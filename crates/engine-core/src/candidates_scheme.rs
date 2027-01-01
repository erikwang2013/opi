// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! **按键类展开一族**（9/14 键方案）—— 2026-10-12 从 `candidates.rs` 拆出（当初为
//! 500 行门禁；拆分先例与 `engine_punct.rs` / `engine_readings.rs` 同套，语义一字未动）。
//! 同日该拆分随「上文拼接」一并被裁决撤除**行为**，但**文件拆分保留**（删了它
//! `candidates.rs` 会重新越线）。
//!
//! 为什么它值得单独一个文件：这条路**表达不成前缀查询**（「64」不是任何键的前缀），
//! 与全键盘路的数据来源、算法形状都不同（见 [`rank_and_pick_scheme`] 的长头注）。
//! 对外路径不变：`candidates.rs` 里 `pub use` 回来，调用方仍写
//! `candidates::rank_and_pick_scheme`。

use crate::candidates::{Candidate, CandidateKind, rank_score};
use crate::candidates_tiers_impl as tiers;
use crate::candidates_tiers_impl::Meta;
use crate::dictionary::{Dictionary, SCHEME_MATCH_CAP};
use crate::learner::Learner;

/// **按键类展开**（9/14 键方案，2026-10-09）：`input` 是一串按键符号，按
/// [`crate::scheme::Scheme::matches`] 的类前缀语义匹配词库键。
///
/// 为什么另起一条路而不是塞进 [`rank_and_pick_with`]：这条匹配**表达不成前缀
/// 查询**（「64」不是任何键的前缀），只能全量遍历词库逐键比对
/// （`Dictionary::visit_entries`）—— 数据来源、算法形状都不同，硬合并会把两条
/// 路都读不懂。打分/去重/截断规则与全键盘**逐字相同**（exact 加成按「键长相等」
/// 判，与 pinyin_len == 输入长度同义），保证两套键盘的候选行为一致；整串无命中时
/// 还有 26 键同一条**回退**（2026-10-10 扩到 9 键：`644269` → 你好一族）。
/// 返回 `(候选, 逐条读音)`：`readings[i]` = `cands[i]` 的词典拼音（截断后同序，
/// 两串等长）。9 键的缓冲是数字串，界面上要显示「拼音读数」时靠它 ——
/// `display_buffer` 取第一条（主流输入法 9 键候选栏左侧那格同款），
/// `candidate_readings` 读同一份缓存并按读音**去重保序**（2026-10-12 用户裁决
/// 「左列去重」；逐条对应只到本函数返回值与引擎内部缓存为止，不再是出口契约）。
/// 没有候选时两条都为空。14 键同路返回；它的缓冲是**按键符号**（`b` = n/b），
/// 显示层同样取读数（2026-10-27 起，见 `display_buffer`）。
// 9 个参数（7 个 + `prefer_simplified` + `tail_guess`）踩了 clippy 的默认上限。**有意放行**：
// 这两个开关必须在**本函数内部的截断之前**生效（截断后再分区 = 被截掉的简体候选回不来），
// 所以只能从参数进来；而把它们收进 struct 会牵动唯一调用方之外的测试与全键盘那条路
// （`RankOptions` 已有三个开关，两条路的开关面并不相同 —— 合并要另立一次裁决）。
// `tail_guess` 的唯一「关」的调用方是收尾探针（`engine_segment::digit_tail_to_keep`）：
// 它问的是「这条尾巴在**严格档**下有没有候选」，宽松档必须被排除，否则 2026-10-15 那条
// 「长死尾巴不留」的裁决会被本档悄悄废掉（详见 `tail_guess` 的注记）。
#[allow(clippy::too_many_arguments)]
pub fn rank_and_pick_scheme<D: Dictionary + ?Sized>(
    dict: &D,
    learner: &Learner,
    input: &str,
    limit: usize,
    boost: u64,
    scheme: crate::scheme::Scheme,
    pin: Option<&str>,
    prefer_simplified: bool,
    tail_guess: bool,
) -> (Vec<Candidate>, Vec<String>) {
    if input.is_empty() || limit == 0 {
        return (Vec::new(), Vec::new());
    }
    let exact_bonus = boost / 2;
    // 一趟扫描 = 一个输入串的整档（读音随条目一起暂存：pinyin 的生命周期出不了
    // visit_entries 的回调）。两趟（回退态）共用这一份。
    // 每条 =（候选，逐条读音，分档元数据）—— 三样必须**一起搬**（分档只换次序，
    // 候选↔读音的配对不能散；元数据出了本函数就没有了）。`None` = 非主查询条目。
    let scan = |input: &str| -> Vec<(Candidate, String, Option<Meta>)> {
        let input_len = input.len();
        // 按键类匹配走 `Dictionary::scheme_entries`（区间枚举 + 静态词频 top-N 截断）——
        // 2026-10-11 移动端实测：此前是全表逐条 `matches`，936k 条下单键 268ms（桌面
        // release），手机端每键秒级。pin 过滤（左列点一行拼音）= **读音恰等**，
        // 2026-10-16 裁决；语义与 `dictionary.rs::scheme_entries_scan` 同源。
        dict.scheme_entries(input, scheme, pin, SCHEME_MATCH_CAP)
            .into_iter()
            .map(|(e, pinyin)| {
                let exact = pinyin.len() == input_len;
                // 一次查找同时喂分档与分数（9 键首击 2048 条，两次 BTreeMap 查找是白付）。
                let user = learner.freq_of(&e.word);
                let meta = Meta {
                    pinyin_len: pinyin.len(),
                    exact,
                    // 同全键盘：学过的排第 0 档（见 `candidates_tiers.rs` 头注）。
                    learned: user > 0,
                    tail: false,
                };
                let score = rank_score(e.freq, user, boost).saturating_add(if exact {
                    exact_bonus
                } else {
                    0
                });
                (
                    Candidate {
                        text: e.word,
                        kind: CandidateKind::Hanzi,
                        score,
                    },
                    pinyin,
                    Some(meta),
                )
            })
            .collect()
    };
    let mut merged = scan(input);
    // ── 多音字补读音（2026-10-15「单独打『么』没有候选」那一类）────────────────
    // 9/14 键的缓冲是按键串，走 `hits_for`（按音节建的 `hits` 查不到按键串）。
    // 精确性按**键长相等**判 —— 与全键盘那条路同义（本文件头注的既有契约）；
    // 表里只有词库真缺的条目 ⇒ 去重交给下面的 `seen`。
    let dict_max = dict.max_freq(); // 量纲判据 + 缩放（见 `polyphone.rs`）
    // 钉读音时补读音条目的放行名单：**缺的读音恰是钉住那个**才进（`hits(pin)` 的成员，
    // 2026-10-16 裁决「读音恰等」的一部分）—— 钉 `me` 时 `那`（缺的读音是 ne）出局、
    // `幺/末`（缺的读音恰是 me）保留，都靠这条。多音节钉（如 `ni'hao`）不在表里 ⇒ 全不出。
    let pin_hits = pin.map(crate::polyphone::hits);
    let add_polyphone = |merged: &mut Vec<(Candidate, String, Option<Meta>)>, query: &str| {
        let query_len = query.len();
        for (word, freq, plen, reading) in crate::polyphone::hits_for(scheme, query)
            .iter()
            .filter(|_| crate::polyphone::applies(dict_max))
        {
            if let Some(hits) = pin_hits
                && !hits.iter().any(|(ch, _)| ch == word)
            {
                continue;
            }
            let exact = *plen == query_len;
            let user = learner.freq_of(word);
            let freq = crate::polyphone::scaled_freq(*freq, dict_max);
            merged.push((
                Candidate {
                    text: (*word).to_string(),
                    kind: CandidateKind::Hanzi,
                    score: rank_score(freq, user, boost).saturating_add(if exact {
                        exact_bonus
                    } else {
                        0
                    }),
                },
                // 读数取**这条补读音自己的拼音**（2026-10-27 订正）：此前写输入键序，
                // 9 键左列会多出一行 `6'3` 这种数字串（用户报障「打 ne 显示 63」）。
                // 钉住时仍报钉住读音：放行名单已保证它就是这一条。
                pin.unwrap_or(*reading).to_string(),
                Some(Meta {
                    pinyin_len: *plen,
                    exact,
                    learned: user > 0,
                    tail: false,
                }),
            ));
        }
    };
    add_polyphone(&mut merged, input);
    // ── 数字空间回退（2026-10-10 扩到 9 键）：整串**没有精确命中**时改扫第一个音节
    // （第一个字）的整档（判定唯一实现 `scheme::scheme_fallback_len`；命中态非空 ⇒
    // 一行不重，重扫深度 ≤ 1）。
    // ⚠️ 判据在**补读音之后**算（与全键盘那条路同姿态）：`Meta.exact` 只对精确条目
    // 为真 —— **前缀扩展不算**（2026-10-18 用户报障：`64426` 命中 `nihao...` 长词时
    // `merged` 非空，旧判据 `merged.is_empty()` 把逐字确认挡住了）。
    // `tail` = 严格档**读不出来**的那一段余键（宽松兜底档的输入，见 `tail_guess`）：
    // 整串精确命中 / 组合命中 ⇒ 空串（本档一行不做）；回退吃了第一个音节 ⇒ 余键；
    // 连回退都没落点 ⇒ 整串。
    let exact_hit = merged
        .iter()
        .any(|(_, _, meta)| meta.as_ref().is_some_and(|m| m.exact));
    // ── 多字组合（2026-10-23；9/14 键共用）──────────────────────────────────
    // 与全键盘 `composition::merge` 的差别只有一条（2026-10-27）：**不因「有精确
    // 命中」而停手**。9/14 键的「精确」只表示**键长相等**，同一个按键串常有多种
    // 同长度读音；拿它当闸门会把整句组合挡掉，用户看到的就是「匹配错误/不完整」。
    // 组合结果与精确词一起排序，由分数裁决（组合按段平均分，见 composition_scheme）；
    // 仍保留「更长的多字前缀词」闸门：那是更具体的直接匹配（同全键盘）。
    let long_prefix = merged.iter().any(|(c, p, meta)| {
        meta.as_ref().is_some_and(|m| m.pinyin_len > input.len())
            && c.text.chars().count() > 1
            && covers_full_syllables(p, input.len())
    });
    let composed = if pin.is_none()
        && !input.contains('\'')
        // 组合是「2 段、每段 ≥2 键、至少一个多音节段」：真库的多音节键通常最短
        // 5 键（`zhege`）⇒ ≥7 键；这里按 6 键早退留一档余量（防 3 键的 `nia`
        // 这类两音节键）。精确命中时按这条早退，保住命中态「主扫一趟」的延迟门禁
        // （2026-10-27 加精确命中组合后实测：`nihao` 会白扫 3 次）；无精确命中时
        // 维持既有口径（回退档的记账用例盯着它）。
        && (!exact_hit || input.len() >= 6)
        && !merged.iter().any(|(c, _, meta)| {
            meta.as_ref().is_some_and(|m| m.pinyin_len > input.len()) && c.text.chars().count() > 1
        }) {
        crate::composition_scheme::candidates(dict, learner, boost, scheme, input)
    } else {
        Vec::new()
    };
    let mut tail: &str = "";
    // `long_prefix`：输入是「≥3 个完整音节 + 更长词」的前缀（26 键
    // `segment_fallback` 判据 3b 的镜像）。此时整档**保留前缀扩展候选**，
    // 不许被首字回退替换 —— 否则 `shengrikuai` 只剩「生」，而 26 键给「生日快乐」。
    if !exact_hit && composed.is_empty() && !long_prefix {
        match crate::scheme::scheme_fallback_len(dict, input, scheme, pin) {
            // k == 整串：`scan` 的结果与上面那次逐字相同（2026-10-25 首击尖峰 ——
            // 单键 9 的 w/x/y/z 四段全扫一遍已够贵，重复扫把 9 键首击翻倍）。
            Some(k) if k < input.len() => {
                merged = scan(&input[..k]);
                add_polyphone(&mut merged, &input[..k]);
                tail = &input[k..];
            }
            Some(_) => {}
            None => tail = input,
        }
    }
    // 组合命中按「整串精确覆盖」并入（`Meta.exact` ⇒ 分档落词组档，pinyin_len ==
    // 输入键数）；读音是各段拼音的拼接 —— 9 键拼音行因此显示完整拼音（yan'chun'zheng）。
    for h in composed {
        merged.push((
            Candidate {
                text: h.text,
                kind: CandidateKind::Hanzi,
                score: h.score,
            },
            h.pinyin,
            Some(Meta {
                pinyin_len: input.len(),
                exact: true,
                learned: false,
                tail: false,
            }),
        ));
    }
    merged.sort_by(|a, b| b.0.score.cmp(&a.0.score).then(a.0.text.cmp(&b.0.text)));
    // 排序后借用文本去重：先算 keep 掩码再 retain，避免为每条候选克隆一个 String
    // （9/14 键整档可达 2048 条，这是每键都会走的热路径）。
    let keep: Vec<bool> = {
        let mut seen = std::collections::HashSet::with_capacity(merged.len());
        merged
            .iter()
            .map(|(c, _, _)| seen.insert(c.text.as_str()))
            .collect()
    };
    let mut next = 0usize;
    merged.retain(|_| {
        let keep = keep[next];
        next += 1;
        keep
    });
    // ── 宽松兜底档（用户裁决 2026-10-15「没匹配的用按钮上最前的开始匹配字、词」）────
    // 触发面：有尾巴（上面那三种情形）且调用方允许（收尾探针会关它）。
    if tail_guess && !tail.is_empty() {
        // 只借用当前候选文本，不把整档再克隆进展集合；尾档命中数很小，
        // 由 tail_guess_hits 内部用持有集合去重。
        let guess = {
            let existing: std::collections::HashSet<&str> =
                merged.iter().map(|(c, _, _)| c.text.as_str()).collect();
            tail_guess_hits(dict, learner, tail, scheme, boost, &existing)
        };
        if !guess.is_empty() {
            // 读数改写（**只在产出非空时**）：本次逐条读数统一成「前缀首条读音 + 尾字母」
            // —— 9 键拼音行因此把这条尾巴**显示出来**（`ni'g` / `ni'hao'w`），
            // 而不是像报障当时那样「后面还藏着东西但看不出来」。产出为空 ⇒ 一个字不改
            // （稀疏夹具的既有断言因此保绿）。
            // 2026-10-23：尾巴剩下的键由 `display_buffer` 按「键面首字母」补全（完整显示、
            // 不再用「·」）；这里仍只放最后一个字母，保持逐条读数（左列）的既有语义。
            let letter = tail
                .chars()
                .next_back()
                .and_then(|k| scheme.key_leading_letter(k));
            let mut reading = merged
                .first()
                .map(|(_, p, _)| p.clone())
                .unwrap_or_default();
            if let Some(l) = letter {
                reading.push(l);
            }
            merged.extend(guess);
            for (_, p, _) in merged.iter_mut() {
                *p = reading.clone();
            }
        }
    }
    // ── 候选三档（2026-10-14 用户裁决）────────────────────────────────────────
    // 与全键盘**同一条**（「两套键盘的候选行为一致」是本文件头注里的既有契约）：
    // 9/14 键的缓冲是按键串，读数就是它展开出的拼音，档位判据（精确 = 键长相等）
    // 与全键盘同义。`apply` 只换次序，三元组整体搬 ⇒ 候选↔读音的配对不散。
    // 简体优先（见参数注）：**截断之前**分区，且**必须先于分档** —— 两步都是按位稳定
    // 分区，跑在后面会把三档重排掉（理由与实测见 `candidates_tiers.rs` 头注）。
    // 成对分区（读音跟候选一起搬 —— 两者必须保持同序），档位线同全键盘路。
    if prefer_simplified {
        crate::trad_chars::demote_traditional_by(
            &mut merged,
            boost / 2,
            |(c, _, _)| c.score,
            |(c, _, _)| &c.text,
        );
    }
    merged = tiers::apply(merged);
    merged.truncate(limit);
    // 读音**逐条**带出（与候选同序、同一次排名）—— 调用方按需取首条或全量；
    // 分开再算一次 = 第二次全量扫描，别在调用链上再开这条路。
    merged.into_iter().map(|(c, p, _)| (c, p)).unzip()
}

/// `pinyin` 的前 `keys` 个字母是不是**若干个完整音节**（≥3 个、且切分拼回原串）。
///
/// 26 键 `segment_fallback` 判据 3b 的镜像：只有「输入恰好覆盖 ≥3 个完整音节、
/// 后面还有更长的词」才算「用户打的是一个长词的前缀」，此时不许首字回退。
/// 半截音节（`zhongguor` 的 `r`）与 1–2 音节输入不成立（逐字确认仍要能用）。
fn covers_full_syllables(pinyin: &str, keys: usize) -> bool {
    let Some(head) = pinyin.get(..keys) else {
        return false;
    };
    let segs = crate::pinyin::segment(head);
    segs.len() >= 3 && segs.iter().all(|s| crate::pinyin::is_syllable(s)) && segs.concat() == head
}

/// 前段（整段当一个音）出的**单字**上限。
const TAIL_CHARS: usize = 4;
/// 前段出的**词**上限。
const TAIL_WORDS: usize = 4;
/// 后段（逐键起音）每个键出的单字上限。
const TAIL_PER_KEY_CHARS: usize = 2;
/// 后段总上限。
const TAIL_KEY_CHARS_MAX: usize = 8;
/// 每次字母前缀查询的取回上限（兜底档不追求穷尽；与 26 键那条路的 `PREFIX_MATCH_CAP` 同量级）。
const TAIL_LETTER_CAP: usize = 256;

/// 宽松兜底档产物的元数据：`tail = true` 让它落进「词组之后、联想单字之前」那一档
/// （见 `Meta::tail` 的注记 —— 用户裁决 2026-10-16，实测判据在那边）。`pinyin_len` 按
/// 「一个字母的读音」记 1（本档不看它，只是别留个 0 冒充长度）。
fn tail_meta() -> Meta {
    Meta {
        pinyin_len: 1,
        exact: false,
        learned: false,
        tail: true,
    }
}

/// 三元组别名（与 `scan` 的产物同形）——直写会踩 clippy 的 `type_complexity`（同
/// `polyphone::DigitHit` 的先例）。
type TailHit = (Candidate, String, Option<Meta>);

/// **宽松兜底档**（用户裁决 2026-10-15；报障原文「输入 ni 后不停点 i 所在的按钮……再次
/// 输入其他拼音无反应，候选词显示无匹」+「没匹配的用按钮上最前的开始匹配字、词」）。
///
/// `tail` = 严格档读不出来的那段余键。**先段后键**两段（用户从三选一里拍板）：
/// 1. **前段**（整段当一个音）：取**最后一个**键的首字母 `L1`（9 键 `4`→`g`），一次前缀
///    查询后按最终分排、分两串：单字 ≤ [`TAIL_CHARS`]、词 ≤ [`TAIL_WORDS`]，**字在前词在后**；
/// 2. **后段**（逐键起音）：尾巴里每个键各取首字母出单字（每键 ≤ [`TAIL_PER_KEY_CHARS`]、
///    总 ≤ [`TAIL_KEY_CHARS_MAX`]）；**同字母只查一次**（连按同一个键是报障现场的常态）。
///
/// 产物带 `tail_meta()`（`tail = true` ⇒ 分档插在词组之后、联想单字之前，见 `Meta::tail`）；
/// 中间那格（读音）留空 —— 由调用方在**产出非空**时统一改写成「前缀首条读音 + 尾字母」
/// （见 `rank_and_pick_scheme` 那段），本函数不自己造读数。一律不吃 `exact_bonus`
/// —— 同「变体命中一律 exact=false」的硬纪律。
///
/// 任一键取不到类（`0`/`1`/字母混进缓冲）⇒ 空（整档不启用，与 `Scheme::matches` 同姿态）。
/// `seen` 与既有候选共用一份（前段字/前段词/后段字之间也不重复）。
fn tail_pool<'a, D: Dictionary + ?Sized>(
    cache: &'a mut std::collections::HashMap<char, Vec<Candidate>>,
    letter: char,
    dict: &D,
    learner: &Learner,
    boost: u64,
) -> &'a [Candidate] {
    cache
        .entry(letter)
        .or_insert_with(|| {
            let mut pool: Vec<Candidate> = dict
                .query_prefix_top(&letter.to_string(), TAIL_LETTER_CAP)
                .into_iter()
                .map(|e| {
                    let score = rank_score(e.freq, learner.freq_of(&e.word), boost);
                    Candidate {
                        text: e.word,
                        kind: CandidateKind::Hanzi,
                        score,
                    }
                })
                .collect();
            pool.sort_by(|a, b| b.score.cmp(&a.score).then(a.text.cmp(&b.text)));
            pool
        })
        .as_slice()
}

fn tail_guess_hits<D: Dictionary + ?Sized>(
    dict: &D,
    learner: &Learner,
    tail: &str,
    scheme: crate::scheme::Scheme,
    boost: u64,
    existing: &std::collections::HashSet<&str>,
) -> Vec<TailHit> {
    // 9/14 键同一条（2026-10-27 开 14 键）：14 键的键类首字母 == 键自身
    // （`'b' => ['b','n']` 的首字母是 `b`）⇒ 本档对它是「按键面字母起音」，
    // 与 9 键「按键面最前字母起音」同语义。用户报障「14 键匹配不完整」的
    // 兜底面因此与 9 键对齐。
    if !matches!(
        scheme,
        crate::scheme::Scheme::Nine | crate::scheme::Scheme::Fourteen
    ) {
        return Vec::new();
    }
    let heads: Option<Vec<char>> = tail.chars().map(|k| scheme.key_leading_letter(k)).collect();
    let Some(heads) = heads else {
        return Vec::new();
    };
    let Some(&l1) = heads.last() else {
        return Vec::new();
    };
    // 每个字母的**前缀池**（排好序，只查一次、按字母缓存）：连按同一个键是报障现场的
    // 常态，同一个字母不该查第二遍 —— 计数门禁按「每次抓取尾档 1 次查询」钉着
    // （`tests/fetch_counts.rs`）。池子两段共用：前段取字与词，后段从同一池里继续取字。
    let mut cache: std::collections::HashMap<char, Vec<Candidate>> =
        std::collections::HashMap::new();
    // 尾档产出很小；只对已产出的文本持有去重，不把整档候选克隆一遍。
    let mut added: std::collections::HashSet<String> = std::collections::HashSet::new();
    let mut out: Vec<TailHit> = Vec::new();
    // 前段（整段当一个音）：字 ≤ TAIL_CHARS、词 ≤ TAIL_WORDS，同一个池里分区、字在前词在后。
    let mut chars = 0usize;
    let mut words = 0usize;
    for c in tail_pool(&mut cache, l1, dict, learner, boost) {
        let single = c.text.chars().count() == 1;
        let (slot, cap) = if single {
            (&mut chars, TAIL_CHARS)
        } else {
            (&mut words, TAIL_WORDS)
        };
        if *slot >= cap || existing.contains(c.text.as_str()) || !added.insert(c.text.clone()) {
            continue;
        }
        *slot += 1;
        out.push((c.clone(), String::new(), Some(tail_meta())));
    }
    // 后段（逐键起音）：每个键各取首字母、从同一个池里继续取字（每键 ≤ TAIL_PER_KEY_CHARS、
    // 总 ≤ TAIL_KEY_CHARS_MAX）；existing + added 保证与前段不重。
    let mut per_key_total = 0usize;
    for &letter in &heads {
        if per_key_total >= TAIL_KEY_CHARS_MAX {
            break;
        }
        let mut taken = 0usize;
        for c in tail_pool(&mut cache, letter, dict, learner, boost) {
            if taken >= TAIL_PER_KEY_CHARS || per_key_total >= TAIL_KEY_CHARS_MAX {
                break;
            }
            if c.text.chars().count() != 1
                || existing.contains(c.text.as_str())
                || !added.insert(c.text.clone())
            {
                continue;
            }
            taken += 1;
            per_key_total += 1;
            out.push((c.clone(), String::new(), Some(tail_meta())));
        }
    }
    out
}
