// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 英文单词联想（用户裁决 2026-10-18「把词典整合成词库，在英文模式下调用匹配」）。
//!
//! **数据不是牛津词典**：`data/raw/en_words.tsv` 是 Google Books Ngrams v3 英文
//! 1-gram 的前 10000 词（orgtre/google-books-ngram-frequency，**CC-BY 3.0**，pin 与
//! 署名见 `data/raw/LICENSES.md` 与 `scripts/gen_en_dict.py`）。牛津词典（OUP）有版权、
//! 本仓无授权，**不能**抄；换数据只需替换 TSV（本模块不认词源），逻辑不动。
//!
//! 表三列 `词形\t查询键\t词频` 由 `gen_en_dict.py` 生成；2027-01-01 起运行期内嵌的是
//! `scripts/gen_en_pack.py` 产出的 **ENPK 源片段组合包**（`data/raw/en_words.pack`，
//! 约 125KB，原 TSV 236KB）：单字符/常见词缀为源 token，每条词形与查询键各是 token
//! 下标序列，`include_bytes!` 嵌入、首次使用时解码进 `OnceLock`，运行期零 IO：
//! - **第一列是规范词形**（`China` / `café` / `I` —— 专名与大写词形的 178 条在这里）；
//! - 第二列是小写 ASCII 查询键（`china` / `cafe`）——匹配一律按它；
//! - 第三列是缩放后的词频（生成器保证全表**严格递减**，故按它排序无并列）。
//!
//! **整词优先**（2026-11-01）：缓冲恰好等于某个查询键时，该词排第一，其次才是
//! 学习过的同前缀词、最后按静态词频。用户已打完整词（`abandon`）时要的是这个词，
//! 不是词频更高的派生词（`abandoned`）—— 与中文精确等长匹配分层的产品语义一致。
//!
//! 索引在首次使用时解析 + 按查询键排序（`OnceLock`，之后只读）；每次查询 =
//! 二分找前缀区间 + 只对命中项按词频排序，**不重排全表**。

use crate::candidates::{Candidate, CandidateKind};
use crate::learner::Learner;
use std::sync::OnceLock;

/// 压缩包 `词形/查询键` 源片段组合编码（`scripts/gen_en_pack.py` 生成；许可与来源见
/// `data/raw/LICENSES.md` —— 与 `en_words.tsv` 同一 CC-BY 3.0 数据）。
const PACK: &[u8] = include_bytes!("../../../data/raw/en_words.pack");

struct Word {
    /// 规范词形（候选上屏的文本）。
    text: String,
    /// 小写 ASCII 查询键（前缀匹配用）。
    key: String,
    freq: u32,
}

fn u32_at(data: &[u8], pos: usize) -> u32 {
    u32::from_le_bytes(data[pos..pos + 4].try_into().unwrap())
}

/// 解码 `ENPK` 源词库组合包（布局见 `scripts/gen_en_pack.py` 头注释）。
fn decode_pack(data: &[u8]) -> Vec<Word> {
    if data.len() < 20 || &data[0..4] != b"ENPK" {
        return Vec::new();
    }
    let count = u32_at(data, 4) as usize;
    let token_count = u32_at(data, 8) as usize;
    let text_total = u32_at(data, 12) as usize;
    let key_total = u32_at(data, 16) as usize;
    let table = 20usize;
    let text_start = table + token_count * 10;
    let key_start = text_start + text_total;
    let entries_start = key_start + key_total;
    if entries_start > data.len() {
        return Vec::new();
    }
    let mut tokens: Vec<(&str, &str)> = Vec::with_capacity(token_count);
    for i in 0..token_count {
        let rec = table + i * 10;
        let to = u32_at(data, rec) as usize;
        let ko = u32_at(data, rec + 4) as usize;
        let tl = data[rec + 8] as usize;
        let kl = data[rec + 9] as usize;
        let text = std::str::from_utf8(&data[text_start + to..text_start + to + tl])
            .expect("en pack token text UTF-8");
        let key = std::str::from_utf8(&data[key_start + ko..key_start + ko + kl])
            .expect("en pack token key UTF-8");
        tokens.push((text, key));
    }
    let mut pos = entries_start;
    let mut v = Vec::with_capacity(count);
    for _ in 0..count {
        let Some(&ntok) = data.get(pos) else {
            return Vec::new();
        };
        let ntok = ntok as usize;
        pos += 1;
        let mut text = String::new();
        let mut key = String::new();
        for _ in 0..ntok {
            if pos + 2 > data.len() {
                return Vec::new();
            }
            let tid = u16::from_le_bytes(data[pos..pos + 2].try_into().unwrap()) as usize;
            pos += 2;
            let (t, k) = tokens.get(tid).expect("en pack token id");
            text.push_str(t);
            key.push_str(k);
        }
        if pos + 4 > data.len() {
            return Vec::new();
        }
        let freq = u32_at(data, pos);
        pos += 4;
        v.push(Word { text, key, freq });
    }
    v
}

fn words() -> &'static [Word] {
    static WORDS: OnceLock<Vec<Word>> = OnceLock::new();
    WORDS.get_or_init(|| {
        let mut v = decode_pack(PACK);
        // 生成器已按查询键升序；这里再排一次，改生成器也不会让二分查失效（同 trad_chars）。
        v.sort_unstable_by(|a, b| a.key.cmp(&b.key));
        v
    })
}

/// 以 `buffer` 为前缀的词，按**学习词频优先、静态词频次之**排序，最多 `limit` 条。
///
/// 学习词频用**原始次数**（不乘中文那套 `user_boost`：英文表静态词频是十亿量级，
/// 中文量纲的加成在这里没有意义）。没有任何学习记录时（全部为 0）与旧行为逐条相同
/// —— 仍按静态词频降序。
///
/// 大小写不敏感（缓冲降小写后比查询键）；显示用规范词形，但**缓冲首字母大写**时
/// 规范小写词形跟着首字母大写（用户按 ⇧ 的语义不能丢）。空缓冲 → 无候选。
pub(crate) fn candidates(buffer: &str, limit: usize, learner: &Learner) -> Vec<Candidate> {
    if buffer.is_empty() || limit == 0 {
        return Vec::new();
    }
    let prefix = buffer.to_ascii_lowercase();
    let all = words();
    let start = all.partition_point(|w| w.key.as_str() < prefix.as_str());
    let mut hits: Vec<(&Word, u32, bool)> = all[start..]
        .iter()
        .take_while(|w| w.key.starts_with(&prefix))
        .map(|w| (w, learned_freq(learner, &w.text), w.key == prefix))
        .collect();
    // (整词, 学习次数, 静态词频) 的字典序降序 —— 整词最先，其次学过的词。
    hits.sort_unstable_by_key(|(w, learned, exact)| std::cmp::Reverse((*exact, *learned, w.freq)));
    hits.truncate(limit);
    let capitalize = buffer
        .as_bytes()
        .first()
        .is_some_and(|b| b.is_ascii_uppercase());
    hits.into_iter()
        .map(|(w, learned, exact)| {
            let mut text = w.text.clone();
            // 只对**小写**规范词形做首字母大写：专名（China/I）本来就是规范写法。
            if capitalize
                && text
                    .as_bytes()
                    .first()
                    .is_some_and(|b| b.is_ascii_lowercase())
            {
                text[..1].make_ascii_uppercase();
            }
            Candidate {
                text,
                kind: CandidateKind::English,
                // 与排序键同构：bit63 整词、中间 32 位学习次数、低 32 位静态词频
                // （表最大 4e9 < 2^32）⇒ 候选**按 score 降序**这条既有不变量仍成立。
                score: ((exact as u64) << 63) | ((learned as u64) << 32) | w.freq as u64,
            }
        })
        .collect()
}

/// 该词条的学习次数。提交时记的是**当次显示词形**（首字母大写的缓冲会把 `help`
/// 记成 `Help`），查询按小写缓冲取规范词形 —— 两种词形取 max，学习对大小写不敏感。
fn learned_freq(learner: &Learner, canonical: &str) -> u32 {
    let base = learner.freq_of(canonical);
    if base > 0
        || !canonical
            .as_bytes()
            .first()
            .is_some_and(|b| b.is_ascii_lowercase())
    {
        return base;
    }
    let mut upper = canonical.to_string();
    upper[..1].make_ascii_uppercase(); // 首字节已确认 ASCII，切片安全
    learner.freq_of(&upper)
}
