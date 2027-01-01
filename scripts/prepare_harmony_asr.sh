#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# HarmonyOS 语音输入的本机构建准备：
#   1. 交叉编译 opi-asr（cdylib）与 opi_ffi（staticlib），暂存到 HAP 会打包的位置；
#   2. 取 sherpa-onnx v1.12.9 的 OHOS arm64 预编译库（sha256 与 sherpa-rs-sys 0.6.8
#      checksum.txt 一致），连同 NDK 的 libc++_shared 一起放进 entry/libs/arm64-v8a；
#   3. 所有档位都不随包模型：清掉 rawfile/asr，由设置页/首启按需下载
#      （2027-01-01 起，full 档与 normal 同体积，HAP <100MB）。
#
# 用法：scripts/prepare_harmony_asr.sh [normal|full]
# 环境：HARMONY_CLI_HOME（默认 /home/component/command-line-tools）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TIER="${1:-normal}"
case "$TIER" in
  normal|full) ;;
  *) echo "usage: $0 [normal|full]" >&2; exit 2 ;;
esac

CLI_HOME="${HARMONY_CLI_HOME:-/home/component/command-line-tools}"
NDK="$CLI_HOME/sdk/default/openharmony/native"
BIN="$NDK/llvm/bin"
SYSROOT="$NDK/sysroot"
TARGET="aarch64-unknown-linux-ohos"
CACHE="${OPI_ASR_CACHE:-$ROOT/target/harmony-asr}"
SHERPA_TAG="v1.12.9"
SHERPA_ARCHIVE="sherpa-onnx-$SHERPA_TAG-ohos-arm64-v8a.tar.bz2"
SHERPA_SHA="f899ef7fe027c0cd3c7559cd465273a4bef10dd301fc43626a2b2e78e7ae44b2"
SHERPA_DIR="$CACHE/sherpa-onnx-$SHERPA_TAG-ohos-arm64-v8a"

test -x "$BIN/aarch64-unknown-linux-ohos-clang" || {
  echo "[harmony-asr] 找不到 OHOS NDK：$NDK" >&2; exit 1
}

# ---- sherpa-onnx OHOS 预编译库 ------------------------------------------------
mkdir -p "$CACHE"
# 每次都要对缓存归档核对 SHA；仅存在已解压目录不足以放行（可能被替换/污染）。
if [ -f "$SHERPA_DIR/lib/libsherpa-onnx-c-api.so" ]; then
  if [ ! -f "$CACHE/$SHERPA_ARCHIVE" ] \
      || ! echo "$SHERPA_SHA  $CACHE/$SHERPA_ARCHIVE" | sha256sum -c - >/dev/null 2>&1; then
    echo "[harmony-asr] 已解压目录缺少可信归档，重新下载并解压"
    rm -rf "$SHERPA_DIR"
    rm -f "$CACHE/$SHERPA_ARCHIVE"
  fi
fi
if [ ! -f "$SHERPA_DIR/lib/libsherpa-onnx-c-api.so" ]; then
  if [ -f "$CACHE/$SHERPA_ARCHIVE" ] && ! echo "$SHERPA_SHA  $CACHE/$SHERPA_ARCHIVE" | sha256sum -c - >/dev/null 2>&1; then
    echo "[harmony-asr] 缓存压缩包校验失败，重新下载"
    rm -f "$CACHE/$SHERPA_ARCHIVE"
  fi
  if [ ! -f "$CACHE/$SHERPA_ARCHIVE" ]; then
    echo "[harmony-asr] 下载 $SHERPA_ARCHIVE"
    curl -fL --retry 5 --retry-delay 3 --connect-timeout 30 \
      "https://github.com/k2-fsa/sherpa-onnx/releases/download/$SHERPA_TAG/$SHERPA_ARCHIVE" \
      -o "$CACHE/$SHERPA_ARCHIVE.part"
    mv "$CACHE/$SHERPA_ARCHIVE.part" "$CACHE/$SHERPA_ARCHIVE"
  fi
  echo "$SHERPA_SHA  $CACHE/$SHERPA_ARCHIVE" | sha256sum -c -
  tar -xjf "$CACHE/$SHERPA_ARCHIVE" -C "$CACHE"
fi

# sherpa-rs-sys 对 target_os=linux 加 -lstdc++，OHOS 只带 libc++；补一个同内容
# 的 libstdc++.so（SONAME 仍是 libc++_shared.so，运行时依赖不会指错）。
if [ ! -f "$SHERPA_DIR/lib/libc++_shared.so" ]; then
  cp "$NDK/llvm/lib/aarch64-linux-ohos/libc++_shared.so" "$SHERPA_DIR/lib/libc++_shared.so"
fi
[ -e "$SHERPA_DIR/lib/libstdc++.so" ] || ln -s libc++_shared.so "$SHERPA_DIR/lib/libstdc++.so"

# ---- Rust 交叉编译 ------------------------------------------------------------
export CC_aarch64_unknown_linux_ohos="$BIN/aarch64-unknown-linux-ohos-clang"
export AR_aarch64_unknown_linux_ohos="$BIN/llvm-ar"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_OHOS_LINKER="$BIN/aarch64-unknown-linux-ohos-clang"
export BINDGEN_EXTRA_CLANG_ARGS="--target=aarch64-linux-ohos --sysroot=$SYSROOT -I$SYSROOT/usr/include -I$SYSROOT/usr/include/aarch64-linux-ohos"

cd "$ROOT"
cargo build -p opi_ffi --release --target "$TARGET"
# download-binaries 的 dist.json 没有 OHOS 目标，必须显式关掉后走 SHERPA_LIB_PATH。
# sherpa-rs-sys 的 build.rs 拷库到 target/<triple>/release/deps 前不建目录。
mkdir -p "$ROOT/target/$TARGET/release/deps"
# cdylib 自己没有 RUNPATH：加 $ORIGIN，让它和同目录的 sherpa/onnxruntime 互相解析，
# 不依赖加载器是否继承主库的搜索路径。
SHERPA_LIB_PATH="$SHERPA_DIR" \
  RUSTFLAGS='-C link-arg=-Wl,-rpath,$ORIGIN' \
  cargo build -p opi-asr --release --target "$TARGET" --no-default-features --features sherpa

CPP_LIB="$ROOT/harmony/entry/src/main/cpp/libs/arm64-v8a"
APP_LIB="$ROOT/harmony/entry/libs/arm64-v8a"
mkdir -p "$CPP_LIB" "$APP_LIB"
cp -f "$ROOT/target/$TARGET/release/libopi_ffi.a" "$CPP_LIB/libopi_ffi.a"
for lib in libopi_asr.so libsherpa-onnx-c-api.so libonnxruntime.so libc++_shared.so; do
  if [ "$lib" = "libopi_asr.so" ]; then
    cp -f "$ROOT/target/$TARGET/release/$lib" "$APP_LIB/$lib"
  else
    cp -f "$SHERPA_DIR/lib/$lib" "$APP_LIB/$lib"
  fi
done
ls -l "$CPP_LIB/libopi_ffi.a" "$APP_LIB"

# ---- 模型档位：三档均不随包模型（2027-01-01）----
RAW="$ROOT/harmony/entry/src/main/resources/rawfile/asr"
rm -rf "$RAW"
echo "[harmony-asr] ${TIER}：不随包模型（设置页/首启按需下载）"
