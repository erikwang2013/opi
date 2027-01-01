// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! engine-data：.opid 二进制词库的格式、校验与 mmap 加载（M2）。

pub mod checksum;
pub mod dict_text;
pub mod dictionary;
pub mod format;
pub mod format_assoc;
pub mod format_compact;
mod format_compact_encode;
pub mod format_packed;
mod format_packed_encode;
pub mod loader;
pub mod user_words;

pub use checksum::fnv1a64;
pub use dict_text::{Parsed, load_extra_dict, parse_report};
pub use dictionary::{fallback_dict, load_or_fallback};
pub use format::{FormatError, OpDict, RawEntry, Validated, parse, serialize, validate};
pub use format_assoc::{AssocRow, AssocView, serialize_with_extras};
pub use format_compact::CompactLayout;
pub use format_compact_encode::serialize_compact;
pub use format_packed::PackedLayout;
pub use format_packed_encode::serialize_packed;
pub use loader::{LoadError, MmapDictionary, load_bytes, load_mmap};
pub use user_words::{atomic_write, read_document};
// Dictionary trait 一并转发：opi-tools 的 verify 子命令（bin，不可用 dev-dep）需要
pub use engine_core::dictionary::Dictionary;
