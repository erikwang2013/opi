// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ClipAutoAcceptTest {

    @Test
    fun autoAcceptOnlyAppliesToIncomingOffersWhenBothSwitchesAreOn() {
        assertTrue(shouldAutoAcceptTransfer(outgoing = false, transferEnabled = true, autoAccept = true))
        assertFalse(shouldAutoAcceptTransfer(outgoing = true, transferEnabled = true, autoAccept = true))
        assertFalse(shouldAutoAcceptTransfer(outgoing = false, transferEnabled = false, autoAccept = true))
        assertFalse(shouldAutoAcceptTransfer(outgoing = false, transferEnabled = true, autoAccept = false))
    }

    @Test
    fun textLimitIsMeasuredInUtf8Bytes() {
        assertFalse(clipTextExceedsLimit("a".repeat(CLIP_TEXT_MAX_BYTES)))
        assertTrue(clipTextExceedsLimit("a".repeat(CLIP_TEXT_MAX_BYTES + 1)))
        // 10 万汉字 UTF-16 长度只有 10 万，但 UTF-8 约 300 KiB，必须提前拒绝。
        assertTrue(clipTextExceedsLimit("汉".repeat(100_000)))
    }
}
