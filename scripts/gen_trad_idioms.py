#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""上游成语里的繁体专形条目 → `data/raw/trad_idioms.tsv`（繁体补充层，产物入库）。

用户裁决（2027-01-02）：简繁词库都要有成语。`gen_extra_phrases` 按「简体库不得混
繁体字形」把 upstream 中 147 条含繁体专形字的成语整条丢弃，其中 12 条已在 trad
既有源里，其余 135 条本脚本原形保留进繁体库（不转成简体，避免把异体/古字改坏）。

数据源与 `gen_extra_phrases.py` 同一 pin（chinese-xinhua idiom.json）、同一 OpenCC
TSCharacters 与 Unihan 判繁口径；需要 OpenCC TSCharacters / Unihan 时仍校验 pin。
产物词频 `3_000_000 - rank`（低于 terra 词组段、独立于 `trad_from_simp` 的 200 万段）。

用法：python3 scripts/gen_trad_idioms.py [--idiom <idiom.json>]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from extra_sources import parse_idiom, parse_ts  # noqa: E402
from gen_extra_phrases import IDIOM, OPENCC, fetch, key_ok, load_syllables  # noqa: E402
from hanzi_freq import (  # noqa: E402
    gb2312_levels,
    load_variants,
    normalize,
    unihan_member,
)

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "data" / "raw" / "trad_idioms.tsv"
EXISTING = (
    REPO / "data" / "raw" / "trad_hanzi.tsv",
    REPO / "data" / "raw" / "trad_phrases.tsv",
    REPO / "data" / "raw" / "trad_modern.tsv",
    REPO / "data" / "raw" / "trad_from_simp.tsv",
    REPO / "data" / "raw" / "kangxi_trad.tsv",
)
FREQ_TOP = 3_000_000
EXPECTED_TRAD_ONLY = 135


def existing_keys() -> set[tuple[str, str]]:
    keys: set[tuple[str, str]] = set()
    for path in EXISTING:
        if not path.is_file() or path == OUT:
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            cols = line.split("\t")
            if len(cols) >= 2 and cols[0] and cols[1]:
                keys.add((cols[0], cols[1]))
    return keys


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--idiom", type=Path, default=None, help="本地 idiom.json（缺省按 pin 下载）")
    args = ap.parse_args()
    text = (
        args.idiom.read_text(encoding="utf-8")
        if args.idiom
        else fetch(IDIOM[0], IDIOM[1])
    )
    rows = parse_idiom(text)
    if len(rows) != IDIOM[2]:
        raise SystemExit(f"idiom 行数 {len(rows)} != pin {IDIOM[2]}")

    first, second = gb2312_levels()
    gb = set(first) | set(second)
    _, simp_of = load_variants(unihan_member("Unihan_Variants.txt"))
    ts = parse_ts(fetch(OPENCC[0], OPENCC[1]))
    if len(ts) != OPENCC[2]:
        raise SystemExit(f"TSCharacters 行数 {len(ts)} != pin {OPENCC[2]}")

    def is_trad(ch: str) -> bool:
        if ch in gb:
            return False
        targets = ts.get(ch)
        if targets is not None and ch not in targets:
            return True
        return any(v in gb for v in simp_of.get(ch, []))

    syls = load_syllables()
    existing = existing_keys()
    found: list[tuple[str, str]] = []
    for word, toks, _abbr in rows:
        if not any(is_trad(ch) for ch in word):
            continue
        cjk = [ch for ch in word if "一" <= ch <= "鿿"]
        if len(toks) != len(cjk):
            raise SystemExit(f"繁体成语拼音对齐失败：{word!r} {toks!r}")
        py = "".join(normalize(t) for t in toks)
        if not key_ok(py, syls):
            raise SystemExit(f"繁体成语拼音非法：{word!r} -> {py!r}")
        if (word, py) not in existing:
            found.append((word, py))
    if len(found) != EXPECTED_TRAD_ONLY:
        raise SystemExit(f"繁体专形成语 {len(found)} 条 != 预期 {EXPECTED_TRAD_ONLY}")  # 147 条中 12 条已在既有 trad 源
    found.sort(key=lambda e: (e[0], e[1]))
    if FREQ_TOP - len(found) <= 50_000:
        raise SystemExit("繁体成语层超出词频区间")
    lines = [f"{w}\t{py}\t{FREQ_TOP - i}" for i, (w, py) in enumerate(found)]
    OUT.write_text("".join(line + "\n" for line in lines), encoding="utf-8")
    print(f"繁体专形成语 {len(found)} 条 → {OUT.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
