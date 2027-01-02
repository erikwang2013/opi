#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""`gen_extra_phrases.py` 的上游解析器与共享工具（2026-10-11 拆出）。

拆出去的原因：`gen_extra_phrases.py` 贴着 500 行门禁，加 OpenCC 繁简判据就超
（照 `symbol_keywords.py` 从 `gen_symbols.py` 拆出的先例）。解析器把上游文本转成
内存行；`order_columns` 负责扩展层词频编码，`self_test` 做注音准确率自检——过滤
与排序策略仍留在生成器里。
"""
import json
import re
import sys
from collections import Counter
from pathlib import Path

from hanzi_freq import is_cjk, normalize


def parse_ice(text: str) -> list:
    """rime dict.yaml 正文 → [(word, [音节...], weight)]（front-matter 至 '...' 止）。"""
    rows, started = [], False
    for line in text.splitlines():
        if not started:
            if line.strip() == "...":
                started = True
            continue
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        rows.append((parts[0], parts[1].split(), int(parts[2])))
    return rows


def parse_essay(text: str) -> list:
    out = []
    for line in text.splitlines():
        if not line:
            continue
        w, _, f = line.partition("\t")
        out.append((w, int(f) if f.strip().isdigit() else 0))
    return out


def parse_thuocl(text: str) -> list:
    out = []
    for line in text.splitlines():
        if not line.strip():
            continue
        w, _, d = line.partition("\t")
        out.append((w.strip(), int(d.strip()) if d.strip().isdigit() else 0))
    return out


def parse_manual(path: Path, expect_n: int) -> list:
    """人工表 `word\t拼音`（拼音人工写死）；行数不符即 FATAL（防手滑）。"""
    if expect_n == 0:
        raise RuntimeError("先填 %s 的实测行数（常量 0 是防呆，不是可用值）" % path.name)
    lines = [l for l in path.read_text(encoding="utf-8").splitlines() if l.strip()]
    if len(lines) != expect_n:
        raise RuntimeError("%s 行数 %d != 常量 %d：改表必须同改常量"
                           % (path.name, len(lines), expect_n))
    out = []
    for l in lines:
        w, _, k = l.partition("\t")
        out.append((w.strip(), k.strip()))
    return out


def parse_idiom(text: str) -> list:
    out = []
    for d in json.loads(text):
        # 上游部分长成语的拼音用全角逗号连在一起（`xī，wù`），按分隔符切开，
        # 否则会因 token 数不等于汉字数被对齐门误丢（2027-01-02）。
        toks = [t for t in re.split(r"[\s,，、;；]+", d.get("pinyin", "").strip()) if t]
        out.append((d["word"], toks, d.get("abbreviation", "")))
    return out


def _strip_parens(s: str) -> str:
    for _ in range(5):
        ns = re.sub(r"（[^（）]*）", "", s)
        if ns == s:
            break
        s = ns
    return s


def parse_xie(text: str) -> list:
    out = []
    seen = set()
    for d in json.loads(text):
        riddle = str(d.get("riddle", ""))
        answer = str(d.get("answer", ""))
        # 上游有 158 条把拼音注释的括号劈进 riddle/answer 两栏；单栏内括号不配对，
        # 合并后会把「——」吞进括号里。直接丢弃这些损坏条目。
        if riddle.count("（") != riddle.count("）") or answer.count("（") != answer.count("）"):
            continue
        s = _strip_parens(riddle) + "——" + _strip_parens(answer)
        s = re.sub(r"[A-Za-z0-9]+", "", s)
        s = re.sub(r"\s+", "", s)
        s = "".join(
            {";": "；", ",": "，", ":": "：", "{": "（", "}": "）", "-": "", "~": "～"}.get(c, c)
            for c in s
        ).strip("；;，,")
        if "——" not in s or s.startswith("——") or s.endswith("——") or s in seen:
            continue
        seen.add(s)
        out.append(s)
    return out


def order_columns(total: int, split_at: int | None, cutoff: int) -> list[int]:
    """生成 `extra_phrases.tsv` 的 order 列：扩展层固定在 cutoff 以下（见 gen_extra）。"""
    if split_at is None:
        return [total - i for i in range(total)]
    return [cutoff + (split_at - i) for i in range(split_at)] + [
        cutoff - 1 - j for j in range(total - split_at)
    ]


def parse_ts(text: str) -> dict:
    """OpenCC TSCharacters.txt → {繁形字: {候选简形字...}}。

    ⚠️ **含自靶的行不是纯繁形**：`乾 → 干 乾`、`覆 → 覆 复` 这类把原字也列进目标
    （该字形在简体语境里另有合法读音/用法，如 乾隆/覆盖）—— 判繁时必须先排除自靶，
    否则会把 乾隆 这类词整批误杀（旧的 Unihan 判据正是为规避这类误报才加 GB 门）。
    本函数的调用方（生成器的 `is_trad`）负责 `ch not in targets` 这条判断。"""
    ts: dict = {}
    for line in text.splitlines():
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 2 or not parts[0] or not parts[1].strip():
            continue
        ts.setdefault(parts[0], set()).update(parts[1].split())
    return ts


def self_test(note, readings, probe: list, rng, sample_n: int, accuracy_min: float) -> None:
    """拿 base/ext 的真拼音当标准答案：剥掉重注逐词比对；打印错字榜。"""
    sample = rng.sample(probe, min(sample_n, len(probe)))
    ok = 0
    char_err: Counter = Counter()
    examples: dict = {}
    for word, toks, _wt in sample:
        ours_true = "".join(normalize(t) for t in toks)
        our, _conf = note(word)
        if our == ours_true:
            ok += 1
            continue
        got = readings(word)
        if got is None:
            continue
        ours, _ = got
        if len(ours) == len(ours_true):
            cjk = [c for c in word if is_cjk(c)]
            i = 0
            for ch, tok in zip(cjk, toks):
                ln = len(normalize(tok))
                if ours[i : i + ln] != normalize(tok):
                    char_err[ch] += 1
                    examples.setdefault(ch, word)
                i += ln
    acc = ok / len(sample)
    print("注音自测（vs base/ext 真拼音，n=%d）：逐词一致 %.1f%%（下限 %.0f%%）"
          % (len(sample), 100 * acc, 100 * accuracy_min), file=sys.stderr)
    if acc < accuracy_min:
        raise RuntimeError("注音准确率 %.3f < 下限 %.2f —— 先补错字榜/覆盖表"
                           % (acc, accuracy_min))
    if char_err:
        print("错字榜（供补 reading_overrides.tsv）：" + "、".join(
            "%s(%d，如%s)" % (c, n, examples[c]) for c, n in char_err.most_common(20)),
            file=sys.stderr)
