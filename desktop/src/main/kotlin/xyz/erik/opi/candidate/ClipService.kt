// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 跨设备剪贴板宿主：专用线程独占 thread-confined FFI 句柄；[ClipControlServer] 只入队命令。

package xyz.erik.opi.candidate

import com.sun.jna.Pointer
import java.nio.file.Files
import java.security.SecureRandom
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

private const val PEER_REFRESH_MS = 1000L
private const val EVENT_POLL_MS = 100
private const val IDLE_POLL_MS = 200L
private const val LOCAL_POLL_MS = 300L
private const val CORE_RETRY_NS = 2_000_000_000L

internal class ClipService {
    private val windows = isWindows()
    private val mode = currentClipMode(windows)
    private val deviceNameState = ClipDeviceNameState(
        System.getenv("COMPUTERNAME") ?: System.getenv("HOSTNAME"),
    )
    private val commands = LinkedBlockingQueue<ClipCommand>()
    private val token = randomToken()

    @Volatile private var enabled = false
    @Volatile private var closed = false
    @Volatile private var snapshot: String = ""
    private var thread: Thread? = null
    private var control: ClipControlServer? = null
    // ---- 以下字段只在剪贴板线程上读写 ----
    private var ffi: OpiClipFfi? = null
    private var ffiLoadAttempted = false
    private var ffiError: String? = null
    private var handle: Pointer? = null
    private var adapter: ClipboardAdapter? = null
    private var peers: List<ClipPeer> = emptyList()
    /// 文本/剪贴板路由；空串 = 该方向全部已配对设备。
    private var textRoutes = "" to ""
    private var ui = ClipUiState()
    private val transfers = TransferService(
        ffi = { ffi },
        handle = { handle },
        enabled = { enabled },
        reportError = { message -> ui = ui.copy(lastError = message) },
    )
    private val autoClipboard = AutoClipboardGate(
        enabled = { enabled },
        trustedPeerCount = { peers.count { it.trusted } },
        publish = ::publish,
    )
    private var lastPeersAt = 0L
    private var lastLocalAt = 0L
    private var lastCoreAttempt = 0L
    private var lastLanCheck = 0L

    /** 内核启动时实际使用的地址；换网（WSL→Wi-Fi、DHCP 换段）时据此重启。 */
    private var coreLanIp: String? = null
    private var coreLanPrefix: Int? = null
    private var beaconsSent = 0L
    private var beaconsReceived = 0L
    init {
        publishSnapshot()
    }

    fun start() {
        thread = Thread({ run() }, "opi-clip").apply {
            isDaemon = true
            start()
        }
        control = ClipControlServer(
            controlFile = clipControlPath(),
            token = token,
            status = { snapshot },
            enqueue = { commands.offer(it) },
        ).also { it.start() }
        runCatching {
            Runtime.getRuntime().addShutdownHook(Thread({ close() }, "opi-clip-stop"))
        }
    }

    fun setEnabled(on: Boolean) {
        if (!closed) commands.offer(ClipCommand.SetEnabled(on))
    }

    fun setDeviceName(name: String) {
        if (!closed) commands.offer(ClipCommand.SetDeviceName(name))
    }

    fun close() {
        if (closed) return
        closed = true
        runCatching { control?.close() }
        runCatching { thread?.join(1500) }
    }
    // ---------- 循环（剪贴板线程） ----------

    private fun run() {
        try {
            while (!closed) {
                // 首条命令必须真正处理：只判空会把单发的 SetEnabled 永远吞掉（传输开不起来）。
                val first = commands.poll(if (enabled) 0L else IDLE_POLL_MS, TimeUnit.MILLISECONDS)
                if (first != null) {
                    handleCommand(first)
                    while (true) handleCommand(commands.poll() ?: break)
                }
                if (closed) break
                if (!enabled) continue
                ensureCore()
                val f = ffi ?: run {
                    Thread.sleep(IDLE_POLL_MS)
                    continue
                }
                val h = handle ?: run {
                    Thread.sleep(IDLE_POLL_MS)
                    continue
                }
                pollLocal()
                pollEvents(f, h)
                maybeRefreshPeers(f, h)
                maybeFollowNetwork()
            }
        } finally {
            stopCore()
        }
    }

    private fun handleCommand(cmd: ClipCommand) {
        when (cmd) {
            is ClipCommand.SetEnabled -> setEnabledState(cmd.on)
            is ClipCommand.SetDeviceName -> setDeviceNameState(cmd.name)
            is ClipCommand.Pair -> withPeer(cmd.peer) { f, h, arg ->
                f.opi_clip_pair_start(h, arg.memory, arg.len)
            }
            is ClipCommand.Probe -> {
                val f = ffi
                val h = handle
                if (f != null && h != null) {
                    val arg = Utf16Arg(cmd.ip)
                    if (f.opi_clip_probe(h, arg.memory, arg.len) == 0.toByte()) {
                        ui = ui.copy(lastError = readLastError(f))
                    } else {
                        ui = ui.copy(lastError = null)
                    }
                } else {
                    ui = ui.copy(lastError = "Clipboard engine is not ready; try again shortly")
                }
                publishSnapshot()
            }
            is ClipCommand.Confirm -> withPeer(cmd.peer) { f, h, arg ->
                f.opi_clip_pair_confirm(
                    h, arg.memory, arg.len, if (cmd.accept) 1.toByte() else 0.toByte(),
                )
            }
            is ClipCommand.Forget -> {
                withPeer(cmd.peer) { f, h, arg ->
                    f.opi_clip_forget_peer(h, arg.memory, arg.len)
                }
                refreshPeersNow()
            }
            is ClipCommand.SendText -> {
                if (!enabled) {
                    ui = ui.copy(lastError = "Cross-device clipboard is off; not sent")
                    publishSnapshot()
                    return
                }
                if (cmd.text.length > CLIP_TEXT_MAX_CHARS) {
                    ui = ui.copy(lastError = "Text exceeds the 256 KiB limit and was not sent")
                    publishSnapshot()
                } else {
                    publish(cmd.text)
                }
            }
            is ClipCommand.SetTextRoutes -> {
                textRoutes = cmd.send to cmd.receive
                val f = ffi
                val h = handle
                if (f != null && h != null) {
                    val error = runCatching { setClipTextRoutes(f, h, textRoutes) }
                        .getOrElse { transportError(it) }
                    if (error != null) ui = ui.copy(lastError = error)
                    publishSnapshot()
                }
            }
            is ClipCommand.SendFiles -> {
                transfers.send(cmd.peer, cmd.filesJson)
                publishSnapshot()
            }
            is ClipCommand.RespondTransfer -> {
                transfers.respond(cmd.id, cmd.accept, cmd.saveDir)
                publishSnapshot()
            }
            is ClipCommand.CancelTransfer -> { transfers.cancel(cmd.id); publishSnapshot() }
            is ClipCommand.ClearFinishedTransfers -> { transfers.clearFinished(); publishSnapshot() }
        }
    }
    /** 改名要在已运行时重建内核：beacon/握手里的名字是启动时快照。 */
    private fun setDeviceNameState(custom: String) {
        if (!deviceNameState.update(custom)) return
        if (enabled) {
            destroyCore()
            peers = emptyList()
            transfers.reset()
            ensureCore()
        }
        publishSnapshot()
    }

    private fun setEnabledState(on: Boolean) {
        if (on) {
            if (enabled && handle != null) return
            enabled = true
            ffiLoadAttempted = false
            lastCoreAttempt = 0L
            ui = ui.copy(lastError = null)
            publishSnapshot()
        } else {
            if (!enabled && handle == null) return
            stopCore()
            peers = emptyList()
            ui = ClipUiState()
            transfers.reset()
            publishSnapshot()
        }
    }

    /** 在剪贴板线程上执行一条 peer 命令；peer 参数缓冲活到调用结束。 */
    private inline fun withPeer(peer: String, call: (OpiClipFfi, Pointer, Utf16Arg) -> Byte) {
        val f = ffi
        val h = handle
        if (f == null || h == null) {
            ui = ui.copy(lastError = "剪贴板内核未启动")
            publishSnapshot()
            return
        }
        val arg = Utf16Arg(peer)
        try {
            if (call(f, h, arg) == 0.toByte()) {
                ui = ui.copy(lastError = readLastError(f))
            } else {
                ui = ui.copy(lastError = null)
            }
        } catch (t: Throwable) {
            ui = ui.copy(lastError = transportError(t))
        }
        publishSnapshot()
    }
    // ---------- 内核生命周期 ----------

    private fun ensureCore() {
        if (handle != null) return
        val now = System.nanoTime()
        if (lastCoreAttempt != 0L && now - lastCoreAttempt < CORE_RETRY_NS) return
        lastCoreAttempt = now

        val f = ffi ?: run {
            if (ffiLoadAttempted) return
            ffiLoadAttempted = true
            when (val loaded = loadClipFfi()) {
                is FfiLoad.Loaded -> {
                    ffi = loaded.ffi
                    ffiError = null
                    loaded.ffi
                }
                is FfiLoad.Unavailable -> {
                    ffiError = loaded.reason
                    publishSnapshot()
                    null
                }
            }
        } ?: return

        try {
            Files.createDirectories(clipDataDir())
        } catch (t: Throwable) {
            ui = ui.copy(lastError = "无法创建数据目录：${t.javaClass.simpleName}")
            publishSnapshot()
            return
        }
        val lan = localLanAddress()
        val config = Utf16Arg(
            clipConfigJson(
                clipDataDir().toString(),
                deviceNameState.current,
                advertiseIp = lan?.ip,
                advertisePrefix = lan?.prefix,
            ),
        )
        val clip = f.opi_clip_create(config.memory, config.len)
        if (clip == null) {
            ui = ui.copy(lastError = readLastError(f))
            publishSnapshot()
            return
        }
        if (f.opi_clip_start(clip) == 0.toByte()) {
            val why = readLastError(f)
            f.opi_clip_destroy(clip)
            ui = ui.copy(lastError = why)
            publishSnapshot()
            return
        }
        handle = clip
        val routeError = runCatching { setClipTextRoutes(f, clip, textRoutes) }
            .getOrElse { transportError(it) }
        if (routeError != null) ui = ui.copy(lastError = routeError)
        coreLanIp = lan?.ip
        coreLanPrefix = lan?.prefix
        adapter = createClipboardAdapter(windows, mode)
        if (adapter == null) {
            ui = ui.copy(lastError = "剪贴板适配器不可用（当前桌面环境不支持）")
        } else {
            ui = ui.copy(lastError = null)
        }
        peers = emptyList()
        lastPeersAt = 0L
        lastLocalAt = 0L
        publishSnapshot()
    }
    private fun stopCore() {
        destroyCore()
        enabled = false
        publishSnapshot()
    }

    private fun destroyCore() {
        val f = ffi
        val h = handle
        if (f != null && h != null) {
            runCatching { f.opi_clip_stop(h) }
            runCatching { f.opi_clip_destroy(h) }
        }
        handle = null
        coreLanIp = null
        coreLanPrefix = null
        beaconsSent = 0L
        beaconsReceived = 0L
        runCatching { adapter?.close() }
        adapter = null
    }

    /** 5 秒查一次：没有已发现设备时，若局域网地址变了就按新网卡重建内核。 */
    private fun maybeFollowNetwork() {
        val now = System.nanoTime()
        if (lastLanCheck != 0L && now - lastLanCheck < 5_000_000_000L) return
        lastLanCheck = now
        if (peers.isNotEmpty()) return
        val lan = localLanAddress() ?: return
        if (lan.ip == coreLanIp) return
        destroyCore()
        lastCoreAttempt = 0L
        ensureCore()
    }

    // ---------- 本机 → 远端 ----------

    private fun pollLocal() {
        val now = System.nanoTime()
        if ((now - lastLocalAt) / 1_000_000L < LOCAL_POLL_MS) return
        lastLocalAt = now
        val text = try {
            adapter?.poll()
        } catch (t: Throwable) {
            ui = ui.copy(lastError = transportError(t))
            publishSnapshot()
            null
        } ?: return
        if (text.length > CLIP_TEXT_MAX_CHARS) {
            ui = ui.copy(lastError = "Local clipboard text exceeds 256 KiB and was not sent")
            publishSnapshot()
            return
        }
        // 自动剪贴板只在有已信任设备时才发布；逐会话过滤仍由内核负责。
        autoClipboard.onLocalText(text)
    }

    private fun publish(text: String) {
        val f = ffi
        val h = handle
        if (f == null || h == null) {
            ui = ui.copy(lastError = "剪贴板内核未启动，未发送")
            publishSnapshot()
            return
        }
        val arg = Utf16Arg(text)
        val rc = try {
            f.opi_clip_local_text(h, arg.memory, arg.len)
        } catch (t: Throwable) {
            ui = ui.copy(lastError = transportError(t))
            publishSnapshot()
            return
        }
        // 0 = 已发布，1 = 防回环抑制（正常），-1 = 失败。
        ui = ui.copy(lastError = if (rc < 0) readLastError(f) else null)
        publishSnapshot()
    }
    // ---------- 远端 → 本机 ----------

    private fun pollEvents(f: OpiClipFfi, h: Pointer) {
        val json = try {
            f.opi_clip_poll_event(h, EVENT_POLL_MS).takeText(f)
        } catch (t: Throwable) {
            ui = ui.copy(lastError = transportError(t))
            publishSnapshot()
            return
        }
        if (json.isEmpty()) return
        val event = parseClipEvent(json) ?: return
        if (event is ClipEvent.ClipboardReceived) {
            val next = ui.applyEvent(event)
            if (next === ui) return // 同一 event_id 重复投递：不重复写、不重复提示
            ui = next
            val written = adapter?.write(event.text) ?: false
            if (!written) {
                ui = ui.copy(lastError = "收到远端内容，但写入本机剪贴板失败")
            }
        } else if (event is ClipEvent.Transfer) {
            transfers.apply(event.event)
        } else {
            val pendingBefore = ui.pending.size
            ui = ui.applyEvent(event)
            if (ui.pending.size != pendingBefore || event is ClipEvent.PairingFinished) {
                refreshPeersNow()
            }
        }
        publishSnapshot()
    }

    private fun maybeRefreshPeers(f: OpiClipFfi, h: Pointer) {
        val now = System.nanoTime()
        if ((now - lastPeersAt) / 1_000_000L < PEER_REFRESH_MS) return
        lastPeersAt = now
        val json = runCatching { f.opi_clip_peers(h).takeText(f) }.getOrNull() ?: return
        applyPeers(parseClipPeers(json))
        refreshCoreStats(f, h)
    }

    /** 每秒读一次核心状态：发现计数 + 核心真正绑定的地址（设置页诊断用）。 */
    private fun refreshCoreStats(f: OpiClipFfi, h: Pointer) {
        val json = runCatching { f.opi_clip_status(h).takeText(f) }.getOrNull() ?: return
        val m = parseLine(json) ?: return
        val sent = (m["beacons_sent"] as? JVal.JNum)?.v ?: 0L
        val received = (m["beacons_received"] as? JVal.JNum)?.v ?: 0L
        val ip = (m["advertise_ipv4"] as? JVal.JStr)?.v
        val prefix = (m["advertise_prefix"] as? JVal.JNum)?.v?.toInt()
        if (sent == beaconsSent && received == beaconsReceived &&
            ip == coreLanIp && prefix == coreLanPrefix
        ) {
            return
        }
        beaconsSent = sent
        beaconsReceived = received
        if (ip != null) coreLanIp = ip
        if (prefix != null) coreLanPrefix = prefix
        publishSnapshot()
    }

    private fun refreshPeersNow() {
        val f = ffi ?: return
        val h = handle ?: return
        val json = runCatching { f.opi_clip_peers(h).takeText(f) }.getOrNull() ?: return
        applyPeers(parseClipPeers(json))
        lastPeersAt = System.nanoTime()
    }

    private fun applyPeers(list: List<ClipPeer>) {
        peers = list.sortedWith(compareBy({ !it.connected }, { !it.trusted }, { it.name }))
        // 事件里的名字可能比列表早到（pairing_prompt）；并集保证来源提示尽量给人名。
        ui = ui.copy(names = ui.names + peers.associate { it.instanceId to it.name })
        publishSnapshot()
    }
    // ---------- 杂项 ----------

    private fun buildStatus(): ClipStatus = ClipStatus(
        enabled = enabled,
        running = handle != null,
        mode = mode,
        deviceName = deviceNameState.current,
        peers = peers,
        pending = ui.pending.values.sortedBy { it.instanceId },
        lastSource = ui.lastSource,
        lastError = ui.lastError,
        ffiError = ffiError,
        beaconsSent = beaconsSent,
        beaconsReceived = beaconsReceived,
        advertiseIp = coreLanIp,
        advertisePrefix = coreLanPrefix,
        transfers = transfers.state.items,
    )

    private fun publishSnapshot() {
        snapshot = encodeClipStatus(buildStatus())
    }

    private fun randomToken(): String {
        val bytes = ByteArray(16)
        SecureRandom().nextBytes(bytes)
        return buildString(32) {
            for (b in bytes) append((b.toInt() and 0xFF).toString(16).padStart(2, '0'))
        }
    }
}
