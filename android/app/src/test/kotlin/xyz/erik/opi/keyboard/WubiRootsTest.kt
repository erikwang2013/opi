// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import xyz.erik.opi.engine.InputScheme
import xyz.erik.opi.ime.composingPreviewText

/** 五笔 86 键面字根表与键面/预览映射（纯函数，JVM 可测）。 */
class WubiRootsTest {

    @Test
    fun everyWubiKeyExceptZHasMultipleRoots() {
        assertEquals(25, WUBI86_KEY_ROOTS.size)
        for (ch in "abcdefghijklmnopqrstuvwxy") {
            val roots = WUBI86_KEY_ROOTS[ch]!!
            assertTrue("$ch 应显示多个字根", roots.length in 2..4)
            assertEquals("$ch 主字根取字根首字", roots.take(1), WUBI86_MAIN_ROOTS[ch])
        }
        assertNull("z 是万能键，没有字根", wubiRootFor('z'))
        assertEquals("金勺儿夕", wubiRootHint("Q"))
        assertEquals("人八亻", wubiRootHint("w"))
        assertEquals("山由贝几", wubiRootHint("m"))
    }

    @Test
    fun everyKeyExposesAllRootsForLongPressSelection() {
        assertEquals(25, WUBI86_ALL_ROOTS.size)
        for (ch in "abcdefghijklmnopqrstuvwxy") {
            val all = WUBI86_ALL_ROOTS[ch]!!
            val shown = WUBI86_KEY_ROOTS[ch]!!
            assertTrue("$ch 全部字根至少包含键面字根", all.length in shown.length..9)
            for (r in shown) assertTrue("$ch 全部字根缺 $r", all.contains(r))
        }
        assertEquals("金钅勺儿夕犭勹鱼氏", wubiAllRoots("Q").joinToString(""))
        val alts = wubiRootAlternatives("q")
        assertEquals(wubiAllRoots("q"), alts.map { it.label })
        assertTrue("选字根应进入编码组合（不是直提上屏）", alts.all { !it.direct })
        assertTrue("字根项必须带 wubiRoot 标记", alts.all { it.wubiRoot })
        assertTrue("字根项提交的是该键字母", alts.all { it.value == "q" })
        assertTrue(wubiAllRoots("z").isEmpty())
    }

    @Test
    fun rootTextMapsTypedCodeAndFallsBackToLetters() {
        assertEquals("", wubiRootsText(""))
        assertEquals("人 金 女 子", wubiRootsText("wqvb"))
        assertEquals("人 金 女 子", wubiRootsText("WQVB"))
        assertEquals("人 z", wubiRootsText("wz"))
        // 长按选根覆盖主字根：只影响该位置显示；不属于该键的覆盖忽略。
        assertEquals("人 勺 女 子", wubiRootsText("wqvb", mapOf(1 to "勺")))
        assertEquals("人 金 女 子", wubiRootsText("wqvb", mapOf(1 to "人")))
        assertEquals("人 金 女 子", wubiRootsText("wqvb", mapOf(9 to "勺")))
    }

    @Test
    fun wubiKeysShowRootHintsWithoutDigitCorners() {
        assertEquals("金勺儿夕", qwertyKeyHint("q", wubi = true, englishLayout = false, pinyinLayout = true))
        assertEquals("人八亻", qwertyKeyHint("w", wubi = true, englishLayout = false, pinyinLayout = true))
        assertNull(qwertyKeyHint("z", wubi = true, englishLayout = false, pinyinLayout = true))
        assertNull(qwertyCornerHint("q", wubi = true, pinyinLayout = true))
        // 拼音 26 键行为不变：Q 行仍有数字角标，A/Z 行仍是符号。
        assertEquals("1", qwertyCornerHint("q", wubi = false, pinyinLayout = true))
        assertEquals("“", qwertyKeyHint("h", wubi = false, englishLayout = false, pinyinLayout = true))
    }

    @Test
    fun composingPreviewShowsRootsOnlyForPureWubi() {
        assertEquals("人 金 女 子", composingPreviewText("wqvb", InputScheme.WUBI, 0))
        assertEquals("人 勺 女 子", composingPreviewText("wqvb", InputScheme.WUBI, 0, mapOf(1 to "勺")))
        // 混输可能是拼音，原样显示；其它方案不受影响。
        assertEquals("wqvb", composingPreviewText("wqvb", InputScheme.WUBI, 1))
        assertEquals("ni'hao", composingPreviewText("ni'hao", InputScheme.FULL, 0))
    }

    @Test
    fun wubiRootTableStaysInSyncAcrossClients() {
        val expected = WUBI86_KEY_ROOTS.mapKeys { (k, _) -> k.toString() }
        val ios = File("../../ios/ModeKeySymbols.swift").readText()
            .substringAfter("static let wubiKeyRoots")
            .substringAfter("= [")
            .substringBefore("]")
        val iosRoots = Regex("\"([a-z])\"\\s*:\\s*\"([^\"]+)\"").findAll(ios)
            .associate { it.groupValues[1] to it.groupValues[2] }
        assertEquals("iOS 五笔键面字根表必须与 Android 一致", expected, iosRoots)
        val harmony = File(
            "../../harmony/entry/src/main/ets/InputMethodExtensionAbility/WubiRoots.ets",
        ).readText().substringAfter("const WUBI86_KEY_ROOTS").substringBefore("};")
        val harmonyRoots = Regex("'([a-z])'\\s*:\\s*'([^']+)'").findAll(harmony)
            .associate { it.groupValues[1] to it.groupValues[2] }
        assertEquals("鸿蒙五笔键面字根表必须与 Android 一致", expected, harmonyRoots)

        // 长按全部字根表（2027-01-01）同样两端同源。
        val expectedAll = WUBI86_ALL_ROOTS.mapKeys { (k, _) -> k.toString() }
        val iosAll = File("../../ios/ModeKeySymbols.swift").readText()
            .substringAfter("static let wubiAllKeyRoots")
            .substringAfter("= [")
            .substringBefore("]")
        val iosAllRoots = Regex("\"([a-z])\"\\s*:\\s*\"([^\"]+)\"").findAll(iosAll)
            .associate { it.groupValues[1] to it.groupValues[2] }
        assertEquals("iOS 五笔全部字根表必须与 Android 一致", expectedAll, iosAllRoots)
        val harmonyAll = File(
            "../../harmony/entry/src/main/ets/InputMethodExtensionAbility/WubiRoots.ets",
        ).readText().substringAfter("const WUBI86_ALL_ROOTS").substringBefore("};")
        val harmonyAllRoots = Regex("'([a-z])'\\s*:\\s*'([^']+)'").findAll(harmonyAll)
            .associate { it.groupValues[1] to it.groupValues[2] }
        assertEquals("鸿蒙五笔全部字根表必须与 Android 一致", expectedAll, harmonyAllRoots)
    }

    @Test
    fun wubiHintsAndPreviewAreWiredIntoTheUi() {
        val kb = File("src/main/kotlin/xyz/erik/opi/keyboard/QwertyKeyboard.kt").readText()
        assertTrue("字母键必须走 qwertyKeyHint", kb.contains("hint = qwertyKeyHint("))
        assertTrue("五笔态不能再画数字角标", kb.contains("cornerHint = qwertyCornerHint("))
        assertTrue("五笔长按必须走全部字根备选", kb.contains("wubiRootAlternatives("))
        val bar = File("src/main/kotlin/xyz/erik/opi/ime/ComposingBar.kt").readText()
        assertTrue("输入预览必须走 composingPreviewText", bar.contains("composingPreviewText("))
        assertFalse("长串编码提示不能再画进预览", bar.contains("编码提示 \${hint"))
    }
}
