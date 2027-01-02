#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

"""简体词组库 → 对应繁体词组层（`data/raw/trad_from_simp.tsv`，产物提交入库）。

用户裁决（2027-01-02）：「简体的词组库，对应的繁体也要有」。把已部署简体主词库
`luna.opid` 里的多字词组按 OpenCC `s2t.json` 做**词组级**简→繁转换，补进繁体库，
让简体词组在繁体模式下都有对应繁体写法（同形词也补，如 沙井 / 多福巷；含地名、
机构、景区、人名与外部词库）。

设计：
- 源是入库资产 `android/app/src/main/assets/luna.opid`（含全部简体词组），
  按 (词形, 拼音) 去重并跳过 `trad_hanzi / trad_phrases / trad_modern /
  trad_idioms / kangxi_trad` 已有的条目（保留既有繁体词排序与词频）；
- 词频取固定区间 `[2_000_000 - 行序]`（按源词频降序排，源词频高的繁体对应也高）：
  该区间**低于** terra 词组段（≥4.8e8）与单字层，**高于** trad_modern 的 50000，
  既不改既有首屏排序，又给新词一个唯一、确定的顺序（避免大量同频并列）；
- 转换需要 OpenCC CLI（`opencc -c s2t.json`；本产物用 1.1.9 生成）。换 OpenCC
  版本会改变个别异体字，重跑后必须过 `cargo test -p opi-tools --test trad_modern`
  等门禁；`--opencc` 可指定可执行文件路径（或带 `LD_LIBRARY_PATH` 的包装脚本）。

许可：luna.opid 含 rime-ice（GPL-3.0-only）等层，整体按 GPL-3.0 分发；本派生层
与 `trad.opid` 随之整体按 GPL-3.0 分发（逐条见 data/raw/LICENSES.md）。

用法：
    python3 scripts/gen_trad_from_simp.py [--luna <luna.opid>] [--opencc opencc]
    python3 scripts/gen_trad_from_simp.py --check   # 校验产物确由当前 luna 生成
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from gen_trad_dict import write_atomic  # noqa: E402
from merge_luna_kangxi import read_opid  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
DEFAULT_LUNA = REPO / "android" / "app" / "src" / "main" / "assets" / "luna.opid"
OUT = REPO / "data" / "raw" / "trad_from_simp.tsv"
EXISTING = (
    REPO / "data" / "raw" / "trad_hanzi.tsv",
    REPO / "data" / "raw" / "trad_phrases.tsv",
    REPO / "data" / "raw" / "trad_modern.tsv",
    REPO / "data" / "raw" / "trad_idioms.tsv",
    REPO / "data" / "raw" / "kangxi_trad.tsv",
)

OPENCC_VERSION = "1.1.9"
# 转换行为指纹：同版本不同词典补丁会改变个别异体字，先钉住已知 s2t 结果。
OPENCC_SENTINELS = (
    ("头发", "頭髮"), ("出发", "出發"), ("计算机", "計算機"), ("里面", "裏面"),
    ("鼠标", "鼠標"), ("软件", "軟件"), ("数据库", "數據庫"),
)
FREQ_TOP = 2_000_000
FREQ_FLOOR = 50_000
MAX_WORD_LEN = 64
BATCH = 50_000


def check_opencc_version(opencc: str) -> None:
    proc = subprocess.run(
        [opencc, "--version"],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
        env=os.environ.copy(),
    )
    out = (proc.stdout or "") + (proc.stderr or "")
    if OPENCC_VERSION not in out:
        raise SystemExit(
            f"OpenCC 版本不匹配（需要 {OPENCC_VERSION}，实际：{out.strip() or '未知'}）"
        )
    want = [t for _, t in OPENCC_SENTINELS]
    got = convert([s for s, _ in OPENCC_SENTINELS], opencc)
    if got != want:
        raise SystemExit(f"OpenCC s2t 转换表指纹不符：{list(zip(got, want))}")


def convert(words: list[str], opencc: str) -> list[str]:
    """一次进程转换整批词；行数必须一一对应（OpenCC 不改行数）。"""
    proc = subprocess.run(
        [opencc, "-c", "s2t.json"],
        input="\n".join(words) + "\n",
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
        env=os.environ.copy(),
    )
    if proc.returncode != 0:
        raise SystemExit(f"opencc 失败（{proc.returncode}）：{proc.stderr}")
    out = proc.stdout.splitlines()
    if len(out) != len(words):
        raise SystemExit(f"OpenCC 行数变了：{len(words)} → {len(out)}")
    return out


def load_existing() -> set[tuple[str, str]]:
    keys: set[tuple[str, str]] = set()
    for path in EXISTING:
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            cols = line.split("\t")
            if len(cols) >= 2 and cols[0] and cols[1]:
                keys.add((cols[0], cols[1]))
    return keys


def build_lines(luna: Path, opencc: str) -> tuple[int, list[str]]:
    check_opencc_version(opencc)
    existing = load_existing()
    rows = [(w, py, f) for w, py, f in read_opid(luna) if len(w) >= 2]
    # 同一 (词形, 拼音) 取源词频最高者（luna 已按位置编码，词频唯一）。
    best: dict[tuple[str, str], int] = {}
    for w, py, f in rows:
        best[(w, py)] = max(best.get((w, py), 0), f)
    src = sorted(best.items(), key=lambda kv: (-kv[1], kv[0]))

    converted: list[tuple[str, str, int]] = []
    for i in range(0, len(src), BATCH):
        chunk = src[i : i + BATCH]
        words = [w for (w, _py), _f in chunk]
        out = convert(words, opencc)
        for ((_w, py), f), tw in zip(chunk, out):
            tw = tw.strip()
            if not tw or len(tw) > MAX_WORD_LEN or any(c.isspace() for c in tw):
                continue
            if (tw, py) in existing:
                continue
            converted.append((tw, py, f))

    # 去重（多个简体词可能转成同一繁体词形）并保留最高源词频。
    uniq: dict[tuple[str, str], int] = {}
    for tw, py, f in converted:
        uniq[(tw, py)] = max(uniq.get((tw, py), 0), f)
    ordered = sorted(uniq.items(), key=lambda kv: (-kv[1], kv[0][0], kv[0][1]))
    if FREQ_TOP - len(ordered) <= FREQ_FLOOR:
        raise SystemExit(f"新增条目 {len(ordered)} 超出词频区间容量")
    lines = [
        f"{tw}\t{py}\t{FREQ_TOP - rank}"
        for rank, ((tw, py), _f) in enumerate(ordered)
    ]
    return len(rows), lines


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--luna", type=Path, default=DEFAULT_LUNA)
    ap.add_argument("--opencc", default="opencc")
    ap.add_argument("--check", action="store_true", help="只校验当前产物与 luna 一致")
    args = ap.parse_args()

    count, lines = build_lines(args.luna, args.opencc)
    if args.check:
        if not OUT.is_file():
            raise SystemExit(f"缺少产物 {OUT.relative_to(REPO)}")
        current = OUT.read_text(encoding="utf-8").splitlines()
        if current != lines:
            raise SystemExit(
                f"{OUT.relative_to(REPO)} 与当前 luna/OpenCC 现算结果不一致"
                f"（文件 {len(current)} 行，现算 {len(lines)} 行）"
            )
        print(f"OK: {OUT.relative_to(REPO)} 与 luna 一致（{len(lines)} 条）")
        return 0
    write_atomic(str(OUT), lines)
    print(
        f"luna 词组 {count} → 新增繁体 {len(lines)} 条 → {OUT.relative_to(REPO)} "
        f"（词频 {FREQ_TOP}..{FREQ_TOP - len(lines) + 1}）"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
