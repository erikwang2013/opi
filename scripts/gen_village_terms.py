#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""全国村级（村委会/居委会）地名 → data/raw/village_terms.tsv（word\\tpinyin）。

来源：modood/Administrative-divisions-of-China `dist/villages.csv`（WTFPL，2023 年
统计用区划代码和城乡划分代码，620,573 行；commit + sha256 + 行数三件套钉死）。
原表是机构全名（`多福巷社区居委会`、`楼梓庄村委会`、`小红门村民委员会`），本脚本：
1. 去行政后缀得到地名本体（多福巷 / 楼梓庄 / 小红门 / 岗厦），2 字本体同样保留，
   并补全 `村` / `社区` 两种常用称谓（已有后缀不重复补），作为全国村名与地方名；
2. 注音：先用现有词典（`extra_phrases.tsv` + luna 单字读音 + Unihan kMandarin 兜底）
   做最长前缀匹配（地名多音字如 厦门/六安/乐清 已被前缀词校正），余下按字注音；
   `place_sources` 的地名多音校正（CHAR_FIX / WORD_FIX / PREFIX_FIX）一并生效；
3. 过滤：只留 2–12 个汉字的纯汉字词，跳过已在 luna/extra 词库出现的词（避免同词
   不同拼音的重复条目），拼音按 pinyin.rs SYLLABLES 全切分校验。
产物入库；gen_extra_phrases 作为「村镇地名」层读入。用法（需网络或本地缓存）：
    OPI_VILLAGE_CSV=/path/villages.csv OPI_UNIHAN_ZIP=/path/Unihan.zip \
        python3 scripts/gen_village_terms.py
"""
from __future__ import annotations

import csv
import hashlib
import io
import os
import sys
import urllib.request
from pathlib import Path

from hanzi_freq import (
    gb2312_levels,
    is_cjk,
    load_kmandarin,
    load_variants,
    normalize,
    trad_only,
    unihan_member,
)
from merge_luna_kangxi import read_opid
from place_sources import CHAR_FIX, PREFIX_FIX, WORD_FIX

# 繁体判据（与 gen_extra_phrases 同一口径）：GB2312 内=简体；否则 OpenCC TSCharacters
# （排除自靶行）+ Unihan 兜底。少量村名含「垵/塚/迴」等被该口径判繁的字，跳过后再入表。
TS_URL = (
    "https://raw.githubusercontent.com/BYVoid/OpenCC/ver.1.1.9/data/dictionary/"
    "TSCharacters.txt"
)
TS_SHA256 = "6b5a0a799bea2bb22c001f635eaa3fc2904310f0c08addbff275477a80ecf09a"
_TS = {}


def _is_trad(ch: str) -> bool:
    if not _TS:
        local = os.environ.get("OPI_OPENCC_TS", "")
        if local and os.path.isfile(local):
            text = Path(local).read_text(encoding="utf-8")
        else:
            with urllib.request.urlopen(TS_URL, timeout=120) as r:
                data = r.read()
            if hashlib.sha256(data).hexdigest() != TS_SHA256:
                raise RuntimeError("TSCharacters 摘要与 pin 不符")
            text = data.decode("utf-8")
        ts = {}
        for line in text.splitlines():
            if line.startswith("#") or not line.strip():
                continue
            c = line.split("\t")
            if len(c) == 2:
                ts[c[0]] = set(c[1].split())
        _TS["chars"] = ts
        first, second = gb2312_levels()
        _TS["gb"] = set(first) | set(second)
        _trad, simp = load_variants(unihan_member("Unihan_Variants.txt"))
        _TS["simp"] = simp
    if ch in _TS["gb"]:
        return False
    targets = _TS["chars"].get(ch)
    if targets is not None and ch not in targets:
        return True
    return trad_only(ch, gb=_TS["gb"], simp_of=_TS["simp"])

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "raw" / "village_terms.tsv"
LUNA = ROOT / "android" / "app" / "src" / "main" / "assets" / "luna.opid"
EXTRA = ROOT / "data" / "raw" / "extra_phrases.tsv"

VILLAGE_COMMIT = "c49d495b40ac73eb1a66f6eeae5f8fd10696f035"
VILLAGE_URL = (
    "https://raw.githubusercontent.com/modood/Administrative-divisions-of-China/"
    f"{VILLAGE_COMMIT}/dist/villages.csv"
)
VILLAGE_SHA256 = "31a824829aeef7b472fced6a3f9f8321cbd9fb26661052be98904f9763ec88ce"
VILLAGE_ROWS = 620_573

SUFFIX_GROUPS = (
    ("村民委员会", "village"),
    ("村委会", "village"),
    ("社区居民委员会", "community"),
    ("社区居委会", "community"),
    ("居民委员会", "community"),
    ("居委会", "community"),
    ("社区", "community"),
)

# 常见地名前缀多音校正（补充 place_sources；按最长前缀优先）。
EXTRA_PREFIX_FIX = {
    "六合": "luhe",
    "六安": "luan",
    "乐清": "yueqing",
    "乐亭": "laoting",
    "单县": "shanxian",
}


def fetch() -> str:
    local = os.environ.get("OPI_VILLAGE_CSV", "")
    if local and os.path.isfile(local):
        data = Path(local).read_bytes()
    else:
        with urllib.request.urlopen(VILLAGE_URL, timeout=300) as r:
            data = r.read()
    got = hashlib.sha256(data).hexdigest()
    if got != VILLAGE_SHA256:
        raise RuntimeError(
            f"villages.csv 摘要与 pin 不符：期望 {VILLAGE_SHA256}，实得 {got}"
        )
    return data.decode("utf-8-sig")


def load_names(text: str) -> list[str]:
    rows = list(csv.DictReader(io.StringIO(text)))
    if len(rows) != VILLAGE_ROWS:
        raise RuntimeError(f"villages.csv 行数 {len(rows)} != pin {VILLAGE_ROWS}")
    return [r["name"].strip() for r in rows if r.get("name")]


def split_variants(names: list[str]) -> list[tuple[str, str]]:
    """→ [(词, 组别)]：本体 + 村/社区补全；组别用于统计。"""
    out: list[tuple[str, str]] = []
    seen: set[str] = set()
    for raw in names:
        group = "place"
        base = raw
        for suf, g in SUFFIX_GROUPS:
            if raw.endswith(suf):
                base = raw[: -len(suf)]
                group = g
                break
        while base.endswith("村村"):
            base = base[:-1]
        while base.endswith("社区社区"):
            base = base[:-2]
        for tail in ("委员会", "村委会", "居委会"):
            if base.endswith(tail) and len(base) > len(tail):
                base = base[: -len(tail)]
                break
        # 2027-01-02：用户反馈众多 2 字地名/村名（深圳的岗厦/水围/皇岗/西丽…）输入
        # 拼音后完全查不到候选 —— 裸地名一律保留（含 2 字），补全的「XX村 / XX社区」
        # 照旧；村镇地名层排在常用词库之后，不会挤占常用候选首位。
        candidates = []
        if base.endswith("村") or base.endswith("社区"):
            # 本体已带通名（一村/中关村）：不再补后缀，否则造出「一村村」。
            candidates.append(base)
        else:
            candidates.append(base)
            if group == "village":
                candidates.append(base + "村")
            elif group == "community":
                candidates.append(base + "社区")
        for word in candidates:
            if not (2 <= len(word) <= 12):
                continue
            if not all(is_cjk(c) for c in word):
                continue
            if any(_is_trad(c) for c in word):
                continue
            if word not in seen:
                seen.add(word)
                out.append((word, group))
    return out


TERM_FILES = (
    "village_terms.tsv",
    "geo_terms.tsv",
    "scenic_terms.tsv",
    "legend_terms.tsv",
    "name_terms.tsv",
)


def _term_words() -> set[str]:
    """已并入 extra/luna 的扩展层词集合：重建时先剔除，避免把旧产出当「已存在」
    而把本轮结果整表跳空（2027-01-01 实测踩过：重跑生成器 kept 0）。"""
    out: set[str] = set()
    for name in TERM_FILES:
        p = ROOT / "data" / "raw" / name
        if p.is_file():
            for line in p.read_text(encoding="utf-8").splitlines():
                if line.strip():
                    out.add(line.split("\t", 1)[0])
    # extra_phrases 里 order < 500000 的行就是历次生成的扩展地名/人名层（即使某个
    # 术语文件被重写或暂时少了一行，也不会被误当成「已存在」而漏生成）。
    ep = ROOT / "data" / "raw" / "extra_phrases.tsv"
    if ep.is_file():
        for line in ep.read_text(encoding="utf-8").splitlines():
            cols = line.split("\t")
            if len(cols) >= 3:
                try:
                    if int(cols[2]) < 500_000:
                        out.add(cols[0])
                except ValueError:
                    pass
    return out


def load_existing():
    skip = _term_words()
    words: dict[str, str] = {}
    keys: set[str] = set()
    with EXTRA.open(encoding="utf-8") as f:
        for line in f:
            cols = line.rstrip("\n").split("\t")
            if len(cols) >= 2:
                if cols[1]:
                    keys.add(cols[1])
                if cols[0] not in skip and cols[0] not in words:
                    words[cols[0]] = cols[1]
    luna_rows = read_opid(LUNA)
    luna_words = {w for w, _, _ in luna_rows if w not in skip}
    keys.update(py for _, py, _ in luna_rows if py)
    return words, luna_words, keys


def build_charmap() -> dict[str, str]:
    singles: dict[str, tuple[int, str]] = {}
    for w, py, freq in read_opid(LUNA):
        if len(w) == 1 and (w not in singles or freq > singles[w][0]):
            singles[w] = (freq, py)
    charmap = {w: py for w, (_, py) in singles.items()}
    km = load_kmandarin(unihan_member("Unihan_Readings.txt"))
    for ch, readings in km.items():
        if ch not in charmap and readings:
            charmap[ch] = normalize(readings[0])
    for ch, py in CHAR_FIX.items():
        if ch in charmap:
            charmap[ch] = py
    return charmap


def make_annotator(existing: dict[str, str], charmap: dict[str, str], key_ok):
    max_pref = 8
    # WORD_FIX 里带行政后缀的地名取其短名做前缀校正（六合镇→六合）。
    prefix_fix: dict[str, str] = {}
    for word, py in WORD_FIX.items():
        pinyins = [py] if isinstance(py, str) else list(py)
        if not pinyins:
            continue
        short = word
        for suf in ("街道", "镇", "乡", "区", "县", "市"):
            if short.endswith(suf) and len(short) > len(suf) + 1:
                short = short[: -len(suf)]
                break
        if len(short) >= 2 and short not in prefix_fix:
            prefix_fix[short] = pinyins[0]
    prefix_fix.update(EXTRA_PREFIX_FIX)
    for p, py in PREFIX_FIX.items():
        prefix_fix[p] = py if isinstance(py, str) else "".join(py)
        if isinstance(py, tuple):
            prefix_fix[p] = "".join(py)

    def chars_py(s: str) -> str | None:
        out = []
        for ch in s:
            py = charmap.get(ch)
            if not py:
                return None
            out.append(py)
        return "".join(out)

    def annotate(word: str) -> str | None:
        # 1. 已有多字词最长前缀匹配（4..8 字尽量长；2..3 字也可作前缀）
        for L in range(min(len(word), max_pref), 1, -1):
            p = word[:L]
            if p in existing:
                rest = word[L:]
                rpy = "" if not rest else chars_py(rest)
                if rpy is not None:
                    py = existing[p] + rpy
                    if key_ok(py, SYLS):
                        return py
        for L in range(min(len(word), max_pref), 1, -1):
            p = word[:L]
            if p in prefix_fix:
                rest = word[L:]
                rpy = "" if not rest else chars_py(rest)
                if rpy is not None:
                    py = prefix_fix[p] + rpy
                    if key_ok(py, SYLS):
                        return py
        py = chars_py(word)
        if py is not None and key_ok(py, SYLS):
            return py
        return None

    return annotate


# 延迟从 gen_extra_phrases 导入（避免模块顶层循环）
from gen_extra_phrases import key_ok as _key_ok, load_syllables  # noqa: E402

SYLS = load_syllables()
key_ok = _key_ok


def main() -> int:
    names = load_names(fetch())
    variants = split_variants(names)
    existing, luna_words, existing_keys = load_existing()
    charmap = build_charmap()
    annotate = make_annotator(existing, charmap, key_ok)

    all_words = {w for w, _ in variants}
    out: list[tuple[str, str]] = []
    seen: set[tuple[str, str]] = set()
    skipped_existing = 0
    dropped = 0
    groups = {"village": 0, "community": 0, "place": 0}
    for word, group in variants:
        if word in luna_words or word in existing:
            skipped_existing += 1
            continue
        py = annotate(word)
        if py is None:
            dropped += 1
            continue
        # 2 字裸村名（倪河/坭河/倪浒 这类纯乡村）：只在该拼音键还没有任何词条、且
        # 全国没有同名「XX社区」时补入，避免与既有常用词/三字词抢前缀输入
        # （如 nih → 你好）。2 字社区名（岗厦/水围/皇岗/西丽 等城市地名）照常补入。
        if (len(word) == 2 and py in existing_keys
                and (word + "社区") not in all_words):
            dropped += 1
            continue
        if (word, py) in seen:
            dropped += 1
            continue
        seen.add((word, py))
        groups[group] += 1
        out.append((word, py))
    out.sort(key=lambda e: (len(e[0]), e[0]))
    OUT.write_text("".join(f"{w}\t{py}\n" for w, py in out), encoding="utf-8")
    print(
        f"villages {len(names)} → variants {len(variants)} → kept {len(out)} "
        f"(existing {skipped_existing}, dropped {dropped}, groups {groups}) → {OUT}",
        file=sys.stderr,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
