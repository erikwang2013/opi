// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 9/14 键「拼音读数」一族（2026-10-09 二期从 `engine.rs` 拆出 —— 那里加逐条读数与
//! 语言切换后越了 500 行门禁，与 engine_punct.rs / candidates_tests 同一套先例）。
//!
//! 拆的是**同一对缓存的两个视图**：[`Engine::display_buffer`]（首条，候选栏左格/读屏用）
//! 与 [`Engine::candidate_readings`]（逐条，9/14 键左列用）—— 都读 `scheme_readings`
//! 这一对 `(算它时的缓冲, 逐条原始拼音)`。9/14 键缓存存的是**词典原始拼音**（未分词），
//! 分词/去重都在本文件的出口按需做（2026-11-02 性能项 6）：宽前缀下 `candidates(MAX)`
//! 不再为整页候选各切一次音节。双拼缓存存的已经是展示形（`shuangpin::display`）。
//! 写点在 `Engine::candidates()` 的九键分支（仍在 engine.rs；14 键 2026-10-27 起同路）。
//! 全键盘的显示分词（2026-10-23）不走缓存：它是缓冲的纯函数（`pinyin::segment`），
//! 缓冲一变自动跟着变。
//!
//! 字段可见性：本文件要用 `Engine::scheme_readings`，故它升成 `pub(crate)`
//! （**crate 内**，不泄漏给依赖方）—— 同 engine_punct.rs 头注记的拆分裂代价。

use crate::composer::Mode;
use crate::engine::Engine;
use crate::scheme::Scheme;

impl Engine {
    /// **显示用**缓冲（2026-10-09，用户裁决「输入的时候没在左侧显示拼音」）：
    /// 9 键方案的缓冲是**数字串**（键位序列，不是拼音）——直接摆出来用户不认；
    /// 换成**候选的拼音**（「64」→ ni、「64426」→ nihao），即主流输入法 9 键候选栏
    /// 左侧那格「输入时显示的拼音」。首条等长优先；没有等长读数且首条更短时，
    /// 未覆盖的键按**键面首字母**补全（2026-10-23「完整显示、不用省略号/·」，
    /// 见 [`scheme_display_reading`]）。无候选（读数空）时为空串。
    /// **14 键同一条**（2026-10-27）：它的缓冲也是按键符号（`b` 键 = n/b），
    /// 直接摆出来会显示成 `be` 这类非拼音串。
    /// 其余方案 = 实际缓冲（26 键字母串本来就是拼音；英文/数字/符号模式的缓冲
    /// 也不是拼音，一律回本体）。FFI 的 buffer 出口读这里 —— 别的端没有 9/14 键
    /// 方案，读到的与原值逐字节相同。
    pub fn display_buffer(&self) -> String {
        // 逐字确认态（2026-10-17）：已确认的字**留在候选区** —— 显示串以它们打头
        // （「中guo」），四端预编辑/拼音行都读这一份。
        let mut out = self.pending_text();
        if matches!(self.mode(), Mode::Pinyin | Mode::Traditional) {
            match self.scheme() {
                // 9 键与 14 键同一条（2026-10-27）：14 键的缓冲也是**按键符号**
                // （`b` = n 或 b），直接显示会看到「be」这种非拼音串。14 键的读数
                // 缓存本来就与 9 键同源（`rank_and_pick_scheme` 一并返回）。
                Scheme::Nine | Scheme::Fourteen => {
                    // **带分词的**读数（主流输入法「拼音9键显示分词」同款）：音节用 `'`
                    // 连起来，「nihao」显示成「ni'hao」—— 一眼看到引擎怎么切的音节。
                    // 缓存是原始拼音，这里只给**选中的那一条**分词（2026-11-02 惰性化）。
                    let cached = self.scheme_readings.borrow();
                    // 缓冲变了（提交/退格/清空）而读数还是旧缓冲那一次算的 ⇒ 作废，报空串 ——
                    // 界面按「读不到拼音」处理（左列回标点列）。下次 candidates() 会按新缓冲重算。
                    let buffer = self.buffer();
                    if cached.0 == buffer {
                        out.push_str(&scheme_display_reading(self.scheme(), buffer, &cached.1));
                    }
                    return out;
                }
                Scheme::Shuangpin => {
                    let cached = self.scheme_readings.borrow();
                    if cached.0 == self.buffer() {
                        out.push_str(cached.1.first().map(String::as_str).unwrap_or_default());
                    }
                    return out;
                }
                // 全键盘（2026-10-23）：显示层自动分词，缓冲本体一字不动（行为判定读
                // `buffer()`，见 API 的「两个出口别合并」）。`segment` 把手写的 `'`
                // 当硬边界跳过 ⇒ 用户的分词位置保留，其余按音节补 `'`；半截音节原样
                // 成段（`nih` → `ni'h`），不猜、不丢字母。
                Scheme::Full => {
                    out.push_str(&crate::pinyin::segment(self.buffer()).join("'"));
                    return out;
                }
                _ => {}
            }
        }
        out.push_str(self.buffer());
        out
    }

    /// 候选拼音读数（已分词），**去重 + 按长度短→长**（2026-10-12 晚用户裁决
    /// 「输入的拼音，在左侧排列从短到长」）。
    ///
    /// 两条规则叠在一起，次序固定：
    /// 1. **去重保序**（2026-10-12 白天的裁决）：同一读音只出一行，行序 = 该读音最好
    ///    那条候选的名次；真库 `426` 曾实测 8 行里 5 行重复。
    /// 2. **按长度升序**（同晚裁决）：短拼音在前、长的在后；**同长度保持第 1 步的
    ///    名次序**（稳定排序，不改成字典序 —— 用户要的是「短到长」，不是「字母序」）。
    ///    长度按**显示串**（含 `'` 分词符）的字符数算：`mo`(2) < `men`(3) < `mo'ni`(5)。
    ///    实测来由：真机左列当时是 `mo'ni / mo'mo / mo / o / men`（按名次），用户要
    ///    `o / mo / men / mo'ni / mo'mo`。
    ///
    /// ⚠️ 两条都发生在**本出口**，内部缓存（`scheme_readings`）与 [`Self::display_buffer`]
    /// 一字不动：候选↔读数的逐条对应不再是公共契约（左列不需要它；钉读音按
    /// **字符串**传动，见 [`Self::set_pinned_reading`]，不靠下标）。
    ///
    /// 与 [`Self::display_buffer`] 是**同一对缓存的两个视图**：非 9/14 键方案、
    /// 或缓冲已变（提交/退格/清空）⇒ 空数组。调用方先 `candidates()` 再读它
    /// （同一次刷新里相邻调用 = 同一次排名，不会再扫一遍词库）。
    pub fn candidate_readings(&self) -> Vec<String> {
        if !matches!(self.mode(), Mode::Pinyin | Mode::Traditional) {
            return Vec::new();
        }
        // 双拼同列（2026-10-13）：读数 = 各解析的展示形（左列给的是**解析候选**）。
        if !matches!(
            self.scheme(),
            Scheme::Nine | Scheme::Fourteen | Scheme::Shuangpin
        ) {
            return Vec::new();
        }
        let cached = self.scheme_readings.borrow();
        if cached.0 != self.buffer() {
            return Vec::new();
        }
        // 9/14 键缓存是原始拼音：先按展示形分词，再去重（去重键就是用户看到的串）。
        // 双拼缓存已是展示形，原样用。分词只在这里做一次（2026-11-02 惰性化）。
        let segment = matches!(self.scheme(), Scheme::Nine | Scheme::Fourteen);
        // 去重保序：n = 候选数（≤ 调用方的 limit，量级 8–64）—— 一趟遍历 + 集合判重，
        // 成本在字符级（读音串很短），相对本函数的调用点（一次全库排名）可忽略。
        let mut seen = std::collections::HashSet::new();
        let mut out = Vec::with_capacity(cached.1.len());
        for r in &cached.1 {
            let shown = if segment {
                crate::pinyin::segment(r).join("'")
            } else {
                r.clone()
            };
            if seen.insert(shown.clone()) {
                out.push(shown);
            }
        }
        // 短→长（稳定排序：同长度保持上面的名次序）。长度 = 显示串字符数（见函数注）。
        out.sort_by_key(|r| r.chars().count());
        out
    }

    /// 钉读音（9 键左列点一行拼音：**不确认**，候选列表收窄到**读音恰等**的条目 ——
    /// 2026-10-09 用户裁决「选择后所有候选词也跟着拼音变化显示出来，不要直接确认」；
    /// 2026-10-16 裁决「左侧选择拼音的字了，就不要联想词组了，选择的是字」把过滤从
    /// 「拼音以它开头」收紧为恰等，过滤实现见 `dictionary.rs::scheme_entries_scan` 的注）。
    /// `None`/空串 = 解除。入参允许带分词（界面给的是 `ni'hao`），这里归一为去 `'` 的原串。
    /// 与 `(缓冲, 读音)` 绑存：同一缓冲内有效，缓冲一走到别处即作废（不用谁去清）。
    /// ⚠️ 配对语义的边界：缓冲「变了又变回去」（如退格再打同一串）会复活旧钉 ——
    /// 调用侧（Android `EngineController`）在缓冲变化时显式 `pinReading("")` 清掉，
    /// 引擎这层只管「同缓冲内有效」。
    pub fn set_pinned_reading(&mut self, reading: Option<String>) {
        self.pinned_reading = match reading {
            Some(r) if !r.is_empty() => Some((self.buffer().to_string(), r.replace('\'', ""))),
            _ => None,
        };
    }

    /// 当前生效的钉读音（按缓冲校验过；不生效 ⇒ `None`）。`candidates()` 的九键分支用它。
    pub(crate) fn active_pin(&self) -> Option<&str> {
        match &self.pinned_reading {
            Some((buf, r)) if buf == self.buffer() => Some(r.as_str()),
            _ => None,
        }
    }
}

/// 9/14 键拼音行显示什么（2026-10-23 用户裁决：「图片里显示省略号了，我需要完整显示出来，
/// 超出屏幕的可滑动查看」）。三条规则，按序：
///
/// 1. **优先等长读数**：读数覆盖的字母数 == 缓冲键数（`'` 不算键）⇒ 原样显示。
///    首条等长优先；首条更长（前缀扩展词）时也原样显示（旧行为）；
/// 2. 首条读数比缓冲**短** ⇒ 从缓冲里补上**没被覆盖的键**，每个键取
///    `Scheme::key_leading_letter`（9 键 6→m、2→a；14 键 b→b…）。这取代了旧实现
///    「每个待编键一个『·』」的标记：行里永远是与按键数等长的字母串，不再长得像省略号；
/// 3. 读数**为空**（整段无匹）⇒ 空串（2026-10-13 裁决不变：不把数字/假拼音
///    端上去，反馈交给候选栏「无匹配」；Android 行的原按键回退另在宿主侧）。
///
/// 「超出屏幕可滑动」是宿主的事（Android/iOS/Harmony 的拼音行都改成横向滚动 +
/// 不省略）；引擎只保证**串是完整的**。
fn scheme_display_reading(scheme: Scheme, buffer: &str, readings: &[String]) -> String {
    let Some(first) = readings.first() else {
        return String::new();
    };
    // 缓存存原始拼音：只在**选中的这一条**上分词（2026-11-02 性能项 6）。
    let shown = |r: &str| crate::pinyin::segment(r).join("'");
    let keys = key_count(buffer);
    let first_len = key_count(first);
    let mut out = if first_len == keys {
        shown(first)
    } else if let Some(exact) = readings.iter().find(|r| key_count(r) == keys) {
        // 等长读数可能在后面（组合识别/更长匹配的候选排在首条之后）：取第一条等长的。
        shown(exact)
    } else if first_len > keys {
        // 前缀扩展词的读数比按键长：旧行为原样显示（不截断，不补键）。
        shown(first)
    } else {
        let mut s = shown(first);
        s.push_str(&uncovered_key_letters(scheme, buffer, first_len));
        s
    };
    // **手动分词符**（2026-10-23 用户报障「9 键分词键无效果」）：用户点分词键后 buffer
    // 末尾会多一个 `'`，但候选读数里没有它 ⇒ 行上看不出任何变化。把缓冲末尾的
    // 分隔符补到显示串尾部（已有的不重复补）。
    let trailing = buffer.chars().rev().take_while(|c| *c == '\'').count();
    let shown = out.chars().rev().take_while(|c| *c == '\'').count();
    for _ in shown..trailing {
        out.push('\'');
    }
    out
}

/// 数一个显示串覆盖多少**键**：分词符 `'` 不占键位。
fn key_count(s: &str) -> usize {
    s.chars().filter(|c| *c != '\'').count()
}

/// 缓冲里第 `covered` 个键之后的部分，按键面字母组的首字母展开（`'` 原样保留）。
/// 只给 9/14 键用 —— 两者的缓冲都是按键符号，显示层不能把符号端上去（数字/`b`）；
/// 14 键的首字母是键自身（`key_leading_letter('b') == 'b'`），与键面一致。
fn uncovered_key_letters(scheme: Scheme, buffer: &str, covered: usize) -> String {
    let mut out = String::new();
    let mut index = 0usize;
    for ch in buffer.chars() {
        if ch == '\'' {
            if index >= covered {
                out.push('\'');
            }
            continue;
        }
        if index >= covered {
            out.push(scheme.key_leading_letter(ch).unwrap_or(ch));
        }
        index += 1;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dictionary::InMemoryDictionary;
    use crate::symbols::SymbolEngine;

    fn engine() -> Engine {
        let mut d = InMemoryDictionary::new();
        d.insert("ni", "你", 9000);
        d.insert("ni", "尼", 700);
        d.insert("nihao", "你好", 8000);
        let mut e = Engine::new(
            Box::new(d),
            SymbolEngine::new(Vec::new(), Vec::new()),
            false,
        );
        e.set_scheme(Scheme::Nine);
        e
    }

    /// 2026-11-02 性能项 6：缓存存**原始拼音**，分词推迟到读数出口 —— 宽前缀 /
    /// `candidates(MAX)` 不再为整页候选预先 `segment`。行为仍与旧实现逐条相同。
    #[test]
    fn nine_readings_stay_raw_in_the_cache_and_are_segmented_at_the_exit() {
        let mut e = engine();
        for c in "64".chars() {
            e.input_key(c);
        }
        let cands = e.candidates(usize::MAX);
        assert!(cands.len() >= 2, "前置：主块应有至少两条候选");
        {
            let cached = e.scheme_readings.borrow();
            assert_eq!(cached.0, "64");
            assert!(
                cached.1.iter().all(|r| !r.contains('\'')),
                "缓存里是原始拼音，分词不在 candidates() 里做"
            );
            assert!(cached.1.iter().any(|r| r == "nihao"));
        }
        assert_eq!(e.display_buffer(), "ni");
        assert_eq!(
            e.candidate_readings(),
            vec!["ni".to_string(), "ni'hao".to_string()]
        );
    }
}
