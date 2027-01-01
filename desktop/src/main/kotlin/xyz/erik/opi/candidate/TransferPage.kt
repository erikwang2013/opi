// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 「跨设备传输」操作区：选择目标设备，发送文件/文件夹/媒体/文本/剪贴板，
//! 处理入站 offer 与传输进度。所有耗时操作（文件扫描、对话框、控制面请求）
//! 都在 IO 线程；FFI 只由宿主线程执行，本页只发控制命令。

package xyz.erik.opi.candidate

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.nio.file.Path

/** 设置窗的 AWT 窗口（拖拽入站用；Compose 的 LocalWindow 是 internal）。 */
internal val LocalSettingsWindow = staticCompositionLocalOf<java.awt.Window?> { null }

@Composable
internal fun TransferPage(
    status: ClipStatus,
    report: (String) -> Unit,
    saveDir: String,
    onSaveDir: (String) -> Unit,
    autoAccept: Boolean,
    onAutoAccept: (Boolean) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val targets = sendablePeers(status.peers)
    var target by remember { mutableStateOf(ClipRouteUi.target) }
    var onlySelected by remember { mutableStateOf(ClipRouteUi.onlySelected) }
    // 首次打开不急着下发路由：状态栏宿主里的路由可能来自上一次设置，别把它清成广播。
    var routeTouched by remember { mutableStateOf(false) }
    var text by remember { mutableStateOf("") }
    var picker by remember { mutableStateOf<TransferPickerMode?>(null) }
    // 打开选择器那一刻的目标设备。选择文件可能耗时，期间 peers 刷新不能把
    // 目标悄悄换成列表里的另一台——这正是「选中的没发、没选的发了」的来源。
    var pickerPeer by remember { mutableStateOf("") }
    var saveDirFor by remember { mutableStateOf<String?>(null) }
    var saveDirDraft by remember { mutableStateOf(saveDir) }
    LaunchedEffect(saveDir) { saveDirDraft = saveDir }
    // 目录选择器这次是给「接收目录设置」挑，而不是给某次传输挑。
    var pickingSaveDir by remember { mutableStateOf(false) }

    LaunchedEffect(targets.joinToString { it.instanceId }) {
        // 只在还没有目标时选第一台；绝不因状态刷新覆盖用户已选目标。
        if (target.isEmpty()) target = targets.firstOrNull()?.instanceId.orEmpty()
    }
    // 文本/剪贴板路由：只和选中设备收发；关闭时保持内核的广播/全收行为。
    LaunchedEffect(target, onlySelected, targets.isEmpty(), routeTouched) {
        if (!routeTouched) return@LaunchedEffect
        if (targets.isEmpty() && onlySelected) {
            onlySelected = false
            return@LaunchedEffect
        }
        ClipRouteUi.target = target
        ClipRouteUi.onlySelected = onlySelected
        val peer = if (onlySelected && targets.isNotEmpty()) target else ""
        withContext(Dispatchers.IO) { ClipClient.setTextRoutes(peer, peer) }
    }

    fun sendPaths(peer: String, paths: List<Path>) {
        if (paths.isEmpty()) return
        if (peer.isEmpty()) {
            report("Select a paired online device first")
            return
        }
        if (targets.none { it.instanceId == peer }) {
            report("The selected device is offline; choose another device")
            return
        }
        scope.launch {
            val prep = withContext(Dispatchers.IO) {
                prepareTransferPaths(paths.map { it.toString() })
            }
            when (prep) {
                is TransferPrep.Rejected -> report(prep.reason)
                is TransferPrep.Ready -> {
                    val ok = withContext(Dispatchers.IO) { ClipClient.sendFiles(peer, prep.json) }
                    report(
                        if (ok) {
                            UiLang.t("Submitted ") + prep.entries + UiLang.t(" items / ") +
                                formatTransferBytes(prep.bytes)
                        } else {
                            "Send failed: host is not running or device disconnected"
                        },
                    )
                }
            }
        }
    }

    fun choose(mode: TransferPickerMode) {
        if (targets.none { it.instanceId == target }) {
            report("Select a paired online device first")
            return
        }
        pickerPeer = target
        picker = mode
    }

    fun accept(t: TransferUi) {
        val err = transferSaveDirError(saveDir)
        if (err != null) {
            report(err)
            return
        }
        scope.launch {
            val dir = effectiveTransferSaveDir(saveDir).toString()
            val ok = withContext(Dispatchers.IO) { ClipClient.respondTransfer(t.id, true, dir) }
            report(if (ok) "Accepted, saved to $dir" else "Receive command was not delivered to the host")
        }
    }

    fun chooseSaveDir(t: TransferUi) {
        saveDirFor = t.id
        picker = TransferPickerMode.FOLDER
    }

    fun reject(t: TransferUi) {
        scope.launch {
            val ok = withContext(Dispatchers.IO) {
                ClipClient.respondTransfer(t.id, false, null)
            }
            if (!ok) report("Reject command was not delivered to the host")
        }
    }

    fun cancel(t: TransferUi) {
        scope.launch {
            val ok = withContext(Dispatchers.IO) { ClipClient.cancelTransfer(t.id) }
            if (!ok) report("Cancel command was not delivered to the host")
        }
    }

    fun open(t: TransferUi) {
        val dir = t.savedDir ?: return
        scope.launch {
            val ok = withContext(Dispatchers.IO) { openTransferFolder(dir) }
            if (!ok) report("Cannot open folder: $dir")
        }
    }

    SectionTitle("Transfer")
    Text(
        UiLang.t("Files/folders/media go to the selected paired device; text and clipboard go to all trusted devices by default; turn on “selected device only” to exchange only with the selected device. Up to ") +
            "$TRANSFER_MAX_ENTRIES" + UiLang.t(" items, 2 GiB per file, 8 GiB total."),
        fontSize = 12.sp, color = Muted,
    )
    SectionTitle("Receive folder")
    Text(
        "“Receive (default folder)” saves here; leave empty for Downloads/opi. “Choose folder and receive” can still override the location for a single transfer.",
        fontSize = 12.sp, color = Muted,
    )
    Row(verticalAlignment = Alignment.CenterVertically) {
        ImeTextField(
            value = saveDirDraft,
            onValueChange = { saveDirDraft = it },
            label = "Absolute path; leave empty for Downloads/opi",
            modifier = Modifier.weight(1f),
        )
        Spacer(Modifier.width(8.dp))
        ClipButton("Choose folder", enabled = true) {
            pickingSaveDir = true
            picker = TransferPickerMode.FOLDER
        }
        Spacer(Modifier.width(8.dp))
        ClipButton("Save folder", enabled = true) {
            val err = transferSaveDirError(saveDirDraft)
            if (err != null) {
                report(err)
            } else {
                onSaveDir(saveDirDraft.trim())
                report(
                    if (saveDirDraft.isBlank()) "Restored default receive folder"
                    else "Receive folder saved: ${saveDirDraft.trim()}",
                )
            }
        }
    }
    if (saveDir.isNotEmpty()) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            ClipButton("Restore default folder", enabled = true) {
                saveDirDraft = ""
                onSaveDir("")
                report("Restored default receive folder")
            }
        }
    }
    Spacer(Modifier.height(6.dp))
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(
            "Receive by default: transfers from paired devices are saved to the receive folder without confirmation each time",
            fontSize = 12.sp,
            color = Muted,
            modifier = Modifier.weight(1f),
        )
        Spacer(Modifier.width(8.dp))
        ClipButton(if (autoAccept) "Receive by default ✓" else "Receive by default", enabled = true) {
            onAutoAccept(!autoAccept)
            report(if (!autoAccept) "Default receive is on" else "Default receive is off")
        }
    }
    Spacer(Modifier.height(10.dp))

    SectionTitle("Send target")
    val currentName = targets.firstOrNull { it.instanceId == target }?.name
        ?.ifBlank { target.take(8) } ?: "Not selected"
    Text(
        "Currently sending to: $currentName",
        fontSize = 12.sp,
        color = if (targets.isEmpty()) Muted else Teal,
        fontWeight = FontWeight.SemiBold,
    )
    if (targets.isEmpty()) {
        Spacer(Modifier.height(4.dp))
        Text("No paired online devices. Complete pairing above first.", fontSize = 12.sp, color = Muted)
    } else {
        Spacer(Modifier.height(6.dp))
        for (p in targets) {
            TransferTargetRow(
                name = p.name.ifBlank { p.instanceId.take(8) },
                selected = p.instanceId == target,
            ) {
                target = p.instanceId
                routeTouched = true
            }
        }
    }
    Spacer(Modifier.height(6.dp))
    Row(verticalAlignment = Alignment.CenterVertically) {
        ClipButton(
            label = if (onlySelected) "Send/receive text/clipboard with selected device only ✓" else "Send/receive text/clipboard with selected device only",
            enabled = targets.isNotEmpty(),
        ) {
            onlySelected = !onlySelected
            routeTouched = true
        }
    }
    Spacer(Modifier.height(10.dp))
    TransferDropZone(
        mode = TransferPickerMode.FILES,
        title = "File",
        hint = "Any files, multiple selection",
        enabled = status.running && targets.isNotEmpty(),
        onPick = { choose(TransferPickerMode.FILES) },
        onDrop = { sendPaths(target, it) },
        report = report,
    )
    Spacer(Modifier.height(8.dp))
    TransferDropZone(
        mode = TransferPickerMode.FOLDER,
        title = "Folder",
        hint = "Whole directory tree",
        enabled = status.running && targets.isNotEmpty(),
        onPick = { choose(TransferPickerMode.FOLDER) },
        onDrop = { sendPaths(target, it) },
        report = report,
    )
    Spacer(Modifier.height(8.dp))
    TransferDropZone(
        mode = TransferPickerMode.MEDIA,
        title = "Photos / videos",
        hint = "Images and videos only, multiple selection",
        enabled = status.running && targets.isNotEmpty(),
        onPick = { choose(TransferPickerMode.MEDIA) },
        onDrop = { sendPaths(target, it) },
        report = report,
    )

    Spacer(Modifier.height(8.dp))
    Row(verticalAlignment = Alignment.CenterVertically) {
        ImeTextField(
            value = text,
            onValueChange = { text = it },
            label = "Text to send",
            modifier = Modifier.weight(1f),
        )
        Spacer(Modifier.width(8.dp))
        ClipButton(
            label = "Send text",
            enabled = status.running && text.isNotEmpty() && hasTrustedPeer(status),
        ) {
            val payload = text
            scope.launch {
                val ok = withContext(Dispatchers.IO) { ClipClient.sendText(payload) }
                if (ok) {
                    text = ""
                    report("Text sent to trusted devices (content not shown or logged)")
                } else {
                    report("Send failed: host is not running")
                }
            }
        }
    }
    Row(verticalAlignment = Alignment.CenterVertically) {
        ClipButton("Send current clipboard", enabled = status.running && hasTrustedPeer(status)) {
            scope.launch {
                val clip = withContext(Dispatchers.IO) { readLocalClipboardText() }
                if (clip.isNullOrEmpty()) {
                    report("No text in the local clipboard")
                } else if (clipTextTooLarge(clip)) {
                    report("Text exceeds the 256 KiB limit and was not sent")
                } else {
                    val ok = withContext(Dispatchers.IO) { ClipClient.sendText(clip) }
                    report(if (ok) "Clipboard text sent" else "Send failed: host is not running")
                }
            }
        }
    }

    val items = status.transfers.asReversed()
    if (items.isNotEmpty()) {
        SectionTitle("Transfer history")
        for (t in items) {
            TransferCard(
                t = t,
                name = displayName(t.peerId, emptyMap(), status.peers),
                running = status.running,
                onAccept = { accept(t) },
                onChooseDir = { chooseSaveDir(t) },
                onReject = { reject(t) },
                onCancel = { cancel(t) },
                onOpen = { open(t) },
            )
        }
        if (items.any { it.terminal }) {
            Spacer(Modifier.height(4.dp))
            ClipButton("Clear finished", enabled = status.running) {
                scope.launch {
                    val ok = withContext(Dispatchers.IO) { ClipClient.clearFinishedTransfers() }
                    if (!ok) report("Clear command was not delivered to the host")
                }
            }
        }
    }

    picker?.let { mode ->
        val forSetting = pickingSaveDir
        TransferPickerWindow(
            mode = mode,
            initialDir = if (saveDirFor != null || forSetting) effectiveTransferSaveDir(saveDir) else null,
            onCancel = {
                picker = null; saveDirFor = null; pickerPeer = ""; pickingSaveDir = false
            },
        ) { paths ->
            val dir = paths.firstOrNull()?.toString()
            val id = saveDirFor
            val peer = pickerPeer
            picker = null
            saveDirFor = null
            pickerPeer = ""
            if (forSetting) {
                pickingSaveDir = false
                if (dir != null) {
                    saveDirDraft = dir
                    onSaveDir(dir)
                    report("Receive folder saved: $dir")
                }
            } else if (id != null && dir != null) {
                scope.launch {
                    val ok = withContext(Dispatchers.IO) { ClipClient.respondTransfer(id, true, dir) }
                    report(if (ok) "Accepted, saved to $dir" else "Receive command was not delivered to the host")
                }
            } else {
                sendPaths(peer, paths)
            }
        }
    }
}

/** 文本/剪贴板是广播：至少要有一台已信任设备，否则内核也无处可发。 */
private fun hasTrustedPeer(s: ClipStatus): Boolean = s.peers.any { it.trusted }

@Composable
private fun TransferCard(
    t: TransferUi,
    name: String,
    running: Boolean,
    onAccept: () -> Unit,
    onChooseDir: () -> Unit,
    onReject: () -> Unit,
    onCancel: () -> Unit,
    onOpen: () -> Unit,
) {
    Column(
        Modifier.fillMaxWidth().padding(vertical = 6.dp)
            .border(1.dp, Hairline).padding(14.dp),
    ) {
        Text(
            UiLang.t(if (t.outgoing) "Send · " else "Receive · ") + name,
            fontSize = 14.sp, color = Ink, fontWeight = FontWeight.Bold,
        )
        Text(
            buildString {
                append("${t.fileCount} ").append(UiLang.t("items")).append(" · ")
                    .append(formatTransferBytes(t.totalBytes))
                if (t.state == TransferState.ACTIVE || t.state == TransferState.DONE) {
                    append(" · ").append(UiLang.t("transferred "))
                        .append(formatTransferBytes(t.transferredBytes))
                }
            },
            fontSize = 12.sp, color = Muted,
        )
        when (t.state) {
            TransferState.WAITING -> {
                Text(
                    if (t.outgoing) "Waiting for the other device to accept…" else "The other device is requesting to send the above; verify the source before receiving.",
                    fontSize = 12.sp, color = Ink,
                )
                Spacer(Modifier.height(8.dp))
                if (!t.outgoing) {
                    ClipButton("Receive (default folder)", enabled = running, onClick = onAccept)
                    Spacer(Modifier.width(8.dp))
                    ClipButton("Choose folder and receive", enabled = running, onClick = onChooseDir)
                    Spacer(Modifier.width(8.dp))
                    ClipButton("Reject", enabled = running, onClick = onReject)
                } else {
                    ClipButton("Cancel", enabled = running, onClick = onCancel)
                }
            }
            TransferState.ACTIVE -> {
                val fraction = if (t.totalBytes > 0) {
                    (t.transferredBytes.toFloat() / t.totalBytes).coerceIn(0f, 1f)
                } else {
                    0f
                }
                Text(
                    UiLang.t("Transferring ") + "${(fraction * 100).toInt()}%",
                    fontSize = 12.sp, color = Teal,
                )
                Spacer(Modifier.height(4.dp))
                // 发送/接收共用同一张卡：进度条不分方向，按传输字节走。
                Box(Modifier.fillMaxWidth().height(6.dp).background(Hairline)) {
                    Box(
                        Modifier.fillMaxWidth(fraction).fillMaxHeight()
                            .background(Teal),
                    )
                }
                Spacer(Modifier.height(8.dp))
                ClipButton("Cancel", enabled = running, onClick = onCancel)
            }
            TransferState.DONE -> {
                if (t.outgoing) {
                    Text("Sent", fontSize = 12.sp, color = Teal)
                } else {
                    Text(
                        UiLang.t("Saved to ") + (t.savedDir ?: UiLang.t("(unknown folder)")),
                        fontSize = 12.sp, color = Teal,
                    )
                    Spacer(Modifier.height(8.dp))
                    ClipButton("Open folder", enabled = t.savedDir != null, onClick = onOpen)
                }
            }
            TransferState.FAILED -> Text(
                UiLang.t("Failed: ") + (t.error ?: UiLang.t("Unknown reason")),
                fontSize = 12.sp, color = TransferWarnRed,
            )
            TransferState.CANCELED -> Text("Canceled", fontSize = 12.sp, color = Muted)
        }
    }
}

private val TransferWarnRed = Color(0xFFB3261E)
