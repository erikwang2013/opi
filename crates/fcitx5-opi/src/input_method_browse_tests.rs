// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 符号浏览（「符号大全」）的宿主键路由门禁（lead 裁决 2026-10-10 的条件 ①②③）。
//!
//! 判据（契约全文在 `engine-core/src/engine_symbol_browse.rs` 头）：
//! - 浏览期间只有 `1`-`9`（激活：类目下钻 / 符号上屏）、`-`/`=`（浏览翻页）、Esc
//!   （退出并**吞掉**）归浏览；**其余键一律先退出浏览恢复真缓冲、再按正常路由处理**
//!   —— 尤其是不许让「符号」标题落进任何读缓冲的路径。
//! - 切走/切英文（W1 订正版，2026-10-10 深夜用户裁决）的顺序是**先退浏览、再上
//!   缓冲原文**；本文件用「先读后读」的对照把这个顺序钉成承重条件（不退出时
//!   W1 提交的就是面板标题「符号」）。
//!
//! 两轨逐条同构：本文件 ↔ `crates/tsf-opi/src/logic_browse_tests.rs`（同名同序；
//! 进入/退出在 tsf 轨与 fcitx5 轨同为「宿主直接调状态方法」，键路由部分逐键同构）。

use super::*;
use crate::candidate::CandidateState;

/// 真资产（**打包的那一份**：`crates/fcitx5-opi/data/`，CMake 装到
/// `${CMAKE_INSTALL_DATADIR}/opi/`；与 Android 资产的逐字节门禁在 data_dir.rs）。
const ASSET: &str = include_str!("../data/symbol_categories.tsv");

/// 内置回退词库（ni → 你 / hao → 好）+ 真符号类目数据。
fn browse_state() -> CandidateState {
    let mut s = CandidateState::load(None).expect("内置回退词库");
    assert_eq!(s.load_symbol_categories(ASSET), 0, "真资产无坏行");
    s
}

fn typed(s: &mut CandidateState, word: &str) {
    for c in word.chars() {
        handle_key(s, c as u32, 0);
    }
}

// ---- 条件 ①：浏览态劫持 buffer/候选；数字下钻、翻页、Esc ----

#[test]
fn browse_hijacks_panel_then_digit_drills_and_commits() {
    let mut s = browse_state();
    assert!(s.enter_symbol_browse());
    assert_eq!(s.buffer(), "符号", "浏览态 buffer = 标题（面板靠它显示）");
    assert_eq!(
        s.candidates()[0],
        "常用",
        "一级第一页 = 类目 1..8（名字不带序号，序号归面板）"
    );
    // 按 `1` → 下钻：无提交文本，标题带类目名
    assert_eq!(handle_key(&mut s, '1' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "符号·常用");
    assert!(s.is_symbol_browsing(), "下钻不退出");
    // 二级第一页 = 该类目符号；再按 `1` → 上屏第一个符号并**回一级**（不是退出）
    assert_eq!(s.candidates()[0], "，");
    assert_eq!(
        handle_key(&mut s, '1' as u32, 0),
        KeyAction::Input("，".to_string())
    );
    assert_eq!(s.buffer(), "符号", "提交后回一级");
    assert_eq!(s.candidates()[0], "常用");
    assert!(s.is_symbol_browsing());
}

#[test]
fn category_labels_are_uncommittable_through_keys() {
    // 条件 ③ 的键路由证明：一级任何数字都只可能下钻（EngineHandled，绝无 Input）
    let mut s = browse_state();
    assert!(s.enter_symbol_browse());
    for d in '1'..='8' {
        assert!(s.enter_symbol_browse()); // 幂等 no-op，保证在一级
        assert_eq!(
            handle_key(&mut s, d as u32, 0),
            KeyAction::EngineHandled,
            "一级 `{d}` = 下钻，不是提交"
        );
        s.exit_symbol_browse();
    }
    // 越界数字（本页没有第 9 项时）也**吞掉不直通**（浏览是模态）
    assert!(s.enter_symbol_browse());
    assert_eq!(handle_key(&mut s, '1' as u32, 0), KeyAction::EngineHandled); // 进二级
    // 翻到**末页**：`=` 界内钳制（同 `-` 的首页钳制，见 minus_and_equal 那条），
    // 多按几次必落在末页。⚠️ 别再写死「常用 N 个符号 ⇒ 末页 M 条」—— 2026-10-16
    // 常用补数理化（78→146）当场把钉死的 6 按成 8，本断言改为**性质**：
    // 「一页至多 8 条 + 末页按 9 必被吞」两条与数据条数无关。
    for _ in 0..40 {
        handle_key(&mut s, '=' as u32, 0);
    }
    let last = s.candidates().len();
    assert!(last <= 8, "末页至多 8 条（实 {last}）");
    assert_eq!(
        handle_key(&mut s, '9' as u32, 0),
        KeyAction::EngineHandled,
        "越界数字吞掉（不 PassThrough）"
    );
    assert_eq!(s.buffer(), "符号·常用", "越界不动层级");
}

#[test]
fn minus_and_equal_page_in_browse() {
    let mut s = browse_state();
    assert!(s.enter_symbol_browse());
    assert_eq!(handle_key(&mut s, '=' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.page(), 1);
    assert_eq!(s.candidates()[0], "平假", "第二页从第 9 个类目开始");
    assert_eq!(handle_key(&mut s, '-' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.page(), 0, "'-' 上一页");
    assert_eq!(handle_key(&mut s, '-' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.page(), 0, "首页钳制（不越界）");
    // 显示集合翻了，真缓冲与层级都不动
    assert_eq!(s.buffer(), "符号");
    // 抬起对称：`=` 是 EngineHandled，抬起也必须 EngineHandled（不直通）
    assert_eq!(
        handle_key(&mut s, '=' as u32, KEY_STATE_RELEASED),
        KeyAction::EngineHandled
    );
}

#[test]
fn esc_exits_and_swallows_with_release_symmetry() {
    let mut s = browse_state();
    assert!(s.enter_symbol_browse());
    assert_eq!(
        handle_key(&mut s, KEY_ESCAPE, 0),
        KeyAction::EngineHandled,
        "浏览态 Esc = 退出并吞掉"
    );
    assert!(!s.is_symbol_browsing());
    assert_eq!(
        handle_key(&mut s, KEY_ESCAPE, KEY_STATE_RELEASED),
        KeyAction::EngineHandled,
        "抬起按按下结论（不放行一个被拦的 keyup）"
    );
    // 非浏览态 Esc 仍是老行为直通（Tab 同档）
    assert_eq!(handle_key(&mut s, KEY_ESCAPE, 0), KeyAction::PassThrough);
    assert_eq!(
        handle_key(&mut s, KEY_ESCAPE, KEY_STATE_RELEASED),
        KeyAction::PassThrough
    );
}

// ---- 条件 ②：未处理键 = 先退出浏览（恢复真缓冲）再正常处理 ----

#[test]
fn unhandled_letter_exits_browse_then_types_into_real_buffer() {
    let mut s = browse_state();
    typed(&mut s, "ni");
    assert!(s.enter_symbol_browse());
    assert_eq!(handle_key(&mut s, 'h' as u32, 0), KeyAction::EngineHandled);
    assert!(!s.is_symbol_browsing(), "未处理键先退出浏览");
    assert_eq!(s.buffer(), "nih", "退出后接着打进真缓冲");
    assert_eq!(s.candidates()[0], "你", "候选来自真词库（不是类目表）");
}

#[test]
fn space_enter_backspace_exit_first_and_never_see_the_title() {
    let mut s = browse_state();
    typed(&mut s, "ni");
    assert!(s.enter_symbol_browse());
    // 空格：退出浏览 + 按拼音规则提交首候选（绝不提交标题）
    assert_eq!(
        handle_key(&mut s, KEY_SPACE, 0),
        KeyAction::Input("你".to_string())
    );
    assert_eq!(s.buffer(), "");
    assert!(!s.is_symbol_browsing());
    // 空真缓冲时的退格：退出浏览 + 直通（老行为 —— 不许吞键）
    assert!(s.enter_symbol_browse());
    assert_eq!(
        handle_key(&mut s, KEY_BACK_SPACE, 0),
        KeyAction::PassThrough
    );
    assert!(!s.is_symbol_browsing());
    // 回车：退出浏览 + 提交首候选（真词库）
    typed(&mut s, "hao");
    assert!(s.enter_symbol_browse());
    assert_eq!(
        handle_key(&mut s, KEY_RETURN, 0),
        KeyAction::Input("好".to_string())
    );
    // Delete 同退格路径（浏览态下也被「先退出」覆盖）
    assert!(s.enter_symbol_browse());
    assert_eq!(handle_key(&mut s, KEY_DELETE, 0), KeyAction::PassThrough);
    assert!(!s.is_symbol_browsing());
}

#[test]
fn page_keys_and_shift_are_literal_unhandled() {
    // lead 裁决的键集是**闭集**（1-9 / `-`/`=` / Esc）：PageDown、Shift 都算未处理
    let mut s = browse_state();
    assert!(s.enter_symbol_browse());
    assert_eq!(
        handle_key(&mut s, KEY_PAGE_DOWN, 0),
        KeyAction::EngineHandled
    );
    assert!(!s.is_symbol_browsing(), "PageDown 不在键集里 → 先退出浏览");
    assert!(s.enter_symbol_browse());
    assert_eq!(handle_key(&mut s, KEY_SHIFT_L, 0), KeyAction::EngineHandled);
    assert!(!s.is_symbol_browsing(), "裸 Shift 不在键集里 → 先退出浏览");
}

// ---- 条件 ②（W1 承重条件）：切走/切英文前必须先退浏览 ----

#[test]
fn switch_away_must_exit_first_or_it_commits_the_title() {
    // fcitx5-glue 的 W1 顺序：「先 opi_fcitx5_symbol_browse(0) → 再上缓冲原文」
    // （2026-10-10 深夜用户裁决订正初版「有候选首候选」—— 本用例钉的「顺序承重」
    // 与上屏物无关）。**不退出**时 W1 读到的缓冲就是面板标题，用户会白上屏
    // 「符号」两个字。状态机侧的同序实现 = `switch_mode_confirmed`（见下一条用例）。
    let mut s = browse_state();
    typed(&mut s, "ni");
    assert!(s.enter_symbol_browse());
    // 负对照：不退出 → 面板首项是类目、缓冲是标题（这就是「顺序错了」的形态）
    assert_eq!(s.candidates()[0], "常用");
    assert_eq!(s.buffer(), "符号");
    // 正确顺序：action 0（= exit_symbol_browse）→ 同步，返回后已是真缓冲/真候选
    s.exit_symbol_browse();
    assert_eq!(s.buffer(), "ni", "同步：退出返回后 buffer 已是真缓冲");
    assert_eq!(
        s.candidates()[0],
        "你",
        "退出后候选来自真词库（不是类目表）—— 这是面板点击要用的数据"
    );
    // 面板点击第一条 = 真候选（不是类目展示串）。注意与切走**不同**：
    // 切走（W1 订正版）上的是原文，点击才上候选 —— 两条路都真实存在。
    assert_eq!(s.select(0), "你");
    // 空真缓冲：W1 提交原文 = 空（而不是「符号」两个字）
    let mut e = browse_state();
    assert!(e.enter_symbol_browse());
    assert_eq!(e.buffer(), "符号");
    e.exit_symbol_browse();
    assert_eq!(e.buffer(), "", "无候选无原文：W1 提交空串");
    assert!(e.candidates().is_empty());
}

// ---- W1 的状态机实现：switch_mode_confirmed（确认 + 切换，返回待上屏文本）----

#[test]
fn switch_mode_confirmed_takes_the_raw_buffer() {
    // 订正时间线：W1 初版（2026-10-10 白天）钉「有候选上首候选」；
    // **2026-10-10 深夜用户裁决**「切英文 = 默认是拼音，不要是候选词」——
    // 本用例按新语义**有意识改写**：有候选也上**原文**（移动端同语义已实证：
    // 字段收 ni'hao 而不是「你好」）。
    let mut s = browse_state();
    typed(&mut s, "ni");
    assert_eq!(
        s.candidates()[0],
        "你",
        "前置：真词库候选（本用例的对照点）"
    );
    // 「先确认后切」是承重的：顺序反了，`switch_mode` 先清缓冲，这里会拿到空串
    assert_eq!(
        s.switch_mode_confirmed(Mode::English),
        "ni",
        "有候选也上原文"
    );
    assert_eq!(s.buffer(), "", "确认后缓冲收干净");
    assert_eq!(s.mode(), Mode::English, "切换真的发生了");
    let mut z = browse_state();
    typed(&mut z, "qqq"); // 别拿 zzz：它是 😴 的关键字，会走「有候选」那一支
    assert!(z.candidates().is_empty(), "前置：qqq 无候选");
    assert_eq!(
        z.switch_mode_confirmed(Mode::English),
        "qqq",
        "无候选同样是原文（与有候选同一条路）"
    );
    assert_eq!(z.buffer(), "");
    assert_eq!(z.mode(), Mode::English);
}

#[test]
fn switch_mode_confirmed_exits_browse_first_never_commits_the_title() {
    // 顺序承重：浏览态下 buffer()/candidates() 是面板内容 → 确认必须先退浏览
    let mut s = browse_state();
    typed(&mut s, "ni");
    assert!(s.enter_symbol_browse());
    assert_eq!(s.buffer(), "符号", "负对照：不退出就是标题");
    // 订正（2026-10-10 深夜用户裁决）：本行旧版钉「先退浏览 → 真缓冲的**首候选**」，
    // 按「切英文 = 默认是拼音」改写为原文 —— 退浏览的顺序照旧承重（标题仍不许出）。
    assert_eq!(
        s.switch_mode_confirmed(Mode::English),
        "ni",
        "先退浏览 → 真缓冲的原文（标题/首候选都不出）"
    );
    assert!(!s.is_symbol_browsing(), "确认顺带退了浏览");
    assert_eq!(s.buffer(), "");
    // 空真缓冲（进浏览前的常见形态）：确认 = 空串，绝不是「符号」/「1.常用」
    let mut e = browse_state();
    assert!(e.enter_symbol_browse());
    assert_eq!(
        e.switch_mode_confirmed(Mode::English),
        "",
        "空真缓冲：W1 提交空串"
    );
    assert!(!e.is_symbol_browsing());
    assert_eq!(e.mode(), Mode::English);
}

#[test]
fn switch_mode_confirmed_never_emits_the_first_candidate() {
    // 负对照（2026-10-10 深夜用户裁决「切英文 = 默认是拼音，不要是候选词」）：
    // 有候选时输出的必须是**原文**，任何情况下都不得是首候选文本。
    let mut s = browse_state();
    typed(&mut s, "ni");
    let first = s.candidates()[0].clone();
    assert_eq!(first, "你", "前置：真词库首候选");
    let text = s.switch_mode_confirmed(Mode::English);
    assert_ne!(text, first, "不许出首候选文本");
    assert_eq!(text, "ni", "上的是原文");
    // 浏览态同一条（先退浏览恢复真缓冲后仍是原文）
    let mut b = browse_state();
    typed(&mut b, "ni");
    assert!(b.enter_symbol_browse());
    assert_ne!(b.switch_mode_confirmed(Mode::English), "你");
    assert!(!b.is_symbol_browsing());
}

#[test]
fn switch_mode_confirmed_drops_symbol_keyword_buffer() {
    // 分叉（2026-10-10 深夜裁决二）：「一律原文」只覆盖拼音/繁体的字母缓冲。
    // 符号模式的关键字（dun → 、）**不是待上屏文本** —— 切走时清掉、提交空串
    // （塞进文档比丢缓冲更坏；与 input_space 对符号模式的判据同源）。
    let mut s = browse_state();
    s.switch_mode(Mode::Symbol);
    typed(&mut s, "dun"); // 真关键字：dun → 、（data/raw/symbols.tsv:2）
    assert_eq!(s.buffer(), "dun", "前置：关键字进缓冲");
    assert_eq!(s.candidates()[0], "、", "前置：真符号候选");
    let text = s.switch_mode_confirmed(Mode::English);
    assert_ne!(text, "dun", "负对照：不许出关键字文本");
    assert_eq!(text, "", "关键字不提交：清掉、空串");
    assert_eq!(s.buffer(), "", "缓冲清掉");
    assert_eq!(s.mode(), Mode::English, "切换真的发生了");
}

// ---- C 入口面（opi_fcitx5_symbol_browse / opi_fcitx5_load_symbols）----

#[test]
fn c_entry_symbol_browse_actions_and_loader() {
    // 碰 SINGLETON 的用例一律用 serial_install（crate 级唯一测试锁）
    let _g = crate::serial_install();
    // 数据未装：进入被拒、切换无事发生（入口禁用的表达 = 返回 0）
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(1) }, 0);
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(2) }, 0);
    // 装载真资产（走「宿主 locate 路径、Rust 读文件」那条缝）
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/data/symbol_categories.tsv");
    assert_eq!(
        unsafe { crate::opi_fcitx5_load_symbols(path.as_ptr(), path.len()) },
        0,
        "真资产无坏行"
    );
    // action 2 切换：进（1）→ 退（0）；action 0 幂等
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(2) }, 1);
    assert_eq!(
        crate::with_state(|s| s.buffer()).unwrap(),
        "符号",
        "进入后 buffer = 标题"
    );
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(2) }, 0);
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(0) }, 0);
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(0) }, 0, "退出幂等");
    // action 1 进入 + 未知 action 空操作（返回当前态，不崩）
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(1) }, 1);
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(9) }, 1);
    assert_eq!(unsafe { crate::opi_fcitx5_symbol_browse(0) }, 0);
    // 读侧失败：路径缺失 / 空路径 → -1（入口保持禁用，旧数据不丢）
    let bad = "/nonexistent/symbol_categories.tsv";
    assert_eq!(
        unsafe { crate::opi_fcitx5_load_symbols(bad.as_ptr(), bad.len()) },
        -1
    );
    assert_eq!(
        unsafe { crate::opi_fcitx5_load_symbols(std::ptr::null(), 0) },
        -1
    );
    assert!(crate::with_state(|s| s.symbol_browse_available()).unwrap());
    // 读到但零合法类目 → -2（空文件）
    let dir = std::env::temp_dir().join(format!("opi-sym-cabi-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let empty = dir.join("empty.tsv");
    std::fs::write(&empty, "").unwrap();
    let p = empty.to_string_lossy().into_owned();
    assert_eq!(
        unsafe { crate::opi_fcitx5_load_symbols(p.as_ptr(), p.len()) },
        -2
    );
    assert!(
        !crate::with_state(|s| s.symbol_browse_available()).unwrap(),
        "零合法类目 → 入口禁用"
    );
    let _ = std::fs::remove_dir_all(&dir);
}
