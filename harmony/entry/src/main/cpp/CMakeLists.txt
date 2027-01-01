# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

# ✅ 2026-10-19 实测：本文件已由 hvigor 调用 CMake/Ninja 真编译，产物进 HAP。
# 下面是历史注记：原写作「从未被 CMake 配置过、本机没有 OHOS SDK」——本机现在有
# Command Line Tools 5.1.1.820 / API 19，且 assembleHap 已成功。
#
# 这份 CMakeLists 的位置对应 DevEco 工程里的 entry/src/main/cpp/CMakeLists.txt。
# 还要在 entry/build-profile.json5 里登记，否则**CMake 根本不会被调用**，
# 表现为「没生成 .so、ArkTS 侧 import 得到 undefined」：
#
#   "buildOption": {
#     "externalNativeOptions": {
#       "path": "./src/main/cpp/CMakeLists.txt",
#       "abiFilters": ["arm64-v8a"]
#     }
#   }
#
# ---- 名字一致性（四处必须相同，见 napi_bridge.c 顶部）----
#   target 名 opiime  ⇄  nm_modname "opiime"  ⇄  libopiime.so  ⇄  import 'libopiime.so'

# 3.10：3.4.1 在 CMake 3.31 是弃用警告、4.x 是硬错误（2026-10-19 构建时实测警告）。
cmake_minimum_required(VERSION 3.10)
project(opiime)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
# CMake 默认把所链 .so 的构建机绝对路径写进 RUNPATH；HAP 里只需要下面显式的 $ORIGIN。
set(CMAKE_SKIP_BUILD_RPATH TRUE)

# Rust 引擎：静态库，由 scripts/ 里的命令产出后放到 cpp/libs/${OHOS_ARCH}/
# 见 harmony/README.md「构建集成」。三套 ABI 目录名对应关系：
#   arm64-v8a   ← aarch64-unknown-linux-ohos
#   armeabi-v7a ← armv7-unknown-linux-ohos
#   x86_64      ← x86_64-unknown-linux-ohos
set(OPI_RUST_LIB "${CMAKE_CURRENT_SOURCE_DIR}/libs/${OHOS_ARCH}/libopi_ffi.a")
# opi-asr 的 cdylib 与 sherpa/onnxruntime/libc++ 放 entry/libs/${abi}/，
# hvigor 会把该目录自动打进 HAP（scripts/prepare_harmony_asr.sh 负责产出）。
set(OPI_ASR_LIB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../libs/${OHOS_ARCH}")
set(OPI_ASR_LIB "${OPI_ASR_LIB_DIR}/libopi_asr.so")

add_library(opiime SHARED napi_bridge.c napi_clip.c napi_asr.c)

if(NOT EXISTS "${OPI_RUST_LIB}")
    # 显式报错。少了这一步的表现是「链接期一堆 undefined reference to opi_*」，
    # 看着像 C ABI 写错了，其实是 Rust 库没放对地方。
    message(FATAL_ERROR
        "找不到 Rust 静态库: ${OPI_RUST_LIB}\n"
        "先在仓库根跑 harmony/README.md「构建集成」里的 cargo 命令，"
        "把 libopi_ffi.a 拷到 cpp/libs/${OHOS_ARCH}/。")
endif()

if(NOT EXISTS "${OPI_ASR_LIB}")
    message(FATAL_ERROR
        "找不到语音引擎: ${OPI_ASR_LIB}\n"
        "先跑 scripts/prepare_harmony_asr.sh（会交叉编译 opi-asr 并暂存 sherpa 库）。")
endif()

target_link_libraries(opiime PUBLIC
    "${OPI_RUST_LIB}"       # Rust 引擎（28 个 C 导出，本桥用到 16 个）
    # ASR 依赖链显式进主库 NEEDED（--no-as-needed 防止链接器按未引用丢掉）：
    # sherpa/onnxruntime 各自带 $ORIGIN RUNPATH，加载器和打包都以本目录为准。
    "-Wl,--no-as-needed"
    "${OPI_ASR_LIB}"
    "${OPI_ASR_LIB_DIR}/libsherpa-onnx-c-api.so"
    "${OPI_ASR_LIB_DIR}/libonnxruntime.so"
    "${OPI_ASR_LIB_DIR}/libc++_shared.so"
    libace_napi.z.so        # N-API：napi_module_register / napi_create_string_utf16 ...
    libhilog_ndk.z.so       # 日志（OH_LOG_*）；本桥暂未用，留着以便加调试输出
)

# Rust 静态库自带 std/compiler_builtins，与 OHOS 运行时可能重定义同名符号。
# ⚠️ 这两条是**凭记忆的兜底**，未验证：如果链接报 multiple definition，
# 先试放开；如果反而报 --gc-sections 不认，就整条删掉。
target_link_options(opiime PRIVATE
    "-Wl,--gc-sections"
    "-Wl,--allow-multiple-definition"
    # libopiime.so 与 ASR 依赖同目录：运行时按 $ORIGIN 解析。
    "-Wl,-rpath,\$ORIGIN"
)

# Rust 静态库 release 带 debug_info，未 strip 时约 9 MB（本机实测）。
# 上架前 strip 一次；调试期可注释掉。
target_link_options(opiime PRIVATE "-Wl,-s")
