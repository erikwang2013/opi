#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""康熙字典释义中的字组词 → `data/raw/kangxi_dialect_terms.tsv`（河南话补充层）。

用户裁决（2027-01-02）：「河南话对应的语句在康熙大字典可以找到对应字组词，你全都
找出来，加到词组。」从 `data/raw/dialect_terms.tsv` 的河南话词句取出用字，逐个
读取 `shunshi-kangxi-core@0.1.1` 的 `defs.json.gz`（与 `gen_kangxi_dict.py` 同一
不可变 tarball pin），抽取「：」后的释义示例（去掉括号注与 ASCII，按「。」切分，
保留 2–30 字的纯汉字组合/短句），按现有词典最长前缀 + luna 单字读音 + Unihan 注音，
输出 `word\tpinyin` 两列（已入库）。gen_extra_phrases 作为「康熙河南话」层读入，
`trad_from_simp` 同步生成对应繁体。

用法：python3 scripts/gen_kangxi_dialect_terms.py [--tarball <kangxi-core.tgz>]
"""
from __future__ import annotations

import argparse
import gzip
import io
import json
import re
import sys
import tarfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from gen_kangxi_dict import fetch_tarball  # noqa: E402
from gen_village_terms import (  # noqa: E402
    EXT_ORDER_MAX,
    LUNA,
    SYLS,
    TERM_FILES,
    build_charmap,
    key_ok,
    load_existing,
    make_annotator,
    read_opid,
)

REPO = Path(__file__).resolve().parent.parent
DIALECT = REPO / "data" / "raw" / "dialect_terms.tsv"
OUT = REPO / "data" / "raw" / "kangxi_dialect_terms.tsv"
EXTRA = REPO / "data" / "raw" / "extra_phrases.tsv"
MANUAL = REPO / "data" / "raw" / "extra_manual.tsv"
MAX_WORD_LEN = 30
# 康熙现代释义里的排印残片（不是词），人工剔除。
BAD_EXAMPLES = {"一地水", "汤雪"}
SENTENCE_CHARS = set("我你他她它们这那哪谁吗呢吧啊呀哦嗯")


def definitions(tgz: bytes) -> dict:
    with tarfile.open(fileobj=io.BytesIO(tgz)) as t:
        f = t.extractfile("package/data/defs.json.gz")
        if f is None:
            raise SystemExit("康熙包里没有 package/data/defs.json.gz")
        return json.load(gzip.open(f))


def parse_examples(text: str) -> list[str]:
    """`字` 的现代释义 → 示例词句（去括号解释，仅保留纯汉字）。"""
    for _ in range(4):
        ns = re.sub(r"[（(][^（）()]*[）)]", "", text)
        if ns == text:
            break
        text = ns
    text = re.sub(r"“.*?”", "", text)
    text = re.sub(r"[A-Za-z0-9]+", "", text)
    out: list[str] = []
    for sense in re.split(r"[；;]", text):
        if "：" not in sense:
            continue
        for part in re.split(r"[。，、！？!?,：:]", sense.split("：", 1)[1]):
            word = "".join(c for c in part if "一" <= c <= "鿿")
            if 2 <= len(word) <= MAX_WORD_LEN:
                out.append(word)
    return out


def sentence_like(word: str) -> bool:
    """释义里的完整句子/残句（代词、语气词开头结尾）不收，只留词与短语。"""
    if any(c in SENTENCE_CHARS for c in word) or word in BAD_EXAMPLES:
        return True
    return len(word) >= 3 and word.endswith(("了", "着", "的"))


def occupied_words() -> set[str]:
    """现有词典（不含旧的康熙河南话层本身）里已有的词；重建时跳过，避免重复。"""
    old_kx = {
        line.split("\t")[0]
        for line in OUT.read_text(encoding="utf-8").splitlines()
        if line.strip()
    } if OUT.is_file() else set()
    regular: set[str] = set()
    ext: set[str] = set()
    for line in EXTRA.read_text(encoding="utf-8").splitlines():
        cols = line.split("\t")
        if len(cols) < 3:
            continue
        (regular if int(cols[2]) >= EXT_ORDER_MAX else ext).add(cols[0])
    if MANUAL.is_file():
        regular |= {
            line.split("\t")[0] for line in MANUAL.read_text(encoding="utf-8").splitlines()
            if line.strip()
        }
    for name in TERM_FILES:
        if name == OUT.name:
            continue
        p = REPO / "data" / "raw" / name
        if p.is_file():
            ext |= {
                line.split("\t")[0] for line in p.read_text(encoding="utf-8").splitlines()
                if line.strip()
            }
    luna_words = {w for w, _, _ in read_opid(LUNA)}
    return regular | (ext - old_kx) | (luna_words - ext)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tarball", default=None, help="已下载的 shunshi-kangxi-core tgz")
    args = ap.parse_args()

    dialect = [
        line.split("\t")[0]
        for line in DIALECT.read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]
    chars = sorted({c for w in dialect for c in w if "一" <= c <= "鿿"})
    defs = definitions(fetch_tarball(args.tarball))

    examples: set[str] = set()
    for ch in chars:
        examples.update(parse_examples(defs.get(ch, "")))

    occupied = occupied_words()
    existing, _ = load_existing()
    annotate = make_annotator(existing, build_charmap(), key_ok)
    rows: list[tuple[str, str]] = []
    skipped = 0
    dup = 0
    for word in sorted(examples):
        if word in occupied:
            dup += 1
            continue
        if sentence_like(word):
            continue
        py = annotate(word)
        if py is None or not key_ok(py, SYLS):
            skipped += 1
            continue
        rows.append((word, py))
    OUT.write_text("".join(f"{w}\t{py}\n" for w, py in rows), encoding="utf-8")
    print(
        f"河南话用字 {len(chars)}，康熙示例 {len(examples)}，已有词跳过 {dup}，"
        f"新增 {len(rows)}（注音失败 {skipped}）→ {OUT.relative_to(REPO)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
