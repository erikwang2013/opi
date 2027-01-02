// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** 14 键布局表门禁。发送键 = 字母对首字母（与 scheme.rs 的规范符号约定一致）。 */
class FourteenKeyLayoutTest {

    /** scheme.rs `Scheme::Fourteen.key_class` 的快照（2026-10-09，交叉比对用）。 */
    private val fourteenPairs = mapOf(
        'q' to "qw", 'e' to "er", 't' to "ty", 'u' to "ui", 'o' to "op",
        'a' to "as", 'd' to "df", 'g' to "gh", 'j' to "jk", 'l' to "l",
        'z' to "zx", 'c' to "cv", 'b' to "bn", 'm' to "m",
    )

    @Test
    fun fourteenKeysWithExactlyTwentySixLetters() {
        val keys = fourteenKeyRows.flatten()
        assertEquals(14, keys.size)
        val letters = keys.flatMap { it.label.toList() }
        assertEquals(26, letters.size)
        assertEquals(26, letters.toSet().size)
    }

    @Test
    fun labelLettersMatchSchemePairs() {
        for (k in fourteenKeyRows.flatten()) {
            val expected = fourteenPairs[k.key.first()] ?: error("键 ${k.key} 不在对表里")
            assertEquals("键 ${k.label} 与 scheme.rs 的字母对不符", expected, k.label)
            assertTrue("发送键必须是首字母", k.key.first() == k.label.first())
        }
    }

    /** 2026-10-24 参考图：前两行键面顶部数字提示 1–5 / 6–0（只显示，不发送）。 */
    @Test
    fun digitBadgesCoverTheFirstTwoRowsInOrder() {
        assertEquals(
            listOf("1", "2", "3", "4", "5", "6", "7", "8", "9", "0"),
            fourteenDigitBadges,
        )
        assertEquals(10, fourteenDigitBadges.size)
        assertEquals("前两行共 10 键", 10, fourteenKeyRows[0].size + fourteenKeyRows[1].size)
    }

    /** 第三行四枚字母键的符号提示：ZX(~) CV(!) BN(@) M(?)（参考图 bb.jpg）。 */
    @Test
    fun symbolHintsLiveOnTheThirdRowLetterKeys() {
        assertEquals(listOf("~", "!", "@", "?"), listOf("z", "c", "b", "m").map { fourteenSymbols[it] })
        val thirdRowKeys = fourteenKeyRows[2].map { it.key }.toSet()
        assertTrue("符号表的键必须都在第三行", fourteenSymbols.keys.all { it in thirdRowKeys })
        assertTrue("前两行键面没有符号提示", fourteenKeyRows[0].none { it.key in fourteenSymbols })
    }

    /**
     * 长按/上滑候选（2026-10-25 全键）：`[大写对, 数字或符号, 小写对]`，
     * 默认小写对（与普通点击同义，长按误放不出数字/符号）。
     */
    @Test
    fun everyLetterKeyOffersUppercaseMiddleLowercaseAlternatives() {
        val zx = fourteenKeyRows[2].first { it.key == "z" }
        val zxAlts = fourteenAlternatives(zx, "~")
        assertEquals(listOf("ZX", "~", "zx"), zxAlts.map { it.label })
        assertEquals(listOf("ZX", "~", "z"), zxAlts.map { it.value })
        assertEquals("小写对是弹层默认项", "zx", zxAlts[FOURTEEN_DEFAULT_ALT_INDEX].label)

        // 第一/二行的中间项是上方数字；默认仍是小写对。
        val qw = fourteenKeyRows[0].first { it.key == "q" }
        val qwAlts = fourteenAlternatives(qw, "1")
        assertEquals(listOf("QW", "1", "qw"), qwAlts.map { it.label })
        assertEquals(listOf("QW", "1", "q"), qwAlts.map { it.value })
        assertEquals("小写对是弹层默认项", "qw", qwAlts[FOURTEEN_DEFAULT_ALT_INDEX].label)
        assertEquals("默认项发协议字母", "q", qwAlts[FOURTEEN_DEFAULT_ALT_INDEX].value)
    }

    /** 底行 2026-10-25：符 | 123 | , | 空格（最宽）| 。| 英 | 换行。 */
    @Test
    fun bottomRowMatchesReferenceOrderAndWideSpace() {
        assertEquals(
            listOf("Sym", "123", ",", "Space", "。", "EN", "Enter"),
            fourteenBottomKeys.map { it.label },
        )
        assertEquals(
            listOf(
                FourteenBottomAction.Symbol,
                FourteenBottomAction.Number,
                FourteenBottomAction.Comma,
                FourteenBottomAction.Space,
                FourteenBottomAction.Period,
                FourteenBottomAction.Mode,
                FourteenBottomAction.Enter,
            ),
            fourteenBottomKeys.map { it.action },
        )
        val space = fourteenBottomKeys.first { it.action == FourteenBottomAction.Space }
        assertTrue(
            "空格必须比其余键都宽（参考图是宽空格式）",
            fourteenBottomKeys.filter { it !== space }.all { it.weight < space.weight },
        )
    }
}
