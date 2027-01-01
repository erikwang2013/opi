// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

use super::*;
use crate::format::{self, OpDict, RawEntry, TRAILER_LEN, parse, serialize, validate};
use crate::format_assoc::{AssocRow, serialize_with_extras};
use crate::loader::load_bytes;
use crate::serialize_compact;
use engine_core::dictionary::Dictionary;

fn sample() -> OpDict {
    let mut entries = vec![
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
        RawEntry {
            pinyin: "renmin".into(),
            word: "人民".into(),
            freq: 4000,
        },
        RawEntry {
            pinyin: "renminzhengfu".into(),
            word: "人民政府".into(),
            freq: 3500,
        },
        RawEntry {
            pinyin: "beijingshi".into(),
            word: "北京市".into(),
            freq: 4500,
        },
        RawEntry {
            pinyin: "beijingshirenminzhengfu".into(),
            word: "北京市人民政府".into(),
            freq: 3300,
        },
        RawEntry {
            pinyin: "abandon".into(),
            word: "abandon".into(),
            freq: 9000,
        },
        RawEntry {
            pinyin: "abandoned".into(),
            word: "abandoned".into(),
            freq: 8000,
        },
    ];
    entries.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    let pinyin_total = entries.iter().map(|e| e.pinyin.len()).sum();
    OpDict {
        entries,
        pinyin_total,
    }
}

#[test]
fn compact_roundtrip_is_lossless_and_sorted() {
    let d = sample();
    let bytes = serialize_compact(&d, false, &[]);
    assert_eq!(&bytes[0..4], b"OPID");
    assert_eq!(u16::from_le_bytes([bytes[4], bytes[5]]), VERSION2);
    let v = validate(&bytes).expect("v2 校验");
    assert!(v.compact.is_some());
    assert_eq!(v.count, d.entries.len());
    let parsed = parse(&bytes).expect("v2 parse");
    let mut expected = d.entries.clone();
    expected.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    assert_eq!(parsed.entries, expected);
}

#[test]
fn compact_queries_match_v1_semantics() {
    let d = sample();
    let v1 = load_bytes(serialize(&d)).unwrap();
    let v2 = load_bytes(serialize_compact(&d, false, &[])).unwrap();
    for key in [
        "hao",
        "xiao",
        "renmin",
        "renminzhengfu",
        "beijingshi",
        "abandon",
        "abandoned",
    ] {
        let a = v1.query(key, 10);
        let b = v2.query(key, 10);
        assert_eq!(
            a.iter()
                .map(|e| (&e.word, e.freq, e.pinyin_len))
                .collect::<Vec<_>>(),
            b.iter()
                .map(|e| (&e.word, e.freq, e.pinyin_len))
                .collect::<Vec<_>>(),
            "query {key}"
        );
    }
    for prefix in ["b", "beijing", "ren", "a"] {
        let a = v1.query_prefix_top(prefix, 3);
        let b = v2.query_prefix_top(prefix, 3);
        assert_eq!(a, b, "prefix {prefix}");
    }
}

#[test]
fn compact_supports_word_index_and_assoc() {
    let d = sample();
    let rows = vec![
        AssocRow {
            root: "人民".into(),
            suffix: "政府".into(),
            rank: 10,
        },
        AssocRow {
            root: "北京".into(),
            suffix: "大学".into(),
            rank: 20,
        },
    ];
    let plain = load_bytes(serialize_compact(&d, false, &[])).unwrap();
    assert!(plain.words_with_prefix("人民").is_empty());
    assert!(plain.association_suffixes("人民").is_empty());

    let bytes = serialize_compact(&d, true, &rows);
    let v = validate(&bytes).expect("带尾部 v2 校验");
    assert_eq!(v.flags, 0b11);
    let got = load_bytes(bytes).unwrap();
    assert_eq!(
        got.words_with_prefix("人民"),
        vec![("人民".to_string(), 4000), ("人民政府".to_string(), 3500)]
    );
    assert_eq!(
        got.words_with_prefix("北京"),
        vec![
            ("北京市".to_string(), 4500),
            ("北京市人民政府".to_string(), 3300),
        ]
    );
    assert_eq!(
        got.association_suffixes("北京"),
        vec![("大学".to_string(), 20)]
    );
}

#[test]
fn compact_is_smaller_than_v1_on_repetitive_entries() {
    let mut entries = Vec::new();
    let places = [
        ("北京", "beijing"),
        ("上海", "shanghai"),
        ("广州", "guangzhou"),
        ("深圳", "shenzhen"),
        ("杭州", "hangzhou"),
        ("南京", "nanjing"),
        ("武汉", "wuhan"),
        ("成都", "chengdu"),
        ("西安", "xian"),
        ("重庆", "chongqing"),
        ("天津", "tianjin"),
        ("苏州", "suzhou"),
        ("长沙", "changsha"),
        ("郑州", "zhengzhou"),
        ("济南", "jinan"),
        ("青岛", "qingdao"),
        ("沈阳", "shenyang"),
        ("大连", "dalian"),
        ("厦门", "xiamen"),
        ("福州", "fuzhou"),
    ];
    let agencies = [
        ("人民政府", "renminzhengfu"),
        ("公安局", "gonganju"),
        ("人民法院", "renminfayuan"),
        ("人民检察院", "renminjianchayuan"),
        ("教育局", "jiaoyuju"),
        ("财政局", "caizhengju"),
        ("税务局", "shuiwuju"),
        ("人民医院", "renminyiyuan"),
    ];
    let mut freq = 100000u32;
    for (w, py) in &places {
        for (aw, apy) in &agencies {
            freq -= 1;
            entries.push(RawEntry {
                pinyin: format!("{py}{apy}"),
                word: format!("{w}{aw}"),
                freq,
            });
        }
    }
    entries.sort_by(|a, b| a.pinyin.as_bytes().cmp(b.pinyin.as_bytes()));
    let total = entries.iter().map(|e| e.pinyin.len()).sum();
    let d = OpDict {
        entries,
        pinyin_total: total,
    };
    let v1 = serialize_with_extras(&d, false, &[]).len();
    let v2 = serialize_compact(&d, false, &[]).len();
    assert!(v2 < v1, "v2 {v2} 应小于 v1 {v1}");
}

#[test]
fn compact_rejects_corruption_truncation_and_unsorted() {
    let d = sample();
    let bytes = serialize_compact(&d, false, &[]);
    assert_eq!(parse(&bytes[..10]).unwrap_err(), FormatError::Truncated);

    let mut bad = bytes.clone();
    let tail = bad.len() - TRAILER_LEN;
    bad[tail - 1] ^= 0xFF;
    assert!(matches!(
        parse(&bad),
        Err(FormatError::ChecksumMismatch { .. })
    ));

    // 交换前两条 entry 在 token 流里的整词 token，解码后拼音乱序 → Unsorted。
    let mut b = serialize_compact(&sample(), false, &[]);
    let v = validate(&b).unwrap();
    let layout = v.compact.unwrap();
    let t0 = layout.token_stream_start;
    let (x, y) = (b[t0], b[t0 + 2]);
    b[t0] = y;
    b[t0 + 2] = x;
    let (x, y) = (b[t0 + 1], b[t0 + 3]);
    b[t0 + 1] = y;
    b[t0 + 3] = x;
    let tail = b.len() - TRAILER_LEN;
    let sum = crate::checksum::fnv1a64(&b[4..tail]);
    b[tail..].copy_from_slice(&sum.to_le_bytes());
    let err = parse(&b).unwrap_err();
    assert!(
        matches!(err, FormatError::Unsorted | FormatError::BadOffsets),
        "错乱条目必须拒收，实得 {err:?}"
    );
}

#[test]
fn compact_empty_dict_roundtrips() {
    let bytes = serialize_compact(
        &OpDict {
            entries: vec![],
            pinyin_total: 0,
        },
        false,
        &[],
    );
    let v = validate(&bytes).expect("空 v2");
    assert_eq!(v.count, 0);
    assert_eq!(v.compact.unwrap().token_count, 0);
    let parsed = parse(&bytes).unwrap();
    assert!(parsed.entries.is_empty());
    assert_eq!(v.flags, 0);
    let _ = format::validate;
}
