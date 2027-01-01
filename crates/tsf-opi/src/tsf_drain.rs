// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 候选窗回复（点选 / 直插文本）的执行点（从 `tsf.rs` 拆出守 500 行，2026-10-28）。
//!
//! 线程模型与延迟语义见 `state.rs` 模块头。调用点：`handle_key_inner` 与
//! `key_sink.rs` 的 `OnTestKeyDown`（键事件开头）、`OnSetFocus`（焦点变化），
//! 以及读线程入队后的同步唤醒（`tsf_timer.rs`，点选与直插都在 UI 线程即时落地）。

use crate::tsf::TsfTextService;

impl TsfTextService {
    /// 按键线程上把点选与直插队列取空（逻辑集中在 `TsfSharedState::drain_ui`，
    /// 唤醒窗口与按键/焦点路径共用同一份实现）。
    pub(super) fn drain_pending(&self) {
        self.state.drain_ui();
    }
}
