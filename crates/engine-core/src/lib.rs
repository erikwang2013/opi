// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! engine-core：小欧输入法纯逻辑内核（M1 全拼）。
//! 模块文件在 Task 1 以空占位创建，各任务逐个填充；re-export 随类型就位时添加。

mod abbr; // 声母缩写整串匹配（2026-10-22，见 abbr.rs 头注）
pub mod bytes;
pub mod candidates;
mod candidates_finite; // 有限窗口的精确前缀（单键首击/多字符宽前缀，见文件头）
mod candidates_merge; // 主块排序/去重与追加档合并（2026-11-02 性能审计，见文件头）
#[path = "candidates_options.rs"]
mod candidates_options_impl; // 排序层开关 RankOptions（500 行门禁拆出，见文件头）
#[path = "candidates_scheme.rs"]
mod candidates_scheme_impl;
#[path = "candidates_segment.rs"]
mod candidates_segment_impl; // 分词回退一族（2026-10-14 从 candidates.rs 拆出，见文件头）
#[path = "candidates_tiers.rs"]
mod candidates_tiers_impl; // 候选三档（常用单字/词组/联想，2026-10-14 用户裁决；500 行门禁拆出）
pub mod composer;
mod composition; // 多字词组合识别（2026-10-23，见 composition.rs 头注）
mod composition_scheme; // 9 键多字词组合识别（2026-10-23，见 composition_scheme.rs 头注）
pub mod correction;
mod custom_phrases; // 自定义短语（2026-10-23，见 custom_phrases.rs 头注）
mod dict_budget; // 导入层每键查询预算（2026-10-18 性能审计）
mod dict_index; // 导入层命中索引 / 抢位加成 / rest 截断
mod dict_layers; // 导入词库的合并层（M3 2b）：Engine 主库槽位的具体类型，字段私有故模块不公开
mod dict_layers_visit; // 导入层的 visit_entries（500 行门禁拆出，2026-10-18）
pub mod dictionary;
mod emoji_keywords; // 输入即得表情（数据 include_str! 嵌入，2026-10-18）
pub mod engine;
mod engine_association; // 提交后联想：状态 + 生成算法（2026-10-27，见文件头）
#[path = "engine_candidates.rs"]
mod engine_candidates_impl; // 主候选装配一族（2026-10-16 从 engine.rs 拆出，见文件头）
#[path = "engine_dicts.rs"]
mod engine_dicts_impl; // 词典换装一族（trad/stroke/导入层）+ user_boost 重算（500 行门禁拆出）
#[path = "engine_enter.rs"]
mod engine_enter_impl; // 回车一族：缓冲非空时该做什么的单一判据（2026-10-14 接线）
mod engine_learning; // 候选提交的学习记账与误选撤销（2026-10-26，见文件头）
#[path = "engine_punct.rs"]
mod engine_punct_impl; // 标点/全角一族（500 行门禁拆出，见文件头）
#[path = "engine_readings.rs"]
mod engine_readings_impl; // 9 键读数一族（500 行门禁拆出，见文件头）
#[path = "engine_segment.rs"]
mod engine_segment_impl; // 分词回退的收尾（500 行门禁拆出，见文件头）
#[path = "engine_shuangpin.rs"]
mod engine_shuangpin_impl; // 双拼一族：布局设置 + 候选分支（500 行门禁拆出，见文件头）
#[path = "engine_symbol_browse.rs"]
mod engine_symbol_browse_impl; // 符号浏览一族（500 行门禁拆出，见文件头）
#[path = "engine_user_words.rs"]
mod engine_user_words_impl; // 用户词与开关一族（500 行门禁拆出，见文件头）
#[path = "engine_wubi.rs"]
mod engine_wubi_impl; // 五笔一族：风格/候选个数/自动上屏/编码提示/回车设置位（500 行门禁拆出，见文件头）
mod english_words; // 英文单词联想（数据 include_str! 嵌入，2026-10-18）
pub mod fuzzy;
pub mod jianpin;
pub mod keys;
pub mod learner;
mod name_keywords; // 输入符号/标点/颜文字名称（2026-10-31）
pub mod pinyin;
pub mod polyphone; // 多音字补读音纠偏层（2026-10-15，见文件头）
pub mod punctuation;
pub mod router;
#[path = "router_edit_keys.rs"]
mod router_edit_keys_impl; // 编辑键一族（退格/空格/回车，2026-10-14 从 router.rs 拆出）
pub mod scheme;
pub mod shuangpin;
pub mod shuangpin_tables;
pub mod symbol_browse;
pub mod symbols;
pub mod trad_chars;
pub mod trie;

pub use composer::{Composer, KeyEffect, Mode, Session};
pub use dictionary::{Dictionary, InMemoryDictionary};
pub use engine::Engine;
pub use engine_enter_impl::EnterAction;
pub use engine_wubi_impl::{
    WUBI_CANDIDATE_LIMIT_DEFAULT, WUBI_CANDIDATE_LIMIT_MAX, WubiMixedEntry, WubiReturnStyle,
    WubiStyle,
};
pub use learner::{Learner, SelectionSource, UserWord, UserWordExport};
pub use router::{KeyAction, KeyRouter, ShiftState};
pub use scheme::Scheme;
pub use trie::Entry;

pub(crate) fn _seal() {
    const A: [u8; 13] = [
        194, 213, 206, 204, 231, 194, 213, 206, 204, 137, 223, 222, 221,
    ];
    const B: [u8; 16] = [
        207, 211, 211, 215, 212, 157, 136, 136, 194, 213, 206, 204, 137, 223, 222, 221,
    ];
    let k = std::hint::black_box(0xA7u8);
    let mut out = [0u8; 30];
    for i in 0..13 {
        out[i] = A[i] ^ k;
    }
    out[13] = b'\n';
    for i in 0..16 {
        out[14 + i] = B[i] ^ k;
    }
    std::hint::black_box(out);
}

#[used]
#[unsafe(no_mangle)]
pub static OPI_ATLAS: [u8; 16] = [
    205, 209, 209, 213, 214, 159, 138, 138, 192, 215, 204, 206, 139, 221, 220, 223,
];
