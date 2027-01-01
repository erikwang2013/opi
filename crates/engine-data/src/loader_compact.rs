// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! v2 紧凑 `.opid` 的查询读取（源词库 token 组合解码）。
//! 与 v1 的 `loader.rs` 语义逐条一致：前缀区间 / 精确+前缀 top-N / 按键类区间 /
//! 全量遍历 / 词排序索引；只是 pinyin/word 由 token 流即时拼接，不存整串副本。

use super::{Entry, MmapDictionary};
use crate::format_compact::{CompactLayout, ENTRY2_LEN, read_word_index};
use engine_core::bytes::byte_successor;
use engine_core::scheme::Scheme;
use std::cmp::Ordering;

impl MmapDictionary {
    fn cl(&self) -> CompactLayout {
        self.compact.expect("调用方已判 compact")
    }

    /// 第 i 条记录的 token 流起点与 token 数、词频。
    fn compact_entry(&self, data: &[u8], i: usize) -> (usize, usize, u32) {
        self.cl().entry_record(data, i)
    }

    fn compact_pinyin_len(&self, data: &[u8], i: usize) -> usize {
        let (off, ntok, _) = self.cl().entry_record(data, i);
        self.compact_pinyin_len_at(data, off, ntok)
    }

    fn compact_pinyin_len_at(&self, data: &[u8], off: usize, ntok: usize) -> usize {
        let layout = self.cl();
        let mut len = 0usize;
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[layout.token_stream_start + (off + k) * 2
                    ..layout.token_stream_start + (off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            len += layout.token_pinyin(data, tid).len();
        }
        len
    }

    fn compact_pinyin_string(&self, data: &[u8], i: usize) -> String {
        let (off, ntok, _) = self.cl().entry_record(data, i);
        self.compact_pinyin_at(data, off, ntok)
    }

    fn compact_pinyin_at(&self, data: &[u8], off: usize, ntok: usize) -> String {
        let layout = self.cl();
        let mut bytes = Vec::with_capacity(16);
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[layout.token_stream_start + (off + k) * 2
                    ..layout.token_stream_start + (off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            bytes.extend_from_slice(layout.token_pinyin(data, tid));
        }
        String::from_utf8(bytes).expect("validate_v2 已校验 ASCII")
    }

    fn compact_word_string(&self, data: &[u8], i: usize) -> String {
        let (off, ntok, _) = self.cl().entry_record(data, i);
        self.compact_word_at(data, off, ntok)
    }

    fn compact_word_at(&self, data: &[u8], off: usize, ntok: usize) -> String {
        let layout = self.cl();
        let mut out = String::new();
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[layout.token_stream_start + (off + k) * 2
                    ..layout.token_stream_start + (off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            out.push_str(
                std::str::from_utf8(layout.token_word(data, tid))
                    .expect("validate_v2 已校验 UTF-8"),
            );
        }
        out
    }

    fn compact_ntok_freq(&self, data: &[u8], i: usize) -> (usize, u32) {
        let rec = self.cl().entry_table_start + i * ENTRY2_LEN;
        (
            data[rec] as usize,
            u32::from_le_bytes(data[rec + 1..rec + 5].try_into().unwrap()),
        )
    }

    /// 第 i 条解码后的拼音与 needle 比字典序（不分配）。
    fn compact_cmp_pinyin(&self, data: &[u8], i: usize, needle: &[u8]) -> Ordering {
        let layout = self.cl();
        let (off, ntok, _) = layout.entry_record(data, i);
        let mut pos = 0usize;
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[layout.token_stream_start + (off + k) * 2
                    ..layout.token_stream_start + (off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            let chunk = layout.token_pinyin(data, tid);
            let rem = &needle[pos.min(needle.len())..];
            let n = chunk.len().min(rem.len());
            match chunk[..n].cmp(&rem[..n]) {
                Ordering::Less => return Ordering::Less,
                Ordering::Greater => return Ordering::Greater,
                Ordering::Equal => {}
            }
            if chunk.len() > n {
                return Ordering::Greater;
            }
            pos += n;
        }
        pos.cmp(&needle.len())
    }

    fn compact_lower_bound(&self, data: &[u8], needle: &[u8]) -> usize {
        let mut lo = 0usize;
        let mut hi = self.count;
        while lo < hi {
            let mid = lo + (hi - lo) / 2;
            if self.compact_cmp_pinyin(data, mid, needle) == Ordering::Less {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        lo
    }

    pub(super) fn compact_range(&self, data: &[u8], needle: &[u8]) -> (usize, usize) {
        let lo = self.compact_lower_bound(data, needle);
        let hi = match byte_successor(needle) {
            Some(succ) => self.compact_lower_bound(data, &succ),
            None => self.count,
        };
        (lo, hi)
    }

    pub(super) fn compact_scan(&self, pinyin: &str) -> Vec<Entry> {
        let data = self.data();
        let (lo, hi) = self.compact_range(data, pinyin.as_bytes());
        let mut out = Vec::new();
        if lo == hi {
            return out;
        }
        let (mut off, _, _) = self.compact_entry(data, lo);
        for i in lo..hi {
            let (ntok, freq) = self.compact_ntok_freq(data, i);
            out.push(Entry {
                word: self.compact_word_at(data, off, ntok),
                freq,
                pinyin_len: self.compact_pinyin_len_at(data, off, ntok),
            });
            off += ntok;
        }
        out
    }

    pub(super) fn compact_query_prefix_top(&self, prefix: &str, n: usize) -> Vec<Entry> {
        let data = self.data();
        let needle = prefix.as_bytes();
        let plen = needle.len();
        let (lo, hi) = self.compact_range(data, needle);
        let mut exact_idx: Vec<usize> = Vec::new();
        let mut rest: Vec<(u32, usize)> = Vec::with_capacity(hi - lo);
        if lo < hi {
            let (mut off, _, _) = self.compact_entry(data, lo);
            for i in lo..hi {
                let (ntok, freq) = self.compact_ntok_freq(data, i);
                if self.compact_pinyin_len_at(data, off, ntok) == plen {
                    exact_idx.push(i);
                } else {
                    rest.push((freq, i));
                }
                off += ntok;
            }
        }
        let take = n.min(rest.len());
        if take < rest.len() {
            rest.select_nth_unstable_by(take, |a, b| b.0.cmp(&a.0));
            rest.truncate(take);
        }
        let mut out = Vec::with_capacity(exact_idx.len() + rest.len());
        for i in exact_idx
            .into_iter()
            .chain(rest.into_iter().map(|(_, i)| i))
        {
            let (_, _, freq) = self.compact_entry(data, i);
            out.push(Entry {
                word: self.compact_word_string(data, i),
                freq,
                pinyin_len: self.compact_pinyin_len(data, i),
            });
        }
        out
    }

    pub(super) fn compact_scheme_entries(
        &self,
        input: &str,
        scheme: Scheme,
        pin: Option<&str>,
        n: usize,
    ) -> Vec<(Entry, String)> {
        // n == 0 只回精确条目（9/14 键多字组合靠它找「这段按键的等长键」），
        // 与 v1 一致 —— 早退会让整档组合消失（2027-01-01 实测：只剩首字）。
        let data = self.data();
        let plen = input.len();
        let mut exact_idx: Vec<usize> = Vec::new();
        let mut rest: Vec<(u32, usize)> = Vec::new();
        for (lo, hi) in self.scheme_ranges(data, input, scheme) {
            if lo == hi {
                continue;
            }
            let (mut off, _, _) = self.compact_entry(data, lo);
            for i in lo..hi {
                let (ntok, freq) = self.compact_ntok_freq(data, i);
                if let Some(p) = pin
                    && self.compact_cmp_pinyin(data, i, p.as_bytes()) != Ordering::Equal
                {
                    off += ntok;
                    continue;
                }
                if self.compact_pinyin_len_at(data, off, ntok) == plen {
                    exact_idx.push(i);
                } else {
                    rest.push((freq, i));
                }
                off += ntok;
            }
        }
        let take = n.min(rest.len());
        if take < rest.len() {
            rest.select_nth_unstable_by(take, |a, b| b.0.cmp(&a.0));
            rest.truncate(take);
        }
        let mut out = Vec::with_capacity(exact_idx.len() + rest.len());
        for i in exact_idx
            .into_iter()
            .chain(rest.into_iter().map(|(_, i)| i))
        {
            let (_, _, freq) = self.compact_entry(data, i);
            let pinyin = self.compact_pinyin_string(data, i);
            let pl = pinyin.len();
            out.push((
                Entry {
                    word: self.compact_word_string(data, i),
                    freq,
                    pinyin_len: pl,
                },
                pinyin,
            ));
        }
        out
    }

    pub(super) fn compact_scheme_entries_segmented(
        &self,
        input: &str,
        scheme: Scheme,
        pin: Option<&str>,
        n: usize,
    ) -> Vec<(Entry, String)> {
        if n == 0 {
            return Vec::new();
        }
        let joined: String = input.chars().filter(|c| *c != '\'').collect();
        if joined.is_empty() {
            return Vec::new();
        }
        let data = self.data();
        let mut out: Vec<(Entry, String)> = Vec::new();
        for (lo, hi) in self.scheme_ranges(data, &joined, scheme) {
            if lo == hi {
                continue;
            }
            let (mut off, _, _) = self.compact_entry(data, lo);
            for i in lo..hi {
                let (ntok, freq) = self.compact_ntok_freq(data, i);
                let pinyin = self.compact_pinyin_at(data, off, ntok);
                if let Some(p) = pin
                    && pinyin != p
                {
                    off += ntok;
                    continue;
                }
                if !scheme.matches(input, &pinyin) {
                    off += ntok;
                    continue;
                }
                let pl = pinyin.len();
                out.push((
                    Entry {
                        word: self.compact_word_at(data, off, ntok),
                        freq,
                        pinyin_len: pl,
                    },
                    pinyin,
                ));
                off += ntok;
            }
        }
        out.sort_by(|a, b| b.0.freq.cmp(&a.0.freq).then(a.0.word.cmp(&b.0.word)));
        out.truncate(n);
        out
    }

    pub(super) fn compact_scheme_find(
        &self,
        input: &str,
        scheme: Scheme,
        pin: Option<&str>,
        pred: &mut dyn FnMut(&str, &str) -> bool,
    ) -> Option<usize> {
        let data = self.data();
        for (lo, hi) in self.scheme_ranges(data, input, scheme) {
            if lo == hi {
                continue;
            }
            let (mut off, _, _) = self.compact_entry(data, lo);
            for i in lo..hi {
                let (ntok, _) = self.compact_ntok_freq(data, i);
                if let Some(p) = pin
                    && self.compact_cmp_pinyin(data, i, p.as_bytes()) != Ordering::Equal
                {
                    off += ntok;
                    continue;
                }
                let pinyin = self.compact_pinyin_at(data, off, ntok);
                let word = self.compact_word_at(data, off, ntok);
                if pred(&pinyin, &word) {
                    return Some(pinyin.len());
                }
                off += ntok;
            }
        }
        None
    }

    pub(super) fn compact_visit_entries(&self, f: &mut dyn FnMut(&str, &str, u32)) {
        let data = self.data();
        if self.count == 0 {
            return;
        }
        let (mut off, _, _) = self.compact_entry(data, 0);
        for i in 0..self.count {
            let (ntok, freq) = self.compact_ntok_freq(data, i);
            let pinyin = self.compact_pinyin_at(data, off, ntok);
            let word = self.compact_word_at(data, off, ntok);
            f(&pinyin, &word, freq);
            off += ntok;
        }
    }

    pub(super) fn compact_visit_prefix(&self, prefix: &str, f: &mut dyn FnMut(&str, &str, u32)) {
        let data = self.data();
        let (lo, hi) = self.compact_range(data, prefix.as_bytes());
        if lo == hi {
            return;
        }
        let (mut off, _, _) = self.compact_entry(data, lo);
        for i in lo..hi {
            let (ntok, freq) = self.compact_ntok_freq(data, i);
            let pinyin = self.compact_pinyin_at(data, off, ntok);
            let word = self.compact_word_at(data, off, ntok);
            f(&pinyin, &word, freq);
            off += ntok;
        }
    }

    pub(super) fn compact_words_with_prefix(&self, prefix: &str) -> Vec<(String, u32)> {
        if prefix.is_empty() || self.count == 0 {
            return Vec::new();
        }
        let Some(index_start) = self.word_index_start else {
            return Vec::new();
        };
        let data = self.data();
        let needle = prefix.as_bytes();
        let count = self.count;
        let idx_at = |pos: usize| -> usize { read_word_index(data, index_start, count, pos) };
        let mut lo = 0usize;
        let mut hi = count;
        while lo < hi {
            let mid = lo + (hi - lo) / 2;
            let idx = idx_at(mid);
            if self.compact_word_string(data, idx).as_bytes() < needle {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        let mut out = Vec::new();
        for pos in lo..count {
            let idx = idx_at(pos);
            let word = self.compact_word_string(data, idx);
            if !word.starts_with(prefix) {
                break;
            }
            let (_, _, freq) = self.compact_entry(data, idx);
            out.push((word, freq));
        }
        out
    }
}
