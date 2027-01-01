// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! .opid v1 二进制词库格式的 serialize/parse。
//!
//! 布局（全部 little-endian）：
//! - header 11B：`MAGIC` `b"OPID"`(4) + version u16=1(2) + flags u8=0(1) + count u32(4)
//! - entries 表 `[11, 11 + count*14)`：每条 14B =
//!   pinyin_blob_off u32 + pinyin_len u8 + word_blob_off u32 + word_len u8 + freq u32
//! - pinyin blob 紧随 entries 表；word blob 紧随 pinyin blob
//! - trailer 8B：FNV-1a64 覆盖 `[11, len-8)`
//!
//! pinyin_blob_off 相对 pinyin blob 起点，word_blob_off 相对 word blob 起点。
//! entries 必须按 pinyin 字节序升序。

use crate::checksum::fnv1a64;
use crate::format_assoc::AssocView;
use crate::format_compact::CompactLayout;
use crate::format_packed::PackedLayout;

pub const MAGIC: &[u8; 4] = b"OPID";
pub const VERSION: u16 = 1;
pub const HEADER_LEN: usize = 11;
pub const ENTRY_LEN: usize = 14;
pub const TRAILER_LEN: usize = 8;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RawEntry {
    pub pinyin: String,
    pub word: String,
    pub freq: u32,
}

/// 排序后的词库（entries 按 pinyin 字节序升序）。pinyin_total 为 pinyin blob 字节数，
/// 由 compile/parse 维护，loader 据此定位 word blob。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OpDict {
    pub entries: Vec<RawEntry>,
    pub pinyin_total: usize,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FormatError {
    BadMagic,
    BadVersion(u16),
    Truncated,
    ChecksumMismatch { expected: u64, actual: u64 },
    Unsorted,
    BadOffsets,
    BadFlags(u8),
}

/// 序列化为 .opid v1。条目先按 pinyin 字节序排序（不改动入参）。
/// 不变式：pinyin/word 非空且 ≤255 字节（编译管线保证）。违反即 panic —— `parse`
/// 会以 `BadOffsets` 拒收空 pinyin/空 word，放过就等于产出一个自己解不开的文件。
pub fn serialize(dict: &OpDict) -> Vec<u8> {
    let (table, pinyin_blob, word_blob, sorted) = build_parts(dict);
    let mut out = Vec::with_capacity(
        HEADER_LEN + table.len() + pinyin_blob.len() + word_blob.len() + TRAILER_LEN,
    );
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&VERSION.to_le_bytes());
    out.push(0); // flags
    out.extend_from_slice(&(sorted.len() as u32).to_le_bytes());
    out.extend_from_slice(&table);
    out.extend_from_slice(&pinyin_blob);
    out.extend_from_slice(&word_blob);
    let sum = fnv1a64(&out[HEADER_LEN..]);
    out.extend_from_slice(&sum.to_le_bytes());
    out
}

/// `serialize` 与带扩展尾部的序列化共用的基础段：entry table、pinyin blob、
/// word blob，以及按 pinyin 排好的条目引用。
pub(crate) fn build_parts(dict: &OpDict) -> (Vec<u8>, Vec<u8>, Vec<u8>, Vec<&RawEntry>) {
    let mut sorted: Vec<&RawEntry> = dict.entries.iter().collect();
    sorted.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    let mut pinyin_blob = Vec::new();
    let mut word_blob = Vec::new();
    let mut table = Vec::with_capacity(sorted.len() * ENTRY_LEN);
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
        let po = pinyin_blob.len() as u32;
        pinyin_blob.extend_from_slice(e.pinyin.as_bytes());
        let wo = word_blob.len() as u32;
        word_blob.extend_from_slice(e.word.as_bytes());
        table.extend_from_slice(&po.to_le_bytes());
        table.push(u8::try_from(e.pinyin.len()).expect("pinyin > 255 bytes"));
        table.extend_from_slice(&wo.to_le_bytes());
        table.push(u8::try_from(e.word.len()).expect("word > 255 bytes"));
        table.extend_from_slice(&e.freq.to_le_bytes());
    }
    debug_assert_eq!(pinyin_blob.len(), dict.pinyin_total);
    (table, pinyin_blob, word_blob, sorted)
}

/// 校验通过、但**不物化条目**的布局信息。`parse` 与 `load_mmap` 都需要它：
/// 前者据此建 `OpDict`，后者只需要这三个数字（mmap 路径不再付物化 7 万条 `String` 的钱）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Validated {
    pub count: usize,
    pub pinyin_total: usize,
    pub max_freq: u32,
    pub flags: u8,
    pub word_end: usize,
    pub word_index: Option<usize>,
    pub assoc: Option<AssocView>,
    /// v2 紧凑布局；v1 为 None。
    pub compact: Option<CompactLayout>,
    /// v3 去偏移紧凑布局（非拼音码表）；其余为 None。
    pub packed: Option<PackedLayout>,
}

/// 解析并完整校验 .opid v1。
///
/// 校验逻辑**只有这一份**（`validate`）：`parse` = 校验 + 物化，`load_mmap` = 只校验。
/// 两份校验必然漂移，故行循环在 `validate` 里跑两遍（第一遍定 pinyin_total，第二遍逐条检查），
/// 不物化任何 `String`。
pub fn validate(data: &[u8]) -> Result<Validated, FormatError> {
    if data.len() < HEADER_LEN + TRAILER_LEN {
        return Err(FormatError::Truncated);
    }
    if &data[0..4] != MAGIC {
        return Err(FormatError::BadMagic);
    }
    let version = u16::from_le_bytes(data[4..6].try_into().unwrap());
    if version == crate::format_compact::VERSION2 {
        return crate::format_compact::validate_v2(data);
    }
    if version == crate::format_packed::VERSION3 {
        return crate::format_packed::validate_v3(data);
    }
    if version != VERSION {
        return Err(FormatError::BadVersion(version));
    }
    let flags = data[6];
    if flags & !0b11 != 0 {
        return Err(FormatError::BadFlags(flags & !0b11));
    }
    let tail = data.len() - TRAILER_LEN;
    let expected = u64::from_le_bytes(data[tail..].try_into().unwrap());
    let actual = fnv1a64(&data[HEADER_LEN..tail]);
    if expected != actual {
        return Err(FormatError::ChecksumMismatch { expected, actual });
    }
    let count = u32::from_le_bytes(data[7..11].try_into().unwrap()) as usize;
    // count 来自文件，而 32 位 target（armeabi-v7a 在出货）上 usize 与 u32 同宽，
    // `count * ENTRY_LEN` 会回绕并绕过下面的 table_end 检查，随后在
    // Vec::with_capacity / 切片处 panic —— 契约是「坏文件 → Err」。全部改 checked。
    let table_end = count
        .checked_mul(ENTRY_LEN)
        .and_then(|n| n.checked_add(HEADER_LEN))
        .ok_or(FormatError::Truncated)?;
    if table_end > tail {
        return Err(FormatError::Truncated);
    }
    let pinyin_start = table_end;
    // 第一遍：pinyin_total = 各条 pinyin 终点最大值（word blob 紧随其后），顺带取 max_freq。
    // po + pl 同样可回绕（po=0xFFFFFFFF、pl=255 → 254），会让越界的 pinyin
    // 切片落回合法范围，从而「接受」一个数据错位的文件、击败 BadOffsets 校验。
    let mut pinyin_total = 0usize;
    let mut max_freq = 0u32;
    for i in 0..count {
        let rec = HEADER_LEN + i * ENTRY_LEN;
        let row = &data[rec..rec + ENTRY_LEN];
        let po = u32::from_le_bytes(row[0..4].try_into().unwrap()) as usize;
        let pl = row[4] as usize;
        pinyin_total = pinyin_total.max(po.checked_add(pl).ok_or(FormatError::BadOffsets)?);
        max_freq = max_freq.max(u32::from_le_bytes(row[10..14].try_into().unwrap()));
    }
    let word_start = pinyin_start
        .checked_add(pinyin_total)
        .ok_or(FormatError::BadOffsets)?;
    if word_start > tail {
        return Err(FormatError::BadOffsets);
    }
    let tail_info = crate::format_assoc::parse_tail(data, count, word_start, tail)?;
    let word_total = tail_info
        .word_end
        .checked_sub(word_start)
        .ok_or(FormatError::BadOffsets)?;
    // 第二遍：逐条边界 / UTF-8 / 有序性。检查顺序与旧版单遍实现逐字一致
    // （错得早的变体仍然先被报出），`prev` 借切片而非 String，避免校验期分配。
    let mut prev: Option<&str> = None;
    for i in 0..count {
        let rec = HEADER_LEN + i * ENTRY_LEN;
        let row = &data[rec..rec + ENTRY_LEN];
        let po = u32::from_le_bytes(row[0..4].try_into().unwrap()) as usize;
        let pl = row[4] as usize;
        let wo = u32::from_le_bytes(row[5..9].try_into().unwrap()) as usize;
        let wl = row[9] as usize;
        // pinyin 侧越界由 word_start > tail 推导捕获，这里只需非零与 word 侧边界。
        // wo + wl 同样 checked：回绕会让越界切片落回合法范围（同 pinyin 侧）。
        let w_end = wo.checked_add(wl).ok_or(FormatError::BadOffsets)?;
        if pl == 0 || wl == 0 || w_end > word_total {
            return Err(FormatError::BadOffsets);
        }
        let pinyin = std::str::from_utf8(&data[pinyin_start + po..pinyin_start + po + pl])
            .map_err(|_| FormatError::BadOffsets)?;
        // 词库拼音键必须是 ASCII：`scheme::matches_segmented` 按字节切段（分词键），
        // 非 ASCII 拼音会在多字节字符中间切开 panic。坏文件 → Err 是格式契约。
        if !pinyin.is_ascii() {
            return Err(FormatError::BadOffsets);
        }
        std::str::from_utf8(&data[word_start + wo..word_start + wo + wl])
            .map_err(|_| FormatError::BadOffsets)?;
        if let Some(p) = prev
            && p.as_bytes() > pinyin.as_bytes()
        {
            return Err(FormatError::Unsorted);
        }
        prev = Some(pinyin);
    }
    // word index 的读取端按词字节序做二分（loader_word_index.rs）；只校验下标范围不够
    // —— 乱序索引会让前缀查询静默漏结果，这里核一遍有序性。
    if let Some(index_start) = tail_info.word_index {
        let mut prev_word: Option<&[u8]> = None;
        for i in 0..count {
            let off = index_start + i * 4;
            let idx = u32::from_le_bytes(data[off..off + 4].try_into().unwrap()) as usize;
            let rec = HEADER_LEN + idx * ENTRY_LEN;
            let row = &data[rec..rec + ENTRY_LEN];
            let wo = u32::from_le_bytes(row[5..9].try_into().unwrap()) as usize;
            let wl = row[9] as usize;
            let word = &data[word_start + wo..word_start + wo + wl];
            if let Some(prev) = prev_word
                && prev > word
            {
                return Err(FormatError::Unsorted);
            }
            prev_word = Some(word);
        }
    }
    Ok(Validated {
        count,
        pinyin_total,
        max_freq,
        flags,
        word_end: tail_info.word_end,
        word_index: tail_info.word_index,
        assoc: tail_info.assoc,
        compact: None,
        packed: None,
    })
}

/// 校验 + 物化全部条目（opi-tools 与测试用；加载路径走 `validate`）。
pub fn parse(data: &[u8]) -> Result<OpDict, FormatError> {
    if data.len() >= 6
        && &data[0..4] == MAGIC
        && u16::from_le_bytes(data[4..6].try_into().unwrap()) == crate::format_compact::VERSION2
    {
        return crate::format_compact::parse_v2(data);
    }
    if data.len() >= 6
        && &data[0..4] == MAGIC
        && u16::from_le_bytes(data[4..6].try_into().unwrap()) == crate::format_packed::VERSION3
    {
        return crate::format_packed::parse_v3(data);
    }
    let v = validate(data)?;
    let pinyin_start = HEADER_LEN + v.count * ENTRY_LEN;
    let word_start = pinyin_start + v.pinyin_total;
    let mut entries = Vec::with_capacity(v.count);
    for i in 0..v.count {
        let rec = HEADER_LEN + i * ENTRY_LEN;
        let row = &data[rec..rec + ENTRY_LEN];
        let po = u32::from_le_bytes(row[0..4].try_into().unwrap()) as usize;
        let pl = row[4] as usize;
        let wo = u32::from_le_bytes(row[5..9].try_into().unwrap()) as usize;
        let wl = row[9] as usize;
        let freq = u32::from_le_bytes(row[10..14].try_into().unwrap());
        entries.push(RawEntry {
            pinyin: std::str::from_utf8(&data[pinyin_start + po..pinyin_start + po + pl])
                .expect("validate 已校验 UTF-8")
                .to_string(),
            word: std::str::from_utf8(&data[word_start + wo..word_start + wo + wl])
                .expect("validate 已校验 UTF-8")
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
    use super::*;

    fn sample() -> OpDict {
        OpDict {
            entries: vec![
                RawEntry {
                    pinyin: "hao".into(),
                    word: "好".into(),
                    freq: 5000,
                },
                RawEntry {
                    pinyin: "hao".into(),
                    word: "号".into(),
                    freq: 1200,
                },
                RawEntry {
                    pinyin: "xiao".into(),
                    word: "笑".into(),
                    freq: 3000,
                },
            ],
            // pinyin blob = "hao"(3) + "hao"(3) + "xiao"(4) = 10 字节
            pinyin_total: 10,
        }
    }

    #[test]
    fn layout_byte_by_byte() {
        let bytes = serialize(&sample());
        assert_eq!(&bytes[0..4], b"OPID");
        assert_eq!(u16::from_le_bytes(bytes[4..6].try_into().unwrap()), 1);
        assert_eq!(bytes[6], 0);
        assert_eq!(u32::from_le_bytes(bytes[7..11].try_into().unwrap()), 3);
        // 第一条记录：hao/好/5000
        assert_eq!(u32::from_le_bytes(bytes[11..15].try_into().unwrap()), 0); // pinyin_blob_off
        assert_eq!(bytes[15], 3); // pinyin_len
        assert_eq!(u32::from_le_bytes(bytes[16..20].try_into().unwrap()), 0); // word_blob_off
        assert_eq!(bytes[20], 3); // word_len
        assert_eq!(u32::from_le_bytes(bytes[21..25].try_into().unwrap()), 5000);
        // pinyin blob 紧跟 entries 表（11 + 3*14 = 53）
        assert_eq!(&bytes[53..56], b"hao");
        assert_eq!(&bytes[56..59], b"hao");
        assert_eq!(&bytes[59..63], b"xiao");
        // trailer 校验和覆盖 [11, len-8)
        let expected = crate::checksum::fnv1a64(&bytes[11..bytes.len() - 8]);
        assert_eq!(
            u64::from_le_bytes(bytes[bytes.len() - 8..].try_into().unwrap()),
            expected
        );
    }

    #[test]
    fn roundtrip_restores_entries_sorted() {
        let parsed = parse(&serialize(&sample())).unwrap();
        assert_eq!(parsed.entries.len(), 3);
        assert_eq!(parsed.entries[0].word, "好");
        assert_eq!(parsed.entries[1].word, "号");
        assert_eq!(parsed.entries[2].word, "笑");
        assert_eq!(parsed.entries[2].freq, 3000);
        assert_eq!(parsed.pinyin_total, 10);
    }

    #[test]
    fn empty_dict_roundtrips() {
        let d = OpDict {
            entries: vec![],
            pinyin_total: 0,
        };
        let parsed = parse(&serialize(&d)).unwrap();
        assert!(parsed.entries.is_empty());
        assert_eq!(parsed.pinyin_total, 0);
    }

    /// `serialize` 是 pub：空 pinyin / 空 word 会造出 `parse` 自己拒收（`BadOffsets`）的文件。
    /// 编译管线已在边界挡掉空列（`compiler.rs`），故这是不变式的**显式**拒绝 ——
    /// 宁可炸在写文件之前，也不要产出一个解不开的词库。
    #[test]
    #[should_panic(expected = "pinyin 为空")]
    fn serialize_rejects_empty_pinyin() {
        serialize(&OpDict {
            entries: vec![RawEntry {
                pinyin: String::new(),
                word: "好".into(),
                freq: 1,
            }],
            pinyin_total: 0,
        });
    }

    #[test]
    #[should_panic(expected = "word 为空")]
    fn serialize_rejects_empty_word() {
        serialize(&OpDict {
            entries: vec![RawEntry {
                pinyin: "hao".into(),
                word: String::new(),
                freq: 1,
            }],
            pinyin_total: 3,
        });
    }

    #[test]
    fn bad_magic_rejected() {
        let mut bytes = serialize(&sample());
        bytes[0] = b'X';
        assert_eq!(parse(&bytes).unwrap_err(), FormatError::BadMagic);
    }

    #[test]
    fn bad_version_rejected() {
        let mut bytes = serialize(&sample());
        bytes[4] = 4;
        assert_eq!(parse(&bytes).unwrap_err(), FormatError::BadVersion(4));
    }

    #[test]
    fn truncated_rejected() {
        let bytes = serialize(&sample());
        assert_eq!(parse(&bytes[..10]).unwrap_err(), FormatError::Truncated);
    }

    #[test]
    fn payload_corruption_detected() {
        let mut bytes = serialize(&sample());
        bytes[20] ^= 0xFF;
        assert!(matches!(
            parse(&bytes),
            Err(FormatError::ChecksumMismatch { .. })
        ));
    }

    #[test]
    fn checksummed_but_unsorted_rejected() {
        // 交换第 0 与第 2 条记录（hao ↔ xiao）并重算校验和，格式仍应拒绝无序表
        let mut bytes = serialize(&sample());
        for i in 0..ENTRY_LEN {
            bytes.swap(11 + i, 11 + 2 * ENTRY_LEN + i);
        }
        let sum = crate::checksum::fnv1a64(&bytes[11..bytes.len() - 8]);
        let tail = bytes.len() - TRAILER_LEN;
        bytes[tail..].copy_from_slice(&sum.to_le_bytes());
        assert_eq!(parse(&bytes).unwrap_err(), FormatError::Unsorted);
    }

    #[test]
    fn out_of_bounds_offset_rejected() {
        let mut bytes = serialize(&sample());
        bytes[11] = 0xFF; // 第一条 pinyin_blob_off 越界（校验和重算后仍应被拒绝）
        let sum = crate::checksum::fnv1a64(&bytes[11..bytes.len() - 8]);
        let tail = bytes.len() - TRAILER_LEN;
        bytes[tail..].copy_from_slice(&sum.to_le_bytes());
        assert_eq!(parse(&bytes).unwrap_err(), FormatError::BadOffsets);
    }

    /// 非 ASCII 拼音（等长替换 "ni" → "é"）必须被 validate 拒绝：分词匹配按字节切段，
    /// 放过去会在多字节字符中间切开 panic。
    #[test]
    fn non_ascii_pinyin_rejected() {
        let mut bytes = serialize(&OpDict {
            entries: vec![RawEntry {
                pinyin: "ni".into(),
                word: "你".into(),
                freq: 1,
            }],
            pinyin_total: 2,
        });
        let pos = HEADER_LEN + ENTRY_LEN; // 单条：pinyin blob 紧随 11+14 字节表
        assert_eq!(&bytes[pos..pos + 2], b"ni");
        bytes[pos] = 0xC3; // 'é' 的 UTF-8 两字节
        bytes[pos + 1] = 0xA9;
        let sum = crate::checksum::fnv1a64(&bytes[HEADER_LEN..bytes.len() - TRAILER_LEN]);
        let tail = bytes.len() - TRAILER_LEN;
        bytes[tail..].copy_from_slice(&sum.to_le_bytes());
        assert_eq!(parse(&bytes).unwrap_err(), FormatError::BadOffsets);
    }
}
