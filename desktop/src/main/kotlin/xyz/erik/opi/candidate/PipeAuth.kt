// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 候选管道（v3，PRIMARY）握手认证：服务端/客户端共享用户私有 control.token，
//! 用双方随机 nonce 的 SHA-256 挑战应答确认对端身份；认证完成前不交换 show/ctl。
//! v1.31.23 旧 DLL 仍走无认证的 v2 兼容管道（过渡期；宿主重启后即消失）。

package xyz.erik.opi.candidate

import com.sun.jna.platform.win32.Kernel32
import com.sun.jna.platform.win32.WinNT
import com.sun.jna.ptr.IntByReference
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.security.SecureRandom

private const val AUTH_TIMEOUT_MS = 2_000L
private const val MAX_AUTH_LINE = 4096

private fun sha256Hex(text: String): String =
    MessageDigest.getInstance("SHA-256").digest(text.toByteArray(Charsets.UTF_8))
        .joinToString("") { "%02x".format(it.toInt() and 0xFF) }

internal fun pipeAuthProof(role: String, token: String, nonce: String): String =
    sha256Hex("opi-pipe-$role:$token:$nonce")

internal fun pipeAuthNonce(): String {
    val bytes = ByteArray(16)
    SecureRandom().nextBytes(bytes)
    return bytes.joinToString("") { "%02x".format(it.toInt() and 0xFF) }
}

internal fun pipeAuthHex(value: String, length: Int): Boolean =
    value.length == length && value.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' }

private fun constantTimeEquals(a: String, b: String): Boolean {
    if (a.length != b.length) return false
    var diff = 0
    for (i in a.indices) diff = diff or (a[i].code xor b[i].code)
    return diff == 0
}

private fun writePipeLine(pipe: WinNT.HANDLE, line: String): Boolean {
    val bytes = (line + "\n").toByteArray(Charsets.UTF_8)
    var off = 0
    while (off < bytes.size) {
        val written = IntByReference()
        val ok = Kernel32.INSTANCE.WriteFile(
            pipe, bytes.copyOfRange(off, bytes.size), bytes.size - off, written, null,
        )
        if (!ok || written.value <= 0) return false
        off += written.value
    }
    return true
}

/** 非阻塞轮询读一整行（与 PipeServer.readLoop 同风格，不阻塞 ConnectNamedPipe 之外）。 */
private fun readPipeLine(pipe: WinNT.HANDLE, timeoutMs: Long): String? {
    val deadline = System.nanoTime() + timeoutMs * 1_000_000L
    val pending = ByteArrayOutputStream()
    val buf = ByteArray(512)
    while (pending.size() <= MAX_AUTH_LINE) {
        val avail = IntByReference()
        if (!Kernel32.INSTANCE.PeekNamedPipe(pipe, null, 0, null, avail, null)) return null
        if (avail.value > 0) {
            val n = IntByReference()
            if (!Kernel32.INSTANCE.ReadFile(pipe, buf, minOf(buf.size, avail.value), n, null) || n.value <= 0) {
                return null
            }
            pending.write(buf, 0, n.value)
            val bytes = pending.toByteArray()
            val nl = bytes.indexOf('\n'.code.toByte())
            if (nl >= 0) return String(bytes, 0, nl, Charsets.UTF_8)
        } else if (System.nanoTime() >= deadline) {
            return null
        } else {
            Thread.sleep(2)
        }
    }
    return null
}

/**
 * 服务端握手：发送 challenge → 校验客户端 proof → 回 auth_ok（含服务端 proof）。
 * 失败/超时返回 false（调用方关闭该连接并重建单实例管道）。
 */
internal fun pipeAuthServerHandshake(pipe: WinNT.HANDLE, token: String): Boolean {
    val serverNonce = pipeAuthNonce()
    if (!writePipeLine(pipe, """{"nonce":"$serverNonce","type":"auth_challenge"}""")) return false
    val line = readPipeLine(pipe, AUTH_TIMEOUT_MS) ?: return false
    val obj = parseLine(line) ?: return false
    if ((obj["type"] as? JVal.JStr)?.v != "auth") return false
    val proof = (obj["proof"] as? JVal.JStr)?.v ?: return false
    val clientNonce = (obj["nonce"] as? JVal.JStr)?.v ?: return false
    if (!pipeAuthHex(clientNonce, 32)) return false
    val expected = pipeAuthProof("client", token, serverNonce)
    if (!constantTimeEquals(proof.lowercase(), expected)) return false
    val serverProof = pipeAuthProof("server", token, "$serverNonce:$clientNonce")
    return writePipeLine(pipe, """{"proof":"$serverProof","type":"auth_ok"}""")
}

internal fun pipeAuthNegotiatePayload(token: String, serverNonce: String, clientNonce: String): String {
    val proof = pipeAuthProof("client", token, serverNonce)
    return """{"nonce":"$clientNonce","proof":"$proof","type":"auth"}"""
}

internal fun pipeAuthServerAccept(clientNonce: String, serverNonce: String, token: String): String =
    """{"proof":"${pipeAuthProof("server", token, "$serverNonce:$clientNonce")}","type":"auth_ok"}"""
