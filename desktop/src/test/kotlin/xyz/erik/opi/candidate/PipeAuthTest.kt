// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.candidate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PipeAuthTest {
    private val token = "a".repeat(64)
    private val serverNonce = "b".repeat(32)
    private val clientNonce = "c".repeat(32)

    @Test
    fun `challenge response vectors match the rust client format`() {
        assertEquals(
            "660f1be7f732900df9a51e2ad3fff81cb29f6e37a3962dce74588e9f7bee7af4",
            pipeAuthProof("client", token, serverNonce),
        )
        assertEquals(
            "df9f44514e75a9104dc8a39645e3a0fbb16001c70519ab8cb65b68206a08c500",
            pipeAuthProof("server", token, "$serverNonce:$clientNonce"),
        )
    }

    @Test
    fun `server proof payload is bound to both nonces`() {
        val payload = pipeAuthServerAccept(clientNonce, serverNonce, token)
        assertTrue(payload.contains("\"type\":\"auth_ok\""))
        assertTrue(payload.contains("df9f44514e75a9104dc8a39645e3a0fbb16001c70519ab8cb65b68206a08c500"))
        assertFalse(pipeAuthServerAccept("d".repeat(32), serverNonce, token).contains("df9f4451"))
    }

    @Test
    fun `nonces are hex and fresh`() {
        val a = pipeAuthNonce()
        val b = pipeAuthNonce()
        assertTrue(pipeAuthHex(a, 32))
        assertTrue(pipeAuthHex(b, 32))
        assertFalse(a == b)
    }
}
