#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# 跨端版本一致性门禁：唯一真源是 `Cargo.toml` 的 `[workspace.package] version`。
# 校验各端写死的版本位 —— 鸿蒙 `versionName`/`versionCode`、Android `versionName`、
# desktop `opiAppVersion`、iOS/macOS `Info.plist`、Windows 安装器的 ISCC 用法示例、
# 站点 `version.json`。
#
# Android 的 `versionCode` **不在这里**：它是独立递增计数器（97→98→…，docs/install/
# android.md §3.2），不是 maj.min.pat 编码；「versionName 变了必须严格变大」那条判据
# 需要对比最新 release tag，放在 ci.yml 的 versions job（那里才取 tag）。
#
# **stdout 只打印版本号**（CI 的 artifact 名从这里取），诊断一律走 stderr ——
# 否则 `ver="$(scripts/check-versions.sh)"` 会把诊断文本一起吞进变量。
#
# 用法：
#   scripts/check-versions.sh      # 全一致 → stdout 打印 1.26.4；否则非零退出
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

# 真源的取法与形态校验只有一份实现（scripts/apple/version.sh），不在这里抄第二份。
v="$(bash scripts/apple/version.sh)"
IFS=. read -r major minor patch <<<"$v"
# 鸿蒙 versionCode 的构造规则（1.26.4 → 12604）。10# 前缀是必须的：
# bash 算术把带前导零的数当八进制，1.08.0 会直接报 "value too great for base"。
want_code=$((10#$major * 10000 + 10#$minor * 100 + 10#$patch))

fail=0
check() { # 文件 字段 实际值 期望值
  if [ -z "$3" ]; then
    echo "!! $1: 取不到 $2" >&2
    fail=1
  elif [ "$3" != "$4" ]; then
    echo "!! $1: $2=$3 ≠ $4" >&2
    fail=1
  fi
}

plist_str() { # 文件 key → 值；key 与 <string> 之间允许夹注释行（iOS 那份就夹了）
  awk -v key="$2" '
    !found && index($0, "<key>" key "</key>") { found = 1; next }
    found && /<string>/ {
      sub(/^.*<string>/, ""); sub(/<\/string>.*$/, ""); print; exit
    }
  ' "$1"
}

check harmony/AppScope/app.json5 versionName \
  "$(sed -n 's/^[[:space:]]*"versionName"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' harmony/AppScope/app.json5)" \
  "$v"
check harmony/AppScope/app.json5 versionCode \
  "$(sed -n 's/^[[:space:]]*"versionCode"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' harmony/AppScope/app.json5)" \
  "$want_code"
check harmony/entry/oh-package.json5 version \
  "$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' harmony/entry/oh-package.json5)" \
  "$v"
check android/app/build.gradle.kts versionName \
  "$(sed -n 's/^[[:space:]]*versionName = "\(.*\)"/\1/p' android/app/build.gradle.kts)" \
  "$v"
check desktop/build.gradle.kts opiAppVersion \
  "$(sed -n 's/^val opiAppVersion = "\(.*\)"/\1/p' desktop/build.gradle.kts)" \
  "$v"
check ios/Info.plist CFBundleShortVersionString \
  "$(plist_str ios/Info.plist CFBundleShortVersionString)" "$v"
check macos/Info.plist CFBundleShortVersionString \
  "$(plist_str macos/Info.plist CFBundleShortVersionString)" "$v"
check macos/Info.plist CFBundleVersion \
  "$(plist_str macos/Info.plist CFBundleVersion)" "$v"
# 真正的 AppVersion 由 CI 从 Cargo.toml 传进来；这里守的是文件头那句用法示例
# （发版清单里的一格，历史上有过漂移）。
check scripts/windows/opi.iss 'ISCC /DAppVersion 示例' \
  "$(sed -n 's/^; *ISCC\.exe \/DAppVersion=\([0-9][0-9.]*\).*/\1/p' scripts/windows/opi.iss)" \
  "$v"
# 静态站点只在 dev 分支维护；main 是发布树，没有 site/ 时跳过站点门禁。
if [ -f site/version.json ]; then
check site/version.json version \
  "$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' site/version.json)" \
  "$v"
# 站点下载卡片：所有 download/opi-* 链接必须指向当前版本。历史 changelog 没有下载 URL，
# 所以可以整页匹配；防的是「version.json 改了、页面下载链接还挂旧版」这种半更新。
for page in site/index.html site/en/index.html; do
  bad="$(grep -oE '(\.\./)?download/((v[0-9.]+/)?(full|normal|basic)/)?opi-[0-9][^"[:space:]]*' "$page" \
    | grep -vE "download/((v[0-9.]+/)?(full|normal|basic)/)?opi-$v-" || true)"
  if [ -n "$bad" ]; then
    echo "!! $page: 下载链接版本不是 $v：" >&2
    printf '   %s\n' "$bad" >&2
    fail=1
  fi
  if ! grep -qE "download/((v[0-9.]+/)?(full|normal|basic)/)?opi-$v-" "$page"; then
    echo "!! $page: 没有 $v 的下载链接" >&2
    fail=1
  fi
done

# 发布包/组件必须都带 64 位十六进制 sha256：应用内更新与桌面安装都以它做完整性校验，
# null 会被客户端拒绝安装/打开（sha 的值由发布流程按实际产物回填）。
if ! V="$v" python3 - <<'PY'
import hashlib, json, os, sys
from pathlib import Path
v = json.load(open('site/version.json'))
site = Path('site')
cur = os.environ.get('V', '')
bad = []

verify_hash = os.environ.get('OPI_VERIFY_HASH') == '1'

def check_file(label, p, path):
    sha = p.get('sha256')
    size = p.get('size')
    if not (isinstance(sha, str) and len(sha) == 64):
        bad.append(f'{label} 缺少 sha256')
        return
    if not path.is_file():
        return
    if isinstance(size, int) and path.stat().st_size != size:
        bad.append(f'{label} size={path.stat().st_size} ≠ {size}')
    # 大文件逐字节哈希很重：默认只查大小；需要时 OPI_VERIFY_HASH=1（或 verify-release.py --hash）。
    if not verify_hash:
        return
    h = hashlib.sha256()
    with path.open('rb') as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b''):
            h.update(chunk)
    if h.hexdigest() != sha.lower():
        bad.append(f'{label} sha256 不符')

for k, tiers in v.get('packages', {}).items():
    if 'full' in tiers and 'normal' in tiers and tiers['full'] != tiers['normal']:
        bad.append(f'packages.{k}.full 与 normal 别名不一致')
    for t, p in tiers.items():
        label = f'packages.{k}.{t}'
        sha = p.get('sha256')
        rel = p.get('url', '').split('/download/', 1)[-1]
        path = site / 'download' / rel
        # 新版本刚 bump、产物尚未构建并回填时允许 null（客户端缺 SHA 会拒绝安装/打开）；
        # 本地 download 文件已在却缺 sha / 哈希体积不符都算错。
        if sha is None and not path.exists():
            continue
        check_file(label, p, path)
for k, c in v.get('components', {}).items():
    rel = c.get('url', '').split('/download/', 1)[-1]
    check_file(f'components.{k}', c, site / 'download' / rel)
# 当前版本目录已存在于本机 = 正在部署：version.json 里当前版本的包必须都已落盘。
pending = site / 'download' / f'v{cur}'
if cur and pending.is_dir():
    for k, tiers in v.get('packages', {}).items():
        for t, p in tiers.items():
            rel = p.get('url', '').split('/download/', 1)[-1]
            if rel.startswith(f'v{cur}/') and not (site / 'download' / rel).is_file():
                bad.append(f'packages.{k}.{t} 缺少本地文件 {rel}')
    if (site / 'download' / 'components').is_dir():
        for k, c in v.get('components', {}).items():
            rel = c.get('url', '').split('/download/', 1)[-1]
            if not (site / 'download' / rel).is_file():
                bad.append(f'components.{k} 缺少本地文件 {rel}')
if bad:
    print('!! site/version.json 校验失败：', file=sys.stderr)
    for b in bad:
        print('   ' + b, file=sys.stderr)
    sys.exit(1)
PY
then
  fail=1
fi

# 站点里所有指向 download/ 的相对链接必须有对应文件（防官网 404：HAP/TSV 踩过）。
if ! V="$v" python3 - <<'PY'
from pathlib import Path
import os, re, sys
site = Path('site')
cur = os.environ.get('V', '')
pending = site / 'download' / f'v{cur}'
# site/download 全目录被 .gitignore 忽略：CI checkout 里没有分发产物，只有部署机/本地才有。
# 没有产物目录时跳过存在性核验（否则 CI 上所有链接都会被判成 404）。
dl = site / 'download'
if not (dl / 'components').exists() and not any(dl.glob('v*')):
    sys.exit(0)
bad = []
for page in site.rglob('*.html'):
    text = page.read_text(encoding='utf-8', errors='ignore')
    for m in re.finditer(r'(?:href|src)="([^"#?]+)"', text):
        u = m.group(1)
        if 'download/' not in u or u.startswith('http') or u.startswith('//'):
            continue
        rel = u.split('download/', 1)[1]
        # 当前版本目录尚未发布/拷入磁盘 = 新版本发布中（产物由 CI 构建后回填）。
        if cur and rel.startswith(f'v{cur}/') and not pending.exists():
            continue
        if not (site / 'download' / rel).exists():
            bad.append(f'{page}: {u}')
if bad:
    print('!! 站点下载链接指向不存在的文件：', file=sys.stderr)
    for b in bad:
        print('   ' + b, file=sys.stderr)
    sys.exit(1)
PY
then
  fail=1
fi
fi

[ "$fail" = 0 ] || {
  echo "版本不一致或无产物（真源 Cargo.toml=$v）—— 上面带 !! 的每一处都要一起动" >&2
  exit 1
}
echo "版本 $v：各端版本位一致（鸿蒙 versionCode=$want_code）" >&2
printf '%s\n' "$v"
