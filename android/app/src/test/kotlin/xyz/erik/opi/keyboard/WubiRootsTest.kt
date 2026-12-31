// SPDX-FileCopyrightText: 2026 erik.xyz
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
    fun rootTextMapsTypedCodeAndFallsBackToLetters() {
        assertEquals("", wubiRootsText(""))
        assertEquals("人 金 女 子", wubiRootsText("wqvb"))
        assertEquals("人 金 女 子", wubiRootsText("WQVB"))
        assertEquals("人 z", wubiRootsText("wz"))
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
    }

    @Test
    fun wubiHintsAndPreviewAreWiredIntoTheUi() {
        val kb = File("src/main/kotlin/xyz/erik/opi/keyboard/QwertyKeyboard.kt").readText()
        assertTrue("字母键必须走 qwertyKeyHint", kb.contains("hint = qwertyKeyHint("))
        assertTrue("五笔态不能再画数字角标", kb.contains("cornerHint = qwertyCornerHint("))
        val bar = File("src/main/kotlin/xyz/erik/opi/ime/ComposingBar.kt").readText()
        assertTrue("输入预览必须走 composingPreviewText", bar.contains("composingPreviewText("))
        assertFalse("长串编码提示不能再画进预览", bar.contains("编码提示 \${hint"))
    }
}
