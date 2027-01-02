// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import xyz.erik.opi.engine.EngineController
import xyz.erik.opi.engine.FakeEngine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** 9 键逐字态收尾：残余缓冲无候选时回车走 inputSpace 提交（2027-01-02）。 */
class KeyRouterPendingTest {
    @Test
    fun enterWithPendingFlushesViaInputSpaceInsteadOfSelect() {
        val fake = FakeEngine().apply {
            buf = "3"
            pending = "你好"
            spaceResult = "你好"
        }
        val ctrl = EngineController(fake)
        val commits = mutableListOf<String>()
        var enters = 0
        val r = KeyRouter(ctrl, { commits += it }, {}, { enters++ })
        r.handleEnter()
        assertEquals(listOf("你好"), commits)
        assertEquals(0, enters)
        assertTrue("逐字态回车不得走 select(0)", fake.selectCalls.isEmpty())
    }
}
