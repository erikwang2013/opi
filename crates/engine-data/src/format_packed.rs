// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! `.opid` v3 去偏移紧凑格式（2027-01-01）：给非拼音方案码表（笔画/五笔）用。
//!
//! 这类码表的键不是音节（笔画串/五笔码），v2 的「单字读音 token 组合」切不动，
//! 每条都会退化成整词 token 而超过 u16 上限。但 v1 的表里 pinyin_off / word_off
//! 在顺序 blob 布局下本来就是前缀和（可以现算）：v3 把它们删掉，条目表从 14B
//! 降到 6B，每 64 条存一对块起点 u32，校验和与 v1 同口径。
//!
//! 布局（全部 little-endian）：
//! - header 11B：`MAGIC` + version u16=3 + flags u8=0 + count u32
//! - entry 表 `count × 6B`：pinyin_len u8 + word_len u8 + freq u32
//! - 块偏移表 `ceil(count/64) × 8B`：pinyin_off u32 + word_off u32（块首条目）
//! - pinyin blob（ASCII，按条目顺序拼接）→ word blob（UTF-8，同顺序）
//! - trailer FNV-1a64（覆盖 `[11, len-8)`）

use crate::format::{FormatError, HEADER_LEN, OpDict, RawEntry, TRAILER_LEN, Validated};

pub const VERSION3: u16 = 3;
pub const ENTRY3_LEN: usize = 6;
pub const PACK_BLOCK: usize = 64;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct PackedLayout {
    pub entry_table_start: usize,
    pub block_start: usize,
    pub pinyin_start: usize,
    pub word_start: usize,
}

impl PackedLayout {
    /// 第 `i` 条的 (pinyin_off, pinyin_len, word_off, word_len, freq)。
    pub fn record(&self, data: &[u8], i: usize) -> (usize, usize, usize, usize, u32) {
        let block = i / PACK_BLOCK;
        let boff = self.block_start + block * 8;
        let mut po = u32::from_le_bytes(data[boff..boff + 4].try_into().unwrap()) as usize;
        let mut wo = u32::from_le_bytes(data[boff + 4..boff + 8].try_into().unwrap()) as usize;
        let start = block * PACK_BLOCK;
        for j in start..i {
            let rec = self.entry_table_start + j * ENTRY3_LEN;
            po += data[rec] as usize;
            wo += data[rec + 1] as usize;
        }
        let rec = self.entry_table_start + i * ENTRY3_LEN;
        let pl = data[rec] as usize;
        let wl = data[rec + 1] as usize;
        let freq = u32::from_le_bytes(data[rec + 2..rec + 6].try_into().unwrap());
        (po, pl, wo, wl, freq)
    }
}

pub(crate) fn validate_v3(data: &[u8]) -> Result<Validated, FormatError> {
    if data.len() < HEADER_LEN + TRAILER_LEN {
        return Err(FormatError::Truncated);
    }
    let flags = data[6];
    if flags != 0 {
        return Err(FormatError::BadFlags(flags));
    }
    let tail = data.len() - TRAILER_LEN;
    let expected = u64::from_le_bytes(data[tail..].try_into().unwrap());
    let actual = crate::checksum::fnv1a64(&data[HEADER_LEN..tail]);
    if expected != actual {
        return Err(FormatError::ChecksumMismatch { expected, actual });
    }
    let count = u32::from_le_bytes(data[7..11].try_into().unwrap()) as usize;
    let entry_table_start = HEADER_LEN;
    let table_end = count
        .checked_mul(ENTRY3_LEN)
        .and_then(|n| n.checked_add(entry_table_start))
        .ok_or(FormatError::Truncated)?;
    let blocks = count.div_ceil(PACK_BLOCK);
    let block_start = table_end;
    let pinyin_start = blocks
        .checked_mul(8)
        .and_then(|n| n.checked_add(block_start))
        .ok_or(FormatError::BadOffsets)?;
    if pinyin_start > tail {
        return Err(FormatError::BadOffsets);
    }
    let mut po = 0usize;
    let mut wo = 0usize;
    let mut max_freq = 0u32;
    for i in 0..count {
        let rec = entry_table_start + i * ENTRY3_LEN;
        let pl = data[rec] as usize;
        let wl = data[rec + 1] as usize;
        if pl == 0 || wl == 0 {
            return Err(FormatError::BadOffsets);
        }
        if i % PACK_BLOCK == 0 {
            let boff = block_start + (i / PACK_BLOCK) * 8;
            let sp = u32::from_le_bytes(data[boff..boff + 4].try_into().unwrap()) as usize;
            let sw = u32::from_le_bytes(data[boff + 4..boff + 8].try_into().unwrap()) as usize;
            if sp != po || sw != wo {
                return Err(FormatError::BadOffsets);
            }
        }
        max_freq = max_freq.max(u32::from_le_bytes(
            data[rec + 2..rec + 6].try_into().unwrap(),
        ));
        po = po.checked_add(pl).ok_or(FormatError::BadOffsets)?;
        wo = wo.checked_add(wl).ok_or(FormatError::BadOffsets)?;
    }
    let word_start = pinyin_start
        .checked_add(po)
        .ok_or(FormatError::BadOffsets)?;
    if word_start > tail || word_start.checked_add(wo) != Some(tail) {
        return Err(FormatError::BadOffsets);
    }
    let layout = PackedLayout {
        entry_table_start,
        block_start,
        pinyin_start,
        word_start,
    };
    let mut prev_pinyin: Option<&[u8]> = None;
    for i in 0..count {
        let (po, pl, wo, wl, _) = layout.record(data, i);
        let py = &data[pinyin_start + po..pinyin_start + po + pl];
        if !py.is_ascii() {
            return Err(FormatError::BadOffsets);
        }
        if let Some(p) = prev_pinyin
            && p > py
        {
            return Err(FormatError::Unsorted);
        }
        prev_pinyin = Some(py);
        std::str::from_utf8(&data[word_start + wo..word_start + wo + wl])
            .map_err(|_| FormatError::BadOffsets)?;
    }
    Ok(Validated {
        count,
        pinyin_total: po,
        max_freq,
        flags,
        word_end: word_start + wo,
        word_index: None,
        assoc: None,
        compact: None,
        packed: Some(layout),
    })
}

pub(crate) fn parse_v3(data: &[u8]) -> Result<OpDict, FormatError> {
    let v = validate_v3(data)?;
    let layout = v.packed.expect("validate_v3 必带 packed");
    let mut entries = Vec::with_capacity(v.count);
    for i in 0..v.count {
        let (po, pl, wo, wl, freq) = layout.record(data, i);
        entries.push(RawEntry {
            pinyin: std::str::from_utf8(
                &data[layout.pinyin_start + po..layout.pinyin_start + po + pl],
            )
            .expect("validate_v3 已校验 ASCII")
            .to_string(),
            word: std::str::from_utf8(&data[layout.word_start + wo..layout.word_start + wo + wl])
                .expect("validate_v3 已校验 UTF-8")
                .to_string(),
            freq,
        });
    }
    Ok(OpDict {
        entries,
        pinyin_total: v.pinyin_total,
    })
}

#[cfg(test)]
mod tests {
    use crate::format::{OpDict, RawEntry, parse, validate};
    use crate::loader::load_bytes;
    use crate::serialize_packed;
    use engine_core::dictionary::Dictionary;

    fn sample() -> OpDict {
        let entries = [
            ("a", "工", 99454797),
            ("aa", "式", 71453053),
            ("aa", "工", 551000000),
            ("nqyj", "懰", 33100),
        ]
        .into_iter()
        .map(|(p, w, f)| RawEntry {
            pinyin: p.into(),
            word: w.into(),
            freq: f,
        })
        .collect::<Vec<_>>();
        let mut sorted = entries;
        sorted.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
        let pinyin_total = sorted.iter().map(|e| e.pinyin.len()).sum();
        OpDict {
            entries: sorted,
            pinyin_total,
        }
    }

    #[test]
    fn packed_roundtrips_and_queries() {
        let d = sample();
        let bytes = serialize_packed(&d);
        assert_eq!(u16::from_le_bytes([bytes[4], bytes[5]]), super::VERSION3);
        let v = validate(&bytes).expect("v3 校验");
        assert!(v.packed.is_some());
        assert_eq!(parse(&bytes).unwrap().entries, d.entries);
        let dict = load_bytes(bytes).unwrap();
        assert_eq!(dict.query("aa", 10).len(), 2);
        assert_eq!(dict.query("nqyj", 10)[0].word, "懰");
    }

    #[test]
    fn packed_multi_block_queries_match_entries() {
        let entries = (0..130)
            .map(|i| RawEntry {
                pinyin: format!("k{i:03}"),
                word: format!("w{i}"),
                freq: (130 - i) as u32,
            })
            .collect::<Vec<_>>();
        let d = OpDict {
            entries,
            pinyin_total: (0..130).map(|i| format!("k{i:03}").len()).sum(),
        };
        let bytes = serialize_packed(&d);
        let dict = load_bytes(bytes).unwrap();
        assert_eq!(dict.query("k064", 10)[0].word, "w64");
        assert_eq!(dict.query("k129", 10)[0].word, "w129");
        assert_eq!(dict.query_prefix_top("k12", 5).len(), 5);
    }

    #[test]
    fn packed_rejects_corruption_and_unsorted() {
        let mut b = serialize_packed(&sample());
        let tail = b.len() - crate::format::TRAILER_LEN;
        b[tail - 1] ^= 0xFF;
        assert!(matches!(
            parse(&b),
            Err(crate::format::FormatError::ChecksumMismatch { .. })
        ));
        // 交换前两条 token 不可行（v3 存明文），直接交换两个 entry 的 pinyin/word 长度：
        // 第一条 a/工、第二条 aa/式长度不同，交换长度后解码成 b 与 空 → 乱序/错误。
        let mut b = serialize_packed(&sample());
        let e0 = 11;
        let e1 = 11 + super::ENTRY3_LEN;
        let (pl0, wl0) = (b[e0], b[e0 + 1]);
        let (pl1, wl1) = (b[e1], b[e1 + 1]);
        b[e0] = pl1;
        b[e0 + 1] = wl1;
        b[e1] = pl0;
        b[e1 + 1] = wl0;
        let tail = b.len() - crate::format::TRAILER_LEN;
        let sum = crate::checksum::fnv1a64(&b[11..tail]);
        b[tail..].copy_from_slice(&sum.to_le_bytes());
        assert!(parse(&b).is_err());
    }
}
