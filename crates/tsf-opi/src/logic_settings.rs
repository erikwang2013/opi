// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! **引擎设置位一族**（2026-10-13/14 陆续加满，2026-10-14 收拢）：学习/中文标点/
//! 模糊音（含逐对）/简拼/纠错/双拼布局/方案 + **五笔一族**（装载 + 五个设置位）。
//! 从 `logic.rs` 拆出
//! （500 行硬门禁：加完这批那里 549/500）。
//!
//! ⚠️ 拆出去**不等于脱离同构纪律**：两轨的这一族**逐字相同**（只有类型名与日志前缀不同），
//! 改了这边必须改那边（`tsf-opi/src/logic_wubi.rs` ↔ `fcitx5-opi/src/candidate_wubi.rs`）。
//! 与主文件的分工：主文件管键路由/候选状态，这里只管「配置值 → 引擎设置位」。

use crate::TsfLogic;

impl TsfLogic {
    /// 装载五笔码表（2026-10-14，M4 第二波；宿主按 `WubiPlan` 选 `wubi86.opid` /
    /// `wubi98.opid` 后把**绝对路径**传进来）。与 stroke 同一条严格装载：坏路径
    /// **不**回落内置（内置是拼音 35 词，装成码表语义错误）⇒ 返回 false，方案回退
    /// 普通路径。**装载不换方案**（要用五笔还得 `set_scheme(Wubi)`）。
    /// 配对：``fcitx5-opi/src/candidate.rs`` 的同名方法（两轨同构）。
    pub fn load_wubi(&mut self, path: &str) -> bool {
        self.invalidate_fetch_cache();
        match engine_data::load_mmap(std::path::Path::new(path)) {
            Ok(d) => {
                self.engine.set_wubi_dict(Some(Box::new(d)));
                true
            }
            Err(e) => {
                tlog!("tsf-opi: 五笔码表装载失败，方案回退普通路径: {e:?}");
                false
            }
        }
    }

    /// 五笔设置位（2026-10-14，M4 第二波）：风格 / 混输进入方式 / 候选个数 / 回车行为 /
    /// 自动上屏，五个都**不清缓冲**（只改「同一缓冲怎么装配候选」，与 `set_scheme` 相反）。
    /// 收**枚举**：整数码 ↔ 枚举的换算在 engine-core 的 `code()/from_code()` **一处**
    /// 完成（四端唯一真源，本层不写第二张表）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构，改一处必须改另一处）。
    pub fn set_wubi_style(&mut self, style: engine_core::WubiStyle) {
        self.invalidate_fetch_cache();
        self.engine.set_wubi_style(style);
    }

    pub fn set_wubi_mixed_entry(&mut self, entry: engine_core::WubiMixedEntry) {
        self.invalidate_fetch_cache();
        self.engine.set_wubi_mixed_entry(entry);
    }

    pub fn set_wubi_candidate_limit(&mut self, n: usize) {
        self.invalidate_fetch_cache();
        self.engine.set_wubi_candidate_limit(n);
    }

    pub fn set_wubi_return_style(&mut self, style: engine_core::WubiReturnStyle) {
        self.invalidate_fetch_cache();
        self.engine.set_wubi_return_style(style);
    }

    pub fn set_wubi_auto_commit(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_wubi_auto_commit(on);
    }

    /// 学习开关（值来自 `%LOCALAPPDATA%\opi\settings.ini` 的 `Learn`；本端在
    /// `Activate` 与控制面 `reload` 时重读，见 settings.rs 模块头）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构，改一处必须改另一处）。
    pub fn set_learner(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_learner(on);
    }

    /// 智能联想开关（`Association`，默认关）：关掉时顺手清掉引擎残留，
    /// 别留一条看不见却能链式点击的联想（fcitx5 轨在 C++ 侧 gate，无同名配对）。
    pub(crate) fn apply_association_setting(&mut self, on: bool) {
        self.association_enabled = on;
        if !on {
            self.engine.dismiss_association();
        }
    }

    /// 清空用户词（学习记忆）。候选集参与排名 ⇒ 作废抓取缓存并回第一页。
    /// 配对：`fcitx5-opi/src/candidate.rs::clear_user_words`。
    pub fn clear_user_words(&mut self) {
        self.engine.clear_user_words();
        self.page = 0;
        self.invalidate_fetch_cache();
    }

    /// 中文标点**配置值**（不是按模式折算后的生效值 —— 设置/状态栏动作翻的是这个）。
    pub fn chinese_punct(&self) -> bool {
        self.engine.chinese_punct()
    }

    /// 当前拼音方案（模式 token 派生要用：全拼/五笔分属不同档）。
    pub fn scheme(&self) -> engine_core::Scheme {
        self.engine.scheme()
    }

    /// 英文专业模式（会话内，见 `logic.rs` 字段注释）。
    pub fn english_pro(&self) -> bool {
        self.english_pro
    }

    /// 英文短语实际可命中（开关开 + 表非空，2026-10-24）：普通英文模式也要缓冲，
    /// 否则字母直出进文档、trigger 永远匹配不到（配对 fcitx5 `english_phrases_active`）。
    pub fn english_phrases_active(&self) -> bool {
        self.engine.english_custom_phrases_active()
    }

    /// 普通 ⇄ 专业：切换时清掉引擎缓冲/候选（旧串语义不同）。配对：
    /// fcitx5-opi `candidate.rs::set_english_pro`（两轨同构）。
    pub fn set_english_pro(&mut self, on: bool) {
        if self.english_pro == on {
            return;
        }
        self.english_pro = on;
        self.clear();
    }

    /// 中文标点开关（值来自 settings.ini 的 `ChinesePunct`）。配对同上。
    pub fn set_chinese_punct(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_chinese_punct(on);
    }

    /// 模糊音开关（值同上，键 `Fuzzy`）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构，改一处必须改另一处）。
    pub fn set_fuzzy(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_fuzzy(on);
    }

    /// 模糊音**逐对**（2026-10-13；键 `FuzzyPairs`，组名串见
    /// `engine_core::fuzzy::pair_names`，解析走 `fuzzy::mask_from_names` —— 唯一一份）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构）。
    pub fn set_fuzzy_pairs(&mut self, names: &str) {
        self.invalidate_fetch_cache();
        self.engine
            .set_fuzzy_pairs(engine_core::fuzzy::mask_from_names(names));
    }

    /// 简拼开关。配对同上。
    pub fn set_jianpin(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_jianpin(on);
    }

    /// 拼音纠错开关（2026-10-13；键 `Correction`）。配对：`fcitx5-opi/src/candidate.rs`。
    pub fn set_correction(&mut self, on: bool) {
        self.invalidate_fetch_cache();
        self.engine.set_correction(on);
    }

    /// 双拼布局（2026-10-13；键 `ShuangpinLayout`）。收**下标**（0=自然码…5=拼音加加，
    /// 表序见 `shuangpin_tables.rs`）—— 本端把 ini 里的方案名换算成下标再进来（换算在
    /// [`Self::apply_settings`]，用 `shuangpin::layout_index_of_name` 这唯一一份）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构）。
    pub fn set_shuangpin_layout(&mut self, index: usize) {
        self.invalidate_fetch_cache();
        self.clear_held_keys();
        self.engine.set_shuangpin_layout(index);
    }

    /// 输入方案（2026-10-14；键 `PinyinMethod`，值 = 方案名，名字表见
    /// `engine_core::Scheme::from_name`）。**清缓冲**（引擎侧语义，见
    /// `Engine::set_scheme`）；认不得的名字由调用方拦下（`apply_settings`）。
    /// 配对：`fcitx5-opi/src/candidate.rs` 的同名方法（两轨同构）。
    pub fn set_scheme(&mut self, scheme: engine_core::Scheme) {
        self.invalidate_fetch_cache();
        self.clear_held_keys();
        self.engine.set_scheme(scheme);
    }
}
