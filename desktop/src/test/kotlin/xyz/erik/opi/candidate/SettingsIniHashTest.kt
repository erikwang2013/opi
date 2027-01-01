// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.candidate

import org.junit.Assert.assertEquals
import org.junit.Test

class SettingsIniHashTest {
    @Test
    fun `ini values keep hash characters while comments still strip`() {
        val s = OpSettings.fromIni(
            "TransferSaveDir=/home/u/My#Files\nClipDeviceName=desk#1\nLearn=False # 关掉\n",
        )
        assertEquals("/home/u/My#Files", s.transferSaveDir)
        assertEquals("desk#1", s.clipDeviceName)
        assertEquals(false, s.learn)
    }
}
