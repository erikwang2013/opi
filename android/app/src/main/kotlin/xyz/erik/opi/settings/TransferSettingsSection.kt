// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ListItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.clip.ClipRouting
import xyz.erik.opi.clip.ClipRuntime
import xyz.erik.opi.clip.ClipTransfer
import xyz.erik.opi.clip.TransferActivity
import xyz.erik.opi.clip.TransferPhase
import xyz.erik.opi.clip.formatTransferBytes
import xyz.erik.opi.clip.isFinished
import xyz.erik.opi.clip.openSavedFolder
import xyz.erik.opi.clip.transferSaveSubdirError
import xyz.erik.opi.i18n.Text

/**
 * 设置 → 传输里的「发送 / 接收 / 传输记录」（2026-11-04 用户要求与键盘传输面板对齐）。
 *
 * 逻辑全部复用 [ClipRuntime] 与 [TransferActivity]：文件/文件夹/媒体/文本走同一个
 * 透明 Activity（SAF 结果由它交给内核），剪贴板走 publish_text；入站 offer 直接
 * 在记录里接收/拒绝，接收落点由 [ClipRuntime.respondTransfer] 计算并导入公共 Download/opi。
 */
@Composable
internal fun TransferSettingsSection(toast: (String) -> Unit) {
    val context = LocalContext.current
    val connected = ClipRuntime.peers.filter { it.trusted && it.connected }
    // 选中的设备离线时不要悄悄换成另一台；只在从未选过时自动选第一台。
    val target = connected.firstOrNull { it.instanceId == ClipRouting.selectedPeer }
    var folderNote by remember { mutableStateOf("") }
    val prefs = remember { ImePreferences(AndroidPrefStore(context)) }
    var saveSubdirDraft by remember { mutableStateOf(prefs.transferSaveSubdir) }
    var autoAccept by remember { mutableStateOf(prefs.transferAutoAccept) }

    LaunchedEffect(connected.joinToString { it.instanceId }) {
        if (ClipRouting.selectedPeer.isEmpty() && connected.isNotEmpty()) {
            ClipRouting.select(connected.first().instanceId)
        }
    }

    ListItem(
        headlineContent = { Text("Send & receive") },
        supportingContent = { Text("Files/folders/media/text/clipboard go only to paired connected devices") },
    )
    if (connected.isEmpty()) {
        ListItem(
            headlineContent = { Text("No connected devices") },
            supportingContent = { Text("Complete pairing above first; the other device must also enable transfer") },
        )
    } else {
        for (peer in connected) {
            ListItem(
                headlineContent = { Text(peer.name.ifEmpty { peer.instanceId.take(8) }) },
                supportingContent = { Text(peer.address.ifEmpty { "Connected" }) },
                trailingContent = {
                    TextButton(onClick = { ClipRouting.select(peer.instanceId) }) {
                        Text(if (peer == target) "Selected" else "Select")
                    }
                },
            )
        }
        ListItem(
            headlineContent = { Text("Send/receive text/clipboard with selected device only") },
            supportingContent = { Text("When off, send to and receive from all paired devices") },
            trailingContent = {
                Switch(
                    checked = ClipRouting.onlySelected,
                    onCheckedChange = { ClipRouting.setOnlySelectedMode(it) },
                )
            },
        )
    }

    SendRow("Photos / videos", "System picker, multiple selection", target != null) {
        target?.let { TransferActivity.start(context, TransferActivity.MODE_MEDIA, it.instanceId) }
    }
    SendRow("File", "Any files, multiple selection", target != null) {
        target?.let { TransferActivity.start(context, TransferActivity.MODE_FILES, it.instanceId) }
    }
    SendRow("Folder", "Choose a whole folder tree", target != null) {
        target?.let { TransferActivity.start(context, TransferActivity.MODE_FOLDER, it.instanceId) }
    }
    SendRow("Text", "Enter text to send", target != null) {
        TransferActivity.start(context, TransferActivity.MODE_TEXT)
    }
    SendRow("Clipboard", "Send plain text from the current system clipboard", target != null) {
        toast(ClipRuntime.publishCurrentClipboard(context))
    }
    ListItem(
        headlineContent = { Text("Receive folder") },
        supportingContent = { Text("Custom subfolder under public Download; empty = Download/opi") },
    )
    OutlinedTextField(
        value = saveSubdirDraft,
        onValueChange = { saveSubdirDraft = it },
        singleLine = true,
        label = { Text("Subfolder, e.g. MyTransfer") },
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
    )
    transferSaveSubdirError(saveSubdirDraft)?.let {
        Text(it, color = androidx.compose.ui.graphics.Color.Red)
    }
    Row {
        TextButton(onClick = {
            val err = transferSaveSubdirError(saveSubdirDraft)
            if (err != null) {
                toast(err)
            } else {
                prefs.transferSaveSubdir = saveSubdirDraft.trim()
                toast(if (saveSubdirDraft.isBlank()) "Restored default receive folder" else "Receive folder saved")
            }
        }) { Text("Save folder") }
        if (saveSubdirDraft.isNotEmpty()) {
            TextButton(onClick = {
                saveSubdirDraft = ""
                prefs.transferSaveSubdir = ""
                toast("Restored default receive folder")
            }) { Text("Restore default") }
        }
    }
    if (ClipRuntime.transferMessage.isNotEmpty()) {
        ListItem(headlineContent = { Text(ClipRuntime.transferMessage) })
    }

    ListItem(
        headlineContent = { Text("Receive by default") },
        supportingContent = { Text("When enabled, transfers from paired devices are saved directly to the receive folder without confirmation each time") },
        trailingContent = {
            Switch(
                checked = autoAccept,
                onCheckedChange = { on ->
                    autoAccept = on
                    prefs.transferAutoAccept = on
                    toast(if (on) "Default receive is on" else "Default receive is off")
                },
            )
        },
    )

    HorizontalDivider()
    ListItem(
        headlineContent = { Text("Transfer history") },
        supportingContent = { Text("Recent sends and receives; received files are saved under public Download/opi") },
    )
    if (ClipRuntime.transfers.isEmpty()) {
        ListItem(headlineContent = { Text("No transfer history yet") })
    } else {
        for (transfer in ClipRuntime.transfers) {
            TransferRecord(transfer) { folderNote = it }
            HorizontalDivider()
        }
        if (ClipRuntime.transfers.any { it.phase.isFinished }) {
            TextButton(onClick = { ClipRuntime.clearFinishedTransfers() }) { Text("Clear finished") }
        }
    }
    if (folderNote.isNotEmpty()) {
        ListItem(headlineContent = { Text(folderNote) })
    }
}

@Composable
private fun SendRow(label: String, hint: String, enabled: Boolean, onClick: () -> Unit) {
    ListItem(
        headlineContent = { Text(label) },
        supportingContent = { Text(hint) },
        trailingContent = {
            TextButton(enabled = enabled, onClick = onClick) { Text("Send") }
        },
    )
}

@Composable
private fun TransferRecord(transfer: ClipTransfer, note: (String) -> Unit) {
    val context = LocalContext.current
    ListItem(
        headlineContent = {
            Text(
                (if (transfer.outgoing) "Sent to " else "From ") + transfer.peerName,
                fontWeight = FontWeight.SemiBold,
            )
        },
        supportingContent = {
            Column {
                Text(
                    "${transfer.files.size} " + UiLang.t("items") + " · " +
                        formatTransferBytes(transfer.totalBytes),
                    fontSize = 12.sp,
                )
                when (transfer.phase) {
                    TransferPhase.OFFERED -> {
                        Text("The other device is waiting for you to accept")
                        Row {
                            TextButton(onClick = {
                                ClipRuntime.respondTransfer(context, transfer.id, accept = true)
                            }) { Text("Receive") }
                            TextButton(onClick = {
                                ClipRuntime.respondTransfer(context, transfer.id, accept = false)
                            }) { Text("Reject") }
                        }
                    }
                    TransferPhase.ACTIVE -> {
                        val percent = if (transfer.totalBytes > 0) {
                            (transfer.transferredBytes * 100 / transfer.totalBytes).coerceIn(0, 100)
                        } else {
                            0
                        }
                        LinearProgressIndicator(
                            progress = { percent / 100f },
                            modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp).height(4.dp),
                        )
                        Text(
                            "$percent% · ${formatTransferBytes(transfer.transferredBytes)} / " +
                                formatTransferBytes(transfer.totalBytes),
                            fontSize = 12.sp,
                        )
                        TextButton(onClick = { ClipRuntime.cancelTransfer(transfer.id) }) {
                            Text("Cancel")
                        }
                    }
                    TransferPhase.COMPLETED -> {
                        Text(if (transfer.outgoing) "Sent" else "Received")
                        val dir = transfer.savedDir
                        if (!transfer.outgoing && !dir.isNullOrEmpty()) {
                            TextButton(onClick = { note(openSavedFolder(context, dir)) }) {
                                Text("Open folder")
                            }
                        }
                    }
                    TransferPhase.FAILED -> Text(
                        UiLang.t("Failed: ") + UiLang.t(transfer.reason.ifEmpty { "Unknown reason" }),
                        color = androidx.compose.material3.MaterialTheme.colorScheme.error,
                    )
                    TransferPhase.CANCELED -> Text("Canceled")
                }
            }
        },
    )
}
