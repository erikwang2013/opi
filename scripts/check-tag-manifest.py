#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 erik.xyz
# SPDX-License-Identifier: MIT
"""校验发布 tag 内的 site/version.json 与本次发布资产一致。

## 为什么要有这个门禁

发布产物 build 之后再回填 `site/version.json` 的 size/sha256，回填提交曾落在
tag 之后：线上站点正确，但 tag 自带的清单包摘要全是 null，从 tag 重建/部署
不可复现。attach-release 在附资产前运行本脚本，tag 清单不齐或与已归位资产
大小不符就直接失败。
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", type=Path, required=True)
    ap.add_argument("--assets", type=Path, required=True)
    ap.add_argument("--existing", type=Path)
    args = ap.parse_args()
    try:
        data = json.loads(args.manifest.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"!! 读取 tag 清单失败：{exc}", file=sys.stderr)
        return 1
    existing = set()
    if args.existing and args.existing.is_file():
        existing = {line.strip() for line in args.existing.read_text().splitlines() if line.strip()}
    errors: list[str] = []
    packages = data.get("packages")
    if not isinstance(packages, dict) or not packages:
        errors.append("tag version.json 缺少 packages")
        packages = {}
    for platform, tiers in packages.items():
        if not isinstance(tiers, dict):
            continue
        for tier, entry in tiers.items():
            label = f"packages.{platform}.{tier}"
            sha = entry.get("sha256") if isinstance(entry, dict) else None
            size = entry.get("size") if isinstance(entry, dict) else None
            url = entry.get("url") if isinstance(entry, dict) else None
            if not isinstance(sha, str) or len(sha) != 64:
                errors.append(f"{label}: 缺少 64 位 sha256（tag 未回填发布产物）")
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
            elif name not in existing:
                errors.append(f"{label}: Release 与本次资产都找不到 {name}")
    components = data.get("components")
    if isinstance(components, dict):
        for key, entry in components.items():
            if not key.startswith("asr-engine-"):
                continue
            label = f"components.{key}"
            sha = entry.get("sha256") if isinstance(entry, dict) else None
            size = entry.get("size") if isinstance(entry, dict) else None
            url = entry.get("url") if isinstance(entry, dict) else None
            if not isinstance(sha, str) or len(sha) != 64:
                errors.append(f"{label}: 缺少 64 位 sha256")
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
            elif name not in existing:
                errors.append(f"{label}: Release 与本次资产都找不到 {name}")
    if errors:
        for err in errors:
            print(f"!! {err}", file=sys.stderr)
        return 1
    print(f"OK: tag 清单 {len(packages)} 个平台与发布资产一致")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
