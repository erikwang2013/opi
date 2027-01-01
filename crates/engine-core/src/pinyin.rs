// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

/// 全拼音节表。为保确定性排序，音节按字典序排列，查询用二分。
pub const SYLLABLES: &[&str] = &[
    "a", "ai", "an", "ang", "ao", "ba", "bai", "ban", "bang", "bao", "bei", "ben", "beng", "bi",
    "bian", "biao", "bie", "bin", "bing", "bo", "bu", "ca", "cai", "can", "cang", "cao", "ce",
    "cen", "ceng", "cha", "chai", "chan", "chang", "chao", "che", "chen", "cheng", "chi", "chong",
    "chou", "chu", "chua", "chuai", "chuan", "chuang", "chui", "chun", "chuo", "ci", "cong", "cou",
    "cu", "cuan", "cui", "cun", "cuo", "da", "dai", "dan", "dang", "dao", "de", "dei", "den",
    "deng", "di", "dia", "dian", "diao", "die", "ding", "diu", "dong", "dou", "du", "duan", "dui",
    "dun", "duo", "e", "ei", "en", "eng", "er", "fa", "fan", "fang", "fei", "fen", "feng", "fo",
    "fou", "fu", "ga", "gai", "gan", "gang", "gao", "ge", "gei", "gen", "geng", "gong", "gou",
    "gu", "gua", "guai", "guan", "guang", "gui", "gun", "guo", "ha", "hai", "han", "hang", "hao",
    "he", "hei", "hen", "heng", "hong", "hou", "hu", "hua", "huai", "huan", "huang", "hui", "hun",
    "huo", "ji", "jia", "jian", "jiang", "jiao", "jie", "jin", "jing", "jiong", "jiu", "ju",
    "juan", "jue", "jun", "ka", "kai", "kan", "kang", "kao", "ke", "kei", "ken", "keng", "kong",
    "kou", "ku", "kua", "kuai", "kuan", "kuang", "kui", "kun", "kuo", "la", "lai", "lan", "lang",
    "lao", "le", "lei", "leng", "li", "lia", "lian", "liang", "liao", "lie", "lin", "ling", "liu",
    "lo", "long", "lou", "lu", "luan", "lun", "luo", "lv", "lve", "ma", "mai", "man", "mang",
    "mao", "me", "mei", "men", "meng", "mi", "mian", "miao", "mie", "min", "ming", "miu", "mo",
    "mou", "mu", "na", "nai", "nan", "nang", "nao", "ne", "nei", "nen", "neng", "ni", "nian",
    "niang", "niao", "nie", "nin", "ning", "niu", "nong", "nou", "nu", "nuan", "nun", "nuo", "nv",
    "nve", "o", "ou", "pa", "pai", "pan", "pang", "pao", "pei", "pen", "peng", "pi", "pian",
    "piao", "pie", "pin", "ping", "po", "pou", "pu", "qi", "qia", "qian", "qiang", "qiao", "qie",
    "qin", "qing", "qiong", "qiu", "qu", "quan", "que", "qun", "ran", "rang", "rao", "re", "ren",
    "reng", "ri", "rong", "rou", "ru", "ruan", "rui", "run", "ruo", "sa", "sai", "san", "sang",
    "sao", "se", "sen", "seng", "sha", "shai", "shan", "shang", "shao", "she", "shei", "shen",
    "sheng", "shi", "shou", "shu", "shua", "shuai", "shuan", "shuang", "shui", "shun", "shuo",
    "si", "song", "sou", "su", "suan", "sui", "sun", "suo", "ta", "tai", "tan", "tang", "tao",
    "te", "teng", "ti", "tian", "tiao", "tie", "ting", "tong", "tou", "tu", "tuan", "tui", "tun",
    "tuo", "wa", "wai", "wan", "wang", "wei", "wen", "weng", "wo", "wu", "xi", "xia", "xian",
    "xiang", "xiao", "xie", "xin", "xing", "xiong", "xiu", "xu", "xuan", "xue", "xun", "ya", "yan",
    "yang", "yao", "ye", "yi", "yin", "ying", "yo", "yong", "you", "yu", "yuan", "yue", "yun",
    "za", "zai", "zan", "zang", "zao", "ze", "zei", "zen", "zeng", "zha", "zhai", "zhan", "zhang",
    "zhao", "zhe", "zhei", "zhen", "zheng", "zhi", "zhong", "zhou", "zhu", "zhua", "zhuai",
    "zhuan", "zhuang", "zhui", "zhun", "zhuo", "zi", "zong", "zou", "zu", "zuan", "zui", "zun",
    "zuo",
];

/// 断言音节表已按字典序排序（保护确定性）。
pub fn assert_sorted() {
    debug_assert!(SYLLABLES.windows(2).all(|w| w[0] < w[1]));
}

/// 判断 s 是否为合法音节前缀。
pub fn is_syllable_prefix(s: &str) -> bool {
    SYLLABLES
        .binary_search_by(|&cand| {
            if cand.starts_with(s) {
                std::cmp::Ordering::Equal
            } else {
                cand.as_bytes().cmp(s.as_bytes())
            }
        })
        .is_ok()
}

/// 判断 s 是否为**完整**合法音节。与 [`is_syllable_prefix`] 相对：`zh` 是前缀、不是音节。
/// 表已按字典序排序，二分即可。模糊音用它把 `shong` 这类非法产物挡在词库之外（fuzzy.rs）。
pub fn is_syllable(s: &str) -> bool {
    SYLLABLES.binary_search(&s).is_ok()
}

/// 在音节表里找长度为 `len` 且满足 `ok` 的音节。
/// 2026-10-26 从 `scheme_fallback_len` 抽出：只枚举 ~400 条音节，避免扫整段词库区间
/// （16 键长串原实现 7ms）。
pub(crate) fn find_syllable<F>(len: usize, mut ok: F) -> Option<&'static str>
where
    F: FnMut(&str) -> bool,
{
    SYLLABLES.iter().copied().find(|s| s.len() == len && ok(s))
}

/// 对输入的拼音串做最长匹配切分（贪婪，最大音节长 6）。
/// `'` 为硬分隔符，单字母未匹配时按单字母切。
pub fn segment(input: &str) -> Vec<String> {
    let mut result = Vec::new();
    let chars: Vec<char> = input.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        if chars[i] == '\'' {
            i += 1;
            continue;
        }
        let mut matched = None;
        let mut len = (chars.len() - i).min(6);
        while len >= 1 {
            let cand: String = chars[i..i + len].iter().collect();
            if is_syllable_prefix(&cand) {
                matched = Some(cand);
                break;
            }
            len -= 1;
        }
        match matched {
            Some(syl) => {
                i += syl.chars().count();
                result.push(syl);
            }
            None => {
                result.push(chars[i].to_string());
                i += 1;
            }
        }
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn syllables_sorted() {
        assert_sorted();
    }

    #[test]
    fn syllable_count_is_410() {
        assert_eq!(SYLLABLES.len(), 410);
    }

    #[test]
    fn longest_match_basic() {
        assert_eq!(segment("xian"), vec!["xian"]);
    }

    #[test]
    fn greedy_longest_chain() {
        assert_eq!(segment("shurufa"), vec!["shu", "ru", "fa"]);
    }

    #[test]
    fn apostrophe_is_hard_separator() {
        assert_eq!(segment("xi'an"), vec!["xi", "an"]);
        assert_eq!(segment("ni'hao"), vec!["ni", "hao"]);
    }

    #[test]
    fn single_letters_fallback() {
        assert_eq!(segment("abc"), vec!["a", "b", "c"]);
    }

    #[test]
    fn max_syllable_len_six() {
        assert_eq!(segment("zhuangzhuang"), vec!["zhuang", "zhuang"]);
    }

    #[test]
    fn prefix_checked() {
        assert!(is_syllable_prefix("zh"));
        assert!(!is_syllable_prefix("zx"));
    }

    /// 完整音节判定与前缀判定相对：前缀命中 ≠ 音节命中（`zh`、`zhongg` 都是前缀）。
    /// 表里每条都必须自反 —— 二分对 &str 的序必须与 `assert_sorted` 的 `<` 同源。
    #[test]
    fn is_syllable_is_exact() {
        assert!(SYLLABLES.iter().all(|s| is_syllable(s)));
        assert!(!is_syllable("zh"));
        assert!(!is_syllable("shong"));
        assert!(!is_syllable("zhongg"));
        assert!(!is_syllable(""));
        // 前缀命中 ≠ 音节命中：`zh`/`zhon` 都是前缀，都不是音节
        assert!(is_syllable_prefix("zh") && !is_syllable("zh"));
        assert!(is_syllable_prefix("zhon") && !is_syllable("zhon"));
        // 而 `shong` 连前缀都不是（表里没有以 shong 开头的音节）
        assert!(!is_syllable_prefix("shong"));
        assert!(is_syllable("zhong") && is_syllable_prefix("zhong"));
    }
}
