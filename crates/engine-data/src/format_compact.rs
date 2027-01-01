// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! `.opid` v2 紧凑格式：**源词库（token 字典）+ 组合编码**（2026-12-31）。
//!
//! 背景：v1 每条记录都完整存一份 `pinyin` 与 `word` 字节（外加 4+1+4+1 字节偏移），
//! 98 万条时 pinyin/word blob 各 ~10MB、表 13.7MB。用户要求「一份源数词库让词语库
//! 匹配组合，减小词库大小，中英文都可以这样压缩」。
//!
//! v2 的源词库 = 一组 `(词片段, 拼音片段)` 二元组（token）：单字读音、非汉字字符，
//! 外加从高频词条选出的多字片段（人民/政府/委员会…）。每条词条只存一串 u16 token
//! 下标；把 token 的词片段按序拼接得到 word，把拼音片段按序拼接得到 pinyin。中文按
//! 字/词组合，英文（ASCII 字符亦为 token）按字母/片段组合，同一套编码。
//!
//! 布局（全部 little-endian）：
//! - header 27B：`MAGIC`(4) + version u16=2(2) + flags u8(1) + count u32(4) +
//!   token_count u32(4) + token_total u32(4) + token_word_total u32(4) +
//!   token_pinyin_total u32(4)
//! - token 表 `token_count × 10B`：word_off u32 + pinyin_off u32 + word_len u8 +
//!   pinyin_len u8（偏移相对各自 blob 起点）
//! - token_word_blob（UTF-8 片段）→ token_pinyin_blob（ASCII 片段）
//! - entry 表 `count × 5B`：ntok u8 + freq u32（token 起始偏移由每 64 条的块偏移表
//!   前缀和还原；2027-01-01 去掉逐条 token_off，luna 省 5.5MB）
//! - token 块偏移表：`ceil(count / 64) × u32`（每块首条的 token 流下标）
//! - token 流：`token_total` 个 u16 token 下标
//! - 可选尾部：词排序索引（flags bit0，按 `ceil(log2(count))` bit 紧致打包；
//!   2027-01-01 由 count × u32 改为位压缩，luna 省 1.9MB）→ assoc（flags bit1）→
//!   assoc_len u32 → trailer FNV-1a64（覆盖 `[4, len-8)`）。
//!
//! 词条按「解码后的 pinyin 字节序」升序；validate 会解码每一条逐条验证（含 UTF-8 /
//! ASCII / 非空 / 有序）。v1 读者读不了 v2（版本号检查），v2 读者兼容 v1。

use crate::format::{FormatError, OpDict, RawEntry, TRAILER_LEN, Validated};
use crate::format_assoc::parse_tail_len;

pub const VERSION2: u16 = 2;
pub const HEADER2_LEN: usize = 27;
pub const TOKEN_REC_LEN: usize = 10;
pub const ENTRY2_LEN: usize = 5;
/// token 起点块大小：每块存一个 u32 起点，条内用 ntok 前缀和还原（最多 63 次加法）。
pub const TOKEN_BLOCK: usize = 64;

/// 词排序索引每个 entry 下标的位宽（至少 1 bit）。
pub fn word_index_bits(count: usize) -> usize {
    if count <= 1 {
        1
    } else {
        usize::BITS as usize - (count - 1).leading_zeros() as usize
    }
}

/// 词排序索引字节数（位压缩）。
pub fn word_index_len(count: usize) -> usize {
    (count * word_index_bits(count)).div_ceil(8)
}

/// 读词排序索引第 `pos` 项（flags bit0 存在时；validate 已校验下标范围）。
pub fn read_word_index(data: &[u8], start: usize, count: usize, pos: usize) -> usize {
    let bits = word_index_bits(count);
    let bit = pos * bits;
    let byte = start + bit / 8;
    let shift = bit % 8;
    let mut v = 0u64;
    let mut n = 0usize;
    while n * 8 < bits + shift {
        v |= (data[byte + n] as u64) << (n * 8);
        n += 1;
    }
    ((v >> shift) & ((1u64 << bits) - 1)) as usize
}

/// v2 布局参数（validate 校验通过后给出；loader 据此定位各区段）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CompactLayout {
    pub token_count: usize,
    pub token_table_start: usize,
    pub token_word_start: usize,
    pub token_word_total: usize,
    pub token_pinyin_start: usize,
    pub token_pinyin_total: usize,
    pub entry_table_start: usize,
    pub token_block_start: usize,
    pub token_stream_start: usize,
    pub token_total: usize,
}

impl CompactLayout {
    pub fn token_word<'a>(&self, data: &'a [u8], tid: usize) -> &'a [u8] {
        let rec = self.token_table_start + tid * TOKEN_REC_LEN;
        let wo = u32::from_le_bytes(data[rec..rec + 4].try_into().unwrap()) as usize;
        let wl = data[rec + 8] as usize;
        let start = self.token_word_start + wo;
        &data[start..start + wl]
    }

    pub fn token_pinyin<'a>(&self, data: &'a [u8], tid: usize) -> &'a [u8] {
        let rec = self.token_table_start + tid * TOKEN_REC_LEN;
        let po = u32::from_le_bytes(data[rec + 4..rec + 8].try_into().unwrap()) as usize;
        let pl = data[rec + 9] as usize;
        let start = self.token_pinyin_start + po;
        &data[start..start + pl]
    }

    /// 第 `i` 条 entry 的 (token_off, token_count, freq)。
    /// token_off = 所在 64 条块起点 + 块内前 `i % 64` 条的 ntok 前缀和。
    pub fn entry_record(&self, data: &[u8], i: usize) -> (usize, usize, u32) {
        let off = self.entry_table_start + i * ENTRY2_LEN;
        let count = data[off] as usize;
        let freq = u32::from_le_bytes(data[off + 1..off + 5].try_into().unwrap());
        let block = i / TOKEN_BLOCK;
        let boff = self.token_block_start + block * 4;
        let mut token_off = u32::from_le_bytes(data[boff..boff + 4].try_into().unwrap()) as usize;
        let start = block * TOKEN_BLOCK;
        for j in start..i {
            token_off += data[self.entry_table_start + j * ENTRY2_LEN] as usize;
        }
        (token_off, count, freq)
    }
}

pub(crate) fn validate_v2(data: &[u8]) -> Result<Validated, FormatError> {
    if data.len() < HEADER2_LEN + TRAILER_LEN {
        return Err(FormatError::Truncated);
    }
    let flags = data[6];
    if flags & !0b11 != 0 {
        return Err(FormatError::BadFlags(flags & !0b11));
    }
    let tail = data.len() - TRAILER_LEN;
    let expected = u64::from_le_bytes(data[tail..].try_into().unwrap());
    let actual = crate::checksum::fnv1a64(&data[4..tail]);
    if expected != actual {
        return Err(FormatError::ChecksumMismatch { expected, actual });
    }
    let count = u32::from_le_bytes(data[7..11].try_into().unwrap()) as usize;
    let token_count = u32::from_le_bytes(data[11..15].try_into().unwrap()) as usize;
    let token_total = u32::from_le_bytes(data[15..19].try_into().unwrap()) as usize;
    let token_word_total = u32::from_le_bytes(data[19..23].try_into().unwrap()) as usize;
    let token_pinyin_total = u32::from_le_bytes(data[23..27].try_into().unwrap()) as usize;

    let token_table_start = HEADER2_LEN;
    let token_table_end = token_count
        .checked_mul(TOKEN_REC_LEN)
        .and_then(|n| n.checked_add(token_table_start))
        .ok_or(FormatError::Truncated)?;
    if token_table_end > tail {
        return Err(FormatError::Truncated);
    }
    let token_word_start = token_table_end;
    let token_pinyin_start = token_word_start
        .checked_add(token_word_total)
        .ok_or(FormatError::BadOffsets)?;
    let entry_table_start = token_pinyin_start
        .checked_add(token_pinyin_total)
        .ok_or(FormatError::BadOffsets)?;
    let entry_table_end = count
        .checked_mul(ENTRY2_LEN)
        .and_then(|n| n.checked_add(entry_table_start))
        .ok_or(FormatError::Truncated)?;
    let blocks = count.div_ceil(TOKEN_BLOCK);
    let token_block_start = entry_table_end;
    let token_stream_start = blocks
        .checked_mul(4)
        .and_then(|n| n.checked_add(token_block_start))
        .ok_or(FormatError::BadOffsets)?;
    if token_stream_start > tail {
        return Err(FormatError::BadOffsets);
    }
    let token_stream_end = token_total
        .checked_mul(2)
        .and_then(|n| n.checked_add(token_stream_start))
        .ok_or(FormatError::BadOffsets)?;
    if token_stream_end > tail {
        return Err(FormatError::BadOffsets);
    }
    let index_len = if flags & 0b01 != 0 {
        word_index_len(count)
    } else {
        0
    };
    let tail_info = parse_tail_len(data, count, token_stream_end, tail, index_len)?;

    // token 表：每项片段边界 / UTF-8（word）/ ASCII（pinyin）。
    for tid in 0..token_count {
        let rec = token_table_start + tid * TOKEN_REC_LEN;
        let wo = u32::from_le_bytes(data[rec..rec + 4].try_into().unwrap()) as usize;
        let po = u32::from_le_bytes(data[rec + 4..rec + 8].try_into().unwrap()) as usize;
        let wl = data[rec + 8] as usize;
        let pl = data[rec + 9] as usize;
        let w_end = wo.checked_add(wl).ok_or(FormatError::BadOffsets)?;
        let p_end = po.checked_add(pl).ok_or(FormatError::BadOffsets)?;
        if wl == 0 || w_end > token_word_total || p_end > token_pinyin_total {
            return Err(FormatError::BadOffsets);
        }
        if std::str::from_utf8(&data[token_word_start + wo..token_word_start + w_end]).is_err() {
            return Err(FormatError::BadOffsets);
        }
        if !data[token_pinyin_start + po..token_pinyin_start + p_end].is_ascii() {
            return Err(FormatError::BadOffsets);
        }
    }

    let mut max_freq = 0u32;
    let mut prev_pinyin: Vec<u8> = Vec::new();
    let mut cur_pinyin: Vec<u8> = Vec::new();
    let mut running = 0usize;
    for i in 0..count {
        let rec = entry_table_start + i * ENTRY2_LEN;
        let ntok = data[rec] as usize;
        let freq = u32::from_le_bytes(data[rec + 1..rec + 5].try_into().unwrap());
        if i % TOKEN_BLOCK == 0 {
            let boff = token_block_start + (i / TOKEN_BLOCK) * 4;
            let stored = u32::from_le_bytes(data[boff..boff + 4].try_into().unwrap()) as usize;
            if stored != running {
                return Err(FormatError::BadOffsets);
            }
        }
        let token_off = running;
        max_freq = max_freq.max(freq);
        if ntok == 0 {
            return Err(FormatError::BadOffsets);
        }
        let end = token_off.checked_add(ntok).ok_or(FormatError::BadOffsets)?;
        if end > token_total {
            return Err(FormatError::BadOffsets);
        }
        running = end;
        cur_pinyin.clear();
        let mut word_bytes = 0usize;
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[token_stream_start + (token_off + k) * 2
                    ..token_stream_start + (token_off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            if tid >= token_count {
                return Err(FormatError::BadOffsets);
            }
            let trec = token_table_start + tid * TOKEN_REC_LEN;
            let pl = data[trec + 9] as usize;
            let po = u32::from_le_bytes(data[trec + 4..trec + 8].try_into().unwrap()) as usize;
            cur_pinyin
                .extend_from_slice(&data[token_pinyin_start + po..token_pinyin_start + po + pl]);
            let wl = data[trec + 8] as usize;
            word_bytes += wl;
        }
        if cur_pinyin.is_empty() || !cur_pinyin.is_ascii() || word_bytes == 0 {
            return Err(FormatError::BadOffsets);
        }
        if prev_pinyin.as_slice() > cur_pinyin.as_slice() {
            return Err(FormatError::Unsorted);
        }
        std::mem::swap(&mut prev_pinyin, &mut cur_pinyin);
    }
    if running != token_total {
        return Err(FormatError::BadOffsets);
    }
    if let Some(index_start) = tail_info.word_index {
        for i in 0..count {
            if read_word_index(data, index_start, count, i) >= count {
                return Err(FormatError::BadOffsets);
            }
        }
    }

    let layout = CompactLayout {
        token_count,
        token_table_start,
        token_word_start,
        token_word_total,
        token_pinyin_start,
        token_pinyin_total,
        entry_table_start,
        token_block_start,
        token_stream_start,
        token_total,
    };
    Ok(Validated {
        count,
        // v2 没有独立的 pinyin blob；保留字段给旧调用方，置 0 由 loader 以 compact 为准。
        pinyin_total: 0,
        max_freq,
        flags,
        word_end: tail_info.word_end,
        word_index: tail_info.word_index,
        assoc: tail_info.assoc,
        compact: Some(layout),
        packed: None,
    })
}

pub(crate) fn parse_v2(data: &[u8]) -> Result<OpDict, FormatError> {
    let v = validate_v2(data)?;
    let layout = v.compact.expect("validate_v2 必带 compact");
    let mut entries = Vec::with_capacity(v.count);
    let mut pinyin_total = 0usize;
    for i in 0..v.count {
        let (token_off, ntok, freq) = layout.entry_record(data, i);
        let mut pinyin = Vec::new();
        let mut word = String::new();
        for k in 0..ntok {
            let tid = u16::from_le_bytes(
                data[layout.token_stream_start + (token_off + k) * 2
                    ..layout.token_stream_start + (token_off + k) * 2 + 2]
                    .try_into()
                    .unwrap(),
            ) as usize;
            pinyin.extend_from_slice(layout.token_pinyin(data, tid));
            word.push_str(
                std::str::from_utf8(layout.token_word(data, tid))
                    .expect("validate_v2 已校验 UTF-8"),
            );
        }
        pinyin_total += pinyin.len();
        entries.push(RawEntry {
            pinyin: String::from_utf8(pinyin).expect("validate_v2 已校验 ASCII"),
            word,
            freq,
        });
    }
    Ok(OpDict {
        entries,
        pinyin_total,
    })
}

#[cfg(test)]
#[path = "format_compact_tests.rs"]
mod tests;
