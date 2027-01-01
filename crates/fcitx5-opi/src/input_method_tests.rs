// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

use super::*;
use crate::candidate::{CandidateState, ShiftState};
use engine_core::dictionary::InMemoryDictionary;
/// 20 个 "qwx" 词条 + 引擎：确定性的 3 页候选（键避开符号/emoji 关键字）。
fn state() -> CandidateState {
    let mut d = InMemoryDictionary::new();
    for i in 0..20 {
        d.insert("qwx", &format!("词{i:02}"), (5000 - i) as u32);
    }
    let symbols = engine_core::symbols::SymbolEngine::builtin();
    let mut s = CandidateState {
        engine: engine_core::Engine::new(Box::new(d), symbols, true),
        page: 0,
        buffer_snapshot: String::new(),
        shift_state: ShiftState::Off,
        held_passthrough: Default::default(),
        dicts: Default::default(),
        english_pro: true,
        fetch_cache: Default::default(),
        persist: Default::default(),
    };
    s.buffer_snapshot = s.engine.buffer().to_string();
    s
}
fn pinyin_state() -> CandidateState {
    let mut s = state();
    s.switch_mode(Mode::Pinyin);
    s
}
// ---- 拼音模式：字母入缓冲 ----
#[test]
fn pinyin_letter_goes_to_engine_buffer() {
    let mut s = pinyin_state();
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "ab");
}
#[test]
fn pinyin_uppercase_keysym_lowercased_into_buffer() {
    // xkb 应用物理 shift 后给出 'A' 键值；composer 转小写入缓冲
    let mut s = pinyin_state();
    assert_eq!(handle_key(&mut s, 'A' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
}
// 标点两条（含被改写的那对旧名）在 input_method_punct_tests.rs：本文件已顶到 500 行
// 上限，标点用例归标点文件也更顺。
// ---- 空格 ----
#[test]
fn space_with_buffer_commits_top_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(
        handle_key(&mut s, KEY_SPACE, 0),
        KeyAction::Input("词00".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn space_with_empty_buffer_commits_space() {
    let mut s = pinyin_state();
    assert_eq!(
        handle_key(&mut s, KEY_SPACE, 0),
        KeyAction::Input(" ".into())
    );
    assert_eq!(s.buffer(), "");
}
// ---- 回车 ----
#[test]
fn enter_with_buffer_selects_first_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(
        handle_key(&mut s, KEY_RETURN, 0),
        KeyAction::Input("词00".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn enter_with_empty_buffer_passes_through() {
    let mut s = pinyin_state();
    assert_eq!(handle_key(&mut s, KEY_RETURN, 0), KeyAction::PassThrough);
}
// ---- 退格 ----
#[test]
fn backspace_with_buffer_deletes_codepoint() {
    let mut s = pinyin_state();
    for c in ['a', 'b'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(
        handle_key(&mut s, KEY_BACK_SPACE, 0),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "a");
    assert_eq!(
        handle_key(&mut s, KEY_BACK_SPACE, 0),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "");
    // 空缓冲 → 直通客户端
    assert_eq!(
        handle_key(&mut s, KEY_BACK_SPACE, 0),
        KeyAction::PassThrough
    );
}
#[test]
fn backspace_release_event_consumed() {
    let mut s = pinyin_state();
    handle_key(&mut s, 'a' as u32, 0);
    assert_eq!(
        handle_key(&mut s, KEY_BACK_SPACE, KEY_STATE_RELEASED),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "a");
}
#[test]
fn empty_buffer_backspace_and_enter_release_pass_through() {
    // 空缓冲时按下放行（交应用），抬起也必须放行：否则客户端收到 keydown
    // 却收不到 keyup，依赖键状态的游戏/编辑器会卡键。
    let mut s = pinyin_state();
    for key in [KEY_BACK_SPACE, KEY_RETURN] {
        assert_eq!(
            handle_key(&mut s, key, 0),
            KeyAction::PassThrough,
            "按下放行"
        );
        assert_eq!(
            handle_key(&mut s, key, KEY_STATE_RELEASED),
            KeyAction::PassThrough,
            "抬起须与按下同判（keyval {key}）"
        );
    }
}
// ---- Delete（与退格同一路由分支） ----
#[test]
fn delete_mirrors_backspace() {
    let mut s = pinyin_state();
    for c in ['a', 'b'] {
        handle_key(&mut s, c as u32, 0);
    }
    // 缓冲非空 → 引擎按码点删
    assert_eq!(handle_key(&mut s, KEY_DELETE, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
    handle_key(&mut s, KEY_DELETE, 0);
    assert_eq!(s.buffer(), "");
    // 空缓冲 → 直通客户端
    assert_eq!(handle_key(&mut s, KEY_DELETE, 0), KeyAction::PassThrough);
    // 抬起按**它自己那次按下**的结论回复：上面最后一次 Delete 按下是空缓冲直通，
    // 中间按下的 'a' 不再顶掉它的记录（旧单槽会顶掉）。放行也不删字符。
    handle_key(&mut s, 'a' as u32, 0);
    assert_eq!(
        handle_key(&mut s, KEY_DELETE, KEY_STATE_RELEASED),
        KeyAction::PassThrough
    );
    assert_eq!(s.buffer(), "a");
}
// ---- Tab / Esc：一律直通（不拦截，不消费） ----
#[test]
fn tab_and_esc_pass_through() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(handle_key(&mut s, KEY_TAB, 0), KeyAction::PassThrough);
    assert_eq!(handle_key(&mut s, KEY_ESCAPE, 0), KeyAction::PassThrough);
    assert_eq!(s.buffer(), "qwx"); // 缓冲未被吞
}
// ---- 英文模式直传（镜像 handleKey） ----
fn english_state() -> CandidateState {
    let mut s = state();
    s.switch_mode(Mode::English);
    s
}
#[test]
fn english_empty_buffer_lowercase_enters_engine() {
    // 2026-10-18 单词联想：空缓冲不再直传 —— 字母入缓冲、候选 = 前缀匹配。
    let mut s = english_state();
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
    assert!(!s.engine.candidates(8).is_empty(), "英文缓冲应有前缀候选");
}
#[test]
fn english_normal_mode_commits_letters_directly() {
    // 2026-10-19 用户裁决：en26 默认普通，只输出字母，不查词库；pro 才联想。
    let mut s = english_state();
    s.set_english_pro(false);
    assert_eq!(
        handle_key(&mut s, 'a' as u32, 0),
        KeyAction::Input("a".into())
    );
    assert_eq!(s.buffer(), "", "普通模式不建缓冲");
    assert!(s.engine.candidates(8).is_empty(), "普通模式无候选");
}

#[test]
fn english_empty_buffer_single_shift_buffers_upper_and_consumes() {
    let mut s = english_state();
    s.shift_tap(); // Off → Single
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    // single 已消费：下个字母小写
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "Ab");
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn english_empty_buffer_lock_keeps_uppercase() {
    let mut s = english_state();
    s.shift_long_press(); // Lock
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    // Lock 不被消费
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "AB");
    assert_eq!(s.shift_state(), ShiftState::Lock);
}
#[test]
fn english_empty_buffer_physical_shift_keysym_buffers_upper() {
    // xkb 已应用物理 shift：键值为 'A' + SHIFT 位，composer 按引擎 shift 大写
    let mut s = english_state();
    s.shift_tap();
    assert_eq!(
        handle_key(&mut s, 'A' as u32, KEY_STATE_SHIFT),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "A");
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn english_letters_fill_buffer_and_match() {
    // 英文自己的缓冲：字母进引擎、候选随前缀更新（与 Android 同一条语义）。
    let mut s = english_state();
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "ab");
    // 缓冲非空：标点先按空格语义收尾，标点排在后面（与 KeyRouter 同构）。
    let mut s = english_state();
    for c in ['z', 'z', 'z', 'q'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert!(s.engine.candidates(8).is_empty());
    assert_eq!(
        handle_key(&mut s, ',' as u32, 0),
        KeyAction::Input("zzzq,".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn english_nonempty_buffer_letter_goes_to_engine() {
    // 英文自己的缓冲（含经 engine 直入的）继续匹配，字母不被直传。
    let mut s = english_state();
    s.engine.input_key('x'); // 绕过路由器直入引擎缓冲
    assert_eq!(s.buffer(), "x");
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "xb");
    // 缓冲非空：未命中标点表的符号先收尾缓冲、再插入标点
    assert_eq!(
        handle_key(&mut s, ',' as u32, 0),
        KeyAction::Input("xb,".into())
    );
}
#[test]
fn english_nonempty_buffer_shift_uppercases_in_engine() {
    // 引擎 shift 打开时，非空缓冲路径由 composer 大写（镜像同一分支）
    let mut s = english_state();
    s.engine.input_key('x');
    s.shift_tap();
    assert_eq!(handle_key(&mut s, 'b' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "xB");
}
// ---- ⇧ 状态机（镜像 EngineController.shiftTap） ----
#[test]
fn shift_tap_cycles_off_single_off() {
    let mut s = english_state();
    assert_eq!(handle_key(&mut s, KEY_SHIFT_L, 0), KeyAction::EngineHandled);
    assert_eq!(s.shift_state(), ShiftState::Single);
    assert_eq!(handle_key(&mut s, KEY_SHIFT_R, 0), KeyAction::EngineHandled);
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn shift_release_and_repeat_do_not_toggle() {
    let mut s = english_state();
    assert_eq!(
        handle_key(&mut s, KEY_SHIFT_L, KEY_STATE_RELEASED),
        KeyAction::EngineHandled
    );
    assert_eq!(s.shift_state(), ShiftState::Off);
    s.shift_tap();
    assert_eq!(
        handle_key(&mut s, KEY_SHIFT_L, KEY_STATE_REPEAT),
        KeyAction::EngineHandled
    );
    assert_eq!(s.shift_state(), ShiftState::Single);
}
#[test]
fn shift_long_press_locks() {
    let mut s = english_state();
    assert_eq!(
        handle_key(&mut s, KEY_SHIFT_L, KEY_STATE_LONG_PRESSED),
        KeyAction::EngineHandled
    );
    assert_eq!(s.shift_state(), ShiftState::Lock);
}
#[test]
fn switch_mode_clears_frontend_shift_lock() {
    // 与 Android EngineController.resetShift 同源：切模式须清**前端** ⇧ 状态。
    // 英文模式空缓冲直传的大小写由 ShiftState 决定（不查 composer 的 shift），
    // 故 Lock 残留时切回英文仍全大写 —— 引擎侧清了不足以覆盖这条。
    let mut s = english_state();
    handle_key(&mut s, KEY_SHIFT_L, KEY_STATE_LONG_PRESSED);
    assert_eq!(s.shift_state(), ShiftState::Lock, "前置：长按已锁定");

    s.switch_mode(Mode::Pinyin);

    assert_eq!(
        s.shift_state(),
        ShiftState::Off,
        "切模式须清前端 ⇧（Lock 不得跨模式残留）"
    );
}
// ---- 候选选择与翻页 ----
#[test]
fn digit_selects_candidate_page_relative() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    // '2' → 页内索引 1
    assert_eq!(
        handle_key(&mut s, '2' as u32, 0),
        KeyAction::Input("词01".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn digit_one_selects_first_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    // '1' → 页内索引 0，选中首候选
    assert_eq!(
        handle_key(&mut s, '1' as u32, 0),
        KeyAction::Input("词00".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn digit_out_of_range_passes_through() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    s.next_page();
    s.next_page(); // 末页 4 个候选（词16..词19）
    // '9' → 页内索引 8 越界 → 直通
    assert_eq!(handle_key(&mut s, '9' as u32, 0), KeyAction::PassThrough);
    // '0' → 无索引 → 直通
    assert_eq!(handle_key(&mut s, '0' as u32, 0), KeyAction::PassThrough);
}
// 页内越界（**非末页**）：首页只有 8 项，按 '9' 必须直通 —— 曾按**全量**列表判越界
// （global=page*8+8 落到次页），提交了用户屏幕上看不见的候选。engine-core 侧的钉见
// tests/router_invariants.rs 的 digit_beyond_page_must_not_commit_hidden_candidate。
#[test]
fn digit_beyond_page_passes_through() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(s.candidates().len(), 8, "前置：首页满页");
    assert_eq!(s.page_count(), 3);
    // '9' → 页内索引 8 越界 → 直通（不得提交 词08 = 次页首选）
    assert_eq!(handle_key(&mut s, '9' as u32, 0), KeyAction::PassThrough);
    assert_eq!(s.buffer(), "qwx", "直通时不得动缓冲");
    assert_eq!(s.page(), 0, "直通时不得改页码");
}
#[test]
fn digit_without_candidates_passes_through() {
    let mut s = pinyin_state();
    // 无候选（缓冲空 / 无词条缓冲）
    assert_eq!(handle_key(&mut s, '1' as u32, 0), KeyAction::PassThrough);
    handle_key(&mut s, 'x' as u32, 0);
    handle_key(&mut s, 'x' as u32, 0); // "xx" 无候选
    assert_eq!(handle_key(&mut s, '1' as u32, 0), KeyAction::PassThrough);
}
#[test]
fn page_keys_navigate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        handle_key(&mut s, c as u32, 0);
    }
    assert_eq!(
        handle_key(&mut s, KEY_PAGE_DOWN, 0),
        KeyAction::EngineHandled
    );
    assert_eq!(s.page(), 1);
    assert_eq!(
        handle_key(&mut s, KEY_PAGE_DOWN, 0),
        KeyAction::EngineHandled
    );
    assert_eq!(
        handle_key(&mut s, KEY_PAGE_DOWN, 0),
        KeyAction::EngineHandled
    ); // 钳制
    assert_eq!(s.page(), 2);
    assert_eq!(handle_key(&mut s, KEY_PAGE_UP, 0), KeyAction::EngineHandled);
    assert_eq!(s.page(), 1);
}
// ---- 修饰键与模式 ----
#[test]
fn ctrl_and_alt_combos_pass_through() {
    let mut s = pinyin_state();
    handle_key(&mut s, 'a' as u32, 0);
    assert_eq!(
        handle_key(&mut s, 'c' as u32, KEY_STATE_CTRL),
        KeyAction::PassThrough
    );
    assert_eq!(
        handle_key(&mut s, 'x' as u32, KEY_STATE_CTRL | KEY_STATE_SHIFT),
        KeyAction::PassThrough
    );
    assert_eq!(
        handle_key(&mut s, 'a' as u32, KEY_STATE_ALT),
        KeyAction::PassThrough
    );
    assert_eq!(s.buffer(), "a"); // 未被吞
}
/// Symbol 模式曾与 Number 同臂直通；B3 把它补成真模式后不再直通，
/// 符号模式的键路由见 input_method_symbol_tests.rs（本文件只留 Number 这一半）。
#[test]
fn number_mode_passes_through() {
    let mut s = pinyin_state();
    s.switch_mode(Mode::Number);
    assert_eq!(handle_key(&mut s, '2' as u32, 0), KeyAction::PassThrough);
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::PassThrough);
    assert_eq!(s.buffer(), "");
}
#[test]
fn non_ascii_keyval_passes_through() {
    let mut s = pinyin_state();
    assert_eq!(handle_key(&mut s, 0x4e2d, 0), KeyAction::PassThrough); // 中
    assert_eq!(handle_key(&mut s, u32::MAX, 0), KeyAction::PassThrough);
    assert_eq!(s.buffer(), "");
}
#[test]
fn mode_switch_clears_buffer_then_english_buffers() {
    // 拼音输入后切英文（switch_mode 清缓冲）：英文从空缓冲起步、字母进引擎
    let mut s = pinyin_state();
    handle_key(&mut s, 'a' as u32, 0);
    assert_eq!(s.buffer(), "a");
    s.switch_mode(Mode::English);
    assert_eq!(s.buffer(), "");
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
}

// ---- 可打印字符的抬起不得二次入引擎（回归：拼音缓冲翻倍 / 英文重复提交） ----
// 缺陷形态：`_ =>` 可打印分支漏判 `released`，而同一函数里每个特殊键分支都判了。
// fcitx5 侧 C++ 显式按 keyEvent.isRelease() 置位（opi_fcitx5.cpp），故抬起必然到达这里。
#[test]
fn printable_release_does_not_refeed_pinyin_buffer() {
    let mut s = pinyin_state();
    assert_eq!(handle_key(&mut s, 'n' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(
        handle_key(&mut s, 'n' as u32, KEY_STATE_RELEASED),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "n", "抬起事件不得再次送入引擎（否则缓冲翻倍）");
    handle_key(&mut s, 'i' as u32, 0);
    handle_key(&mut s, 'i' as u32, KEY_STATE_RELEASED);
    assert_eq!(s.buffer(), "ni", "两键按下+抬起后应为 ni，而非 nnii");
}

#[test]
fn printable_release_does_not_refeed_english_buffer() {
    let mut s = english_state();
    // 英文缓冲：按下进引擎一次
    assert_eq!(handle_key(&mut s, 'a' as u32, 0), KeyAction::EngineHandled);
    assert_eq!(s.buffer(), "a");
    // 抬起不得再入引擎一次（否则 "a" → "aa"）
    assert_eq!(
        handle_key(&mut s, 'a' as u32, KEY_STATE_RELEASED),
        KeyAction::EngineHandled
    );
    assert_eq!(s.buffer(), "a");
}
