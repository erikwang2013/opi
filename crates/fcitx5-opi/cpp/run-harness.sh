#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# OPI fcitx5 胶水的验证 harness —— **手工跑，不进 CI**（CI 上没有 fcitx5 的
# 头/库，也没有 dbus 会话）。它编译并运行四样东西：
#   opi_json_check    狭 JSON 解析器 vs 真 serde_json 输出（逐字节）
#   opi_panel_driver  直接构造 OpiEngine + 真 fcitx::InputContext，验面板推进
#   opi_ctl_driver    W1 直接确认 + 先退浏览再提交的顺序 + opi-ctl 动作分发
#   opi_e2e.py        真 fcitx5 守护进程 + 私有 dbus 会话（含 opi-ctl 真链路）
#
# 用法：
#   FCITX5_HEADERS=/tmp/fcitx5-hdr/root/usr/include/Fcitx5 \
#     crates/fcitx5-opi/cpp/run-harness.sh
#
# FCITX5_HEADERS 必填：填**包含 Core/ Utils/ Config/ 三个子目录**的那一层。
#   /usr/include/Fcitx5（装了 fcitx5-dev 的机器）
#   /tmp/fcitx5-hdr/root/usr/include/Fcitx5（deb 解包，见下）
# 没装 fcitx5-dev 时这样拿（不需要 root）：
#   cd /tmp && rm -rf fcitx5-hdr && mkdir -p fcitx5-hdr && cd fcitx5-hdr
#   apt-get download libfcitx5core-dev libfcitx5utils-dev libfcitx5config-dev
#   apt-get download libfcitx5core7 libfcitx5config6 libfcitx5utils2
#   for f in *.deb; do dpkg-deb -x "$f" root/; done
#
# FCITX5_LIBS 选填：库目录。缺省从 FCITX5_HEADERS 推（deb 解包布局），推不出
# 就用 /usr/lib/x86_64-linux-gnu。
#
# FCITX5_SYSTEM_ADDONS 选填：系统 addon 目录（缺省
# /usr/lib/x86_64-linux-gnu/fcitx5）。FCITX_ADDON_DIRS 是替换语义，必须把它带
# 上，否则系统输入法全部失效。
#
# OPI_HARNESS_WORK 选填：工作目录。缺省 mktemp 一个（要复查产物就指个固定路径）。
#
# OPI_LUNA_OPID 选填：词库源。缺省 android/app/src/main/assets/luna.opid（入库
# 副本，与 CMakeLists 的缺省源同一份）—— 本地重编的那份 data/generated/luna.opid
# **没入库**，指向它会让本脚本在全新 clone 上直接断在 cp。
#
# OPI_SYMBOL_TSV 选填：符号类目源。缺省取**入库副本**
# crates/fcitx5-opi/data/symbol_categories.tsv（scripts/gen_symbol_categories.py
# 的双写产物；android assets 那份是兼容旧部署路径的副本）。布置到
# $work/data/opi/ —— 不放它，opi-ctl symbols / Ctrl+Shift+Z 走的是「数据缺失」
# 的 err:4 路径（e2e ctl 变体要的是真链路成功面，故必须放）。
#
# 环境是隔离开的：独立的 XDG_CONFIG_HOME / XDG_DATA_HOME / dbus 会话，
# **不会碰用户真正的 fcitx5 配置，也不会连到用户正在跑的实例上**。

set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$here/../../.." && pwd)

: "${FCITX5_HEADERS:?未设置。填包含 Core/ Utils/ Config/ 的目录，例如 /tmp/fcitx5-hdr/root/usr/include/Fcitx5 —— 获取办法见本脚本头部注释}"

if [[ -z "${FCITX5_LIBS:-}" ]]; then
    # 按候选目录**实地探一下有没有 libFcitx5Core.so**，别靠数 ../ 的层数猜
    # （deb 解包是 <root>/usr/include/Fcitx5 + <root>/usr/lib/x86_64-linux-gnu）。
    FCITX5_LIBS=""
    for cand in "$FCITX5_HEADERS/../../lib/x86_64-linux-gnu" \
                "$FCITX5_HEADERS/../../lib64" "$FCITX5_HEADERS/../../lib" \
                /usr/lib/x86_64-linux-gnu /usr/lib64 /usr/lib; do
        if [[ -e "$cand/libFcitx5Core.so" ]]; then
            FCITX5_LIBS=$(cd "$cand" && pwd)
            break
        fi
    done
    : "${FCITX5_LIBS:?推不出库目录（找不到 libFcitx5Core.so），请显式设 FCITX5_LIBS}"
fi

work=${OPI_HARNESS_WORK:-$(mktemp -d /tmp/opi-harness.XXXXXX)}
addons="$work/addons"
rustlib="$repo/target/release"
INC=(-I"$FCITX5_HEADERS/Core" -I"$FCITX5_HEADERS/Utils" -I"$FCITX5_HEADERS/Config")
LNK=(-L"$rustlib" -lfcitx5_opi -L"$FCITX5_LIBS" -lFcitx5Core -lFcitx5Utils -lFcitx5Config)

echo "== 头: $FCITX5_HEADERS"
echo "== 库: $FCITX5_LIBS"
echo "== 工作目录: $work"
mkdir -p "$addons" "$work/data/fcitx5/addon" "$work/data/fcitx5/inputmethod" \
         "$work/data/opi" "$work/cfg/fcitx5"

echo "== 1/6 构建 Rust cdylib"
cargo build --release -p fcitx5_opi --manifest-path "$repo/Cargo.toml"
# opi-ctl（状态栏按钮的 CLI）也要真编一份：e2e 变体 ctl 要跑**真二进制** —— 退出码
# 与 stderr 是跨进程契约的一部分，拿脚本冒充测不到它。产物路径与 build-packages.sh
# 同一处（target/release/opi-ctl），装到 /usr/bin/opi-ctl 见 scripts/nfpm.yaml。
cargo build --release -p opi-tools --bin opi-ctl --manifest-path "$repo/Cargo.toml"
OPI_CTL_BIN="$repo/target/release/opi-ctl"
[ -x "$OPI_CTL_BIN" ] || { echo "!! 编完却找不到 $OPI_CTL_BIN" >&2; exit 1; }

echo "== 2/6 编译并链接胶水 .so（-Wall -Wextra -Werror：警告即失败）"
# -std=c++20 与 cpp/CMakeLists.txt 的 CXX_STANDARD 20 同档（别让两条通路漂）：
# fcitx5 从 5.1.21 起头里要 C++20，钉 17 在那种机器上直接硬报错。理由与实测版本
# 边界见 CMakeLists.txt 的「C++ 标准：20」段。
g++ -std=c++20 -Wall -Wextra -Werror -shared -fPIC \
    -o "$addons/libfcitx5_opi_glue.so" "$here/opi_fcitx5.cpp" \
    "${INC[@]}" "${LNK[@]}" -Wl,-rpath,'$ORIGIN'
cp "$rustlib/libfcitx5_opi.so" "$addons/"
# addon 名 libfcitx5_opi_glue 找不到 libfcitx5_opi 就整条链路失效，先查清楚。
# 注意 grep -c 在「零命中」时退出码是 1，而零命中正是这里要的结果 ——
# 配合 pipefail 会把「一切正常」当成失败，故吞掉退出码自己判。
undef=$(LD_LIBRARY_PATH="$rustlib:$FCITX5_LIBS" ldd -r "$addons/libfcitx5_opi_glue.so" \
        | grep -c 'undefined\|not found' || true)
echo "   ldd -r 未定义符号数: $undef（0 才正常）"
nm -D --defined-only "$addons/libfcitx5_opi_glue.so" | grep fcitx_addon_factory \
    || { echo "   !! 导出符号里没有 fcitx_addon_factory_instance，addon 加载不进来"; exit 1; }

echo "== 3/6 编译四支 C++ 检查程序"
g++ -std=c++20 -Wall -Wextra -Werror -o "$work/opi_panel_driver" \
    "$here/opi_panel_driver.cpp" "${INC[@]}" "${LNK[@]}"
# 状态区外层入口（中/英、简/繁、设）单独一支 —— 面板驱动已 489/500 行，见
# opi_status_driver.cpp 头注释。
g++ -std=c++20 -Wall -Wextra -Werror -o "$work/opi_status_driver" \
    "$here/opi_status_driver.cpp" "${INC[@]}" "${LNK[@]}"
# W1 直接确认 + opi-ctl 动作分发（2026-10-10）：同一支里两件事互相咬合（先退浏览、
# 再提交的顺序），拆开反而要跨驱动共享假 hook 状态。见 opi_ctl_driver.cpp 头注释。
g++ -std=c++20 -Wall -Wextra -Werror -o "$work/opi_ctl_driver" \
    "$here/opi_ctl_driver.cpp" "${INC[@]}" "${LNK[@]}"
g++ -std=c++20 -Wall -Wextra -Werror -o "$work/opi_json_check" \
    "$here/opi_json_check.cpp" "${INC[@]}" "${LNK[@]}"

echo "== 4/6 布置 XDG 数据（addon/inputmethod conf + 词库 + 符号类目）"
cp "$repo/crates/fcitx5-opi/data/addon/opi_fcitx5.conf" "$work/data/fcitx5/addon/"
cp "$repo/crates/fcitx5-opi/data/inputmethod/opi.conf" "$work/data/fcitx5/inputmethod/"
# 词库源取**入库副本**（android 部署那份），与 cpp/CMakeLists.txt 的缺省源同一份。
# 原来这里指的是 data/generated/luna.opid —— 那是 gitignore 的本地重编产物，
# 全新 clone 上**不存在**，而它正是这条 cp 要的那份：于是这条「唯一端到端通路」
# 在干净树上第一步就断在这里（cp 退出码 1）。要用刚重编的那份就显式覆盖：
#   OPI_LUNA_OPID=data/generated/luna.opid crates/fcitx5-opi/cpp/run-harness.sh
: "${OPI_LUNA_OPID:=$repo/android/app/src/main/assets/luna.opid}"
[ -f "$OPI_LUNA_OPID" ] || { echo "!! 找不到词库源：$OPI_LUNA_OPID" >&2; exit 1; }
cp "$OPI_LUNA_OPID" "$work/data/opi/luna.opid"
# 繁体词库（2026-10-09）：与 luna 同一份入库源目录。**必须放**——没它
# Traditional 模式静默回退简体，面板驱动的第 13 段与 e2e 的 modesch 变体
# 都会测不到东西（那个变体因此会 SKIP 而不是假绿）。
: "${OPI_TRAD_OPID:=$repo/android/app/src/main/assets/trad.opid}"
[ -f "$OPI_TRAD_OPID" ] || { echo "!! 找不到繁体词库源：$OPI_TRAD_OPID" >&2; exit 1; }
cp "$OPI_TRAD_OPID" "$work/data/opi/trad.opid"
# 五笔码表两张（2026-10-14，M4 第二波）：与 trad 同一条 —— 放进 addon 的数据目录，
# 让 `opiWubiSync` 真能定位到（否则它按「表不存在 = 可选增强」静默跳过，本 harness
# 就没有走到装载那条路）。两张都给：方案决定装哪张，harness 里按缺省 86。
: "${OPI_WUBI86_OPID:=$repo/data/generated/wubi86.opid}"
: "${OPI_WUBI98_OPID:=$repo/data/generated/wubi98.opid}"
[ -f "$OPI_WUBI86_OPID" ] || { echo "!! 找不到五笔 86 码表源：$OPI_WUBI86_OPID（先跑 scripts/gen_wubi_dict.py）" >&2; exit 1; }
[ -f "$OPI_WUBI98_OPID" ] || { echo "!! 找不到五笔 98 码表源：$OPI_WUBI98_OPID" >&2; exit 1; }
cp "$OPI_WUBI86_OPID" "$work/data/opi/wubi86.opid"
cp "$OPI_WUBI98_OPID" "$work/data/opi/wubi98.opid"
# 符号类目数据（引擎侧 2026-10-10 落地后接线）：与 luna/trad 同一约定，可覆盖。
# 不放它，opi-ctl symbols / Ctrl+Shift+Z 会走「数据缺失」的 err:4 路径。
: "${OPI_SYMBOL_TSV:=$repo/crates/fcitx5-opi/data/symbol_categories.tsv}"
[ -f "$OPI_SYMBOL_TSV" ] || { echo "!! 找不到符号类目源：$OPI_SYMBOL_TSV" >&2; exit 1; }
cp "$OPI_SYMBOL_TSV" "$work/data/opi/symbol_categories.tsv"
# ⚠️ opi_ctl_driver 单独用**符号类目装载失败**的目录（data-nosym）：§7e 的
# 「返回 0 且数据未装载 → err:4 数据缺失」用例要一份装载态为假的目录。
# **订正（2026-10-10，原写「目录里没有这份 tsv」——那条前提已被环境打破，别改回去）**：
#   · fcitx5 的 `StandardPath::global()` 除 XDG 两个环境变量外还**永远**搜编译期
#     datadir（本机 = /usr/share），跳过它的口子只有 5.1.9+ 的另一个构造
#     （skipFcitxPath），global() 没有 ⇒ 机器上装了包（/usr/share/opi/
#     symbol_categories.tsv）之后 locate 照样命中：实测 XDG_DATA_DIRS 指到空目录、
#     XDG_DATA_DIRS 置空串这两组都仍命中 /usr/share 那份。
#   · 于是「定位失败」在这类机器上**不可复现**，而断言没变 ⇒ §7e 静默翻红
#     （假红形态：前提变了、断言没变）。现在放一个**零字节**的 tsv：
#     locate 命中（XDG_DATA_HOME 优先于 /usr/share）、Rust 侧读出零合法类目返回
#     -2 ⇒ 装载态为假，走的仍是「数据缺失」那一支，且全程真定位/真读文件/真判据
#     （没有假 hook 替身）。
# 两份目录仍是**刻意分面、不是重复**：C++ 驱动测失败面（未接线 / 装载失败），
# 符号数据的成功面（真入口 + 真数据 + 真 IC）归 e2e ctl 变体 —— 别合并回去。
mkdir -p "$work/data-nosym/opi"
cp "$work/data/opi/luna.opid" "$work/data/opi/trad.opid" "$work/data-nosym/opi/"
: > "$work/data-nosym/opi/symbol_categories.tsv"
# 输入法组里必须**同时**有 keyboard-us 和 opi：opi 不在组里时 SetCurrentIM("opi")
# 静默无效（不报错、不切换、不发 CurrentIM），看着就像插件坏了。
cat > "$work/cfg/fcitx5/profile" <<'PROFILE'
[Groups/0]
Name=opi-harness
Default Layout=us
DefaultIM=opi

[Groups/0/Items/0]
Name=keyboard-us
Layout=

[Groups/0/Items/1]
Name=opi
Layout=

[Groups/0/Items/2]
Name=pinyin
Layout=

[GroupOrder]
0=opi-harness
PROFILE

echo "== 5/6 C++ 检查（不需要 dbus/守护进程）"
export LD_LIBRARY_PATH="$rustlib:$FCITX5_LIBS"
# XDG_CONFIG_HOME 也指到临时目录：面板驱动的第 9 段要**写一份真实的
# opi_fcitx5.conf** 来验「设置窗 → 配置文件 → 引擎」那条路；不指的话
# StandardPath 会落到用户真实的 ~/.config（驱动里已加守卫，没设就 SKIP）。
XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" "$work/opi_panel_driver"
# 面板驱动 §13 会**点选繁体「後」**，学习词经落盘留在 $work/data；stage 6 的 modes
# 变体在**同一目录**里断言「简体 hou 无後」，残留学习词（第 0 档）会让它排回首位。
# 驱动本身不验落盘（那是 user_words 单测的事），跑完清掉，别把 stage 5 的副作用
# 带进 stage 6。stage 6 内部各变体之间的学习词残留仍保留 —— 那是真实桌面语义。
rm -f "$work/data/opi/opi_user_words.json"
echo
# ctl 驱动故意用 data-nosym（有词库、符号类目是**零字节坏文件**＝装载失败）：
# §7e 的「数据缺失」用例要一份装载态为假的目录 —— 理由与分面说明见 stage 4 末尾那段。
XDG_DATA_HOME="$work/data-nosym" XDG_CONFIG_HOME="$work/config" "$work/opi_ctl_driver"
echo
"$work/opi_status_driver"
echo
"$work/opi_json_check"

echo
echo "== 6/6 端到端（私有 dbus 会话 + 真 fcitx5 守护进程）"
# 每个变体一个**独立**的 dbus-run-session + 独立守护进程。两个理由：
#
# 1) **不加 `-d`**。`-d` 会 daemonize：`$!` 是那个立刻退出的父进程，`kill $!`
#    打空（实测返回 1），真正在跑的守护进程是另一个 pid 且**留下来**。于是
#    「起来 → 跑 e2e → 收掉」这条链的后半段是假的，下一次运行可能落在**旧
#    守护进程**上出结果 —— 改完代码却测出「和上一版毫无区别」的假绿，就是
#    这么来的。前台起，`$!` 才是真 pid；收完再确认一次它真的没了。
# 2) 每个变体独立会话。同一 dbus 会话里起第二个 fcitx5，它会拿不到 dbus 名、
#    把已加载的 addon 全部卸掉、一个字都不服务（日志：`Unable to request dbus
#    name. Is there another fcitx already running?`），而 e2e **照样连上并出
#    结果** —— 出结果是**第一个**实例。共用会话时四个变体还会互相污染状态
#    （当前 IM、残留缓冲），日志也混在一个文件里分不清归属。
#
# 这里**不做** `pkill -f 'fcitx5 --ui=testui'`：每个会话的 bus 地址都不同，
# 别的会话里的残留守护进程根本收不到我们的调用，清它没有收益；而这条命令会
# 误杀同一台机器上别人正在跑的 harness。
e2e_rc=0
vi=0
# punct = 标点模块探针；`punct keyboard-us` 是它的**对照组**（同一个脚本换 IM，
# 见 opi_e2e.py 的 punct 模式说明）。两组必须成对跑，否则「测不出来」没有参照。
variants=(basic page passthrough "caps 0x12" "caps 0x8000000012" punct "punct keyboard-us" punctopi modes fullwidth shift ctl)
for variant in "${variants[@]}"; do
    vi=$((vi + 1))
    echo
    echo "--- e2e 变体 $vi/${#variants[@]}: opi_e2e.py $variant"
    dbus-run-session -- env HARNESS_WORK="$work" E2E_PY="$here/opi_e2e.py" \
        VARIANT="$variant" LOG="$work/fcitx5-$vi.log" OPI_CTL_BIN="$OPI_CTL_BIN" \
        LD_LIBRARY_PATH="$rustlib:$FCITX5_LIBS" bash -s <<'EOS' || e2e_rc=1
set -u
# FCITX_ADDON_DIRS 是**替换**语义：系统目录必须手抄在后面，否则拼音等一起失效。
export FCITX_ADDON_DIRS="$HARNESS_WORK/addons:${FCITX5_SYSTEM_ADDONS:-/usr/lib/x86_64-linux-gnu/fcitx5}"
export XDG_DATA_HOME="$HARNESS_WORK/data"
export XDG_CONFIG_HOME="$HARNESS_WORK/cfg"
# testui 会把其它 addon 全禁掉（Override Enabled Addons: {testui}），
# 所以要额外 --enable 本 addon，否则它根本不加载、测出来全是空信号。
#
# punctuation 也要一并 --enable：它是**用户真实配置里开着**的全局模块
# （/usr/share/fcitx5/addon/punctuation.conf Category=Module + 用户 conf 里
# Enabled=True），而 testui 的 Override 把它一起禁掉了。少这一个 --enable，
# harness 里的标点行为就与用户桌面不一致 —— 实测该 addon 是否加载，取决于
# 这一行（不加则日志里没有 `Loaded addon punctuation`）。
#
# ⚠️ `--enable` 收的是**逗号分隔的一个列表**，不是可重复的开关（fcitx5 --help
# 原文）。写成两个 `--enable` 后者会**覆盖**前者：`--enable opi_fcitx5
# --enable punctuation` 的 Override 实际是 {testui, punctuation}，opi 被挤掉。
# 而 opi **照样能按键出字**（它是 profile 的 DefaultIM，IM addon 会被强制加载），
# 于是这个错误在日志里只表现为 Override 那一行少一项 —— 极易漏过去。
# pinyin 也要在列表里：punctopi 变体靠它把 libpunctuation 拉起来（见 opi_e2e.py
# 的 punctopi 说明）；不在 --enable 列表里的 addon 会被 Override 挡下。
fcitx5 --ui=testui --enable opi_fcitx5,punctuation,pinyin > "$LOG" 2>&1 &
pid=$!
# 等 addon 真的加载起来再送按键。固定 sleep 是假故障源：慢机器上 5s 不够，
# e2e 会连上守护进程但连不到输入法，报出来一堆「无面板更新信号」。
for _ in $(seq 1 80); do
    grep -q 'Loaded addon opi_fcitx5' "$LOG" && break
    kill -0 "$pid" 2>/dev/null || { echo "!! fcitx5 加载完成前就退了，日志见 $LOG"; exit 1; }
    sleep 0.25
done
if ! grep -q 'Loaded addon opi_fcitx5' "$LOG"; then
    echo "!! 20s 内没等到 'Loaded addon opi_fcitx5'，日志见 $LOG"; exit 1
fi
python3 "$E2E_PY" $VARIANT
rc=$?
kill "$pid" 2>/dev/null || true
wait "$pid" 2>/dev/null || true
# 前台的守护进程没被收掉就是清理失败 —— 这正是 `-d` 那版掩盖掉的东西，
# 不能让它再静默一次。
if kill -0 "$pid" 2>/dev/null; then
    echo "!! 守护进程 $pid 仍在跑（$LOG），会污染下一次运行"; rc=1
fi
exit $rc
EOS
done

echo
echo "== 守护进程加载记录（$work/fcitx5-*.log）"
grep -H -E 'Loaded addon opi_fcitx5|Unloading addon opi_fcitx5|Override Enabled Addons' \
    "$work"/fcitx5-*.log || echo "  （没找到 opi_fcitx5 的加载记录 —— 上面 e2e 的信号全是假的，别采信）"
echo
echo "== 完成（e2e 退出码 $e2e_rc）。产物与日志留在 $work"
exit "$e2e_rc"
