// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 可打印键「按下/抬起同判」的回归测试（`#[path]` 引入 logic_input_method.rs，保持各文件 <500 行）。
//!
//! 缺陷形态：本函数上面每个特殊键分支都判了 `released`，可打印分支此前漏判 ——
//! 一个字符被送进引擎两次（拼音缓冲翻倍 "ni"→"nnii"、英文重复提交 "a"→"aa"）；
//! 上一轮修掉了这一半，但修成「抬起一律拦下」，于是反向不对称：
//! 拼音/繁体的非字母符号（'-' 等）、无候选或越界的数字、Number/Symbol 模式下的
//! 全部可见 ASCII 在按下时是 Unhandled（不拦截，键流入应用），抬起却 Consumed
//! （吞键）→ 应用收到 keydown 收不到 keyup（依赖键状态的游戏/编辑器卡键）。
//! 上一轮的注释写着「抬起须与按下同判」，40 行后就被代码否认 —— 现在两者一致了。
//! 同源的 fcitx5 轨用例见 crates/fcitx5-opi/src/input_method_release_tests.rs。

use super::*;
use engine_core::dictionary::InMemoryDictionary;

/// 每个测试文件自带状态构造（与 logic_tests.rs / logic_candidate_tests.rs 同惯例）。
/// 多数用例不需要候选，用内置回退词库即可。
fn pinyin_state() -> TsfLogic {
    let mut s = TsfLogic::load(None).expect("内置回退词库");
    s.switch_mode(Mode::Pinyin);
    s
}

/// 20 条 "hao" 词条（与 logic_tests.rs 的 `state()` 同惯例）：**提交真的会发生**，
/// 回车按下会把缓冲清空 —— 特殊键用例需要「按下改动了缓冲」这个前提。
fn state_with_candidates() -> TsfLogic {
    let mut d = InMemoryDictionary::new();
    for i in 0..20 {
        d.insert("hao", &format!("词{i:02}"), (5000 - i) as u32);
    }
    let symbols = engine_core::symbols::SymbolEngine::builtin();
    let mut s = TsfLogic {
        engine: engine_core::Engine::new(Box::new(d), symbols, true),
        page: 0,
        buffer_snapshot: String::new(),
        shift_state: ShiftState::Off,
        english_pro: true,
        held_passthrough: Default::default(),
        shift_toggle: true,
        association_enabled: true,
        fetch_cache: Default::default(),
        extra_dicts_fingerprint: Default::default(),
    };
    s.refresh_snapshot();
    s.switch_mode(Mode::Pinyin);
    s
}

/// **真的直通**的标点背景：两个标点开关**都关**（真值表第 4 行）——
/// 只关全角不够：中文标点表在 `chinese_punct` 那一档，`.` 仍会出 `。`。
fn halfwidth(s: &mut TsfLogic) {
    s.engine.set_chinese_punct(false);
    s.toggle_fullwidth();
}

// ---- 可打印字符抬起须与按下同判（直通字符的反向不对称） ----
// 缺陷形态与 fcitx5 轨同源（见 input_method.rs 对应分支的注释）：抬起一律
// Consumed，而按下走 handle_printable —— 拼音/繁体的非字母符号（'.'、'-'）、
// 无候选或越界的数字、Number/Symbol 模式下的全部可见 ASCII 都返回 Unhandled。
// TSF 下 Unhandled = 不拦截（BOOL FALSE，键流入应用），Consumed = 吞键：
// 不对称即「应用收到 keydown 收不到 keyup」。
#[test]
fn pinyin_symbol_release_matches_press() {
    let mut s = pinyin_state();
    // '.' 曾是本轨最典型的受害者：0x2E 与 KEY_DELETE 同值，缓冲非空时被当退格。
    // 特殊键改编码（SPECIAL_BASE|VK，见 logic.rs）后它才是普通的直通符号；
    // vk.rs 另有 printable_ascii_is_not_hijacked_by_special_keys 钉住码位不相交。
    // 直通的标点只在**两个标点开关都关**时才有：中文标点表那一档会让 `.` 出 `。`、
    // 全角那一档会让它出 `．`（2026-09-28 拆开关后这是两档，只关一档都不直通）。
    // 记结论的 `held_passthrough` 只在**按下直通**时才有键，故这条必须以真直通为背景。
    halfwidth(&mut s);
    assert_eq!(s.input_key('.' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(
        s.input_key('.' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled,
        "按下放行、抬起拦下 → 应用只有 keydown"
    );
}

#[test]
fn number_mode_digit_release_matches_press() {
    let mut s = pinyin_state();
    s.switch_mode(Mode::Number);
    // Number 模式下整排可见 ASCII 放行（Unhandled）；抬起同样放行（否则整排数字卡键）
    assert_eq!(s.input_key('2' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(
        s.input_key('2' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled
    );
}

#[test]
fn digit_without_candidates_release_matches_press() {
    let mut s = pinyin_state();
    // 无候选：'1' 放行给应用当数字输入；抬起同样放行
    assert_eq!(s.input_key('1' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(
        s.input_key('1' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled
    );
}

#[test]
fn release_of_another_key_falls_back_to_consumed() {
    // 从未按下的键抬起：集合里没有 → 回落到旧行为（吞掉），绝不误放行。
    let mut s = pinyin_state();
    halfwidth(&mut s); // 真直通背景：`.` 直通（两档任一开着它都会被映射）
    assert_eq!(s.input_key('.' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(
        s.input_key('n' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
}

#[test]
fn release_after_rollover_still_matches_its_press() {
    // 键盘 rollover：`.` 按住期间 `n` 按下。旧单槽会被 `n` 顶掉，`.` 的抬起
    // 被误拦 → 应用只有 keydown。集合让两键各自的结论互不覆盖。
    let mut s = pinyin_state();
    halfwidth(&mut s);
    assert_eq!(s.input_key('.' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(s.input_key('n' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(
        s.input_key('.' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled
    );
}

#[test]
fn held_set_is_bounded_evicts_oldest_but_repeat_refreshes() {
    // 上限 8，淘汰**最久未按**：'1'..'8' 按满，重按 '1'（自动重复）刷新为最新，
    // 再按 '9' → '2' 被挤掉。被挤掉的键抬起回落到消费（安全方向）。
    // 与 fcitx5/engine-core 两轨用例同一断言（2026-10-28 定型）。
    let mut s = pinyin_state();
    s.switch_mode(Mode::Number); // 整排可见 ASCII 直通
    for c in '1'..='8' {
        assert_eq!(s.input_key(c as u32, 0), KeyOutcome::Unhandled);
    }
    assert_eq!(
        s.input_key('1' as u32, 0),
        KeyOutcome::Unhandled,
        "重按刷新（自动重复不得挤掉别的按住键）"
    );
    assert_eq!(s.input_key('9' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(
        s.input_key('2' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Consumed,
        "最久未按的一条（'2'）已被挤出，抬起不得误放行"
    );
    assert_eq!(
        s.input_key('1' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled,
        "重按刷新过，仍在表内"
    );
    assert_eq!(
        s.input_key('9' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled,
        "最新一条仍在表内，抬起与按下同判"
    );
}

#[test]
fn mode_switch_clears_held_keys() {
    // 切模式后旧按住键的抬起结论不再可信：应回落到消费，而不是放行。
    let mut s = pinyin_state();
    halfwidth(&mut s);
    assert_eq!(s.input_key('.' as u32, 0), KeyOutcome::Unhandled);
    s.switch_mode(Mode::English);
    assert_eq!(
        s.input_key('.' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
}

// ---- 特殊键抬起须与按下同判（按下会改缓冲，判「当前」缓冲必然不对称） ----
// 缺陷形态（v1.0.11 只修了可打印分支的那一半）：退格/回车的抬起分支判
// `buffer().is_empty()`，判的是**当前**缓冲，而按下分支 handle_backspace /
// handle_enter 会把它改空（退格删掉最后一个字符、回车提交并清缓冲）。
// 于是单字符退格、任意回车提交之后，抬起返回 Unhandled 而按下是 Consumed
// → 应用收到**无 keydown 的 keyup**（依赖键状态的游戏/编辑器卡键）。
// 修法同可打印分支：按下记结论（`held_passthrough`），抬起按同一结论回复。
#[test]
fn backspace_release_matches_press_after_buffer_emptied() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key('n' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(
        s.input_key(KEY_BACK_SPACE, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.buffer(), "", "前置：退格已把缓冲删空");
    assert_eq!(
        s.input_key(KEY_BACK_SPACE, KEY_STATE_RELEASED),
        KeyOutcome::Consumed,
        "按下吞键、抬起放行 → 应用只有 keydown"
    );
    assert_eq!(s.buffer(), "", "抬起事件不得改动缓冲");
}

#[test]
fn enter_release_matches_press_after_commit() {
    let mut s = state_with_candidates();
    for c in ['h', 'a', 'o'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(
        s.input_key(KEY_RETURN, 0),
        KeyOutcome::Commit("词00".into())
    );
    assert_eq!(s.buffer(), "", "前置：回车已提交并清空缓冲");
    assert_eq!(
        s.input_key(KEY_RETURN, KEY_STATE_RELEASED),
        KeyOutcome::Consumed,
        "按下提交、抬起放行 → 应用只有 keydown"
    );
}
