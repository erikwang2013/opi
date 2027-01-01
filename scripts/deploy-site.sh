#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# 部署静态站点（site/ → 远端目录）。先校验本地发布清单/体积/哈希，再分两次 rsync：
#   1) 站点文件（排除 download/）允许删除陈旧文件；
#   2) download/ 只增改不删除 —— 旧版本目录必须留在服务器上。
# 推后可选 VERIFY_URL 用完整 SHA-256 校验线上清单。
#
# 用法：
#   scripts/deploy-site.sh <rsync-target> [--dry-run]
# 例：
#   VERIFY_URL=https://opi.erik.xyz scripts/deploy-site.sh user@host:/var/www/opi/
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

target="${1:?用法: scripts/deploy-site.sh <rsync-target> [--dry-run]}"
shift
dry_count=0
for arg in "$@"; do
  [ "$arg" = "--dry-run" ] && dry_count=1
done

# 发布前门禁：版本/清单一致 + 本地文件齐全 + 体积/SHA-256 全部对得上。
OPI_VERIFY_HASH=1 bash scripts/check-versions.sh >/dev/null
python3 - <<'CHECK'
import json, sys
from pathlib import Path
v = json.load(open('site/version.json'))
urls = [e['url'] for tiers in v.get('packages', {}).values() for e in tiers.values()]
urls += [e['url'] for e in v.get('components', {}).values()]
missing = []
for url in urls:
    rel = url.split('/download/', 1)[-1]
    if not (Path('site/download') / rel).is_file():
        missing.append(rel)
if missing:
    print('!! 本地缺少发布文件（先下载/构建到 site/download/）：', file=sys.stderr)
    for m in missing:
        print('   ' + m, file=sys.stderr)
    sys.exit(1)
CHECK

target_dl="${target%/}/download/"
if [ "$dry_count" -eq 1 ]; then
  rsync -rltz --delete --delay-updates --dry-run --exclude '/download/' site/ "$target"
  rsync -rltz --delay-updates --dry-run site/download/ "$target_dl"
else
  rsync -rltz --delete --delay-updates --exclude '/download/' site/ "$target"
  # download/ 不带 --delete：保留服务器上的历史版本目录。
  rsync -rltz --delay-updates site/download/ "$target_dl"
  if [ -n "${VERIFY_URL:-}" ]; then
    python3 scripts/verify-release.py --site-base "$VERIFY_URL" --hash
  fi
fi
