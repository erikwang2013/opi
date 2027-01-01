// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 设置窗 ⇄ 状态栏宿主 的**本机回环**控制通道。
//!
//! 为什么需要它：剪贴板内核挂在 `--statusbar` 常驻进程里（句柄不可跨线程，更不能跨进程）；
//! 设置窗可能是另一个进程（`--settings`）。两端靠一个只监听 loopback 的 TCP 端口 +
//! 端点文件（含随机 token）通信；端点文件权限按 600 收紧（Windows 上忽略）。
//!
//! 隐私：命令 `send` 会带**手动发送**的剪贴板文本（Wayland 的唯一通路）；应答与状态
//! 快照**只含元数据**，绝不回传文本。

package xyz.erik.opi.candidate

import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketTimeoutException
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.attribute.PosixFilePermissions
import java.security.MessageDigest

internal const val CLIP_CONTROL_MAX_LINE = 1024 * 1024
private const val CLIP_CONTROL_READ_MS = 2000
private const val CLIP_CONTROL_TIMEOUT_MS = 1500

/** 内核的 256 KiB 上限按 UTF-8 字节算；宿主必须用同一口径预检。 */
internal const val CLIP_TEXT_MAX_BYTES = 256 * 1024
internal fun clipTextTooLarge(text: String): Boolean =
    text.toByteArray(Charsets.UTF_8).size > CLIP_TEXT_MAX_BYTES

internal fun clipDataDir(): Path = dictsDir().parent.resolve("clip")

internal fun clipControlPath(): Path = clipDataDir().resolve("control.json")

internal sealed interface ClipCommand {
    data class SetEnabled(val on: Boolean) : ClipCommand
    /** 自定义设备名；重启内核后新名字随 beacon/配对握手广播。 */
    data class SetDeviceName(val name: String) : ClipCommand
    data class Pair(val peer: String) : ClipCommand
    data class Probe(val ip: String) : ClipCommand
    data class Confirm(val peer: String, val accept: Boolean) : ClipCommand
    data class Forget(val peer: String) : ClipCommand

    /** 手动发送（Wayland）：文本只在内存里过一手，不落盘、不记日志。 */
    data class SendText(val text: String) : ClipCommand

    /** 文本/剪贴板路由；空串 = 该方向全部已配对设备。 */
    data class SetTextRoutes(val send: String, val receive: String) : ClipCommand

    /** 文件/文件夹传输：清单只含本机绝对路径，FFI 在宿主线程上展开目录。 */
    data class SendFiles(val peer: String, val filesJson: String) : ClipCommand
    data class RespondTransfer(val id: String, val accept: Boolean, val saveDir: String?) : ClipCommand
    /** 默认接收策略：入站 offer 到达时按此自动答复（saveDir 为空 = 默认接收目录）。 */
    data class SetTransferPolicy(val autoAccept: Boolean, val saveDir: String) : ClipCommand
    data class CancelTransfer(val id: String) : ClipCommand
    /** 清掉已结束（完成/失败/取消）的传输记录。 */
    data object ClearFinishedTransfers : ClipCommand
}

private fun writeJson(socket: Socket, json: String) {
    socket.getOutputStream().write((json + "\n").toByteArray(Charsets.UTF_8))
    socket.getOutputStream().flush()
}

private fun replyError(socket: Socket, message: String) {
    writeJson(socket, "{\"ok\":false,\"error\":${jsonString(message)}}")
}

/** 按字节有界读一行（最多 CLIP_CONTROL_MAX_LINE+1 字节，返回该长度数组表示超限）。 */
private fun readBoundedLine(input: java.io.InputStream): ByteArray {
    val buf = ByteArray(CLIP_CONTROL_MAX_LINE + 1)
    var n = 0
    while (n < buf.size) {
        val b = input.read()
        if (b < 0 || b == '\n'.code) break
        buf[n++] = b.toByte()
    }
    return if (n == buf.size) buf else buf.copyOf(n)
}

/**
 * 本机控制服务器。所有命令都只**入队**（真正的 FFI 调用在宿主剪贴板线程上），
 * `status` 直接读宿主维护的不可变快照。
 */
internal class ClipControlServer(
    private val controlFile: Path,
    private val token: String,
    private val status: () -> String,
    private val enqueue: (ClipCommand) -> Unit,
) {
    @Volatile private var closed = false
    private var server: ServerSocket? = null
    private var thread: Thread? = null

    fun start() {
        thread = Thread({ run() }, "opi-clip-control").apply {
            isDaemon = true
            start()
        }
    }

    private fun run() {
        val ss = try {
            ServerSocket(0, 16, InetAddress.getLoopbackAddress()).also {
                it.soTimeout = 250
                server = it
            }
        } catch (_: Exception) {
            return
        }
        try {
            writeEndpoint(ss.localPort)
        } catch (_: Exception) {
            runCatching { ss.close() }
            return
        }
        try {
            while (!closed) {
                val socket = try {
                    ss.accept()
                } catch (_: SocketTimeoutException) {
                    continue
                } catch (_: Exception) {
                    if (closed) break else continue
                }
                socket.use { handle(it) }
            }
        } finally {
            runCatching { Files.deleteIfExists(controlFile) }
            runCatching { ss.close() }
        }
    }

    private fun writeEndpoint(port: Int) {
        Files.createDirectories(controlFile.parent)
        val text = "{\"port\":$port,\"token\":${jsonString(token)}}\n"
        // 临时文件先收成 0600 再改名，token 不会有世界可读的窗口。
        val tmp = Files.createTempFile(controlFile.parent, ".clip-control.", ".tmp")
        try {
            runCatching {
                Files.setPosixFilePermissions(tmp, PosixFilePermissions.fromString("rw-------"))
            }
            Files.writeString(tmp, text)
            try {
                Files.move(
                    tmp, controlFile,
                    java.nio.file.StandardCopyOption.REPLACE_EXISTING,
                    java.nio.file.StandardCopyOption.ATOMIC_MOVE,
                )
            } catch (_: Exception) {
                Files.move(tmp, controlFile, java.nio.file.StandardCopyOption.REPLACE_EXISTING)
            }
            runCatching {
                Files.setPosixFilePermissions(controlFile, PosixFilePermissions.fromString("rw-------"))
            }
        } finally {
            runCatching { Files.deleteIfExists(tmp) }
        }
    }

    private fun handle(socket: Socket) {
        socket.soTimeout = CLIP_CONTROL_READ_MS
        // 有界读一行：不能用 readLine()（对端不发换行就一直涨内存，token 校验还在读完之后）。
        val bytes = try {
            readBoundedLine(socket.getInputStream())
        } catch (_: Exception) {
            return
        }
        if (bytes.size > CLIP_CONTROL_MAX_LINE) {
            replyError(socket, "Control request too large")
            return
        }
        val line = String(bytes, Charsets.UTF_8)
        val m = parseLine(line) ?: run {
            replyError(socket, "Control request is not valid JSON")
            return
        }
        val given = (m["token"] as? JVal.JStr)?.v
        if (given == null || !MessageDigest.isEqual(
                given.toByteArray(Charsets.UTF_8),
                token.toByteArray(Charsets.UTF_8),
            )
        ) {
            replyError(socket, "Invalid token")
            return
        }
        when ((m["cmd"] as? JVal.JStr)?.v) {
            "status" -> writeJson(socket, status())
            "enable" -> {
                val on = (m["on"] as? JVal.JBool)?.v
                if (on == null) return replyError(socket, "enable is missing on")
                enqueue(ClipCommand.SetEnabled(on))
                writeJson(socket, "{\"ok\":true}")
            }
            "probe" -> {
                val ip = (m["ip"] as? JVal.JStr)?.v?.trim().orEmpty()
                if (ip.isEmpty() || ip.length > 64) return replyError(socket, "Invalid IP address")
                enqueue(ClipCommand.Probe(ip))
                writeJson(socket, "{\"ok\":true}")
            }
            "pair", "forget" -> {
                val peer = peerArg(m) ?: return replyError(socket, "peer must be 32 hex characters")
                enqueue(
                    if ((m["cmd"] as? JVal.JStr)?.v == "pair") {
                        ClipCommand.Pair(peer)
                    } else {
                        ClipCommand.Forget(peer)
                    },
                )
                writeJson(socket, "{\"ok\":true}")
            }
            "confirm" -> {
                val peer = peerArg(m) ?: return replyError(socket, "peer must be 32 hex characters")
                val accept = (m["accept"] as? JVal.JBool)?.v
                    ?: return replyError(socket, "confirm is missing accept")
                enqueue(ClipCommand.Confirm(peer, accept))
                writeJson(socket, "{\"ok\":true}")
            }
            "send" -> {
                val text = (m["text"] as? JVal.JStr)?.v
                    ?: return replyError(socket, "send is missing text")
                if (clipTextTooLarge(text)) {
                    return replyError(socket, "Text exceeds the 256 KiB limit")
                }
                enqueue(ClipCommand.SendText(text))
                writeJson(socket, "{\"ok\":true}")
            }
            "send_files" -> {
                val peer = peerArg(m) ?: return replyError(socket, "peer must be 32 hex characters")
                val files = (m["files"] as? JVal.JStr)?.v
                    ?: return replyError(socket, "send_files is missing files")
                val picks = parseTransferFiles(files)
                    ?: return replyError(socket, "files list is invalid or exceeds the limit")
                enqueue(ClipCommand.SendFiles(peer, encodeTransferFiles(picks)))
                writeJson(socket, "{\"ok\":true}")
            }
            "respond_transfer" -> {
                val id = transferArg(m) ?: return replyError(socket, "transfer id must be 32 hex characters")
                val accept = (m["accept"] as? JVal.JBool)?.v
                    ?: return replyError(socket, "respond_transfer is missing accept")
                val saveDir = (m["save_dir"] as? JVal.JStr)?.v?.takeIf { it.isNotEmpty() }
                if (accept) {
                    val valid = saveDir != null && saveDir.length <= 4096 &&
                        runCatching { java.nio.file.Paths.get(saveDir).isAbsolute }.getOrDefault(false)
                    if (!valid) return replyError(socket, "Accepting a transfer requires an absolute save_dir")
                }
                enqueue(ClipCommand.RespondTransfer(id, accept, saveDir))
                writeJson(socket, "{\"ok\":true}")
            }
            "cancel_transfer" -> {
                val id = transferArg(m) ?: return replyError(socket, "transfer id must be 32 hex characters")
                enqueue(ClipCommand.CancelTransfer(id))
                writeJson(socket, "{\"ok\":true}")
            }
            "transfer_policy" -> {
                val autoAccept = (m["auto_accept"] as? JVal.JBool)?.v
                    ?: return replyError(socket, "transfer_policy is missing auto_accept")
                val saveDir = (m["save_dir"] as? JVal.JStr)?.v.orEmpty()
                if (saveDir.length > 4096) return replyError(socket, "save_dir is too long")
                enqueue(ClipCommand.SetTransferPolicy(autoAccept, saveDir))
                writeJson(socket, "{\"ok\":true}")
            }
            "clear_finished_transfers" -> {
                enqueue(ClipCommand.ClearFinishedTransfers)
                writeJson(socket, "{\"ok\":true}")
            }
            "text_routes" -> {
                val send = routeArg(m, "send")
                    ?: return replyError(socket, "send must be empty or 32 hex characters")
                val receive = routeArg(m, "receive")
                    ?: return replyError(socket, "receive must be empty or 32 hex characters")
                enqueue(ClipCommand.SetTextRoutes(send, receive))
                writeJson(socket, "{\"ok\":true}")
            }
            "stop" -> {
                enqueue(ClipCommand.SetEnabled(false))
                writeJson(socket, "{\"ok\":true}")
            }
            else -> replyError(socket, "Unknown command")
        }
    }

    private fun peerArg(m: Map<String, JVal>): String? =
        (m["peer"] as? JVal.JStr)?.v?.takeIf { it.matches(Regex("[0-9a-fA-F]{32}")) }

    private fun transferArg(m: Map<String, JVal>): String? =
        (m["id"] as? JVal.JStr)?.v?.takeIf { it.matches(Regex("[0-9a-fA-F]{32}")) }

    private fun routeArg(m: Map<String, JVal>, key: String): String? =
        (m[key] as? JVal.JStr)?.v
            ?.takeIf { it.isEmpty() || it.matches(Regex("[0-9a-fA-F]{32}")) }

    fun close() {
        closed = true
        runCatching { server?.close() }
        runCatching { thread?.join(500) }
        runCatching { Files.deleteIfExists(controlFile) }
    }
}

// ---------- 客户端（设置窗侧） ----------

private data class ClipEndpoint(val port: Int, val token: String)

private fun readClipEndpoint(): ClipEndpoint? {
    val text = try {
        Files.readString(clipControlPath())
    } catch (_: Exception) {
        return null
    }
    val m = parseLine(text) ?: return null
    val port = (m["port"] as? JVal.JNum)?.v?.toInt() ?: return null
    val token = (m["token"] as? JVal.JStr)?.v ?: return null
    if (port !in 1..65535 || token.length < 16) return null
    return ClipEndpoint(port, token)
}

internal object ClipClient {
    /** 发送一条带 token 的请求；失败（宿主没起/超时）→ null。端点只用调用方这一份快照。 */
    private fun request(ep: ClipEndpoint, body: String): String? {
        return try {
            Socket().use { s ->
                s.connect(InetSocketAddress(InetAddress.getLoopbackAddress(), ep.port), 600)
                s.soTimeout = CLIP_CONTROL_TIMEOUT_MS
                s.getOutputStream().write((body + "\n").toByteArray(Charsets.UTF_8))
                s.getOutputStream().flush()
                BufferedReader(InputStreamReader(s.getInputStream(), Charsets.UTF_8)).readLine()
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun command(ep: ClipEndpoint, fields: String): Boolean {
        val answer = request(
            ep,
            "{\"token\":${jsonString(ep.token)},\"cmd\":$fields}",
        ) ?: return false
        return (parseLine(answer)?.get("ok")) == JVal.JBool(true)
    }

    private fun command(fields: String): Boolean {
        val ep = readClipEndpoint() ?: return false
        return command(ep, fields)
    }

    fun status(): ClipStatus? {
        val ep = readClipEndpoint() ?: return null
        return request(ep, "{\"token\":${jsonString(ep.token)},\"cmd\":\"status\"}")
            ?.let(::parseClipStatus)
    }

    fun setEnabled(on: Boolean): Boolean = command("\"enable\",\"on\":$on")

    fun pair(peer: String): Boolean = command("\"pair\",\"peer\":${jsonString(peer)}")

    fun probe(ip: String): Boolean = command("\"probe\",\"ip\":${jsonString(ip)}")

    fun confirm(peer: String, accept: Boolean): Boolean =
        command("\"confirm\",\"peer\":${jsonString(peer)},\"accept\":$accept")

    fun forget(peer: String): Boolean = command("\"forget\",\"peer\":${jsonString(peer)}")

    fun sendText(text: String): Boolean = command("\"send\",\"text\":${jsonString(text)}")

    fun setTextRoutes(send: String, receive: String): Boolean =
        command("\"text_routes\",\"send\":${jsonString(send)},\"receive\":${jsonString(receive)}")

    fun sendFiles(peer: String, filesJson: String): Boolean =
        command("\"send_files\",\"peer\":${jsonString(peer)},\"files\":${jsonString(filesJson)}")

    fun respondTransfer(id: String, accept: Boolean, saveDir: String?): Boolean {
        val fields = buildString {
            append("\"respond_transfer\",\"id\":").append(jsonString(id))
            append(",\"accept\":").append(accept)
            if (saveDir != null) append(",\"save_dir\":").append(jsonString(saveDir))
        }
        return command(fields)
    }

    fun cancelTransfer(id: String): Boolean =
        command("\"cancel_transfer\",\"id\":${jsonString(id)}")

    fun setTransferPolicy(autoAccept: Boolean, saveDir: String): Boolean =
        command(
            "\"transfer_policy\",\"auto_accept\":$autoAccept,\"save_dir\":${jsonString(saveDir)}",
        )

    fun clearFinishedTransfers(): Boolean = command("\"clear_finished_transfers\"")

    fun stop(): Boolean = command("\"stop\"")
}
