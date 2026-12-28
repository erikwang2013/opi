#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 erik.xyz
# SPDX-License-Identifier: MIT
#
# 部署静态站点（site/ → 远端目录），推前先跑版本/哈希门禁，推后可选用
# VERIFY_URL 校验线上发布清单。
#
# 用法：
#   scripts/deploy-site.sh <rsync-target> [--dry-run]
# 例：
#   VERIFY_URL=https://opi.erik.xyz scripts/deploy-site.sh user@host:/var/www/opi/
#
# 远端要求：目标目录可由该用户写入；rsync 以 --delay-updates 最后集中改名减少半更新窗口。
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

target="${1:?用法: scripts/deploy-site.sh <rsync-target> [--dry-run]}"
shift
dry_count=0
for arg in "$@"; do
  [ "$arg" = "--dry-run" ] && dry_count=1
done

bash scripts/check-versions.sh >/dev/null
if [ "$dry_count" -eq 1 ]; then
  rsync -rltz --delete --delay-updates --dry-run site/ "$target"
else
  rsync -rltz --delete --delay-updates site/ "$target"
  if [ -n "${VERIFY_URL:-}" ]; then
    python3 scripts/verify-release.py --site-base "$VERIFY_URL"
  fi
fi
