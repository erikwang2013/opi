// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 传输的宿主侧执行器：只在剪贴板 owner 线程上调用，句柄不跨线程。
//!
//! 状态归约是纯逻辑（TransferProtocol.kt），这里只做三件事：调用 `opi_clip_*transfer*`
//! FFI、把结果写进 [TransferUiState]、把失败原因交给宿主显示。目录展开与上限的最终
//! 裁决仍在内核（`transfer::validate_send`），宿主侧的预检只是提前拦。

package xyz.erik.opi.candidate

import com.sun.jna.Pointer

/** 内核 last_error；空串时给一条通用原因。 */
internal fun readLastError(f: OpiClipFfi): String {
    val message = runCatching { f.opi_clip_last_error().takeText(f) }.getOrNull().orEmpty()
    return message.takeIf { it.isNotBlank() } ?: "Clipboard core call failed"
}

/** 异常文本可能带路径/端口，但不会带剪贴板内容；只留类型 + 短消息。 */
internal fun transportError(t: Throwable): String =
    "Clipboard core exception: ${t.javaClass.simpleName}" +
        (t.message?.take(120)?.let { ": $it" } ?: "")

internal class TransferService(
    private val ffi: () -> OpiClipFfi?,
    private val handle: () -> Pointer?,
    private val enabled: () -> Boolean,
    private val reportError: (String?) -> Unit,
) {
    var state: TransferUiState = TransferUiState()
        private set
    private var autoAccept = false
    private var saveDir = ""

    /** 设置宿主侧「默认接收」策略；saveDir 为空 = Downloads/opi。 */
    fun setPolicy(autoAccept: Boolean, saveDir: String) {
        this.autoAccept = autoAccept
        this.saveDir = saveDir
    }

    /** 关闭传输时清空：既不显示旧卡片，也不保留任何待处理 ID。 */
    fun reset() {
        state = TransferUiState()
    }

    /** 清掉已结束（完成/失败/取消）的记录；进行中与等待应答的保留。 */
    fun clearFinished() {
        state = state.clearFinished()
    }

    fun apply(event: TransferEvent) {
        state = state.apply(event)
        if (autoAccept && enabled() && event is TransferEvent.Offer && !event.outgoing) {
            val custom = if (transferSaveDirError(saveDir) == null) saveDir else ""
            respond(event.transferId, true, effectiveTransferSaveDir(custom).toString())
        }
    }

    fun send(peer: String, filesJson: String) {
        val f = ffi()
        val h = handle()
        if (!enabled() || f == null || h == null) {
            reportError("Transfer core is not running; not sent")
            return
        }
        val peerArg = Utf16Arg(peer)
        val filesArg = Utf16Arg(filesJson)
        val id = try {
            f.opi_clip_send_files(
                h, peerArg.memory, peerArg.len, filesArg.memory, filesArg.len,
            ).takeText(f)
        } catch (t: Throwable) {
            reportError(transportError(t))
            return
        }
        // 空串 = 失败（未配对/未连接/超限）；详情在内核 last_error。
        reportError(if (id.isEmpty()) readLastError(f) else null)
    }

    fun respond(id: String, accept: Boolean, saveDir: String?) {
        val f = ffi()
        val h = handle()
        if (!enabled() || f == null || h == null) {
            fail(id, "Transfer engine is not running")
            return
        }
        if (accept && saveDir.isNullOrEmpty()) {
            fail(id, "Accepting a transfer requires a save folder")
            return
        }
        val idArg = Utf16Arg(id)
        val dir = saveDir?.takeIf { it.isNotEmpty() }?.let(::Utf16Arg)
        val ok = try {
            f.opi_clip_respond_transfer(
                h, idArg.memory, idArg.len, if (accept) 1.toByte() else 0.toByte(),
                dir?.memory, dir?.len ?: 0L,
            ) != 0.toByte()
        } catch (t: Throwable) {
            fail(id, transportError(t))
            return
        }
        if (!ok) {
            fail(id, readLastError(f))
        } else {
            state = state.mark(id, if (accept) TransferState.ACTIVE else TransferState.CANCELED)
            reportError(null)
        }
    }

    fun cancel(id: String) {
        val f = ffi()
        val h = handle()
        if (!enabled() || f == null || h == null) {
            reportError("Transfer engine is not running")
            return
        }
        val idArg = Utf16Arg(id)
        val ok = try {
            f.opi_clip_cancel_transfer(h, idArg.memory, idArg.len) != 0.toByte()
        } catch (t: Throwable) {
            reportError(transportError(t))
            return
        }
        reportError(if (ok) null else readLastError(f))
    }

    private fun fail(id: String, message: String) {
        state = state.mark(id, TransferState.FAILED, message)
        reportError(message)
    }
}
