// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

use super::*;
use engine_core::dictionary::InMemoryDictionary;

/// 20 个 "qwx" 词条 + 引擎：确定性的 3 页候选（键避开符号/emoji 关键字）。
fn state() -> TsfLogic {
    // 本文件的英文路由用例按「专业模式」写（前缀联想）；普通模式的直出另见 ctl_tests。
    // 默认值本身由 `english_pro: false` 的构造器钉住。
    let mut d = InMemoryDictionary::new();
    for i in 0..20 {
        d.insert("qwx", &format!("词{i:02}"), (5000 - i) as u32);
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
    s
}
// 「属性设置」的套用用例全在 `settings_tests.rs`（apply_settings 唯一入口 +
// 键解析同源；这里只剩键路由/状态机）—— 本文件贴着 500 行门禁，那条测试搬过去了。

fn pinyin_state() -> TsfLogic {
    let mut s = state();
    s.switch_mode(Mode::Pinyin);
    s
}
fn english_state() -> TsfLogic {
    let mut s = state();
    s.switch_mode(Mode::English);
    s
}
// ---- 拼音模式：字母入缓冲 ----
#[test]
fn pinyin_letter_goes_to_engine_buffer() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "ab");
}
#[test]
fn pinyin_uppercase_keysym_lowercased_into_buffer() {
    // 大写键值（物理 shift 已应用）；composer 转小写入缓冲
    let mut s = pinyin_state();
    assert_eq!(s.input_key('A' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
}
// 标点两条（含被改写的那对旧名）在 logic_punct_tests.rs：本文件已顶到 500 行
// 上限，标点用例归标点文件也更顺。
// ---- 空格 ----
#[test]
fn space_with_buffer_commits_top_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(s.input_key(KEY_SPACE, 0), KeyOutcome::Commit("词00".into()));
    assert_eq!(s.buffer(), "");
}
#[test]
fn space_with_empty_buffer_commits_space() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key(KEY_SPACE, 0), KeyOutcome::Commit(" ".into()));
    assert_eq!(s.buffer(), "");
}
// ---- 回车 ----
#[test]
fn enter_with_buffer_selects_first_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(
        s.input_key(KEY_RETURN, 0),
        KeyOutcome::Commit("词00".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn enter_with_empty_buffer_unhandled() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key(KEY_RETURN, 0), KeyOutcome::Unhandled);
}
// ---- 退格 ----
#[test]
fn backspace_with_buffer_deletes_codepoint() {
    let mut s = pinyin_state();
    for c in ['a', 'b'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(
        s.input_key(KEY_BACK_SPACE, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.buffer(), "a");
    assert_eq!(
        s.input_key(KEY_BACK_SPACE, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.buffer(), "");
    // 空缓冲 → 交应用
    assert_eq!(s.input_key(KEY_BACK_SPACE, 0), KeyOutcome::Unhandled);
}
#[test]
fn backspace_release_event_consumed() {
    let mut s = pinyin_state();
    s.input_key('a' as u32, 0);
    assert_eq!(
        s.input_key(KEY_BACK_SPACE, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.buffer(), "a");
}
#[test]
fn empty_buffer_backspace_and_enter_release_unhandled() {
    // 空缓冲时按下交应用（Unhandled），抬起也必须交应用：否则应用收到
    // keydown 却收不到 keyup，依赖键状态的游戏/编辑器会卡键。
    let mut s = pinyin_state();
    for key in [KEY_BACK_SPACE, KEY_RETURN] {
        assert_eq!(s.input_key(key, 0), KeyOutcome::Unhandled, "按下交应用");
        assert_eq!(
            s.input_key(key, KEY_STATE_RELEASED),
            KeyOutcome::Unhandled,
            "抬起须与按下同判（keyval {key}）"
        );
    }
}
// ---- Delete（与退格同一路由分支） ----
#[test]
fn delete_mirrors_backspace() {
    let mut s = pinyin_state();
    for c in ['a', 'b'] {
        s.input_key(c as u32, 0);
    }
    // 缓冲非空 → 引擎按码点删
    assert_eq!(s.input_key(KEY_DELETE, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
    s.input_key(KEY_DELETE, 0);
    assert_eq!(s.buffer(), "");
    // 空缓冲 → 交应用
    assert_eq!(s.input_key(KEY_DELETE, 0), KeyOutcome::Unhandled);
    // 释放按按住键的按下结论回复（上一条 DELETE 按下已直通）；中间的 'a' 不顶掉它，
    // 且释放不删字符
    s.input_key('a' as u32, 0);
    assert_eq!(
        s.input_key(KEY_DELETE, KEY_STATE_RELEASED),
        KeyOutcome::Unhandled
    );
    assert_eq!(s.buffer(), "a");
}
// ---- Tab / Esc：不拦截，交应用 ----
#[test]
fn tab_and_esc_unhandled() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(s.input_key(KEY_TAB, 0), KeyOutcome::Unhandled);
    assert_eq!(s.input_key(KEY_ESCAPE, 0), KeyOutcome::Unhandled);
    assert_eq!(s.buffer(), "qwx"); // 缓冲未被吞
}
// ---- 英文模式直传（镜像 handleKey） ----
#[test]
fn english_empty_buffer_lowercase_enters_engine() {
    // 2026-10-18 单词联想：空缓冲不再直传 —— 字母入缓冲、候选 = 前缀匹配。
    let mut s = english_state();
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
    assert!(!s.engine.candidates(8).is_empty(), "英文缓冲应有前缀候选");
}
#[test]
fn english_empty_buffer_single_shift_buffers_upper_and_consumes() {
    let mut s = english_state();
    s.shift_tap(); // Off → Single
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    // single 已消费：下个字母小写
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "Ab");
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn english_empty_buffer_lock_keeps_uppercase() {
    let mut s = english_state();
    s.shift_long_press(); // Lock
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    // Lock 不被消费
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "AB");
    assert_eq!(s.shift_state(), ShiftState::Lock);
}
#[test]
fn english_empty_buffer_physical_shift_keysym_buffers_upper() {
    // 大写键值 + SHIFT 位：composer 按引擎 shift 大写
    let mut s = english_state();
    s.shift_tap();
    assert_eq!(
        s.input_key('A' as u32, KEY_STATE_SHIFT),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.buffer(), "A");
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn english_letters_fill_buffer_and_match() {
    // 英文自己的缓冲：字母进引擎、候选随前缀更新（与 Android 同一条语义）。
    let mut s = english_state();
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "ab");
    // 缓冲非空：标点先按空格语义收尾，标点排在后面（与 KeyRouter 同构）。
    let mut s = english_state();
    for c in ['z', 'z', 'z', 'q'] {
        s.input_key(c as u32, 0);
    }
    assert!(s.engine.candidates(8).is_empty());
    assert_eq!(
        s.input_key(',' as u32, 0),
        KeyOutcome::Commit("zzzq,".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn english_nonempty_buffer_letter_goes_to_engine() {
    // 英文自己的缓冲（含经 engine 直入的）继续匹配，字母不被直传。
    let mut s = english_state();
    s.engine.input_key('x'); // 绕过路由器直入引擎缓冲
    assert_eq!(s.buffer(), "x");
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "xb");
    // 缓冲非空：未命中标点表的符号先收尾缓冲、再插入标点
    assert_eq!(s.input_key(',' as u32, 0), KeyOutcome::Commit("xb,".into()));
}
#[test]
fn english_nonempty_buffer_shift_uppercases_in_engine() {
    // 引擎 shift 打开时，非空缓冲路径由 composer 大写（镜像同一分支）
    let mut s = english_state();
    s.engine.input_key('x');
    s.shift_tap();
    assert_eq!(s.input_key('b' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "xB");
}
// ---- ⇧ 状态机（镜像 EngineController.shiftTap） ----
#[test]
fn shift_tap_cycles_off_single_off() {
    let mut s = english_state();
    assert_eq!(s.input_key(KEY_SHIFT, 0), KeyOutcome::Consumed);
    assert_eq!(s.shift_state(), ShiftState::Single);
    assert_eq!(s.input_key(KEY_SHIFT, 0), KeyOutcome::Consumed);
    assert_eq!(s.shift_state(), ShiftState::Off);
}
#[test]
fn shift_release_and_repeat_do_not_toggle() {
    let mut s = english_state();
    assert_eq!(
        s.input_key(KEY_SHIFT, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.shift_state(), ShiftState::Off);
    s.shift_tap();
    assert_eq!(
        s.input_key(KEY_SHIFT, KEY_STATE_REPEAT),
        KeyOutcome::Consumed
    );
    assert_eq!(s.shift_state(), ShiftState::Single);
}
#[test]
fn shift_long_press_locks() {
    let mut s = english_state();
    assert_eq!(
        s.input_key(KEY_SHIFT, KEY_STATE_LONG_PRESSED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.shift_state(), ShiftState::Lock);
}
#[test]
fn switch_mode_clears_frontend_shift_lock() {
    // 与 Android EngineController.resetShift 同源：切模式须清**前端** ⇧ 状态。
    // 英文模式空缓冲直传的大小写由 ShiftState 决定（不查 composer 的 shift），
    // 故 Lock 残留时切回英文仍全大写 —— 引擎侧清了不足以覆盖这条。
    let mut s = english_state();
    s.input_key(KEY_SHIFT, KEY_STATE_LONG_PRESSED);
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
        s.input_key(c as u32, 0);
    }
    // '2' → 页内索引 1
    assert_eq!(
        s.input_key('2' as u32, 0),
        KeyOutcome::Commit("词01".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn digit_one_selects_first_candidate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    // '1' → 页内索引 0，选中首候选
    assert_eq!(
        s.input_key('1' as u32, 0),
        KeyOutcome::Commit("词00".into())
    );
    assert_eq!(s.buffer(), "");
}
#[test]
fn digit_out_of_range_unhandled() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    s.next_page();
    s.next_page(); // 末页 4 个候选（词16..词19）
    // '9' → 页内索引 8 越界 → 交应用
    assert_eq!(s.input_key('9' as u32, 0), KeyOutcome::Unhandled);
    // '0' → 无索引 → 交应用
    assert_eq!(s.input_key('0' as u32, 0), KeyOutcome::Unhandled);
}
// 页内越界（**非末页**）：首页只有 8 项，按 '9' 必须交应用 —— 曾按**全量**列表判越界
// （global=page*8+8 落到次页），提交了应用屏幕上看不见的候选。engine-core 侧的钉见
// tests/router_invariants.rs 的 digit_beyond_page_must_not_commit_hidden_candidate。
#[test]
fn digit_beyond_page_unhandled() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(s.candidates().len(), 8, "前置：首页满页");
    assert_eq!(s.page_count(), 3);
    // '9' → 页内索引 8 越界 → 交应用（不得提交 词08 = 次页首选）
    assert_eq!(s.input_key('9' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(s.buffer(), "qwx", "不消费时不得动缓冲");
    assert_eq!(s.page(), 0, "不消费时不得改页码");
}
#[test]
fn digit_without_candidates_unhandled() {
    let mut s = pinyin_state();
    // 无候选（缓冲空 / 无词条缓冲）
    assert_eq!(s.input_key('1' as u32, 0), KeyOutcome::Unhandled);
    s.input_key('x' as u32, 0);
    s.input_key('x' as u32, 0); // "xx" 无候选
    assert_eq!(s.input_key('1' as u32, 0), KeyOutcome::Unhandled);
}
#[test]
fn page_keys_navigate() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    assert_eq!(
        s.input_key(KEY_PAGE_DOWN, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.page(), 1);
    assert_eq!(
        s.input_key(KEY_PAGE_DOWN, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(
        s.input_key(KEY_PAGE_DOWN, 0),
        KeyOutcome::CompositionChanged
    ); // 钳制
    assert_eq!(s.page(), 2);
    assert_eq!(s.input_key(KEY_PAGE_UP, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.page(), 1);
}
#[test]
fn page_key_release_consumed() {
    let mut s = pinyin_state();
    for c in ['q', 'w', 'x'] {
        s.input_key(c as u32, 0);
    }
    // 释放事件：不翻页、不触发候选窗刷新
    assert_eq!(
        s.input_key(KEY_PAGE_DOWN, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.page(), 0);
    assert_eq!(
        s.input_key(KEY_PAGE_UP, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.page(), 0);
    // 释放后再按下仍正常翻页
    assert_eq!(
        s.input_key(KEY_PAGE_DOWN, 0),
        KeyOutcome::CompositionChanged
    );
    assert_eq!(s.page(), 1);
}
// ---- 修饰键与模式 ----
#[test]
fn ctrl_and_alt_combos_unhandled() {
    let mut s = pinyin_state();
    s.input_key('a' as u32, 0);
    assert_eq!(
        s.input_key('c' as u32, KEY_STATE_CTRL),
        KeyOutcome::Unhandled
    );
    assert_eq!(
        s.input_key('x' as u32, KEY_STATE_CTRL | KEY_STATE_SHIFT),
        KeyOutcome::Unhandled
    );
    assert_eq!(
        s.input_key('a' as u32, KEY_STATE_ALT),
        KeyOutcome::Unhandled
    );
    assert_eq!(s.buffer(), "a"); // 未被吞
}
/// Symbol 模式曾与 Number 同臂放行；B3 把它补成真模式后不再放行，
/// 符号模式的键路由见 logic_symbol_tests.rs（本文件只留 Number 这一半）。
#[test]
fn number_mode_unhandled() {
    let mut s = pinyin_state();
    s.switch_mode(Mode::Number);
    assert_eq!(s.input_key('2' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::Unhandled);
    assert_eq!(s.buffer(), "");
}
#[test]
fn non_ascii_keyval_unhandled() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key(0x4e2d, 0), KeyOutcome::Unhandled); // 中
    assert_eq!(s.input_key(u32::MAX, 0), KeyOutcome::Unhandled);
    assert_eq!(s.buffer(), "");
}
#[test]
fn mode_switch_clears_buffer_then_english_buffers() {
    // 拼音输入后切英文（switch_mode 清缓冲）：英文从空缓冲起步、字母进引擎
    let mut s = pinyin_state();
    s.input_key('a' as u32, 0);
    assert_eq!(s.buffer(), "a");
    s.switch_mode(Mode::English);
    assert_eq!(s.buffer(), "");
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
}

// ---- 可打印字符的抬起不得二次入引擎（回归：拼音缓冲翻倍 / 英文重复提交） ----
// 缺陷形态：`_ =>` 可打印分支漏判 `released`，而同一函数里每个特殊键分支都判了。
// TSF 的 OnKeyDown/OnKeyUp 共用同一入口（tsf.rs handle_key），故抬起必然到达这里。
#[test]
fn printable_release_does_not_refeed_pinyin_buffer() {
    let mut s = pinyin_state();
    assert_eq!(s.input_key('n' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(
        s.input_key('n' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.buffer(), "n", "抬起事件不得再次送入引擎（否则缓冲翻倍）");
    s.input_key('i' as u32, 0);
    s.input_key('i' as u32, KEY_STATE_RELEASED);
    assert_eq!(s.buffer(), "ni", "两键按下+抬起后应为 ni，而非 nnii");
}

#[test]
fn printable_release_does_not_refeed_english_buffer() {
    let mut s = english_state();
    // 英文缓冲：按下进引擎一次
    assert_eq!(s.input_key('a' as u32, 0), KeyOutcome::CompositionChanged);
    assert_eq!(s.buffer(), "a");
    // 抬起不得再入引擎一次（否则 "a" → "aa"）
    assert_eq!(
        s.input_key('a' as u32, KEY_STATE_RELEASED),
        KeyOutcome::Consumed
    );
    assert_eq!(s.buffer(), "a");
}
