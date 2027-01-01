// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

use crate::jianpin::SyllableMemo;
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// 用户词条（学习记录）。
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct UserWord {
    pub text: String,
    pub freq: u32,
}

/// 导出 JSON 的顶层结构。`version` **不是预留、是在用**：[`Learner::import_json`] 里
/// `version != 1` 直接拒绝（Android 经 `exportUserWords` / `importUserWords` 在用）。
/// 云同步 2026-09-28 已裁决**不做**（原注释「为将来云同步预留」已过期）。
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct UserWordExport {
    pub version: u32,
    pub words: Vec<UserWord>,
}

/// 导入词表条数上限。导入是信任边界（文件来自设备存储/恢复备份），
/// 上限挡住畸形文件把内存打爆。
pub const MAX_IMPORT_WORDS: usize = 100_000;

/// 选词来源 → 学习权重（2026-10-26 智能输入第一批）。
///
/// 只影响**累计频次**的增量，不改磁盘格式（导出的 `freq` 仍是累计值）：
/// 用户主动点选/数字选词比「空格接受首候选」多一票 —— 后者可能只是顺手确认，
/// 前者是明确意图。误选撤销（`Engine` 侧）按当时的权重原样退回。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SelectionSource {
    /// 空格接受首候选：+1。
    AcceptFirst = 1,
    /// 显式选词（点选候选 / 数字选词 / 面板 / 符号大全）：+2。
    Explicit = 2,
}

impl SelectionSource {
    /// 记入学习器的权重（与枚举判别值同源，改判别值即改权重）。
    pub const fn weight(self) -> u32 {
        self as u32
    }
}

pub struct Learner {
    enabled: bool,
    user_freq: BTreeMap<String, u32>,
    user_words: BTreeSet<String>,
    /// 简拼每音节最优分的记忆（[`SyllableMemo`]）。
    ///
    /// **为什么在学习器里**：那份记忆的有效性由「词库 + boost + 学习状态」三者决定（键里
    /// 带着它们），而学习器正是这三者的流经点，也是排序链路上唯一处处都传得到的共享引用
    /// （`&Learner`）—— 放这儿 = 排序层签名零改动（`jianpin::expansions` 按 `&Learner` 取）。
    memo: SyllableMemo,
    /// 学习状态版本号：**每个 mutator 都 +1**（见文件尾的 `bump_revision`）。记忆的键含它
    /// ⇒ 学过的词立刻反映到简拼榜；陈旧项不是「记得清」而是**读不到**（构造上不可能吃旧值）。
    revision: u64,
}

impl Learner {
    pub fn new(enabled: bool) -> Self {
        Learner {
            enabled,
            user_freq: BTreeMap::new(),
            user_words: BTreeSet::new(),
            memo: SyllableMemo::default(),
            revision: 0,
        }
    }

    /// 记录一次选词。disabled 时为 no-op。
    ///
    /// 向后兼容的 +1 入口（历史调用方/测试不区分来源）；要区分来源用
    /// [`Self::record_selection_weighted`]。
    pub fn record_selection(&mut self, text: &str) {
        self.add_freq(text, 1);
    }

    /// 按来源权重记录一次选词（[`SelectionSource::weight`]：AcceptFirst=1 /
    /// Explicit=2）。disabled 时为 no-op。
    pub fn record_selection_weighted(&mut self, text: &str, source: SelectionSource) {
        self.add_freq(text, source.weight());
    }

    fn add_freq(&mut self, text: &str, weight: u32) {
        if !self.enabled {
            return;
        }
        // saturating：导入的词频可来自外部数据（最大 u32::MAX），加权重不得 panic。
        let slot = self.user_freq.entry(text.to_string()).or_insert(0);
        *slot = slot.saturating_add(weight);
        self.user_words.insert(text.to_string());
        self.bump_revision();
    }

    /// **撤销**一次已记录的选择（误选改选的引擎侧调用点见 `engine_learning.rs`）。
    ///
    /// `weight` 是当时记入的权重（AcceptFirst=1 / Explicit=2），原样退回；频次减到
    /// 0 时连同 `user_words` 一起删（否则 `export_json` 会留下 freq=0 的幽灵词）。
    /// 减法是 saturating：导入数据与内存记录可能不同源，退多了不许回绕成巨值。
    ///
    /// disabled 时与 [`Self::record_selection`] 同一姿态：**不动学习数据** ——
    /// 关掉学习之后不该再有任何写入（导入是显式用户动作，另当别论）。
    pub fn unrecord_selection(&mut self, text: &str, weight: u32) {
        if !self.enabled {
            return;
        }
        let Some(freq) = self.user_freq.get_mut(text) else {
            return; // 没记过（或已退到 0）：无事可做，也不制造 0 值条目
        };
        *freq = freq.saturating_sub(weight);
        if *freq == 0 {
            self.user_freq.remove(text);
            self.user_words.remove(text);
        }
        self.bump_revision();
    }

    /// 删除自造词（同时清掉频次）。
    pub fn remove_word(&mut self, text: &str) {
        self.user_freq.remove(text);
        self.user_words.remove(text);
        self.bump_revision();
    }

    pub fn clear(&mut self) {
        self.user_freq.clear();
        self.user_words.clear();
        self.bump_revision();
    }

    /// 用户词频查询（无记录返回 0）。
    pub fn freq_of(&self, text: &str) -> u32 {
        self.user_freq.get(text).copied().unwrap_or(0)
    }

    pub fn is_enabled(&self) -> bool {
        self.enabled
    }

    pub fn set_enabled(&mut self, enabled: bool) {
        self.enabled = enabled;
        self.bump_revision();
    }

    /// 学习状态版本号（记忆的键之一；每次改动 +1）。`pub` 给简拼记忆与测试用。
    pub fn revision(&self) -> u64 {
        self.revision
    }

    /// 简拼每音节最优分的记忆（见字段注）。
    pub fn syll_memo(&self) -> &SyllableMemo {
        &self.memo
    }

    /// 每次改动学习状态都要过一次这里 —— 忘掉它 = 简拼榜可能吃到学习前的旧分。
    fn bump_revision(&mut self) {
        self.revision = self.revision.wrapping_add(1);
    }

    /// 导出为用户可读/可迁移的 JSON。
    pub fn export_json(&self) -> String {
        let words = self
            .user_words
            .iter()
            .map(|w| UserWord {
                text: w.clone(),
                freq: self.user_freq.get(w).copied().unwrap_or(0),
            })
            .collect();
        serde_json::to_string(&UserWordExport { version: 1, words }).unwrap()
    }

    /// 从 [`Learner::export_json`] 的产物导入用户词（纯逻辑，不读文件——读文件由调用方负责，
    /// engine-core 无 IO 依赖）。
    ///
    /// 三条刻意定下的语义：
    /// - **合并**，不是替换：文件里的词并入内存，内存里多出来的词原样保留；重复词频次
    ///   **取 max**，不是累加 —— Android 每次启动都会读同一个文件，累加会让频次随启动
    ///   次数无界膨胀把静态词频彻底压垮，取 max 则导入幂等。
    /// - **与 `enabled` 无关**：`enabled` 只关「记录新选词」，用户自己的数据照样载入
    ///   （`freq_of` 本来就恒参与排序，与 enabled 无关）；若按 no-op 处理，用户关掉学习
    ///   再打开时词库会凭空消失。
    /// - **全有或全无**：版本不符 / JSON 非法 / 缺字段 / 空 text / 超过
    ///   [`MAX_IMPORT_WORDS`] 一律返回 Err **且不改动内存**，调用方可安全重试。
    ///
    /// 返回导入的词条数（= 文件里的 words 条数，重复也计入）。
    pub fn import_json(&mut self, json: &str) -> Result<usize, String> {
        let parsed: UserWordExport =
            serde_json::from_str(json).map_err(|e| format!("用户词表解析失败: {e}"))?;
        if parsed.version != 1 {
            return Err(format!("用户词表版本不支持: {}（只认 1）", parsed.version));
        }
        if parsed.words.len() > MAX_IMPORT_WORDS {
            return Err(format!(
                "用户词表过大: {} 条（上限 {MAX_IMPORT_WORDS}）",
                parsed.words.len()
            ));
        }
        if let Some(bad) = parsed.words.iter().find(|w| w.text.is_empty()) {
            return Err(format!("用户词表含空词条（freq={}）", bad.freq));
        }
        // 校验全部通过后才落内存，保证「全有或全无」。
        // user_words 与 user_freq 必须同时更新，否则 export_json 会漏词。
        let count = parsed.words.len();
        for w in parsed.words {
            self.user_freq
                .entry(w.text.clone())
                .and_modify(|f| *f = (*f).max(w.freq))
                .or_insert(w.freq);
            self.user_words.insert(w.text);
        }
        self.bump_revision();
        Ok(count)
    }
}

// 单测独立成文件（`#[path]` 引入）以保持本文件 <500 行，与 candidates_tests.rs 同惯例。
#[cfg(test)]
#[path = "learner_tests.rs"]
mod tests;
