// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 回车一族（2026-10-14 接线）：五笔读「回车行为」设置位 —— **判据在引擎**
//! （`engine_core::Engine::enter_action`，实现与理由见 `engine_enter.rs`），
//! 本文件钉住宿主这一侧的**消费**（三种取值 → 三种 KeyOutcome）。
//!
//! 与 `input_method_enter_tests.rs`（fcitx5 轨）逐条对称 —— 两轨同构是本仓纪律。

use super::*;
use engine_core::dictionary::InMemoryDictionary;
use engine_core::{Scheme, WubiReturnStyle};

/// 20 个 "hao" 词条 + 五笔方案（"hao" 也是合法码串；本组只关心回车怎么收尾）。
fn wubi_state() -> TsfLogic {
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
    s.engine.set_scheme(Scheme::Wubi);
    s.refresh_snapshot();
    s
}

fn type_str(s: &mut TsfLogic, text: &str) {
    for c in text.chars() {
        s.input_key(c as u32, 0);
    }
}

/// 五笔 + 默认档（`Clear`）：回车**清空缓冲、什么都不上屏**（旧行为是选首候选）。
#[test]
fn wubi_enter_clear_drops_the_buffer() {
    let mut s = wubi_state();
    type_str(&mut s, "hao");
    assert_eq!(s.input_key(KEY_RETURN, 0), KeyOutcome::Consumed);
    assert_eq!(s.buffer(), "");
}

/// 五笔 + `CommitRaw`：回车把**缓冲原文**（打的码）上屏。
#[test]
fn wubi_enter_commit_raw_commits_the_buffer_text() {
    let mut s = wubi_state();
    s.engine.set_wubi_return_style(WubiReturnStyle::CommitRaw);
    type_str(&mut s, "hao");
    assert_eq!(
        s.input_key(KEY_RETURN, 0),
        KeyOutcome::Commit("hao".to_string())
    );
    assert_eq!(s.buffer(), "");
}

/// 非五笔：设置位不参与，回车仍是「选首候选」（既有行为一字不动）。
#[test]
fn pinyin_enter_still_selects_the_first_candidate() {
    let mut s = wubi_state();
    s.engine.set_scheme(Scheme::Full);
    s.engine.set_wubi_return_style(WubiReturnStyle::CommitRaw); // 故意设成只有五笔认的档
    type_str(&mut s, "hao");
    assert_eq!(
        s.input_key(KEY_RETURN, 0),
        KeyOutcome::Commit("词00".to_string())
    );
}

/// 逐字态：残余缓冲无候选时回车 = 收尾提交（2027-01-02「一直在预览无法到输入框」）。
#[test]
fn enter_flushes_pending_when_residual_has_no_candidates() {
    let mut d = InMemoryDictionary::new();
    d.insert("ni", "你", 900);
    d.insert("hao", "好", 800);
    let symbols = engine_core::symbols::SymbolEngine::new(Vec::new(), Vec::new());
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
    type_str(&mut s, "nihaoz");
    for word in ["你", "好"] {
        let cands = s.engine.candidates(8);
        let idx = cands
            .iter()
            .position(|c| c.text == word)
            .unwrap_or_else(|| panic!("候选里没有 {word}: {cands:?}"));
        assert_eq!(s.select(idx), "", "逐字确认延迟提交");
    }
    assert_eq!(s.engine.pending_text(), "你好");
    assert_eq!(s.buffer(), "z");
    assert_eq!(
        s.input_key(KEY_RETURN, 0),
        KeyOutcome::Commit("你好z".to_string())
    );
    assert_eq!(s.buffer(), "");
    assert_eq!(s.engine.pending_text(), "");
}
