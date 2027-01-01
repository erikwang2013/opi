// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import xyz.erik.opi.engine.EngineMode
import xyz.erik.opi.engine.InputScheme

/** 输入模式的引擎映射（三根轴：方案 / 模式 / 面板）与布局反推。 */
class InputModeTest {

    @Test
    fun engineAxesArePinned() {
        assertEquals(InputScheme.FULL, InputMode.PINYIN26.scheme)
        assertEquals(EngineMode.PINYIN, InputMode.PINYIN26.engineMode)
        assertEquals(InputScheme.NINE, InputMode.PINYIN9.scheme)
        assertEquals(InputScheme.NINE, InputMode.BIG9.scheme)
        assertTrue(InputMode.BIG9.big)
        assertEquals(InputScheme.FOURTEEN, InputMode.PINYIN14.scheme)
        assertEquals(InputScheme.STROKE, InputMode.STROKE.scheme)
        assertEquals(EngineMode.ENGLISH, InputMode.ENGLISH26.engineMode)
        // 生僻字是面板：不进引擎（scheme/mode 是占位值，选中时 UI 层拦下）
        assertTrue(InputMode.RARE.panel)
        // 双拼（2026-10-13）：引擎方案独立，键面复用 26 键（ImeScreen 的 else 臂）
        assertEquals(InputScheme.SHUANGPIN, InputMode.SHUANGPIN.scheme)
        assertEquals(EngineMode.PINYIN, InputMode.SHUANGPIN.engineMode)
        // 五笔（2026-10-14，M4）：同上（键面 26 键，方案 = 五笔 5）
        assertEquals(InputScheme.WUBI, InputMode.WUBI.scheme)
        assertEquals(EngineMode.PINYIN, InputMode.WUBI.engineMode)
    }

    @Test
    fun nineModesWithStyleLabels() {
        assertEquals(9, InputMode.entries.size)
        assertEquals(
            listOf(
                "Pinyin 26-key", "English 26-key", "Pinyin 9-key", "Pinyin 14-key",
                "Big 9-key", "Stroke keyboard", "Rare-character keyboard", "Pinyin Shuangpin", "Wubi",
            ),
            InputMode.entries.map { it.label },
        )
    }

    @Test
    fun layoutForDerivesFromEngineState() {
        // 英文模式恒 26 键（9 键上打英文没有候选路）
        assertEquals(
            InputMode.ENGLISH26,
            layoutFor(InputScheme.NINE, EngineMode.ENGLISH, InputMode.PINYIN9),
        )
        // 9 键方案下保留「大 9」记忆
        assertEquals(InputMode.BIG9, layoutFor(InputScheme.NINE, EngineMode.PINYIN, InputMode.BIG9))
        assertEquals(InputMode.PINYIN9, layoutFor(InputScheme.NINE, EngineMode.PINYIN, InputMode.PINYIN26))
        assertEquals(InputMode.PINYIN14, layoutFor(InputScheme.FOURTEEN, EngineMode.PINYIN, InputMode.PINYIN26))
        assertEquals(InputMode.STROKE, layoutFor(InputScheme.STROKE, EngineMode.PINYIN, InputMode.PINYIN26))
        assertEquals(InputMode.PINYIN26, layoutFor(InputScheme.FULL, EngineMode.TRADITIONAL, InputMode.PINYIN26))
        // 双拼：从引擎方案反推回双拼（否则键盘会把双拼当全键盘画 —— 键面相同但
        // 菜单选中项/后续行为会分叉）
        assertEquals(InputMode.SHUANGPIN, layoutFor(InputScheme.SHUANGPIN, EngineMode.PINYIN, InputMode.PINYIN26))
        assertEquals(InputMode.SHUANGPIN, layoutFor(InputScheme.SHUANGPIN, EngineMode.PINYIN, InputMode.SHUANGPIN))
        // 五笔同理（反推得回来，否则菜单选中项会落在「拼音26键」）
        assertEquals(InputMode.WUBI, layoutFor(InputScheme.WUBI, EngineMode.PINYIN, InputMode.PINYIN26))
    }
}
