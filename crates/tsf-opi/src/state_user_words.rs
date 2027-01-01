// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! TSF 轨用户词落盘的接线（2026-12-31 / 2027-01-01）。
//!
//! 引擎只在内存里学习；本模块把 `%LOCALAPPDATA%\opi\opi_user_words.json` 接上：
//! - Activate / 候选窗重新激活时读入（合并语义，幂等）；
//! - 每次提交候选 / 失活时写回（内容没变不写；2 秒防抖，失活强制落盘）。
//!
//! 文件放在用户数据目录（`dicts` 的父目录），升级安装不删；卸载由安装器询问是否保留。

use super::EngineShared;
use std::time::{Duration, Instant};

/// 两个提交之间的最小落盘间隔（防抖；失活时强制写）。
const SAVE_DEBOUNCE: Duration = Duration::from_secs(2);

impl EngineShared {
    fn default_dicts_dir() -> std::path::PathBuf {
        crate::dict_path::dicts_dir(std::env::var_os("LOCALAPPDATA").as_deref())
    }

    /// 从用户数据目录读入用户词（缺失/坏文件静默跳过；合并语义幂等）。
    pub fn load_default_user_words(&self) {
        let dicts = Self::default_dicts_dir();
        let Some(json) = crate::user_words::load_json(&dicts) else {
            return;
        };
        if let Some(mut logic) = self.lock_logic()
            && logic.engine.import_user_words(&json).is_ok()
            && let Ok(mut last) = self.user_words_last.lock()
        {
            *last = Some(json);
        }
    }

    /// 把学习结果写回用户数据目录；`force=false` 时受 2 秒防抖与内容比较约束。
    pub fn save_default_user_words(&self, force: bool) {
        if !force
            && let Ok(at) = self.user_words_saved_at.lock()
            && at.is_some_and(|t| t.elapsed() < SAVE_DEBOUNCE)
        {
            return;
        }
        let dicts = Self::default_dicts_dir();
        let Some(logic) = self.lock_logic() else {
            return;
        };
        let Ok(mut last) = self.user_words_last.lock() else {
            return;
        };
        if let Ok(wrote) = crate::user_words::save_from(&logic, &dicts, &mut last)
            && wrote
            && let Ok(mut at) = self.user_words_saved_at.lock()
        {
            *at = Some(Instant::now());
        }
    }
}
