// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! **有限窗口的精确前缀**（2026-10-25 首击尖峰；2026-11-02 性能项 6 扩到多字符宽前缀）。
//!
//! 移动端 `candidates(8/64)` 显示候选，选中时 `Engine::select` 用 `candidates(MAX)` 的
//! 全局下标提交。因此有限窗口必须是全量列表的**逐条前缀**，否则会「看到百度、上屏不饿」。
//! 单纯把前缀池从 9216 缩到 2048 或按分数预筛都会破坏这条（词按 `pinyin_len` 先排、
//! 单字按长度分组且每组封顶 6 —— 都不是分数序），所以这里不缩池，而是**只物化首位
//! 那一小段**：
//!
//! 1. 取与 MAX 完全相同的池：`query_prefix_top(input, PREFIX_MATCH_CAP)`（+ 多音字
//!    补读音，与全管线同一张表、同一条量纲门）；
//! 2. 在池上按全管线同一条规则算「每个文本的最佳行」（最高分；同分保留池序）；
//! 3. 按 `tiers::apply` 的档位顺序，只挑出填满 `limit` 所需的分组（整组保留）；
//! 4. 档位内用与全管线相同的键排序：(得分是否 ≤ floor, 是否含繁体, 分数降序, 文本升序)。
//!
//! 启用条件（不成立就返回 `None`，调用方回落全管线，结果相同、只是慢）：
//! - 26 键拼音/繁体、有限 limit；
//! - **单字符**：沿用 2026-10-25 的判据（组合识别不产出该输入的主块条目）；
//! - **多字符**：主查询/补读音里必须有**精确命中**（`pinyin_len == 输入长度`）。
//!   有精确命中时 `abbr`（要求主块为空）、`composition`（其 `merge` 遇精确命中即停）、
//!   分词回退与逐音节汤（都要求无精确命中）都不参与主块；符号/模糊/纠错/简拼只追加在
//!   主块之后，主块够一屏时不可见。无精确命中时这些档都可能改写主块 ⇒ 回落。
//!   多字符下 `polyphone::hits(input)` 直接查按音节建的表，与全管线同一份 patch。

use std::collections::HashMap;

use crate::candidates::{Candidate, CandidateKind, rank_score};
use crate::candidates_tiers_impl::PER_LENGTH_SLOTS;
use crate::dictionary::{Dictionary, PREFIX_MATCH_CAP};
use crate::learner::Learner;

/// 池中的一行（借用词条文本，避免为 9216 条各分配一次 Candidate）。
struct Row<'a> {
    text: &'a str,
    score: u64,
    pinyin_len: usize,
    exact: bool,
    learned: bool,
}

/// 有限 limit 的精确前缀；条件不成立或主块填不满一屏时返回 `None`
/// （调用方回落到全管线，结果相同，只是慢）。
pub(crate) fn finite_prefix<D: Dictionary + ?Sized>(
    dict: &D,
    learner: &Learner,
    input: &str,
    limit: usize,
    boost: u64,
    prefer_simplified: bool,
) -> Option<Vec<Candidate>> {
    if limit == 0 || limit == usize::MAX || input.is_empty() {
        return None;
    }
    let single_char = input.chars().count() == 1;
    // 单字符下组合识别本不产出（至少 3 个音节），仍查一次兜底：将来规则变了就回全管线。
    if single_char && !crate::composition::candidates(dict, learner, boost, input).is_empty() {
        return None;
    }
    let exact_bonus = boost / 2;
    let input_len = input.len();
    // 池要先落成局部变量：`Row` 借用池里的词条文本，临时值活不过这条语句。
    let pool = dict.query_prefix_top(input, PREFIX_MATCH_CAP);
    let mut rows: Vec<Row<'_>> = pool
        .iter()
        .map(|e| {
            let user = learner.freq_of(&e.word);
            let exact = e.pinyin_len == input_len;
            Row {
                text: &e.word,
                score: rank_score(e.freq, user, boost).saturating_add(if exact {
                    exact_bonus
                } else {
                    0
                }),
                pinyin_len: e.pinyin_len,
                exact,
                learned: user > 0,
            }
        })
        .collect();
    // 多音字补读音：与 `candidates.rs` 同一道门（拼音/简体 + 词库量纲同档）。
    // 引擎调用点里 `prefer_simplified` 恰为 `mode == Mode::Pinyin`（繁体传 false）。
    let dict_max = dict.max_freq();
    if prefer_simplified && crate::polyphone::applies(dict_max) {
        for (word, freq) in crate::polyphone::hits(input) {
            let user = learner.freq_of(word);
            let freq = crate::polyphone::scaled_freq(*freq, dict_max);
            rows.push(Row {
                text: word,
                score: rank_score(freq, user, boost).saturating_add(exact_bonus),
                pinyin_len: input_len,
                exact: true,
                learned: user > 0,
            });
        }
    }
    if rows.is_empty() {
        return None;
    }
    // 多字符没有精确命中时，abbr/组合/分词回退都可能改写主块（见模块头）⇒ 回全管线。
    if !single_char && !rows.iter().any(|r| r.exact) {
        return None;
    }

    // 全管线先按 (分数降序, 文本升序) 排序再去重：每个文本保留最高分那一行；
    // 同分保留池序（这里的 `>=` 即「先出现者赢」）。
    let mut best: HashMap<&str, usize> = HashMap::with_capacity(rows.len());
    for (i, row) in rows.iter().enumerate() {
        match best.get(row.text) {
            Some(&j) if rows[j].score >= row.score => {}
            _ => {
                best.insert(row.text, i);
            }
        }
    }
    let trad: Vec<bool> = if prefer_simplified {
        rows.iter()
            .map(|r| crate::trad_chars::contains_trad_only(r.text))
            .collect()
    } else {
        vec![false; rows.len()]
    };
    let ci = |a: usize, b: usize| {
        let (ra, rb) = (&rows[a], &rows[b]);
        let key = |r: &Row<'_>, i: usize| {
            if prefer_simplified {
                (r.score <= exact_bonus, trad[i])
            } else {
                (false, false)
            }
        };
        key(ra, a)
            .cmp(&key(rb, b))
            .then_with(|| rb.score.cmp(&ra.score))
            .then_with(|| ra.text.cmp(rb.text))
    };

    let max_word = best
        .values()
        .map(|&i| &rows[i])
        .filter(|r| !r.learned && r.text.chars().nth(1).is_some())
        .map(|r| r.score)
        .max()
        .unwrap_or(0);
    let (mut learned, mut chars, mut words, mut low_words, mut singles) =
        (Vec::new(), Vec::new(), Vec::new(), Vec::new(), Vec::new());
    for i in best.into_values() {
        let r = &rows[i];
        if r.learned {
            learned.push(i);
        } else if r.text.chars().count() == 1 {
            if r.exact {
                chars.push(i);
            } else {
                singles.push(i);
            }
        } else if !r.exact
            && max_word > 0
            && r.score.saturating_mul(10) < max_word.saturating_mul(6)
        {
            low_words.push(i);
        } else {
            words.push(i);
        }
    }
    // 与 `tiers::apply` 同序：低分词组排在正常词组之后，保持全局分档序（ci）。
    low_words.sort_by(|&a, &b| ci(a, b));
    let mut out: Vec<usize> = Vec::with_capacity(limit);
    // 只要前 `need` 条：先 nth_element 再排前缀，避免为 8 条候选全排序。
    fn prefix_sort(
        v: &mut [usize],
        need: usize,
        cmp: impl Fn(&usize, &usize) -> std::cmp::Ordering,
    ) {
        if need < v.len() {
            v.select_nth_unstable_by(need, &cmp);
        }
        let end = need.min(v.len());
        v[..end].sort_by(cmp);
    }
    let need = |out_len: usize| limit.saturating_sub(out_len);
    let n = need(out.len());
    prefix_sort(&mut learned, n, |a, b| ci(*a, *b));
    for i in learned {
        out.push(i);
        if out.len() == limit {
            return Some(materialize(&rows, &out));
        }
    }
    let n = need(out.len());
    prefix_sort(&mut chars, n, |a, b| ci(*a, *b));
    for i in chars {
        out.push(i);
        if out.len() == limit {
            return Some(materialize(&rows, &out));
        }
    }
    // 词组档：先按拼音长度分组，组内按同一分档键；整组取到填满为止。
    let n = need(out.len());
    prefix_sort(&mut words, n, |&a, &b| {
        rows[a]
            .pinyin_len
            .cmp(&rows[b].pinyin_len)
            .then_with(|| ci(a, b))
    });
    for &i in &words {
        out.push(i);
        if out.len() == limit {
            return Some(materialize(&rows, &out));
        }
    }
    let n = need(out.len());
    prefix_sort(&mut low_words, n, |a, b| ci(*a, *b));
    for i in low_words {
        out.push(i);
        if out.len() == limit {
            return Some(materialize(&rows, &out));
        }
    }
    // 联想档：进入顺序 = 全局分档序；每长度前 `PER_LENGTH_SLOTS` 条进「联想」，其余沉底。
    singles.sort_by(|&a, &b| ci(a, b));
    let mut per_len: HashMap<usize, usize> = HashMap::new();
    let (mut assoc, mut sunk) = (Vec::new(), Vec::new());
    for i in singles {
        let n = per_len.entry(rows[i].pinyin_len).or_insert(0);
        if *n < PER_LENGTH_SLOTS {
            *n += 1;
            assoc.push(i);
        } else {
            sunk.push(i);
        }
    }
    // 联想档按拼音长度升序；同一长度内保持上面的全局分档序（稳定排序）。
    assoc.sort_by_key(|&i| rows[i].pinyin_len);
    for i in assoc.into_iter().chain(sunk) {
        out.push(i);
        if out.len() == limit {
            return Some(materialize(&rows, &out));
        }
    }
    // 主块不够一屏：符号/模糊等追加档可能进屏，交回全管线（结果相同）。
    None
}

fn materialize(rows: &[Row<'_>], idx: &[usize]) -> Vec<Candidate> {
    idx.iter()
        .map(|&i| Candidate {
            text: rows[i].text.to_string(),
            kind: CandidateKind::Hanzi,
            score: rows[i].score,
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dictionary::InMemoryDictionary;

    fn dict(words: usize) -> InMemoryDictionary {
        let mut d = InMemoryDictionary::new();
        for i in 0..words {
            d.insert("ba", &format!("词{i:02}"), 10_000 - i as u32);
        }
        d
    }

    #[test]
    fn fills_exactly_on_the_last_word() {
        // limit 恰好等于词数：最后一组最后一条推入后就应返回 Some（曾在循环顶部
        // 检查长度，填满后没有下一轮 ⇒ 误判为「填不满」并退回全管线）。
        let fast = finite_prefix(&dict(8), &Learner::new(true), "b", 8, 100_000, true);
        assert_eq!(fast.map(|c| c.len()), Some(8));
    }

    #[test]
    fn returns_none_when_the_main_block_cannot_fill_the_page() {
        // 只有 3 条、limit 8：符号/追加档可能补位，必须交回全管线。
        assert!(finite_prefix(&dict(3), &Learner::new(true), "b", 8, 100_000, true).is_none());
    }

    #[test]
    fn multi_char_prefix_with_an_exact_hit_fills_a_page() {
        let mut d = InMemoryDictionary::new();
        d.insert("xin", "心", 9000);
        d.insert("xin", "新", 8000);
        d.insert("xing", "行", 7000); // 前缀扩展单字：精确单字之后才轮到
        let fast = finite_prefix(&d, &Learner::new(true), "xin", 2, 100_000, true)
            .expect("精确命中且主块够一屏 ⇒ 应走有限窗口");
        let texts: Vec<String> = fast.into_iter().map(|c| c.text).collect();
        assert_eq!(texts, vec!["心".to_string(), "新".to_string()]);
    }

    #[test]
    fn multi_char_prefix_without_exact_hit_falls_back_to_the_full_pipeline() {
        let mut d = InMemoryDictionary::new();
        d.insert("xing", "行", 7000);
        // 主块只有一条、limit 1 也「填得满」，但没有精确命中：组合/分词回退可能
        // 改写主块，必须交回全管线。
        assert!(finite_prefix(&d, &Learner::new(true), "xin", 1, 100_000, true).is_none());
    }
}
