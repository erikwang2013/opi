// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! v2 紧凑序列化：从词条构造「源词库」token 字典并做组合编码。
//! 布局与校验见 [`crate::format_compact`]；编码规则：
//! 1. 源词库 = 单字（字 + 该条读音的音节）token + 非汉字字符 token + 原始不可切分
//!    词条 token（整词） + 从高频短词挑出的多字源词 token（整词 + 整串拼音）。
//! 2. 每条词条以字符边界对齐出每字对应的拼音字节区间（拼音按音节数 = 汉字数切分），
//!    再用 DP 在 token trie 上取最少 token 数的组合；对齐失败/无汉字拼音的词条用
//!    自己的整词 token（1 个 token）。
//! 3. token 下标 u16（上限 65535）；条目表 5B（ntok u8 + freq u32），每 64 条存一个
//!    token 流起点 u32；词排序索引按 `ceil(log2(count))` bit 位压缩。

use crate::format::{MAGIC, OpDict, RawEntry};
use crate::format_assoc::AssocRow;
use crate::format_compact::{ENTRY2_LEN, TOKEN_BLOCK, TOKEN_REC_LEN, VERSION2, word_index_bits};
use engine_core::pinyin::is_syllable;
use std::collections::{HashMap, HashSet};
use std::hash::{BuildHasherDefault, Hasher};

/// 源词库 token 上限（token 下标为 u16）。
const MAX_TOKENS: usize = u16::MAX as usize;
/// 多字源词候选的最大字数（同原型：2..=6 个汉字）。
const MAX_SOURCE_WORD_CHARS: usize = 6;

fn is_cjk(c: char) -> bool {
    matches!(c as u32, 0x3400..=0x4DBF | 0x4E00..=0x9FFF | 0x20000..=0x2A6DF)
}

/// 对齐结果：每个字符边界的 UTF-8 字节偏移与拼音字节偏移（长度 chars+1）。
struct Align {
    word_off: Vec<u16>,
    py_off: Vec<u16>,
    chars: Vec<char>,
}

/// 把 ASCII 拼音切成恰好 `k` 个合法音节，返回各音节字节长度（按原序）。
/// `reachable[pos]` 用位图表示「到 pos 已切出 n 个音节」；k ≤ 127（词长上限 255 字节）。
fn split_syllable_lens(py: &str, k: usize) -> Option<Vec<usize>> {
    let n = py.len();
    if k == 0 || k > 120 || n < k || n > k * 6 || !py.is_ascii() {
        return None;
    }
    // can[pos] = 从 pos 到 n 能切出的音节数位图（bit m = 恰好 m 个音节）。
    // 反向 DP 求后缀可行性，再从头按 left 递减重建。
    let mut can = [0u128; 256];
    can[n] = 1;
    for pos in (0..n).rev() {
        let max_l = (n - pos).min(6);
        let mut mask = 0u128;
        for l in 1..=max_l {
            if is_syllable(&py[pos..pos + l]) {
                mask |= can[pos + l] << 1;
            }
        }
        can[pos] = mask;
    }
    if can[0] & (1u128 << k) == 0 {
        return None;
    }
    let mut lens = Vec::with_capacity(k);
    let mut pos = 0usize;
    let mut left = k;
    while left > 0 {
        let mut found = false;
        for l in 1..=(n - pos).min(6) {
            if is_syllable(&py[pos..pos + l]) && can[pos + l] & (1u128 << (left - 1)) != 0 {
                lens.push(l);
                pos += l;
                left -= 1;
                found = true;
                break;
            }
        }
        if !found {
            return None;
        }
    }
    Some(lens)
}

fn align_entry(e: &RawEntry) -> Option<Align> {
    let mut chars = Vec::with_capacity(e.word.chars().count());
    let mut word_off = Vec::with_capacity(chars.capacity() + 1);
    for (i, c) in e.word.char_indices() {
        chars.push(c);
        word_off.push(i as u16);
    }
    word_off.push(e.word.len() as u16);
    let cjk = chars.iter().filter(|c| is_cjk(**c)).count();
    let mut py_off = Vec::with_capacity(chars.len() + 1);
    py_off.push(0u16);
    if cjk == 0 {
        if !e.pinyin.is_empty() {
            return None;
        }
        for _ in &chars {
            py_off.push(0);
        }
        return Some(Align {
            word_off,
            py_off,
            chars,
        });
    }
    let lens = split_syllable_lens(&e.pinyin, cjk)?;
    let mut li = 0usize;
    let mut pos = 0u16;
    for c in &chars {
        if is_cjk(*c) {
            pos = pos.checked_add(lens[li] as u16)?;
            li += 1;
        }
        py_off.push(pos);
    }
    if pos as usize != e.pinyin.len() {
        return None;
    }
    Some(Align {
        word_off,
        py_off,
        chars,
    })
}

struct TrieNode {
    children: HashMap<char, usize, BuildHasherDefault<FxHasher>>,
    terminals: Vec<u16>,
}

impl TrieNode {
    fn new() -> Self {
        Self {
            children: HashMap::default(),
            terminals: Vec::new(),
        }
    }
}

/// 简单确定性哈希（std DefaultHasher 每次进程随机种子，会让编译产物不可复现）。
#[derive(Default)]
struct FxHasher(u64);
impl Hasher for FxHasher {
    fn finish(&self) -> u64 {
        self.0
    }
    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.0 = (self.0.rotate_left(5) ^ b as u64).wrapping_mul(0x517cc1b727220a95);
        }
    }
}

fn push_u32(out: &mut Vec<u8>, v: usize) {
    out.extend_from_slice(&u32::try_from(v).expect("offset > u32::MAX").to_le_bytes());
}

/// 构造 v2 紧凑 `.opid` 字节；`word_index` / `assoc_rows` 同 v1 尾部语义。
pub fn serialize_compact(dict: &OpDict, word_index: bool, assoc_rows: &[AssocRow]) -> Vec<u8> {
    let mut sorted: Vec<&RawEntry> = dict.entries.iter().collect();
    sorted.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    for e in &sorted {
        assert!(
            !e.pinyin.is_empty(),
            "serialize: pinyin 为空（parse 会拒收）"
        );
        assert!(
            e.pinyin.is_ascii(),
            "serialize: pinyin 必须是 ASCII（parse 会拒收）"
        );
        assert!(!e.word.is_empty(), "serialize: word 为空（parse 会拒收）");
        assert!(e.pinyin.len() <= 255, "serialize: pinyin > 255 bytes");
        assert!(e.word.len() <= 255, "serialize: word > 255 bytes");
    }

    let aligns: Vec<Option<Align>> = sorted.iter().map(|e| align_entry(e)).collect();

    // ---- 源词库 token 集合 ----
    let mut key_set: HashSet<(String, String), BuildHasherDefault<FxHasher>> = HashSet::default();
    for (i, e) in sorted.iter().enumerate() {
        match &aligns[i] {
            Some(al) => {
                for j in 0..al.chars.len() {
                    let w = &e.word[al.word_off[j] as usize..al.word_off[j + 1] as usize];
                    let p = &e.pinyin[al.py_off[j] as usize..al.py_off[j + 1] as usize];
                    key_set.insert((w.to_string(), p.to_string()));
                }
            }
            None => {
                key_set.insert((e.word.clone(), e.pinyin.clone()));
            }
        }
    }
    // 多字源词：从词条自身挑「源词」，但只收**净收益为正**的公共片段：
    // 省下的 token 流字节 = 出现次数 ×（字数-1）×2；成本 = token 表 10B + 词形 + 拼音。
    // 先数每个候选 (词形,整串拼音) 在全部对齐词条里作为整段子串出现多少次（按字符
    // 边界 + 拼音字节区间），再把净值降序填到 token 上限（单字 token 已先占位）。
    let mut cand_map: HashMap<String, Vec<(String, usize)>, BuildHasherDefault<FxHasher>> =
        HashMap::default();
    let mut cand_keys: Vec<(String, String)> = Vec::new();
    let mut cand_freq: Vec<u32> = Vec::new();
    for (i, e) in sorted.iter().enumerate() {
        let Some(al) = &aligns[i] else { continue };
        if !(2..=MAX_SOURCE_WORD_CHARS).contains(&al.chars.len())
            || !al.chars.iter().all(|c| is_cjk(*c))
        {
            continue;
        }
        let list = cand_map.entry(e.word.clone()).or_default();
        if let Some((_, idx)) = list.iter().find(|(py, _)| py == &e.pinyin) {
            cand_freq[*idx] = cand_freq[*idx].max(e.freq);
        } else {
            let idx = cand_keys.len();
            cand_keys.push((e.word.clone(), e.pinyin.clone()));
            cand_freq.push(e.freq);
            list.push((e.pinyin.clone(), idx));
        }
    }
    let mut occ = vec![0usize; cand_keys.len()];
    for (i, e) in sorted.iter().enumerate() {
        let Some(al) = &aligns[i] else { continue };
        let n = al.chars.len();
        for start in 0..n {
            let max_len = (n - start).min(MAX_SOURCE_WORD_CHARS);
            for len in 2..=max_len {
                let w = &e.word[al.word_off[start] as usize..al.word_off[start + len] as usize];
                let Some(list) = cand_map.get(w) else {
                    continue;
                };
                let py = &e.pinyin[al.py_off[start] as usize..al.py_off[start + len] as usize];
                for (tok_py, idx) in list {
                    if tok_py == py {
                        occ[*idx] += 1;
                    }
                }
            }
        }
    }
    let mut ranked: Vec<(i64, u32, usize, usize)> = Vec::new(); // (净收益, freq, 字数, idx)
    for (idx, (w, py)) in cand_keys.iter().enumerate() {
        let chars = w.chars().count();
        if chars < 2 {
            continue;
        }
        let save = occ[idx] as i64 * (chars as i64 - 1) * 2;
        let cost = (10 + w.len() + py.len()) as i64;
        let net = save - cost;
        if net > 0 {
            ranked.push((net, cand_freq[idx], chars, idx));
        }
    }
    ranked.sort_by(|a, b| {
        b.0.cmp(&a.0)
            .then(b.1.cmp(&a.1))
            .then(b.2.cmp(&a.2))
            .then_with(|| cand_keys[a.3].0.as_bytes().cmp(cand_keys[b.3].0.as_bytes()))
            .then_with(|| cand_keys[a.3].1.as_bytes().cmp(cand_keys[b.3].1.as_bytes()))
    });
    for &(_, _, _, idx) in &ranked {
        if key_set.len() >= MAX_TOKENS {
            break;
        }
        key_set.insert(cand_keys[idx].clone());
    }
    assert!(
        key_set.len() <= MAX_TOKENS,
        "源词库 token 数 {} 超过 u16 上限",
        key_set.len()
    );

    let mut keys: Vec<(String, String)> = key_set.into_iter().collect();
    keys.sort();
    let token_ids: HashMap<(String, String), u16, BuildHasherDefault<FxHasher>> = keys
        .iter()
        .enumerate()
        .map(|(i, k)| (k.clone(), i as u16))
        .collect();

    // token trie：按词形字符走，终点按拼音匹配（同词形可有多音 token）。
    let mut nodes = vec![TrieNode::new()];
    for (id, (w, _)) in keys.iter().enumerate() {
        let mut at = 0usize;
        for ch in w.chars() {
            let next = match nodes[at].children.get(&ch) {
                Some(&n) => n,
                None => {
                    let n = nodes.len();
                    nodes.push(TrieNode::new());
                    nodes[at].children.insert(ch, n);
                    n
                }
            };
            at = next;
        }
        nodes[at].terminals.push(id as u16);
    }

    // ---- 逐条编码（按 pinyin 字节序）----
    let mut token_stream: Vec<u16> = Vec::new();
    let mut entry_records: Vec<u8> = Vec::with_capacity(sorted.len() * ENTRY2_LEN);
    let mut block_offsets: Vec<usize> = Vec::with_capacity(sorted.len().div_ceil(TOKEN_BLOCK));
    let inf = u32::MAX;
    let mut best: Vec<u32> = Vec::new();
    let mut choice: Vec<(u16, u16)> = Vec::new();
    for (i, e) in sorted.iter().enumerate() {
        let seq: Vec<u16> = match &aligns[i] {
            Some(al) => {
                let n = al.chars.len();
                best.clear();
                best.resize(n + 1, inf);
                choice.clear();
                choice.resize(n, (0, 0));
                best[n] = 0;
                for pos in (0..n).rev() {
                    let mut at = 0usize;
                    for end in pos..n {
                        let ch = al.chars[end];
                        let Some(&next) = nodes[at].children.get(&ch) else {
                            break;
                        };
                        at = next;
                        if nodes[at].terminals.is_empty() || best[end + 1] == inf {
                            continue;
                        }
                        let py = &e.pinyin[al.py_off[pos] as usize..al.py_off[end + 1] as usize];
                        for &tid in &nodes[at].terminals {
                            if keys[tid as usize].1 != py {
                                continue;
                            }
                            let cand = best[end + 1] + 1;
                            if cand < best[pos] {
                                best[pos] = cand;
                                choice[pos] = (tid, (end + 1 - pos) as u16);
                            }
                        }
                    }
                }
                if best[0] == inf || best[0] > 255 {
                    vec![token_ids[&(e.word.clone(), e.pinyin.clone())]]
                } else {
                    let mut seq = Vec::with_capacity(best[0] as usize);
                    let mut pos = 0usize;
                    while pos < n {
                        let (tid, len) = choice[pos];
                        seq.push(tid);
                        pos += len as usize;
                    }
                    seq
                }
            }
            None => vec![token_ids[&(e.word.clone(), e.pinyin.clone())]],
        };
        if i % TOKEN_BLOCK == 0 {
            block_offsets.push(token_stream.len());
        }
        token_stream.extend_from_slice(&seq);
        let ntok = u8::try_from(seq.len()).expect("entry token 数 > 255");
        entry_records.push(ntok);
        entry_records.extend_from_slice(&e.freq.to_le_bytes());
    }

    // ---- 拼装 ----
    let mut flags = 0u8;
    if word_index {
        flags |= 0b01;
    }
    if !assoc_rows.is_empty() {
        flags |= 0b10;
    }
    let mut token_table = Vec::with_capacity(keys.len() * TOKEN_REC_LEN);
    let mut token_word_blob: Vec<u8> = Vec::new();
    let mut token_pinyin_blob: Vec<u8> = Vec::new();
    for (w, p) in &keys {
        push_u32(&mut token_table, token_word_blob.len());
        push_u32(&mut token_table, token_pinyin_blob.len());
        token_table.push(u8::try_from(w.len()).expect("token word > 255 bytes"));
        token_table.push(u8::try_from(p.len()).expect("token pinyin > 255 bytes"));
        token_word_blob.extend_from_slice(w.as_bytes());
        token_pinyin_blob.extend_from_slice(p.as_bytes());
    }
    let mut out = Vec::new();
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&VERSION2.to_le_bytes());
    out.push(flags);
    push_u32(&mut out, sorted.len());
    push_u32(&mut out, keys.len());
    push_u32(&mut out, token_stream.len());
    push_u32(&mut out, token_word_blob.len());
    push_u32(&mut out, token_pinyin_blob.len());
    out.extend_from_slice(&token_table);
    out.extend_from_slice(&token_word_blob);
    out.extend_from_slice(&token_pinyin_blob);
    out.extend_from_slice(&entry_records);
    for off in &block_offsets {
        push_u32(&mut out, *off);
    }
    for tid in &token_stream {
        out.extend_from_slice(&tid.to_le_bytes());
    }

    if word_index {
        let mut order: Vec<usize> = (0..sorted.len()).collect();
        order.sort_by(|&a, &b| {
            sorted[a]
                .word
                .as_bytes()
                .cmp(sorted[b].word.as_bytes())
                .then(sorted[b].freq.cmp(&sorted[a].freq))
                .then(a.cmp(&b))
        });
        let bits = word_index_bits(sorted.len());
        let mut packed = vec![0u8; (sorted.len() * bits).div_ceil(8)];
        let mut bit = 0usize;
        for i in order {
            let mut v = i as u64;
            let mut rem = bits;
            let mut pos = bit;
            while rem > 0 {
                let byte = pos / 8;
                let shift = pos % 8;
                let take = rem.min(8 - shift);
                packed[byte] |= ((v & ((1u64 << take) - 1)) as u8) << shift;
                v >>= take;
                pos += take;
                rem -= take;
            }
            bit += bits;
        }
        out.extend_from_slice(&packed);
    }
    if !assoc_rows.is_empty() {
        let assoc = crate::format_assoc::build_assoc(assoc_rows);
        out.extend_from_slice(&assoc);
        push_u32(&mut out, assoc.len());
    }
    let sum = crate::checksum::fnv1a64(&out[4..]);
    out.extend_from_slice(&sum.to_le_bytes());
    out
}
