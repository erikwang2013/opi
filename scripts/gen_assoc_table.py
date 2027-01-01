#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""从 .opid 词库与短语表生成语义联想小表（Spec §3.8）。

输出 `root<TAB>suffix<TAB>rank`，无表头；root 字节升序，同 root 按
`(rank desc, len asc, bytes asc)`，与运行时的读取顺序一致。

2027-01-01 质量修订：
- 只接受**词边界对齐**的搭配：在短语中，根必须是该位置按词库最长匹配出的词，
  后缀必须是紧跟在根后的下一个最长匹配词（2–4 字），避免从长地名/机构名中间
  切出 "市人→民医 / 潮州→市潮安" 之类的碎片；
- 过滤合成数字串（`一一一一年`）与三连重复字，丢弃重复后缀与以虚词/行政区划
  后缀收尾的组合；
- 默认跳过 `extra_phrases.tsv` 末尾 order < 500000 的扩展地名/人名层，只从通用
  词短语语料学习搭配；`--min-order 0` 可关闭该过滤（trad 短语表默认全保留）。

用法：
    python3 scripts/gen_assoc_table.py --opid data/generated/luna.opid \
        --phrases data/raw/extra_phrases.tsv --out data/generated/luna.assoc.tsv
"""
from __future__ import annotations

import argparse
import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from merge_luna_kangxi import read_opid  # noqa: E402

# 后缀以这些虚词开头时不成搭配（Spec §3.8 第 4 条；2027-01-01 补着/过/之等，
# 减少「今天→着/过/之」这类虚词续接占位）。
PARTICLES = "的了呢吗啊啦吧得地着过之其于而"
ADMIN_ENDINGS = set("省市区县镇乡村")
NUMERALS = set("〇零一二三四五六七八九十百千万亿两")
DEFAULT_MIN_ORDER = 500_000
MAX_PHRASE_LEN = 10


@dataclass(frozen=True)
class Row:
    root: str
    suffix: str
    rank: int


def is_cjk(ch: str) -> bool:
    return "一" <= ch <= "鿿"


def all_cjk(text: str) -> bool:
    return bool(text) and all(is_cjk(c) for c in text)


def usable_phrase(word: str) -> bool:
    """短语是否可作为搭配语料（长度 4–10、非数字模板、无三连重复字）。"""
    if not (4 <= len(word) <= MAX_PHRASE_LEN) or not all_cjk(word):
        return False
    if any(word[i] == word[i + 1] == word[i + 2] for i in range(len(word) - 2)):
        return False
    return sum(c in NUMERALS for c in word) < len(word) - 1


def load_phrases(path: Path, min_order: int | None = None) -> tuple[list[str], int]:
    """短语表是三列 `word<TAB>pinyin<TAB>order`：只取第一列，非空且全 CJK 才留。

    `min_order` 非 None 时丢弃第三列可解析且小于它的行（扩展地名人名层排在文件尾）。
    """
    phrases: list[str] = []
    skipped = 0
    for line in path.read_text(encoding="utf-8").splitlines():
        cols = line.split("\t")
        word = cols[0].strip()
        if not all_cjk(word):
            skipped += 1
            continue
        if min_order is not None and len(cols) >= 3:
            try:
                if int(cols[2]) < min_order:
                    skipped += 1
                    continue
            except ValueError:
                pass
        phrases.append(word)
    return phrases, skipped


def longest_match(words: dict[str, int], text: str, start: int, max_len: int = 10) -> int:
    limit = min(max_len, len(text) - start)
    for n in range(limit, 0, -1):
        if text[start : start + n] in words:
            return n
    return 0


def phrase_associations(words: dict[str, int], phrase: str):
    """短语内符合词边界/后缀约束的 `(root, suffix)` 对（同一短语内去重）。"""
    if not usable_phrase(phrase):
        return
    n = len(phrase)
    seen: set[tuple[str, str]] = set()
    for i in range(n):
        lr = longest_match(words, phrase, i, 8)
        if lr not in (2, 3):
            continue
        root = phrase[i : i + lr]
        if root[-1] in ADMIN_ENDINGS or all(c in NUMERALS for c in root):
            continue
        j = i + lr
        if j >= n:
            continue
        ls = longest_match(words, phrase, j, 6)
        if not (2 <= ls <= 4):
            continue
        suffix = phrase[j : j + ls]
        if suffix[0] in PARTICLES or suffix[-1] in ADMIN_ENDINGS:
            continue
        if all(c in NUMERALS for c in suffix):
            continue
        if root + suffix in words:
            continue
        pair = (root, suffix)
        if pair not in seen:
            seen.add(pair)
            yield pair


def select_roots(words: dict[str, int], phrases: list[str], roots: int) -> list[str]:
    """按有效搭配出现次数（同次数按字节序）取前 `roots` 个根。"""
    counts: Counter[str] = Counter()
    for phrase in phrases:
        for root, _suffix in phrase_associations(words, phrase):
            counts[root] += 1
    ordered = sorted(
        counts,
        key=lambda r: (-counts[r], -words.get(r, 0), r.encode("utf-8")),
    )
    return ordered[:roots]


def collect_rows(
    roots: list[str],
    words: dict[str, int],
    phrases: list[str],
    cap: int,
    min_count: int = 1,
) -> list[Row]:
    """每个根收集对齐边界的 2–4 字后缀，按出现次数降序取前 `cap`。

    rank = 该后缀在短语语料里跟在根后的出现次数；`min_count` 过滤低支持组合。
    """
    root_set = set(roots)
    counts: dict[str, Counter[str]] = {root: Counter() for root in root_set}
    for phrase in phrases:
        for root, suffix in phrase_associations(words, phrase):
            if root in root_set:
                counts[root][suffix] += 1

    rows: list[Row] = []
    for root, suffixes in counts.items():
        ranked = sorted(
            suffixes.items(),
            key=lambda kv: (-kv[1], len(kv[0]), kv[0].encode("utf-8")),
        )
        picked = 0
        for suffix, count in ranked:
            if count < min_count:
                break
            rows.append(Row(root, suffix, count))
            picked += 1
            if picked >= cap:
                break
    return rows


def format_rows(rows: list[Row]) -> list[str]:
    ordered = sorted(
        rows,
        key=lambda r: (r.root.encode("utf-8"), -r.rank, len(r.suffix), r.suffix.encode("utf-8")),
    )
    return [f"{r.root}\t{r.suffix}\t{r.rank}" for r in ordered]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--opid", type=Path, required=True)
    ap.add_argument("--phrases", type=Path, required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--roots", type=int, default=8000)
    ap.add_argument("--cap", type=int, default=4)
    ap.add_argument("--min-count", type=int, default=1)
    ap.add_argument("--min-order", type=int, default=DEFAULT_MIN_ORDER)
    args = ap.parse_args()

    words: dict[str, int] = {}
    for word, _pinyin, freq in read_opid(args.opid):
        words[word] = max(words.get(word, 0), freq)
    phrases, skipped = load_phrases(args.phrases, args.min_order)
    roots = select_roots(words, phrases, args.roots)
    rows = collect_rows(roots, words, phrases, args.cap, args.min_count)
    lines = format_rows(rows)
    args.out.write_text("\n".join(lines) + ("\n" if lines else ""), encoding="utf-8")
    print(
        f"roots {len(roots)}，pairs {len(rows)}，跳过短语 {skipped}",
        file=sys.stderr,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
