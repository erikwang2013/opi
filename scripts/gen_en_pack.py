#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""英文词表压缩包 `data/raw/en_words.pack`（源词库 + 组合编码，2027-01-01）。

背景：用户要求「词库可以压缩，一份源数词库让词语库匹配组合，减小词库大小，中英文
都可以这样压缩」。与中文 `.opid` v2 同一思路：把 `en_words.tsv` 的 10000 条词形/查询键
拆成「源片段 token（文本片段 + 对应查询键片段）」的组合。单字符 token 保底；再按
「净收益 = 出现次数 × (字数-1) × 2 − token 表成本」挑高频多字符片段（英文常见
前缀/后缀/词根，如 ing/ed/tion/er/…）。解码在 `engine-core/src/english_words.rs`
（`include_bytes!` 内嵌）；`en_words.tsv` 仍是可读真源与测试输入。

布局（little-endian）：
- magic `ENPK`(4) + count u32 + token_count u32 + text_total u32 + key_total u32
- token 表 token_count × 10B：text_off u32 + key_off u32 + text_len u8 + key_len u8
- text blob（UTF-8 片段）+ key blob（ASCII 片段）
- entry 流（按 key 字节序）：每条 = ntok u8 + ntok × u16 token 下标 + freq u32

用法：python3 scripts/gen_en_pack.py（读 data/raw/en_words.tsv，写 en_words.pack）
"""
from __future__ import annotations

import struct
import sys
import unicodedata
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "data" / "raw" / "en_words.tsv"
OUT = ROOT / "data" / "raw" / "en_words.pack"
MAX_TOKENS = 65535
MAX_PIECE_CHARS = 10


def char_key(ch: str) -> str:
    return "".join(
        c for c in unicodedata.normalize("NFKD", ch) if not unicodedata.combining(c)
    ).lower()


def load_rows() -> list[tuple[str, str, int]]:
    rows = []
    for line in SRC.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        word, key, freq = line.rstrip("\n").split("\t")
        rows.append((word, key, int(freq)))
    return rows


def align(word: str, key: str) -> list[tuple[str, str]] | None:
    """文本逐字符 → 对应查询键片段；不能逐字对齐时返回 None（整词兜底 token）。"""
    out = []
    pos = 0
    for ch in word:
        k = char_key(ch)
        if key[pos : pos + len(k)] != k:
            return None
        out.append((ch, k))
        pos += len(k)
    if pos != len(key):
        return None
    return out


def build_tokens(rows, max_tokens: int = MAX_TOKENS) -> tuple[list[tuple[str, str]], list]:
    aligned = [align(w, k) for w, k, _ in rows]
    token_set: set[tuple[str, str]] = set()
    for w, k, _ in rows:
        aligned_pairs = align(w, k)
        if aligned_pairs is None:
            token_set.add((w, k))
        else:
            for pair in aligned_pairs:
                token_set.add(pair)
    # 候选多字符片段：统计每个对齐词的所有 2..MAX 字符子串出现次数。
    cand_counts: dict[tuple[str, str], int] = defaultdict(int)
    for w, k, _ in rows:
        pairs = align(w, k)
        if pairs is None:
            continue
        n = len(pairs)
        for i in range(n):
            text = ""
            key = ""
            for j in range(i, min(n, i + MAX_PIECE_CHARS)):
                text += pairs[j][0]
                key += pairs[j][1]
                ln = j - i + 1
                if ln >= 2:
                    cand_counts[(text, key)] += 1
    scored = []
    for (text, key), count in cand_counts.items():
        if (text, key) in token_set:
            continue
        net = count * (len(text) - 1) * 2 - (10 + len(text.encode()) + len(key.encode()))
        if net > 0:
            scored.append((net, count, len(text), text, key))
    scored.sort(key=lambda x: (-x[0], -x[1], -x[2], x[3], x[4]))
    for _, _, _, text, key in scored:
        if len(token_set) >= max_tokens:
            break
        token_set.add((text, key))
    keys = sorted(token_set)
    # 按净收益重排？ID 顺序不影响体积；保持字典序确定。
    return keys, aligned


def encode(keys, aligned, rows):
    index = {k: i for i, k in enumerate(keys)}
    entries = []
    for (w, k, freq), pairs in zip(rows, aligned):
        if pairs is None:
            seq = [index[(w, k)]]
        else:
            n = len(pairs)
            # DP：最少 token 数；平手取更长片段。
            best = [10**9] * (n + 1)
            choice = [None] * n
            best[n] = 0
            for i in range(n - 1, -1, -1):
                text = ""
                key = ""
                for j in range(i, min(n, i + MAX_PIECE_CHARS)):
                    text += pairs[j][0]
                    key += pairs[j][1]
                    tid = index.get((text, key))
                    if tid is not None:
                        cand = 1 + best[j + 1]
                        if cand < best[i] or (
                            cand == best[i] and choice[i] is not None and (j + 1 - i) > choice[i][1]
                        ):
                            best[i] = cand
                            choice[i] = (tid, j + 1 - i)
            if best[0] >= 10**9:
                seq = [index[(w, k)]]
            else:
                seq = []
                i = 0
                while i < n:
                    tid, step = choice[i]
                    seq.append(tid)
                    i += step
        if not (1 <= len(seq) <= 255):
            raise RuntimeError(f"token 数异常：{w!r} -> {len(seq)}")
        entries.append((k, w, freq, seq))
    entries.sort(key=lambda e: e[0].encode("ascii"))
    return entries


def main() -> int:
    rows = load_rows()
    if len(rows) != 10000:
        raise RuntimeError(f"en_words.tsv 行数 {len(rows)} != 10000")
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--max-tokens", type=int, default=800)
    args = ap.parse_args()
    keys, aligned = build_tokens(rows, args.max_tokens)
    entries = encode(keys, aligned, rows)
    text_blob = bytearray()
    key_blob = bytearray()
    table = bytearray()
    for text, key in keys:
        table += struct.pack("<IIBB", len(text_blob), len(key_blob),
                             len(text.encode("utf-8")), len(key.encode("ascii")))
        text_blob += text.encode("utf-8")
        key_blob += key.encode("ascii")
    out = bytearray()
    out += b"ENPK"
    out += struct.pack("<IIII", len(entries), len(keys), len(text_blob), len(key_blob))
    out += table
    out += text_blob
    out += key_blob
    for _key, _word, freq, seq in entries:
        out.append(len(seq))
        for tid in seq:
            out += struct.pack("<H", tid)
        out += struct.pack("<I", freq)
    OUT.write_bytes(bytes(out))
    print(
        f"en_words {len(rows)} 条 → tokens {len(keys)}，pack {len(out)} 字节 "
        f"（tsv {SRC.stat().st_size} 字节）→ {OUT}",
        file=sys.stderr,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
