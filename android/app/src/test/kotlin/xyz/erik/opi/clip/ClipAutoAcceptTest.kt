// SPDX-FileCopyrightText: 2026 erik.xyz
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
}
