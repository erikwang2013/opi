// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

import xyz.erik.opi.i18n.UiLang
import android.content.ClipboardManager
import android.content.Context
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.File
import xyz.erik.opi.settings.AndroidPrefStore
import xyz.erik.opi.settings.ImePreferences

/**
 * 进程内唯一实例：把 [ClipBridge]（内核线程）与 [ClipboardAdapter]（系统剪贴板）
 * 接起来，并把状态投影成 Compose 可观察量（设置页直接读）。
 *
 * 生命周期由调用方决定，本对象不认识开关偏好：
 * · `OpiImeService.onCreate` → 偏好开着就 start（进程内，无需前台服务）；
 * · `ClipSyncService`（connectedDevice 前台服务）→ start / stop，让进程在后台存活；
 * · 设置页开关 → start + 起前台服务；关闭 → stop + 停服务。
 *
 * 安全边界：远端文本只写系统剪贴板，**不自动粘贴**、不自动打开链接；本类与
 * [ClipBridge]/[ClipboardAdapter] 都不写剪贴板内容的日志。
 */
internal object ClipRuntime {
    private const val DISCOVERY_PORT = 45888
    private const val MAX_DEVICE_NAME = 48
    private const val STAGING_DIR = "transfer"
    /** 入站暂存：内核先写这里，完成后再导入公共 Download/opi（见 [importIncomingToPublicDownloads]）。 */
    private const val INCOMING_DIR = "transfer-incoming"
    private const val MAX_TRANSFERS = 20

    val peers = mutableStateListOf<ClipPeer>()
    /** 传输面板的收发记录（只保留最近 20 条；终态不自动消失，便于看「打开文件夹」）。 */
    val transfers = mutableStateListOf<ClipTransfer>()
    var running by mutableStateOf(false)
        private set
    var status by mutableStateOf<ClipStatus?>(null)
        private set
    /** 传输面板里的一次性反馈（复制成功/失败原因），不记录内容。 */
    var transferMessage by mutableStateOf("")
        internal set

    /** 待用户核对的 SAS；绝不自动接受。 */
    var pairingPrompt by mutableStateOf<ClipPairingPrompt?>(null)
        private set

    /** 上次远端内容的来源设备名（只记来源，不记内容）。 */
    var lastSource by mutableStateOf("")
        private set
    var lastPairing by mutableStateOf("")
        private set
    var lastError by mutableStateOf("")
        private set

    private val main = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var bridge: ClipBridge? = null
    private var adapter: ClipboardAdapter? = null
    private var multicastLock: WifiManager.MulticastLock? = null
    /** 发送侧暂存目录：transferId → cacheDir/transfer/<uuid>；终态事件后删除。主线程访问。 */
    private val staged = mutableMapOf<String, File>()

    @Synchronized
    fun start(context: Context) {
        if (bridge != null) return
        if (!xyz.erik.opi.jni.OpiEngine.nativeAvailable) {
            lastError = "Engine unavailable (native library not loaded)"
            return
        }
        val app = context.applicationContext
        val clipboard = app.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        if (clipboard == null) {
            lastError = "System clipboard unavailable"
            return
        }
        // 只对已配对设备自动发送：未配对设备既不产生会话，内核 publish_text 也只发给
        // trusted 会话；这里再挡一层，避免「只发现到未配对设备」时白跑一次发布。
        val clipAdapter = ClipboardAdapter(clipboard) { text ->
            if (ImePreferences.from(app).clipEnabled && hasTrustedTarget(peers)) {
                bridge?.publishLocalText(text)
            }
        }
        lateinit var created: ClipBridge
        created = ClipBridge(
            api = OpiClipNative,
            worker = HandlerWorker("opi-clip"),
            callback = MainCallback({ created }, main),
        )
        adapter = clipAdapter
        bridge = created
        appContext = app
        multicastLock = acquireMulticastLock(app)
        Thread({
            pruneStaleClipStaging(File(app.cacheDir, STAGING_DIR))
            pruneStaleClipStaging(File(app.getExternalFilesDir(null) ?: app.filesDir, INCOMING_DIR))
        }, "opi-clip-prune").start()
        migrateLegacyClipDownloads(app)
        lastError = ""
        lastSource = ""
        lastPairing = ""
        val lan = clipLocalAddress(app)
        created.start(
            clipConfigJson(
                dataDir = File(app.filesDir, "clip").absolutePath,
                deviceName = deviceName(app),
                discoveryPort = DISCOVERY_PORT,
                advertiseIp = lan?.ip,
                advertisePrefix = lan?.prefix,
            ),
        )
        ClipRouting.bind { send, receive -> created.setTextRoutes(send, receive) }
        clipAdapter.start()
    }

    /** 改名后重建内核：beacon/握手里的名字是启动时快照。 */
    @Synchronized
    fun restart(context: Context) {
        stop(context)
        start(context)
    }

    @Synchronized
    fun stop(context: Context) {
        ClipRouting.bind(null)
        adapter?.stop()
        adapter = null
        bridge?.stop()
        bridge = null
        appContext = null
        multicastLock?.let { lock -> runCatching { if (lock.isHeld) lock.release() } }
        multicastLock = null
        peers.clear()
        transfers.clear()
        staged.values.forEach { runCatching { it.deleteRecursively() } }
        staged.clear()
        // 入站暂存里只清空目录（输入为空目录的失败残留）；仍需用户从记录打开的文件保留。
        val incoming = File(context.getExternalFilesDir(null) ?: context.filesDir, INCOMING_DIR)
        incoming.listFiles()?.forEach { dir ->
            runCatching {
                if (dir.isDirectory && dir.listFiles()?.isEmpty() == true) dir.delete()
            }
        }
        running = false
        status = null
        pairingPrompt = null
        lastSource = ""
        lastError = ""
        transferMessage = ""
    }

    fun pairStart(instanceId: String) {
        lastError = ""
        bridge?.pairStart(instanceId)
    }

    /** 手动连接：向对方 IP 的发现端口发探测；对端会单播回复并出现在 peers。 */
    fun probe(ip: String) {
        lastError = ""
        bridge?.probe(ip.trim())
    }

    /** 用户在 SAS 对话框点了允许/拒绝（或关掉对话框 = 拒绝）。 */
    fun pairConfirm(instanceId: String, accept: Boolean) {
        pairingPrompt = null
        bridge?.pairConfirm(instanceId, accept)
    }

    fun forgetPeer(instanceId: String) {
        bridge?.forgetPeer(instanceId)
    }

    /** 手动发送当前剪贴板（后台读剪贴板可能被系统拒绝，这里由设置页前台触发）。 */
    fun publishCurrentClipboard(context: Context): String {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return "System clipboard unavailable"
        val text = try {
            clipboard.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.text?.toString()
        } catch (_: SecurityException) {
            null
        }
        if (text.isNullOrEmpty()) return "No text in the clipboard"
        if (clipTextExceedsLimit(text)) return "Text exceeds the 256 KiB limit"
        if (bridge?.publishLocalText(text) != true) return "Clipboard engine is not running"
        return UiLang.t("Sent ") + "${text.length}" + UiLang.t(" characters (content not shown or logged)")
    }

    /** 传输面板「文本」：与系统剪贴板同一条 publish_text（内核只发给 trusted 会话）。 */
    fun publishText(text: String): String {
        if (text.isEmpty()) return "Text is empty"
        if (clipTextExceedsLimit(text)) return "Text exceeds the 256 KiB limit"
        if (bridge?.publishLocalText(text) != true) return "Transfer engine is not running"
        return UiLang.t("Sent ") + "${text.length}" + UiLang.t(" characters (content not shown or logged)")
    }

    /** 发送侧 staging 目录（cacheDir/transfer/<uuid>），调用方负责复制完再交给内核。 */
    fun newStageDir(context: Context): File {
        val root = File(context.cacheDir, STAGING_DIR)
        if (!root.isDirectory && !root.mkdirs()) {
            throw IllegalStateException("Cannot create transfer staging directory")
        }
        return File(root, java.util.UUID.randomUUID().toString()).apply { mkdirs() }
    }

    /** 文件已复制进 [stage]：发送清单；失败或终态事件后删除 staging。 */
    fun sendStagedFiles(peerId: String, filesJson: String, stage: File) {
        transferMessage = ""
        val current = bridge
        if (current == null) {
            stage.deleteRecursively()
            transferMessage = "Transfer engine is not running"
            return
        }
        current.sendFiles(peerId, filesJson) { id ->
            main.post {
                if (ClipRuntime.bridge !== current) stage.deleteRecursively()
                else if (id == null) { stage.deleteRecursively(); transferMessage = "Send failed" }
                else { staged[id] = stage }
            }
        }
    }

    /**
     * 入站暂存目录（应用专属外部存储，免权限）。内核把文件写完后，
     * [importIncomingToPublicDownloads] 再搬进公共 Download/opi —— Android 10+ 不能直接给内核
     * 一个可写的公共路径，必须走 MediaStore，所以采用「暂存 → 导入」。
     */
    fun incomingSaveDir(context: Context): String? {
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        val dir = File(base, "$INCOMING_DIR/${java.util.UUID.randomUUID()}")
        if (!dir.isDirectory && !dir.mkdirs()) return null
        return dir.absolutePath
    }

    fun respondTransfer(context: Context, transferId: String, accept: Boolean) {
        transferMessage = ""
        val current = bridge
        if (current == null) {
            transferMessage = "Transfer engine is not running"
            return
        }
        val dir = if (accept) incomingSaveDir(context) else ""
        if (dir == null) {
            transferMessage = "Cannot create receive folder"
            return
        }
        // 内核答复成功后才乐观切状态；失败要回滚并删掉刚建的入站暂存目录。
        current.respondTransfer(transferId, accept, dir) { ok ->
            main.post {
                if (ok) {
                    val index = transfers.indexOfFirst { it.id == transferId }
                    if (index >= 0 && transfers[index].phase == TransferPhase.OFFERED) {
                        transfers[index] = transfers[index].copy(
                            phase = if (accept) TransferPhase.ACTIVE else TransferPhase.CANCELED,
                            savedDir = if (accept) dir else null,
                        )
                    }
                } else {
                    if (accept) runCatching { File(dir).deleteRecursively() }; transferMessage = "Failed to respond to transfer"
                }
            }
        }
    }

    fun cancelTransfer(transferId: String) {
        bridge?.cancelTransfer(transferId)
    }

    /** 清掉已结束（完成/失败/取消）的传输记录；进行中与待接收的保留。 */
    fun clearFinishedTransfers() {
        transfers.clearFinishedTransfers()
    }

    private fun deviceName(context: Context): String {
        val custom = runCatching {
            ImePreferences(AndroidPrefStore(context)).clipDeviceName
        }.getOrDefault("")
        val raw = "${Build.MANUFACTURER} ${Build.MODEL}".trim()
        return resolveDeviceName(custom, raw.ifEmpty { "Android" }.take(MAX_DEVICE_NAME))
    }

    /** 组播锁：Android 不持锁时通常收不到 UDP 组播（发现报文）。权限是普通权限。 */
    private fun acquireMulticastLock(context: Context): WifiManager.MulticastLock? = runCatching {
        (context.getSystemService(Context.WIFI_SERVICE) as? WifiManager)
            ?.createMulticastLock("opi-clip")
            ?.apply {
                setReferenceCounted(false)
                acquire()
            }
    }.getOrNull()

    /**
     * worker 线程回调 → 主线程。`owner` 校验挡住 stop 之后迟到的状态（否则
     * `running` 会被旧的 status 重新点亮）。
     */
    private class MainCallback(
        private val owner: () -> ClipBridge,
        private val main: Handler,
    ) : ClipBridge.Callback {
        private fun onMain(block: () -> Unit) {
            main.post {
                if (ClipRuntime.bridge === owner()) block()
            }
        }

        override fun onStatus(status: ClipStatus) = onMain {
            ClipRuntime.status = status
            ClipRuntime.running = status.running
        }

        override fun onPeers(peers: List<ClipPeer>) = onMain {
            if (ClipRuntime.peers == peers) return@onMain
            ClipRuntime.peers.clear()
            ClipRuntime.peers.addAll(peers)
        }

        override fun onPairingPrompt(prompt: ClipPairingPrompt) = onMain {
            ClipRuntime.pairingPrompt = prompt
        }

        override fun onPairingFinished(instanceId: String, trusted: Boolean, reason: String?) = onMain {
            if (ClipRuntime.pairingPrompt?.instanceId == instanceId) ClipRuntime.pairingPrompt = null
            val name = peerName(instanceId)
            ClipRuntime.lastPairing = if (trusted) {
                UiLang.t("Paired with ") + name + UiLang.t(" successfully")
            } else {
                UiLang.t("Pairing with ") + name + UiLang.t(" did not complete") +
                    (reason?.takeIf { it.isNotEmpty() }?.let { ": $it" } ?: "")
            }
        }

        override fun onRemoteText(instanceId: String, text: String) = onMain {
            // 剪贴板开关关闭时只保留文件传输：不得把远端文本写进本机剪贴板。
            if (ClipRuntime.appContext?.let { ImePreferences.from(it).clipEnabled } != true) {
                return@onMain
            }
            // 来源提示只显示设备名；内容只写剪贴板（不写日志、不粘贴）。
            ClipRuntime.lastSource = peerName(instanceId)
            ClipRuntime.adapter?.applyRemote(text)
        }

        override fun onTransfer(event: ClipEvent) = onMain {
            when (event) {
                is ClipEvent.TransferOffer -> {
                    upsert(
                        ClipTransfer(
                            id = event.transferId,
                            instanceId = event.instanceId,
                            peerName = peerName(event.instanceId),
                            outgoing = event.outgoing,
                            files = event.files,
                            totalBytes = event.totalBytes,
                            fileCount = event.files.size,
                            phase = if (event.outgoing) TransferPhase.ACTIVE else TransferPhase.OFFERED,
                        ),
                    )
                    val ctx = ClipRuntime.appContext
                    if (ctx != null) {
                        val prefs = ImePreferences.from(ctx)
                        if (shouldAutoAcceptTransfer(event.outgoing, prefs.transferEnabled, prefs.transferAutoAccept)) {
                            ClipRuntime.respondTransfer(ctx, event.transferId, accept = true)
                        }
                    }
                }
                is ClipEvent.TransferProgress -> update(event.transferId) {
                    it.copy(
                        transferredBytes = event.transferredBytes,
                        totalBytes = event.totalBytes,
                        fileIndex = event.fileIndex,
                        fileCount = event.fileCount,
                        phase = TransferPhase.ACTIVE,
                    )
                }
                is ClipEvent.TransferCompleted -> {
                    cleanupStage(event.transferId)
                    update(event.transferId) {
                        it.copy(
                            phase = TransferPhase.COMPLETED,
                            transferredBytes = event.totalBytes,
                            totalBytes = event.totalBytes,
                            savedDir = event.savedDir,
                            files = event.files,
                        )
                    }
                    // 入站：内核写的是应用专属暂存目录，后台导入公共 Download 后再更新落点。
                    if (!event.outgoing) {
                        val ctx = ClipRuntime.appContext
                        val source = event.savedDir?.let(::File)
                        if (ctx != null && source != null) {
                            Thread({
                                android.os.Process.setThreadPriority(
                                    android.os.Process.THREAD_PRIORITY_BACKGROUND,
                                )
                                val subdir = runCatching {
                                    ImePreferences(AndroidPrefStore(ctx)).transferSaveSubdir
                                }.getOrDefault("")
                                val public = runCatching {
                                    importIncomingToPublicDownloads(ctx, source, subdir)
                                }.getOrNull()
                                if (public != null) {
                                    main.post {
                                        update(event.transferId) { it.copy(savedDir = public) }
                                    }
                                }
                            }, "opi-transfer-import").start()
                        }
                    }
                }
                is ClipEvent.TransferFailed -> {
                    cleanupStage(event.transferId)
                    update(event.transferId) {
                        it.copy(phase = TransferPhase.FAILED, reason = event.reason)
                    }
                }
                is ClipEvent.TransferCanceled -> {
                    cleanupStage(event.transferId)
                    update(event.transferId) { it.copy(phase = TransferPhase.CANCELED) }
                }
                else -> Unit
            }
        }

        override fun onError(message: String) = onMain {
            ClipRuntime.lastError = message
        }

        private fun upsert(transfer: ClipTransfer) {
            val index = ClipRuntime.transfers.indexOfFirst { it.id == transfer.id }
            if (index >= 0) {
                ClipRuntime.transfers[index] = transfer
                return
            }
            if (ClipRuntime.transfers.size >= MAX_TRANSFERS) {
                val terminal = ClipRuntime.transfers.indexOfFirst { it.phase.isFinished }
                ClipRuntime.transfers.removeAt(if (terminal >= 0) terminal else 0)
            }
            ClipRuntime.transfers.add(transfer)
        }

        private fun update(transferId: String, block: (ClipTransfer) -> ClipTransfer) {
            val index = ClipRuntime.transfers.indexOfFirst { it.id == transferId }
            if (index >= 0) ClipRuntime.transfers[index] = block(ClipRuntime.transfers[index])
        }

        private fun cleanupStage(transferId: String) {
            ClipRuntime.staged.remove(transferId)?.let { dir ->
                runCatching { dir.deleteRecursively() }
            }
        }

        private fun peerName(instanceId: String): String =
            ClipRuntime.peers.firstOrNull { it.instanceId == instanceId }
                ?.name?.takeIf { it.isNotEmpty() }
                ?: instanceId.take(8)
    }
}
