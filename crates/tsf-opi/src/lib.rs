// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! tsf-opi：Windows TSF（Text Services Framework）输入法插件（C1 逻辑层 + C2 TSF 胶水）。
//!
//! 结构镜像 Linux 轨（crates/fcitx5-opi）：纯 Rust 逻辑层 + 平台胶水分离。
//! 逻辑层（`logic`）纯 Rust、无 windows/COM 类型，全平台可编译可单测；
//! 键码约定：可打印字符 = Unicode 码点（与 fcitx5 轨一致），特殊键 = Windows VK 码；
//! TSF 胶水（`tsf`，仅 Windows 目标编译）把 TSF 键事件映射为
//! `logic::TsfLogic::input_key` 的参数，并按 `KeyOutcome` 驱动
//! composition/候选窗/文档插入（骨架，见 `tsf` 模块头注释）。

#[macro_use]
mod logging;

pub mod logic;
mod logic_settings;

/// 状态栏/设置 → TSF 的**控制面**语义（平台中立，`candidate_io.rs` 只在 Windows 调它）。
/// 搬出来的理由同 `vk.rs`：协议解析/状态映射/动作分派错了是静默的（按钮无反应或假状态），
/// 而真正的平台胶水只剩管道读写。
pub mod ctl;

/// 候选窗出站队列（平台中立：有界、保序、溢出丢弃/关闭语义）。
/// 平台胶水（`candidate_io.rs`）只在 Windows 编译，而"队列满先丢谁、关闭后还发不发"
/// 这些判定在主机就能测 —— 与 `vk.rs`/`ctl.rs` 同一个理由搬出来。
pub mod candidate_queue;

/// DLL 服务器资料（CLSID/GUID · 注册表键路径 · 模块级对象计数）。
/// 与 `vk.rs` 同样是**平台中立**的：`windows_core::GUID` 是无条件依赖，
/// 主机可构造、可格式化、可单测 —— 而这些值错了的后果全是静默的（见 `dll.rs`）。
pub mod dll;

/// 词库解析（环境变量 → DLL 同目录 → `%LOCALAPPDATA%\opi\` → 内置回退）。
/// 与 `vk.rs`/`dll.rs` 同样是**平台中立**的：真正要守的判定是"走哪个候选、
/// 失败怎么退"，把它留在 `#[cfg(target_os = "windows")]` 里，本机（Linux）门禁
/// 就一条都覆盖不到 —— 而它错了的表现是"输入法装着却只有 35 个词"。
pub mod dict_path;

/// 导入词库装载（扫 `%LOCALAPPDATA%\opi\dicts` + 跳过 `DisabledDicts` 名单，M3 2c）。
/// 与 `dict_path.rs` 同样是**平台中立**的：真正要守的判定是「扫到哪些、哪些没装上」，
/// 它错了的表现是「词库静默不生效」——正是本仓出过事故的那种形态。
pub mod extra_dicts;

/// Windows 目标专属：TSF COM 胶水（ITfTextInputProcessor / ITfKeyEventSink）。
/// Linux/其他主机不编译本模块（`windows` crate 依赖不进入主机构建路径），
/// 保证 `cargo test --workspace` 在 Linux 上全绿。
#[cfg(target_os = "windows")]
pub mod tsf;

/// Windows 目标专属：TSF 键事件 → 引擎键码/键状态（`tsf.rs` 的 Win32 取数部分，
/// 拆出只为守住 500 行；判定本体在平台中立的 `vk.rs`）。
#[cfg(target_os = "windows")]
mod key_state;

/// Windows 目标专属：`ITfThreadFocusSink`（候选管道跟随前台线程；从 `tsf.rs` 拆出守 500 行）。
#[cfg(target_os = "windows")]
mod thread_focus;

/// Windows 目标专属：候选窗接缝 `TsfSink` + 状态推送 + 出口公用件
/// （从 `tsf.rs` 拆出守 500 行；语义见模块头）。
#[cfg(target_os = "windows")]
mod sink;

/// Windows 目标专属：COM 服务器面（类工厂 + `Dll*` 导出 + regsvr32 注册）。
/// 与 `tsf.rs` 同样的 cfg 门：`windows` 依赖不进 Linux 主机构建路径。
/// **注册效果与"能否在 Word 里打字"本机（Linux）无法验证**，见模块头注释。
#[cfg(target_os = "windows")]
pub mod com_server;

/// Windows 目标专属：`regsvr32` 的注册/注销表（COM 键 + TSF profile）。
/// 从 `com_server.rs` 拆出只为守住 500 行；验证边界同 `com_server`。
#[cfg(target_os = "windows")]
mod registration;

/// Shift 轻按判定（平台中立，镜像 fcitx5 轨 C++ 的 `OpiShiftToggle`）：
/// 与大小写三态分开，**不进** Rust 键路由 —— Linux 轨的同一判定在 C++ glue 里，
/// 两轨 Rust 逻辑必须逐事件同构（`two_track_parity`）。接线在 `tsf.rs`。
pub mod shift_tap;

/// Win32 VK → 引擎键码的映射判定（纯函数，无 windows 类型 → 主机可编译可单测）。
/// `tsf.rs` 是 `#[cfg(target_os = "windows")]`：判定若留在那边，Linux 门禁就永远
/// 覆盖不到（本项目的开发/验收主机是 Linux）。
pub mod vk;

/// Windows 语言栏按钮的**图标载具**（平台中立：入库 ico 的 `include_bytes!` + 纯字节解析）。
/// 与 `vk.rs`/`dll.rs`/`dict_path.rs` 同一个理由搬出来：真正会错的是「挑哪条、格式对不对」，
/// 判定留在 `#[cfg(target_os = "windows")]` 的 `langbar.rs` 里，本机门禁一条都覆盖不到 ——
/// 而它错了的表现是"按钮没图标"或"喂了非法位图"，全是静默的。
pub mod langbar_icon;

/// Windows 目标专属：候选窗通信（C3，named pipe 客户端 + TsfSink 生产实现）。
/// 与 tsf.rs 同样的双重隔离（cfg 门 + windows 依赖 target 作用域），
/// 主机（Linux）构建/测试不受影响。
#[cfg(target_os = "windows")]
pub mod candidate_io;

/// Windows 目标专属：候选管道（v2）握手认证，防本地进程抢占管道窃取按键/注入文本。
#[cfg(target_os = "windows")]
mod candidate_auth;

/// Windows 目标专属：候选管道的句柄包装/断开/写帧（从 `candidate_io.rs` 拆出守 500 行）。
#[cfg(target_os = "windows")]
pub mod candidate_pipe;

/// Windows 目标专属：候选窗接缝的生产实现（`TsfSink` → show/hide/position）。
/// 从 `candidate_io.rs` 拆出守 500 行（那边 = 管道，这里 = 事件映射）。
#[cfg(target_os = "windows")]
pub mod candidate_sink;

/// Windows 目标专属：caret 屏幕位置 → 候选窗坐标（从 `tsf.rs` 拆出守 500 行；
/// 坐标空间/编辑会话的理由见模块头）。2026-10-22：候选窗贴着输入位置。
#[cfg(target_os = "windows")]
mod caret;

/// Windows 目标专属：引擎状态 + 文档写入（`tsf.rs` 与 `candidate_io.rs` 共用）。
/// 单独成文件的两个理由（B1 的顺序问题 + 500 行硬规矩）见模块头注释。
#[cfg(target_os = "windows")]
pub mod state;

/// Windows 目标专属：语言栏按钮（宠物小欧的图标位；`langbar_icon.rs` 是它的
/// 平台中立载具）。验证边界与"为什么不用 .rc"见模块头注释。
#[cfg(target_os = "windows")]
pub mod langbar;

/// 设置窗可执行文件的候选表（`settings_exe.rs` 的纯函数；启动动作在 `configure.rs`）。
/// 平台中立：判定错了的表现是「点属性没反应」这种静默失败，不该压在 Windows 胶水里。
pub mod settings_exe;

/// Windows 目标专属：`ITfFnConfigure::Show` 的执行体（拉起设置窗）。
#[cfg(target_os = "windows")]
pub mod configure;

/// 「属性设置」的读侧（`%LOCALAPPDATA%\opi\settings.ini`）。
/// 与 `dict_path.rs` 同样是**平台中立**的：真正要守的是「键名/容错/落点」，
/// 它错了是静默的（用户以为改了）；写侧是 Compose 设置窗（desktop/）。
pub mod settings;

/// 自定义短语的宿主文件读取（`%LOCALAPPDATA%\opi\custom_phrases[_en].json`）。
/// 与 `settings.rs` 同样平台中立：判定错了的表现是「设置窗里配了、输入时没有」。
pub mod custom_phrases;

/// 「清空用户词」的世代标记（`%LOCALAPPDATA%\opi\clear_generation`）。
/// 与 `settings.rs` 同样**平台中立**：路径/读取/去重判定错了的表现是「用户以为
/// 清了、其实没清」，正是静默失败。写侧在 desktop 的 `UserWords.kt`，消费侧在
/// Windows 专属的 `EngineShared::check_clear_generation`（见 `clear_generation.rs`）。
pub mod clear_generation;

/// 用户词（学习结果）落盘：`%LOCALAPPDATA%\opi\opi_user_words.json`（2027-01-01 加）。
/// 平台中立：判定/路径错了的表现是「学了没保存 / 升级后丢了」，有主机单测覆盖。
pub mod user_words;

pub use logic::{KeyOutcome, ShiftState, TsfLogic};
