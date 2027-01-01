// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import org.junit.Assert.assertEquals
import org.junit.Test
import xyz.erik.opi.engine.EngineController
import xyz.erik.opi.engine.FakeEngine

/** 输入模式状态的两条回归：生僻字面板不覆盖落盘模式；手动切模式结束临时英文态。 */
class ImeStateModeRestartTest {
    private fun newState(fake: FakeEngine = FakeEngine()) =
        ImeState(EngineController(fake), commit = {}, debouncer = FakeDebouncer())

    @Test
    fun rarePanelDoesNotOverwriteInputModeOrPersist() {
        var persisted = 0
        val state = newState().apply { persist = { persisted++ } }
        state.selectInputMode(InputMode.PINYIN9)
        val afterNine = persisted
        state.selectInputMode(InputMode.RARE)
        assertEquals("生僻字面板不写输入模式", InputMode.PINYIN9, state.inputMode)
        assertEquals("生僻字面板不落盘", afterNine, persisted)
        assertEquals(ImeState.View.RARE, state.view)
        state.restore(InputMode.PINYIN9, KeyboardModes())
        assertEquals(InputMode.PINYIN9, state.inputMode)
    }

    @Test
    fun manualModeChangeEndsTransientEnglish() {
        val state = newState()
        state.selectInputMode(InputMode.PINYIN9)
        state.enterTransientEnglish()
        assertEquals(InputMode.ENGLISH26, state.inputMode)
        state.selectInputMode(InputMode.PINYIN14)
        state.leaveTransientEnglish()
        assertEquals("离开密码字段不得把用户刚选的新模式改回去", InputMode.PINYIN14, state.inputMode)
    }
}
