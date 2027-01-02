// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

import androidx.compose.ui.unit.sp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** 9 键布局表门禁（纯函数，无 Compose）。 */
class NineKeyLayoutTest {

    /**
     * scheme.rs 的 Nine 类表的**快照**（2026-10-09）。跨语言没有共享常量，故两边
     * 各自钉住 + **交叉比对**（下面第二条断言）：改任何一边都会在这条红。
     * 复核命令（改 scheme.rs 后手跑）：
     *   grep -A10 "'2' =>" ../../../../crates/engine-core/src/scheme.rs
     */
    private val nineClasses = mapOf(
        '2' to "abc", '3' to "def", '4' to "ghi", '5' to "jkl",
        '6' to "mno", '7' to "pqrs", '8' to "tuv", '9' to "wxyz",
    )

    @Test
    fun sendsExactlyTheSchemeKeys() {
        val sent = nineKeyRows.flatten().map { it.key }
        // 主区域第一格是**分词键**（发送 `'`，2026-10-15 用户裁决）；其余是 2–9 输入键。
        assertEquals(listOf("'", "2", "3", "4", "5", "6", "7", "8", "9"), sent)
        // 0/1 不是输入键（引擎只收 2–9），表里也不该有
        assertTrue(sent.none { it == "0" || it == "1" })
    }

    @Test
    fun letterHintsMatchSchemeClasses() {
        for (k in nineKeyRows.flatten()) {
            if (k.hint.isEmpty()) continue
            val expected = nineClasses[k.key.first()] ?: error("键 ${k.key} 不在类表里")
            assertEquals("键 ${k.label} 的提示字母与 scheme.rs 的类不符", expected, k.hint)
        }
    }

    @Test
    fun segmentKeySendsTheBoundarySeparator() {
        // 主区域第一格 = 分词键，发送 engine-core 的**音节边界分隔符** `'`
        // （`scheme.rs::matches_segmented`，`64'26` = ni|an），**不是标点**。
        val seg = nineKeyRows.first().first()
        assertEquals("键面", "Split", seg.label)  // JUnit4：消息在最前
        assertEquals("发送键（协议）", "'", seg.key)
        assertEquals("读屏名", "Split", nineKeySpoken(seg))
    }

    /** 2026-10-24：主区域 3×3 右上角徽标 1..9（按格序）；发送值仍是 T9 的 2..9。 */
    @Test
    fun badgesFollowKeyOrderButSendingStaysSchemeDigits() {
        val badges = nineKeyRows.flatMapIndexed { r, row ->
            row.mapIndexed { c, _ -> nineKeyBadge(r * 3 + c) }
        }
        assertEquals(listOf("1", "2", "3", "4", "5", "6", "7", "8", "9"), badges)
        assertEquals(
            "数字键发送值 = T9 的 2..9（徽标只表示位置，不改协议）",
            listOf("2", "3", "4", "5", "6", "7", "8", "9"),
            nineKeyRows.flatten().drop(1).map { it.key },
        )
    }

    /** 2026-10-24 澄清：字母格弹层末项 = 右上角序号 2..9（选中输入该数字）；分词格不弹层。 */
    @Test
    fun popupLastValueIsTheBadgeOrdinal() {
        nineKeyRows.forEachIndexed { r, row ->
            row.forEachIndexed { c, k ->
                val values = nineKeyAlternativeValues(k, r * 3 + c)
                if (k.hint.isEmpty()) {
                    assertEquals("分词格不弹层", emptyList<String>(), values)
                } else {
                    // 2026-10-25：大写在前、小写随后、数字末位。
                    assertEquals(
                        "大写 + 小写在前",
                        k.hint.map { it.uppercaseChar().toString() } + k.hint.map { it.toString() },
                        values.dropLast(1),
                    )
                    assertEquals("末项 = 序号", nineKeyBadge(r * 3 + c), values.last())
                }
            }
        }
        assertEquals(
            "分词格无弹层条目",
            emptyList<String>(),
            nineKeyAlternativeValues(nineKeyRows[0][0], 0),
        )
    }

    /** 2026-10-26：小写项必须发**选中的字母**，不能三格都发同一个 T9 数字。 */
    @Test
    fun popupLowercaseValuesAreTheChosenLetter() {
        val k = nineKeyRows[1][2] // 6 → mno
        val alts = nineKeyAlternatives(k, 5, 21.sp, 12.sp)
        assertEquals(listOf("M", "N", "O", "m", "n", "o", "6"), alts.map { it.label })
        assertEquals(listOf("M", "N", "O", "m", "n", "o", "6"), alts.map { it.value })
        assertEquals(
            "大写/数字直提，小写进引擎",
            listOf(true, true, true, false, false, false, true),
            alts.map { it.direct },
        )
    }

    /** 2027-01-02：长按弹层默认选中小写首字母（长按误放不再输出数字）；分词格无弹层。 */
    @Test
    fun popupDefaultsToFirstLowercaseLetterAndSplitHasNoPopup() {
        val k = nineKeyRows[1][2] // 6 → mno
        val alts = nineKeyAlternatives(k, 5, 21.sp, 12.sp)
        assertEquals("m", alts[nineKeyDefaultAlternative(k)].value)
        assertTrue("默认项进引擎匹配（非直提）", !alts[nineKeyDefaultAlternative(k)].direct)
        assertTrue(
            "分词格不弹层（长按不输出数字，空缓冲点击仍打 1）",
            nineKeyAlternatives(nineKeyRows[0][0], 0, 21.sp, 12.sp).isEmpty(),
        )
    }

    @Test
    fun spokenNamesCoverDigitsAndSymbols() {
        assertEquals("Number 2, letters a b c", nineKeySpoken(NineKey("2", "2", "abc")))
        // 逗号只剩左列那枚（主区域是分词键了）
        assertEquals("Comma", nineKeySpoken(NineKey("，", ",")))
        assertEquals("Split", nineKeySpoken(NineKey("分词", SEGMENT_KEY)))
        assertEquals("Symbols", spokenKeyName("Sym"))
        assertEquals("Rare character keyboard", spokenKeyName("Rare"))
    }

    @Test
    fun stripPunctsSendEnginePunctKeys() {
        // 左列（空闲时）的标点：发送键必须落在 engine-core `punctuation.rs` 的
        // CHINESE_PUNCT 表里 —— 上层不另造标点通路。
        // 2026-10-24：整列可滚动、条目扩到 16 个（此前 5 个，一屏放得下）。
        assertEquals(
            "键面与顺序（主流输入法左列风格）",
            listOf("，", "。", "、", "？", "！", "：", "；", "（", "）", "“", "‘", "【", "】", "《", "》", "～"),
            nineKeyStripPuncts.map { it.label },
        )
        assertEquals(
            "发送键（引擎标点表的键）",
            listOf(",", ".", "\\", "?", "!", ":", ";", "(", ")", "\"", "'", "[", "]", "<", ">", "~"),
            nineKeyStripPuncts.map { it.key },
        )
        assertTrue("条目必须多于可视三行（不然「可滚动」是空话）", nineKeyStripPuncts.size > 3)
    }

    /** 左列标点的读屏名（同一个 `'` 在主区域是分词、在这一列是单引号）。 */
    @Test
    fun stripSpokenNamesFollowThePunctuationNotTheMainGrid() {
        assertEquals("Comma", nineKeyStripSpoken(NineKey("，", ",")))
        assertEquals("Enumeration comma", nineKeyStripSpoken(NineKey("、", "\\")))
        assertEquals("Double quote", nineKeyStripSpoken(NineKey("“", "\"")))
        assertEquals("Single quote", nineKeyStripSpoken(NineKey("‘", "'")))
        assertEquals("Tilde", nineKeyStripSpoken(NineKey("～", "~")))
    }
}
