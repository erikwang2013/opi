// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! v3 去偏移紧凑序列化（布局见 [`crate::format_packed`]）。

use crate::format::{MAGIC, OpDict};
use crate::format_packed::{ENTRY3_LEN, PACK_BLOCK, VERSION3};

pub fn serialize_packed(dict: &OpDict) -> Vec<u8> {
    let mut sorted: Vec<&crate::format::RawEntry> = dict.entries.iter().collect();
    sorted.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    for e in &sorted {
        assert!(!e.pinyin.is_empty(), "serialize: pinyin 为空");
        assert!(e.pinyin.is_ascii(), "serialize: pinyin 必须是 ASCII");
        assert!(!e.word.is_empty(), "serialize: word 为空");
        assert!(e.pinyin.len() <= 255, "serialize: pinyin > 255 bytes");
        assert!(e.word.len() <= 255, "serialize: word > 255 bytes");
    }
    let mut table = Vec::with_capacity(sorted.len() * ENTRY3_LEN);
    let mut blocks = Vec::with_capacity(sorted.len().div_ceil(PACK_BLOCK) * 8);
    let mut pinyin_blob = Vec::new();
    let mut word_blob = Vec::new();
    for (i, e) in sorted.iter().enumerate() {
        if i % PACK_BLOCK == 0 {
            blocks.extend_from_slice(&(pinyin_blob.len() as u32).to_le_bytes());
            blocks.extend_from_slice(&(word_blob.len() as u32).to_le_bytes());
        }
        table.push(e.pinyin.len() as u8);
        table.push(e.word.len() as u8);
        table.extend_from_slice(&e.freq.to_le_bytes());
        pinyin_blob.extend_from_slice(e.pinyin.as_bytes());
        word_blob.extend_from_slice(e.word.as_bytes());
    }
    let mut out = Vec::with_capacity(
        11 + table.len() + blocks.len() + pinyin_blob.len() + word_blob.len() + 8,
    );
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&VERSION3.to_le_bytes());
    out.push(0);
    out.extend_from_slice(&(sorted.len() as u32).to_le_bytes());
    out.extend_from_slice(&table);
    out.extend_from_slice(&blocks);
    out.extend_from_slice(&pinyin_blob);
    out.extend_from_slice(&word_blob);
    let sum = crate::checksum::fnv1a64(&out[11..]);
    out.extend_from_slice(&sum.to_le_bytes());
    out
}
