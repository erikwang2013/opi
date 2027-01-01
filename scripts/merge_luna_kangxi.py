#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""把 `data/raw/kangxi_luna.tsv` 并入已部署的 luna.opid，输出合并后的 TSV。

用途（CONTRIBUTING 的 luna 重编配方）：

    python3 scripts/merge_luna_kangxi.py > /tmp/luna.tsv
    cargo run --release -p opi-tools --bin opi-tools -- compile --compact /tmp/luna.tsv \
        data/generated/luna.opid
    cp data/generated/luna.opid android/app/src/main/assets/luna.opid

为什么需要它：luna 的**词条源**是 `gen_luna_dict.py` 的 stdout（不落盘，且需要
上游下载）；已入库的部署副本是唯一现成的完整基线。这里按 .opid 布局（v1/v2/v3）还原
`word\tpinyin\tfreq`，再追加康熙差集（只追加，不改既有行序/词频），交给
opi-tools compile 重新排序序列化。可重复执行；若 luna 已含差集，输出与输入等价
（compile 会去重同一 (pinyin, word)）。

用法：python3 scripts/merge_luna_kangxi.py [--luna <opid>] [--extra <tsv>]
"""
import argparse
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DEFAULT_LUNA = REPO / "android/app/src/main/assets/luna.opid"
DEFAULT_EXTRA = REPO / "data/raw/kangxi_luna.tsv"


def _read_opid_v2(data: bytes) -> list[tuple[str, str, int]]:
    """v2 紧凑格式：源词库 token 组合解码（布局见 crates/engine-data/src/format_compact.rs）。"""
    count = struct.unpack_from("<I", data, 7)[0]
    token_count = struct.unpack_from("<I", data, 11)[0]
    token_total = struct.unpack_from("<I", data, 15)[0]
    word_total = struct.unpack_from("<I", data, 19)[0]
    py_total = struct.unpack_from("<I", data, 23)[0]
    token_table = 27
    word_start = token_table + token_count * 10
    py_start = word_start + word_total
    entry_start = py_start + py_total
    blocks = (count + 63) // 64
    block_start = entry_start + count * 5
    stream_start = block_start + blocks * 4
    tokens: list[tuple[str, str]] = []
    for i in range(token_count):
        rec = token_table + i * 10
        wo, po = struct.unpack_from("<II", data, rec)
        wl, pl = data[rec + 8], data[rec + 9]
        tokens.append(
            (
                data[word_start + wo : word_start + wo + wl].decode("utf-8"),
                data[py_start + po : py_start + po + pl].decode("ascii"),
            )
        )
    if stream_start + token_total * 2 > len(data) - 8:
        raise SystemExit("v2 token 流越界")
    stream = struct.unpack_from(f"<{token_total}H", data, stream_start)
    out = []
    off = 0
    for i in range(count):
        rec = entry_start + i * 5
        if i % 64 == 0:
            stored = struct.unpack_from("<I", data, block_start + (i // 64) * 4)[0]
            if stored != off:
                raise SystemExit("v2 token 块偏移不一致")
        ntok = data[rec]
        freq = struct.unpack_from("<I", data, rec + 1)[0]
        start = off
        off += ntok
        w_parts, py_parts = [], []
        for k in range(ntok):
            tw, tpy = tokens[stream[start + k]]
            w_parts.append(tw)
            py_parts.append(tpy)
        out.append(("".join(w_parts), "".join(py_parts), freq))
    return out


def _read_opid_v3(data: bytes) -> list[tuple[str, str, int]]:
    """v3 去偏移紧凑格式（布局见 crates/engine-data/src/format_packed.rs）。"""
    count = struct.unpack_from("<I", data, 7)[0]
    entry_start = 11
    blocks = (count + 63) // 64
    block_start = entry_start + count * 6
    py_start = block_start + blocks * 8
    pl = [data[entry_start + i * 6] for i in range(count)]
    wl = [data[entry_start + i * 6 + 1] for i in range(count)]
    freq = [struct.unpack_from("<I", data, entry_start + i * 6 + 2)[0] for i in range(count)]
    py_total = sum(pl)
    word_start = py_start + py_total
    out = []
    po = wo = 0
    for i in range(count):
        w = data[word_start + wo : word_start + wo + wl[i]].decode("utf-8")
        py = data[py_start + po : py_start + po + pl[i]].decode("ascii")
        out.append((w, py, freq[i]))
        po += pl[i]
        wo += wl[i]
    return out


def read_opid(path: Path) -> list[tuple[str, str, int]]:
    data = path.read_bytes()
    if data[:4] != b"OPID":
        raise SystemExit(f"不是 OPID：{path}")
    version = struct.unpack_from("<H", data, 4)[0]
    if version == 2:
        return _read_opid_v2(data)
    if version == 3:
        return _read_opid_v3(data)
    if version != 1:
        raise SystemExit(f"OPID 版本不是 1/2/3：{path}")
    count = struct.unpack_from("<I", data, 7)[0]
    table = 11
    pinyin_total = 0
    entries = []
    for i in range(count):
        off = table + i * 14
        po, pl, wo, wl = struct.unpack_from("<IBIB", data, off)
        freq = struct.unpack_from("<I", data, off + 10)[0]
        pinyin_total = max(pinyin_total, po + pl)
        entries.append((po, pl, wo, wl, freq))
    pinyin_at = table + count * 14
    word_at = pinyin_at + pinyin_total
    out = []
    for po, pl, wo, wl, freq in entries:
        py = data[pinyin_at + po : pinyin_at + po + pl].decode("utf-8")
        w = data[word_at + wo : word_at + wo + wl].decode("utf-8")
        out.append((w, py, freq))
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--luna", type=Path, default=DEFAULT_LUNA)
    ap.add_argument("--extra", type=Path, default=DEFAULT_EXTRA)
    args = ap.parse_args()

    rows = read_opid(args.luna)
    extra_text = args.extra.read_text(encoding="utf-8") if args.extra.is_file() else ""
    extra = [line for line in extra_text.splitlines() if line.strip()]
    sys.stdout.write("\n".join(f"{w}\t{py}\t{f}" for w, py, f in rows))
    if rows:
        sys.stdout.write("\n")
    if extra:
        sys.stdout.write("\n".join(extra) + "\n")
    print(f"luna {len(rows)} 条 + 康熙差集 {len(extra)} 条", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
