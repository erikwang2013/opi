#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
"""校验发布清单（site/version.json，main 不带站点时取自 dev）与本次发布资产一致。

发布产物 build 之后再回填 `site/version.json` 的 size/sha256，回填提交曾落在
tag 之后：线上站点正确，但 tag 自带的清单包摘要全是 null，从 tag 重建/部署
不可复现。attach-release 在附资产前运行本脚本，清单不齐、版本不符或与已归位资产
大小/摘要不符就直接失败。本地资产逐文件计算 SHA-256；只有 Release 已存在而本次
没带到的条目只能核存在性（调用方应尽量带齐资产）。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import string
import sys
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def is_sha256(value: object) -> bool:
    return isinstance(value, str) and len(value) == 64 and all(c in string.hexdigits for c in value)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", type=Path, required=True)
    ap.add_argument("--version", help="期望的清单版本号（不含 v 前缀）")
    ap.add_argument("--assets", type=Path, required=True)
    ap.add_argument("--existing", type=Path)
    ap.add_argument(
        "--existing-meta",
        type=Path,
        help="Release 现有资产元数据 TSV（name\tsize\tsha256:hex），用于把未随本次归位的资产也纳入哈希校验",
    )
    args = ap.parse_args()
    try:
        data = json.loads(args.manifest.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"!! 读取 tag 清单失败：{exc}", file=sys.stderr)
        return 1
    existing = set()
    if args.existing and args.existing.is_file():
        existing = {line.strip() for line in args.existing.read_text().splitlines() if line.strip()}
    existing_meta: dict[str, tuple[int, str]] = {}
    if args.existing_meta and args.existing_meta.is_file():
        for line in args.existing_meta.read_text().splitlines():
            parts = line.split("\t")
            if not parts or not parts[0].strip():
                continue
            name = parts[0].strip()
            try:
                size = int(parts[1]) if len(parts) > 1 and parts[1].strip() else 0
            except ValueError:
                size = 0
            digest = parts[2].strip() if len(parts) > 2 else ""
            existing.add(name)
            existing_meta[name] = (size, digest)
    errors: list[str] = []
    if args.version and str(data.get("version")) != args.version:
        errors.append(f"清单版本 {data.get('version')} ≠ 期望版本 {args.version}")
    packages = data.get("packages")
    if not isinstance(packages, dict) or not packages:
        errors.append("tag version.json 缺少 packages")
        packages = {}

    entries: list[tuple[str, object, bool]] = []
    for platform, tiers in packages.items():
        if isinstance(tiers, dict):
            for tier, entry in tiers.items():
                entries.append((f"packages.{platform}.{tier}", entry, True))
    components = data.get("components")
    if components is not None and not isinstance(components, dict):
        errors.append("tag version.json components 不是对象")
    elif isinstance(components, dict):
        for key, entry in components.items():
            # dicts/asr 模型包直接部署在站点（不进 GitHub Release），其余组件随 Release。
            entries.append((f"components.{key}", entry, key.startswith("asr-engine-")))

    for label, entry, require_presence in entries:
        sha = entry.get("sha256") if isinstance(entry, dict) else None
        size = entry.get("size") if isinstance(entry, dict) else None
        url = entry.get("url") if isinstance(entry, dict) else None
        if not is_sha256(sha):
            errors.append(f"{label}: 缺少 64 位十六进制 sha256（tag 未回填发布产物）")
        if not isinstance(size, int):
            errors.append(f"{label}: 缺少 size")
        if not isinstance(url, str) or "/" not in url:
            errors.append(f"{label}: 缺少下载 url")
            continue
        name = url.rsplit("/", 1)[-1]
        path = args.assets / name
        if path.is_file():
            if isinstance(size, int) and path.stat().st_size != size:
                errors.append(f"{label}: 资产大小 {path.stat().st_size} ≠ tag 清单 {size}")
            if is_sha256(sha):
                got = sha256_file(path)
                if got != sha.lower():
                    errors.append(f"{label}: 资产 sha256 {got} ≠ tag 清单 {sha}")
        elif name not in existing:
            if require_presence or not label.startswith("components."):
                errors.append(f"{label}: Release 与本次资产都找不到 {name}")
        else:
            meta = existing_meta.get(name)
            if meta is not None:
                ex_size, ex_digest = meta
                if ex_size > 0 and isinstance(size, int) and ex_size != size:
                    errors.append(f"{label}: Release 现有资产大小 {ex_size} ≠ tag 清单 {size}")
                if is_sha256(sha):
                    if not ex_digest.lower().startswith("sha256:"):
                        errors.append(f"{label}: Release 现有资产缺少 sha256 摘要，无法校验")
                    else:
                        got = ex_digest.split(":", 1)[1].strip().lower()
                        if got != sha.lower():
                            errors.append(f"{label}: Release 现有资产 sha256 {got} ≠ tag 清单 {sha}")
    if errors:
        for err in errors:
            print(f"!! {err}", file=sys.stderr)
        return 1
    print(f"OK: 清单 {len(packages)} 个平台与 {len(entries)} 项资产一致")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
