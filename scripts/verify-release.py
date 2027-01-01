#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
"""校验线上发布清单与下载文件（补上 CI checkout 没有分发产物时跳过的门禁）。

用法：
  python3 scripts/verify-release.py [--site-base https://opi.erik.xyz] [--hash]

默认只做 HEAD 存在性 + Content-Length 与 version.json 的 size 对比；
--hash 会流式下载每个文件并核对 SHA-256（文件较大，按需使用）。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import sys
import urllib.error
import urllib.request

UA = "opi-verify-release/1.0"


def fetch(url: str, method: str = "GET", headers: dict[str, str] | None = None, stream=None):
    req = urllib.request.Request(url, method=method, headers={"User-Agent": UA, **(headers or {})})
    return urllib.request.urlopen(req, timeout=30)


def check_entry(label: str, entry: dict, base: str, want_hash: bool, errors: list[str]) -> None:
    url = entry.get("url")
    if not isinstance(url, str) or not url.startswith("https://"):
        errors.append(f"{label}: url 缺失或不是 https")
        return
    if not url.startswith(base.rstrip("/") + "/"):
        errors.append(f"{label}: url 不属于站点 {base}: {url}")
        return
    size = entry.get("size")
    sha = entry.get("sha256")
    if not isinstance(sha, str) or len(sha) != 64:
        errors.append(f"{label}: 缺少有效 sha256")
        return
    if not isinstance(size, int):
        errors.append(f"{label}: 缺少有效 size")
        return
    try:
        with fetch(url, method="HEAD") as resp:
            if resp.status != 200:
                errors.append(f"{label}: HTTP {resp.status}")
                return
            length = resp.headers.get("Content-Length")
            if length is not None and int(length) != size:
                errors.append(f"{label}: Content-Length {length} ≠ size {size}")
                return
        if want_hash:
            digest = hashlib.sha256()
            total = 0
            with fetch(url) as resp:
                while True:
                    chunk = resp.read(1 << 20)
                    if not chunk:
                        break
                    total += len(chunk)
                    digest.update(chunk)
            if total != size:
                errors.append(f"{label}: 实际大小 {total} ≠ size {size}")
            elif digest.hexdigest() != sha.lower():
                errors.append(f"{label}: sha256 不符")
        elif length is None:
            # 无 Content-Length（chunked）时用 Range 探测总长度，不能再静默跳过。
            try:
                with fetch(url, headers={"Range": "bytes=0-0"}) as resp:
                    cr = resp.headers.get("Content-Range", "")
                    total = int(cr.rsplit("/", 1)[-1]) if "/" in cr else None
            except (urllib.error.URLError, TimeoutError, ValueError):
                total = None
            if total is None:
                errors.append(f"{label}: 无法获取文件大小（无 Content-Length/Content-Range）")
            elif total != size:
                errors.append(f"{label}: 实际大小 {total} ≠ size {size}")
    except (urllib.error.URLError, TimeoutError, ValueError) as exc:
        errors.append(f"{label}: 请求失败 {exc}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--site-base", default="https://opi.erik.xyz")
    parser.add_argument("--hash", action="store_true", help="下载并校验每个文件的 SHA-256")
    args = parser.parse_args()
    base = args.site_base.rstrip("/")
    errors: list[str] = []
    try:
        with fetch(f"{base}/version.json") as resp:
            data = json.load(resp)
    except Exception as exc:  # noqa: BLE001 - 命令行校验脚本，直接报告原因
        print(f"!! 读取 {base}/version.json 失败：{exc}", file=sys.stderr)
        return 1
    version = data.get("version")
    if not isinstance(version, str) or not version:
        errors.append("version.json 缺少 version")
    packages = data.get("packages")
    if not isinstance(packages, dict) or not packages:
        errors.append("version.json 缺少 packages")
    else:
        for platform, tiers in packages.items():
            if not isinstance(tiers, dict):
                continue
            for tier, entry in tiers.items():
                check_entry(f"packages.{platform}.{tier}", entry, base, args.hash, errors)
    components = data.get("components")
    if isinstance(components, dict):
        for name, entry in components.items():
            check_entry(f"components.{name}", entry, base, args.hash, errors)
    if errors:
        for err in errors:
            print(f"!! {err}", file=sys.stderr)
        return 1
    print(f"OK: {base} version {version} 清单与下载文件一致")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
