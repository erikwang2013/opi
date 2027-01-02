// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

use crate::candidates::{Candidate, DEFAULT_TOP_N};
use crate::composer::{Composer, KeyEffect, Mode};
use crate::dict_layers::LayeredDictionary;
use crate::dictionary::Dictionary;
use crate::engine_wubi_impl::{WubiMixedEntry, WubiReturnStyle, WubiStyle};
use crate::learner::{Learner, SelectionSource};
use crate::punctuation::Quotes;
use crate::scheme::Scheme;
use crate::symbols::SymbolEngine;

/// 引擎门面：输入法 UI 层（经 FFI）交互的唯一入口。
pub struct Engine {
    /// 主库 = 系统库 + 导入层（M3 2b，2026-10-14）。**具体类型**而非 `Box<dyn Dictionary>`：
    /// `set_extra_dicts` 要直接替换层集合，字段持具体类型就不必下转型、也不会层层嵌套。
    /// 层为空时全部方法直通 base（零分支开销之外的代价）；排序语义见 `dict_layers.rs` 头。
    /// pub(crate)：engine_dicts.rs 的换装族要用（拆分裂代价，见该文件头）。
    pub(crate) dict: LayeredDictionary,
    /// 繁体词典（trad.opid）；None 时 Traditional 模式回退 dict（spec 错误处理）。
    pub(crate) trad_dict: Option<Box<dyn Dictionary>>,
    /// 笔画词典（stroke.opid，2026-10-09）：键是笔画串（`hspnz` 五个字母，
    /// 横竖撇捺折），词是单字。`Scheme::Stroke` 时改查它。None = 笔画方案回退
    /// 普通路径（可选增强，与 trad 同一姿态）。
    pub(crate) stroke_dict: Option<Box<dyn Dictionary>>,
    /// 五笔码表（2026-10-14，M4 3b）：键是码（普通 ASCII 字母），词是字/词。
    /// `Scheme::Wubi` 时改查它；None = 五笔回退普通路径（与 stroke 同一姿态）。
    /// 换装口 `set_wubi_dict` 在 engine_dicts.rs，候选装配在 engine_wubi.rs。
    pub(crate) wubi_dict: Option<Box<dyn Dictionary>>,
    /// 五笔输入风格（纯五笔 / 拼音混输；语义与判定规则见 engine_wubi.rs 头）。
    pub(crate) wubi_style: WubiStyle,
    /// 混输的拼音进入方式（直接字母 / z 键；只在 Mixed 下有语义）。
    pub(crate) wubi_mixed_entry: WubiMixedEntry,
    /// 五笔候选个数档位（引擎侧截断；默认/上限见 engine_wubi.rs 的常量）。
    pub(crate) wubi_candidate_limit: usize,
    /// 四码唯一自动上屏的总闸（默认 `true` = 对齐主流输入法缺省；判据见 engine_wubi.rs）。
    pub(crate) wubi_auto_commit: bool,
    /// 五笔回车键行为（设置位）。**消费判据在 `engine_enter.rs`**（`Engine::enter_action`，
    /// 2026-10-14 接线）：router / fcitx5 / TSF 三处回车都问它；Android 待其 JNI 出口。
    pub(crate) wubi_return_style: WubiReturnStyle,
    pub(crate) composer: Composer, // pub(crate)：engine_segment.rs 的收尾要用（见文件头）
    /// 符号表引擎（`symbol_blocks` 一族的 impl 在 engine_symbol_browse.rs，故 pub(crate)）。
    pub(crate) symbols: SymbolEngine,
    /// 符号浏览（「符号大全」）：数据 + 浏览态（`active` 字段）。**active 时劫持
    /// `buffer()` 返回标题**；契约（含「切走提交前必须先 exit」）见 engine_symbol_browse.rs 头。
    pub(crate) symbol_browse: crate::symbol_browse::SymbolBrowse,
    /// 学习器（`pub(crate)`：符号浏览的提交收尾与 `select_from` 同一条，归 engine_symbol_browse.rs）。
    pub(crate) learner: Learner,
    /// 最近一次候选提交的锚点（误选撤销用；语义与清链时机见 engine_learning.rs 头）。
    pub(crate) last_commit: crate::engine_learning::LastCommit,
    /// 提交后联想（见 engine_association.rs）：拼音/繁体、缓冲空、无逐字片段时可见；提交时算好，显示路径只克隆。
    pub(crate) association: Option<crate::engine_association::Association>,
    pub(crate) association_cache: std::collections::HashMap<(bool, String), Vec<Candidate>>, // 最近 64 个根；换词典清空
    /// 用户词频权重，按词典最大静态词频动态缩放（一次选词即压过所有静态词）。
    pub(crate) user_boost: u64, // pub(crate)：engine_shuangpin.rs 的合并排名要用
    /// 钉读音（9 键左列点一行拼音：**不确认**，候选收窄到该读音 —— 2026-10-09
    /// 用户裁决「选择后所有候选词也跟着拼音变化显示出来，不要直接确认」；
    /// 2026-10-16 裁决再收紧为**读音恰等**，见 `set_pinned_reading`）。
    /// 存 `(钉它时的缓冲, 去分词的原读音)` 一对 —— 缓冲一变即作废（同
    /// `scheme_readings` 的判据），**不需要在每个改缓冲的地方清它**。
    /// 读写口在 engine_readings.rs（`set_pinned_reading` / `active_pin`）。
    pub(crate) pinned_reading: Option<(String, String)>,
    /// 9 键方案的「拼音读数」（显示用，见 [Self::display_buffer] 与
    /// [Self::candidate_readings]）：由 `candidates()` 在九键分支里刷新 ——
    /// **逐条**（`readings[i]` = `candidates(limit)` 第 i 条的**原始词典拼音**；
    /// 同一次排名产出，见 `rank_and_pick_scheme`）。分词是**出口的事**（2026-11-02
    /// 性能项 6：宽前缀下不再为整页候选预先 `segment`，只有显示到的那条才切）；
    /// 出口 `candidate_readings` 再去重保序（2026-10-12 用户裁决「左列去重」）。
    /// 双拼分支存的是展示形（`shuangpin::display`），出口不再重复分词。
    /// **存 `(算它时的缓冲, 逐条读数)` 一对** ——
    /// 缓冲一变（提交/退格/清空）旧读数立即作废，两个出口都返回空，
    /// **不依赖调用方「之后又取了一次候选」的次序**（2026-10-09 用户报障「确定候选词后
    /// 左列不恢复标点」：成因正是这个次序假设 —— 提交清缓冲时没清读数，而下一次
    /// 刷新先读 display_buffer 再取候选）。
    /// `RefCell` 是因为 `candidates()` 是 `&self`
    /// （读侧出口遍布 FFI，改 `&mut` 会连锁）；引擎单例在 Mutex 里，Send 足够。
    pub(crate) scheme_readings: std::cell::RefCell<(String, Vec<String>)>,
    /// 全角开关：`true` = ASCII 标点出**机械全角**（U+FF01..U+FF5E 平移），
    /// `false` = 直通半角。只管宽度 —— 中文标点表是另一档（[`Self::chinese_punct`]）。
    /// 切模式重置为该模式的默认值（[`Mode::default_fullwidth`]）。
    pub(crate) fullwidth: bool,
    /// 中文标点表开关（`,` → `，`、`\` → `、`，含成对引号交替）：`true` = 表生效。
    ///
    /// **全局布尔、不随模式重置**（与 [`Self::fullwidth`] 有意不同）：表只被
    /// Pinyin / Traditional 读，对它而言这是**用户偏好**而不是某个模式的默认值 ——
    /// 切模式重置一个没有 per-mode 含义的偏好是错的（切到英文再切回来，
    /// 用户关掉的表会自己打开）。默认 `true` = 保持既有行为。
    pub(crate) chinese_punct: bool,
    /// 最近一次可打印输入是不是数字（[`Self::input_punct`] 维护）：数字**紧邻**的
    /// 句号键出 ASCII `.`（2026-10-17 用户裁决，桌面端报障「键盘输入数字的时候……
    /// 数字后面点击 . 键默认只能是 .」）。空格/退格/清空/选词/切模式都清掉它 ——
    /// 「数字后面」只认紧邻；9 键输入码不算（缓冲非空守卫见 `input_punct`）。
    pub(crate) after_digit: bool,
    /// 逐字确认的**已确认片段**（2026-10-17 用户裁决「确认一个字，依然在候选栏……
    /// 直到最后的字匹配确认后，才是最后确认到输入框」）：(被消耗的拼音, 确认的文本)。
    /// 非空 = 逐字态 —— 后续确认继续叠；**最后一次把缓冲吃完时整串一次性返回**。
    /// 由 `engine_segment.rs::commit_buffer_after_select` 维护；⌫ 在缓冲空时回滚一段。
    pub(crate) pending_segments: Vec<(String, String)>,
    /// 成对引号的交替状态（复位时机见 [`Quotes`]）。
    pub(crate) quotes: Quotes,
    /// 模糊音开关（「属性设置」可改；排序层的门控见 `candidates::RankOptions`）。
    /// 默认 `true` = 既有行为。
    pub(crate) fuzzy: crate::fuzzy::FuzzyMask, // pub(crate)：engine_segment.rs 判回退时要问它（位掩码 == 0 = 全关）
    pub(crate) correction: bool, // 拼音纠错开关（写读侧见 engine_user_words.rs）
    /// 双拼布局索引（`shuangpin_tables::SHUANGPIN_TABLES` 的下标；越界钳到 0）。
    pub(crate) shuangpin_layout: usize,
    pub(crate) jianpin: bool, // 简拼开关，默认 true；pub(crate)：engine_user_words.rs 的开关一族要用
    /// 自定义短语（见 custom_phrases.rs）：中英两套独立、只存内存（宿主落盘）。
    pub(crate) custom_phrases: crate::custom_phrases::CustomPhrases,
    pub(crate) custom_phrases_en: crate::custom_phrases::CustomPhrases,
}

impl Engine {
    /// 单词典构造（trad=None），JVM/现有调用向后兼容。
    pub fn new(dict: Box<dyn Dictionary>, symbols: SymbolEngine, learner_enabled: bool) -> Self {
        crate::_seal();
        Self::with_dictionaries(dict, None, symbols, learner_enabled)
    }

    /// 双词典构造：Traditional 模式查 trad（None 时回退 dict），其余模式查 dict。
    pub fn with_dictionaries(
        dict: Box<dyn Dictionary>,
        trad: Option<Box<dyn Dictionary>>,
        symbols: SymbolEngine,
        learner_enabled: bool,
    ) -> Self {
        let mut engine = Engine {
            dict: LayeredDictionary::new(dict),
            trad_dict: trad,
            stroke_dict: None,
            wubi_dict: None,
            wubi_style: WubiStyle::default(),
            wubi_mixed_entry: WubiMixedEntry::default(),
            wubi_candidate_limit: crate::engine_wubi_impl::WUBI_CANDIDATE_LIMIT_DEFAULT,
            wubi_auto_commit: true,
            wubi_return_style: WubiReturnStyle::default(),
            composer: Composer::new(),
            symbols,
            learner: Learner::new(learner_enabled),
            last_commit: Default::default(),
            association: None,
            association_cache: Default::default(),
            user_boost: 0, // 占位：紧随其后的 recompute_user_boost 定型（唯一算法处）
            scheme_readings: std::cell::RefCell::new((String::new(), Vec::new())),
            pinned_reading: None,
            fullwidth: Mode::default().default_fullwidth(),
            chinese_punct: true,
            after_digit: false,
            pending_segments: Vec::new(),
            quotes: Quotes::default(),
            // 模糊音**缺省关**（2026-10-15 用户裁决；逐对掩码 0 = 全关）。
            fuzzy: 0,
            correction: true,
            shuangpin_layout: 0,
            jianpin: true,
            symbol_browse: Default::default(),
            custom_phrases: Default::default(),
            custom_phrases_en: Default::default(),
        };
        engine.recompute_user_boost();
        engine
    }

    // ---- 词典换装一族（trad / stroke / 导入层）与 user_boost 重算：impl 体在
    // engine_dicts.rs（500 行门禁拆出）；字段的 pub(crate) 理由见那个文件的头注释。

    /// 当前输入方案（全键盘 / 9 键 / 14 键 / 笔画 / 双拼 / 五笔）。
    pub fn scheme(&self) -> Scheme {
        self.composer.scheme()
    }

    /// 换输入方案。**清缓冲**（与 `switch_mode` 同一条理由）：缓冲是按旧方案
    /// 打进去的串，留着会被新方案的匹配器读出个似是而非的结果（例如把 26 键的
    /// "ni" 拿 9 键规则去套，凑出一堆不相关的候选）。清掉 = 明确的重新开始。
    pub fn set_scheme(&mut self, scheme: Scheme) {
        self.dismiss_association(); // 换方案 = 联想态结束
        self.pending_segments.clear(); // 换方案 = 旧方案的逐字态作废
        self.after_digit = false;
        self.symbol_browse.exit();
        self.composer.set_scheme(scheme);
        self.composer.clear();
        self.last_commit.clear(); // 换方案 = 新的输入上下文（误选撤销不跨方案）
        // 读数与缓冲同生命周期：不清的话换方案后的一次读会拿到上一条输入的拼音。
        *self.scheme_readings.borrow_mut() = (String::new(), Vec::new());
    }

    // ---- 标点表 / 全角一族：impl 体在 engine_punct.rs（500 行门禁拆出）----
    // 字段的 pub(crate) 理由见那个文件的头注释。

    /// 处理一次击键，返回需要提交的文本（空串 = 无提交）。
    /// 空格键在 Engine 层拦截：拼音模式选首候选，其他模式提交缓冲。
    ///
    /// **不吞标点**：既没进缓冲、也没有标点映射的 ASCII 标点，原样交回调用方。
    /// 调用方是「没有客户端可交」的那些端（Android 面板经 JNI、C ABI 直调）——
    /// 三轨的「直通」是把自己交还给客户端应用，Android 没有这一层，返回空串
    /// 就等于吞键（NumberPad 的 `,` `.` 正是靠这条活在引擎里）。
    pub fn input_key(&mut self, ch: char) -> String {
        self.dismiss_association(); // 任何输入 = 联想态结束
        // 浏览态：「未处理键先退出浏览、再按正常流程处理」的统一落点（契约见
        // engine_symbol_browse.rs 头）——不许带着「符号」标题落进正常路由。
        self.leave_symbol_browse_if_needed();
        if ch == ' ' {
            return self.input_space();
        }
        if let Some(text) = self.input_punct(ch) {
            return text;
        }
        let (effect, _session) = self.composer.input_key(ch);
        match effect {
            // 五笔四码唯一自动上屏（2026-10-14，M4 3b 特殊习惯 1）：判据全在
            // engine_wubi.rs::wubi_autocommit，此处只接既有的「单键返回待上屏文本」
            // 通道 —— 非五笔/未命中时它恒 None，四种端的行为一字不动。
            KeyEffect::Updated => self.wubi_autocommit().unwrap_or_default(),
            // 标点类**永远有归宿**：要么被标点表映射（上面那条），要么原样交回调用方。
            // 其余字符（字母/数字/控制符/非 ASCII）不在内 —— 它们各有去处（进缓冲，
            // 或这个模式明确不收），**且不能靠这条救**：缓冲满时 composer 同样返回
            // `Ignored`，那时交回一个字母会把「缓冲满」误当成「这个字符没处放」，
            // 顺手 flush 掉用户打到一半的拼音（实测：满缓冲再打一个字母会把 16 个
            // 字符全提交掉）。
            // 与标点表同一条收尾：先走空格的收尾，标点落在待提交的缓冲**后面**。
            KeyEffect::Ignored if ch.is_ascii_punctuation() => self.input_space() + &ch.to_string(),
            KeyEffect::Ignored => String::new(),
        }
    }

    /// 空格键：拼音/繁体/符号/**英文**模式选中首候选；数字模式提交缓冲。
    ///
    /// 英文（2026-10-18）：有候选 ⇒ 首候选上屏；无候选 ⇒ 原始缓冲 —— 后者是
    /// 「英文打原文」的逃生口（任意英文词都能打出来）。
    ///
    /// 无候选时的行为**有意分叉**：拼音/繁体/英文提交原始缓冲（这是「打英文」的逃生口），
    /// 符号模式什么都不提交 —— 缓冲里是关键字（`dunx`），不是要上屏的文本。
    /// **9 键走符号模式那条**：缓冲是数字（按键编码），提交原文 = 把数字打进字段
    /// （2026-10-11 用户报障「9 键没匹配的时候会变成数字输入」）；14/26 键缓冲是
    /// 字母，逃生口语义仍成立，不动。
    pub fn input_space(&mut self) -> String {
        self.input_space_at(0)
    }

    /// 空格收尾的**页首**变体：`skip` = 当前页首条全局下标（宿主传 `page * PAGE_SIZE`）。
    /// 取 `skip+1` 条即可保住页首；越界按「无候选」逃生口，不静默丢缓冲。
    ///
    /// 入口先收起联想（空格正常执行，不得选中联想项），提交成功后按新文本重建
    /// 联想（Spec §4.4）。标点冲刷走 [`Self::input_space_core`]，**不**建联想。
    pub fn input_space_at(&mut self, skip: usize) -> String {
        self.dismiss_association();
        let out = self.input_space_core(skip);
        if !out.is_empty() {
            self.build_association(&out);
        }
        out
    }

    /// [`Self::input_space_at`] 的实现体：不碰联想状态（标点冲刷路径共用）。
    pub(crate) fn input_space_core(&mut self, skip: usize) -> String {
        self.leave_symbol_browse_if_needed(); // 直调引擎的出口（C ABI）也走同一条（契约 ②）
        self.after_digit = false; // 空格收尾 = 数字上下文结束（见字段注释）
        let limit = skip.saturating_add(1).max(DEFAULT_TOP_N);
        match self.composer.session().mode {
            Mode::Pinyin | Mode::Traditional => {
                let buffer = self.composer.session().buffer.clone();
                let cands = self.candidates(limit);
                if cands.len() <= skip {
                    if self.scheme() == Scheme::Nine {
                        // 无候选：缓冲空或有逐字片段 ⇒ 冲刷并清残余（2027-01-02 修「无法到输入框」）；纯缓冲留着重来。
                        if buffer.is_empty() || !self.pending_segments.is_empty() {
                            self.composer.commit_buffer();
                            return self.take_pending_text();
                        }
                        return String::new();
                    }
                    self.composer.commit_buffer();
                    // 逐字态：已确认片段跟缓冲一起提交（2026-10-17）
                    let mut out = self.take_pending_text();
                    out.push_str(&buffer);
                    out
                } else {
                    // 空格接受首候选 = 来源 AcceptFirst（+1；与显式点选 +2 分开记）。
                    let text = self.select_from_source(&cands, skip, SelectionSource::AcceptFirst);
                    self.composer.commit_buffer(); // 空格 = 整段上屏：不留回退后缀（钉：adversarial_input.rs）
                    // 逐字确认（2026-10-17）与「空格 = 整段上屏」的交界：回退态下那次
                    // select 会**延迟**（把片段攒进 pending）—— 空格在这里把它冲刷出来，
                    // 返回完整文本（老语义：空格提交首候选、整段清空；钉子：
                    // tests/segment_fallback.rs 的两条 space_flushes）。
                    let mut out = self.take_pending_text();
                    out.push_str(&text);
                    out
                }
            }
            // 符号模式：候选就是符号（缓冲是关键字）。无候选 → 空串，路由层据此回
            // EngineHandled，**且不清缓冲**：关键字仍留在预编辑里，用户退格改一个
            // 字母就能重来（清了等于静默吞掉用户打的字）。
            Mode::Symbol => {
                let cands = self.candidates(limit);
                if cands.len() <= skip {
                    String::new()
                } else {
                    self.select_from_source(&cands, skip, SelectionSource::AcceptFirst)
                }
            }
            // 英文（2026-10-18）：有候选 ⇒ 首候选（`select_from` 已清缓冲并收尾
            // 逐字态）；无候选 ⇒ 原始缓冲（英文打原文的逃生口）。两条都宽化 ——
            // 与各端**直传点**的 `fullwidthize` 同一条规则与同一个开关
            // （用户裁决 2026-10-12）。
            Mode::English => {
                let buffer = self.composer.session().buffer.clone();
                let cands = self.candidates(limit);
                let text = if cands.len() <= skip {
                    self.composer.commit_buffer();
                    buffer
                } else {
                    self.select_from_source(&cands, skip, SelectionSource::AcceptFirst)
                };
                let mut out = self.take_pending_text();
                out.push_str(&self.fullwidthize(&text));
                out
            }
            _ => {
                // 数字：缓冲即待上屏文本 ⇒ 全角开时一并宽化（同上一条规则）。
                let buffer = self.composer.session().buffer.clone();
                self.composer.commit_buffer();
                let mut out = self.take_pending_text(); // 逐字态：一并冲刷（2026-10-17）
                out.push_str(&self.fullwidthize(&buffer));
                out
            }
        }
    }

    pub fn backspace(&mut self) {
        self.dismiss_association(); // 退格 = 联想态结束
        self.leave_symbol_browse_if_needed(); // 同 input_space（契约 ②；宿主路由是主路，这里是兜底）
        self.after_digit = false; // 退格 = 数字上下文结束
        // 逐字态（2026-10-17）：缓冲空了再按 ⌫ ⇒ **撤销最后一个已确认的字**，它的拼音
        // 回到缓冲接着编（不越过已提交的正文 —— 缓冲非空时 ⌫ 只退缓冲，见下面注释）。
        if self.composer.session().buffer.is_empty()
            && let Some((pinyin, _text)) = self.pending_segments.pop()
        {
            self.composer.commit_keep_suffix(&pinyin); // 缓冲 := 该段拼音
            return;
        }
        self.composer.backspace();
    }

    pub fn clear(&mut self) {
        self.dismiss_association(); // 清会话 = 联想态结束
        self.symbol_browse.exit(); // 清会话 = 退出浏览（数据留着；面板随 buffer 空收起）
        self.after_digit = false; // 清会话 = 数字上下文结束
        self.pending_segments.clear(); // 逐字态一并清（2026-10-17）
        self.last_commit.clear(); // 清会话 = 误选撤销链结束
        self.composer.clear();
    }

    /// 切模式：全角开关跟着模式默认值重置、引号交替复位（与「清 shift」同一条理由 ——
    /// 跨模式残留的粘滞态会让用户切回来发现「打字变成另一个样子」）。
    ///
    /// **`chinese_punct` 不在此列**：它是用户偏好而非模式默认值（理由见字段注释）。
    pub fn switch_mode(&mut self, mode: Mode) {
        self.dismiss_association(); // 切模式 = 联想态结束
        self.after_digit = false; // 切模式 = 数字上下文结束
        // 逐字态清空（2026-10-17）：宿主切换前会先 commitPendingBuffer（走 input_space
        // 冲刷），能走到这里的只有直调引擎的换模式口 —— 旧模式的拼音不该跨模式复活。
        self.pending_segments.clear();
        self.symbol_browse.exit();
        self.last_commit.clear(); // 切模式 = 新的输入上下文（误选撤销不跨模式）
        self.fullwidth = mode.default_fullwidth();
        self.quotes.reset();
        self.composer.switch_mode(mode);
    }

    /// 触发键：在拼音与符号模式之间切换，返回**需要上屏的文本**（空串 = 无提交）。
    ///
    /// 切模式前先把未提交的缓冲处理掉 —— 照抄 Android
    /// `ImeState.commitPendingBuffer()`（`ImeState.kt:180-189`，`openSymbol` 开面板前先调它）：
    /// 有候选则提交首候选；无候选的乱码缓冲（如 `zzz`）直接清掉而**不上屏**
    /// ——把拼音原文塞进文档比丢掉更糟。`Composer::switch_mode` 只清缓冲，
    /// 拿到这里就是「打到一半的拼音被静默丢弃」，所以这层必须在它之前。
    ///
    /// 放 Engine 层是因为它同时被四端共用（与 [`Self::select_from`] 同一个理由：
    /// 各端各写一份必漂）；**键位不在本层**，本层只出语义。
    ///
    /// ⚠️ **桌面两轨目前没有任何按键指向本函数**（2026-09-28 核对的调用点）：
    /// `Ctrl+\` 两轨都走 [`Self::switch_mode`] —— `tsf-opi/src/vk.rs` 的 `mode_hotkey`
    /// → `tsf.rs` 的 `toggle_mode`、`fcitx5-opi/cpp/opi_fcitx5.cpp` 的
    /// `handleModeHotkey` —— 那条路**不收尾**：`Composer::switch_mode` 只清缓冲，
    /// 打到一半、甚至已经有候选的拼音都一起丢掉（本函数与 `switch_mode` 的语义差别
    /// 就是这个收尾）。它是给**有插入通道、且要保住待提交文本**的端用的，现有入口
    /// 只有两个出口（C ABI `opi_toggle_symbol`、JNI `toggleSymbol`）。Apple 两端接
    /// 热键时要在「照桌面丢缓冲」与「先上屏」之间**明选一个**，别照抄 `Ctrl+\`，
    /// 也别选可打印键（理由同上 [`Self::toggle_fullwidth`]）。
    /// 调用方负责把非空返回插入文档；拿不到插入通道的端
    /// 不要调它 —— 调了等于只记学习记录却不上屏。
    pub fn toggle_symbol(&mut self) -> String {
        self.dismiss_association(); // 触发键 = 联想态结束
        let target = if self.composer.session().mode == Mode::Symbol {
            Mode::Pinyin
        } else {
            Mode::Symbol
        };
        let pending =
            if self.composer.session().buffer.is_empty() && self.pending_segments.is_empty() {
                String::new()
            } else {
                let cands = self.candidates(DEFAULT_TOP_N);
                if cands.is_empty() {
                    self.composer.clear();
                    self.take_pending_text()
                } else {
                    // 与 input_space 同一条收尾；符号模式下 select_from 顺带回拼音，
                    // 下面的 switch_mode(target) 此时是幂等的
                    self.select_from(&cands, 0)
                }
            };
        self.switch_mode(target);
        pending
    }

    pub fn set_shift(&mut self, on: bool) {
        self.dismiss_association(); // 宿主切 Shift 后要重推候选窗（Spec §4.5）
        self.composer.set_shift(on);
    }

    /// 已确认但**尚未提交**的逐字片段（2026-10-17 裁决；显示走 `display_buffer`
    /// 与各端预编辑）。最终提交时随最后一段一起返回给宿主。
    pub fn pending_text(&self) -> String {
        self.pending_segments
            .iter()
            .map(|(_, t)| t.as_str())
            .collect()
    }

    /// 取走并拼接全部已确认片段（内部：`input_space` 收尾用）。
    fn take_pending_text(&mut self) -> String {
        self.pending_segments.drain(..).map(|(_, t)| t).collect()
    }

    pub fn buffer(&self) -> &str {
        // 浏览态返回的是**标题**（一级「符号」/ 二级「符号·名称」），不是 composer 真缓冲
        // —— 面板按「buffer 非空」决定显示，这是载体不是意外（契约见 engine_symbol_browse.rs 头）。
        if self.symbol_browse.is_active() {
            return self.symbol_browse.preedit();
        }
        &self.composer.session().buffer
    }

    pub fn mode(&self) -> Mode {
        self.composer.session().mode
    }

    /// 缓冲是否由**别的模式**带过来（[`Self::switch_language`] 保留缓冲时打标；缓冲
    /// 清空 / 提交 / 回到来处即清）。宿主英文分支的判据：携带缓冲保持旧直传，空缓冲或
    /// 英文自己的缓冲才进引擎匹配（见 `router.rs` 与两轨 English 分支）。
    pub fn buffer_is_carried(&self) -> bool {
        self.composer.carried_from().is_some()
    }

    /// **语言切换**（中↔英 / 中↔繁，2026-10-09 用户裁决「中文输入的时候切换英文，
    /// 拼音保留可继续使用」）：换模式与方案，但**保留缓冲** —— 与 [`Self::switch_mode`] /
    /// [`Self::set_scheme`] 的区别只有这一步。
    ///
    /// 为什么这里可以不清：调用方保证**成对**切换（中→英换到英文方案、英→中换回原方案；
    /// 中→繁只动模式不动方案），缓冲在两头仍是同一套方案语义下的串；而清理的理由
    /// （见 [`Self::set_scheme`] 的注释）是「按旧方案打的串被新方案匹配器读出似是而非的
    /// 结果」——成对切换不产生这个处境。用户可见的「输入模式」面板切换（26/9/14/笔画）
    /// **不走这里**，仍走清缓冲路径（且切换前调用方已 commit pending）。
    ///
    /// 9 键的读数缓存随之作废（同一个缓冲换过方案/模式后，旧读数不再对应当前语境）；
    /// 切回来时下一次 `candidates()` 会重算。
    pub fn switch_language(&mut self, mode: Mode, scheme: Scheme) {
        self.dismiss_association(); // 换模式+方案 = 联想态结束
        self.pending_segments.clear();
        self.after_digit = false;
        self.symbol_browse.exit();
        self.last_commit.clear(); // 换模式+方案 = 新的输入上下文（同 switch_mode）
        self.fullwidth = mode.default_fullwidth();
        self.quotes.reset();
        self.composer.set_scheme(scheme);
        self.composer.switch_mode_keep_buffer(mode);
        *self.scheme_readings.borrow_mut() = (String::new(), Vec::new());
    }

    /// 选中候选项。越界返回空串。记录学习（若开启）。
    ///
    /// **不设上限**（曾是 512，与 [`crate::router::FETCH_LIMIT`] 统一）：512 不省任何成本
    /// —— `rank_and_pick` 无论 limit 多大都全量收集 + 排序（正确性，见该模块「不能下推
    /// limit 到词库」），截断只是扔掉**已经算好**的尾巴 —— 却造出一条**静默失败的下标带**：
    /// `candidates(usize::MAX)` 里有第 513 项（真库 'y' 实测 8017 项），而这里返回空串，
    /// 不提交、不学习，调用方也无从分辨「没有这一项」与「我内部只取了 512 项」（返回值
    /// 只有一个字符串，没有地方承载这个区别）。下标空间与 [`crate::router::KeyRouter`]
    /// 的 `fetched()` 对齐后，同一份候选表算出的下标两条路必给同一个答案。
    /// 门禁：tests/select_index_bounds.rs 的 engine_select_index_space_agrees_with_unlimited_list。
    pub fn select(&mut self, index: usize) -> String {
        let cands = self.candidates(usize::MAX);
        self.select_from(&cands, index)
    }

    // 【另有】候选选中 `select_from` 与学习/误选撤销在 engine_learning.rs；
    // 符号大全 / 分词回退收尾分别在 engine_symbol_browse.rs / engine_segment.rs；
    // 用户词与开关一族（2026-10-11 拆出）在 engine_user_words.rs。
}
