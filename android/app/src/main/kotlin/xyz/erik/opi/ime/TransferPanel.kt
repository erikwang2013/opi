// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Switch
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.clip.ClipRouting
import xyz.erik.opi.clip.ClipRuntime
import xyz.erik.opi.clip.openSavedFolder
import xyz.erik.opi.clip.ClipTransfer
import xyz.erik.opi.clip.TransferPhase
import xyz.erik.opi.clip.TransferActivity
import xyz.erik.opi.clip.formatTransferBytes
import xyz.erik.opi.clip.hasTrustedTarget
import xyz.erik.opi.clip.isFinished
import xyz.erik.opi.i18n.Text
import xyz.erik.opi.keyboard.LocalKeyboardPalette

/**
 * 跨设备传输面板（2026-11-02）：附近设备、五种发送入口、收发状态。
 *
 * 文件/文件夹/媒体经 [TransferActivity]（透明 Activity）拿 SAF 结果，因为 IME 是 Service，
 * 收不到 `onActivityResult`。文本输入也走它 —— IME 窗口里的输入框无法稳定拉起自己的键盘。
 * 剪贴板和文本用内核 `publish_text`，只会发给已配对会话；未配对设备在会话层就被拒绝。
 */
@Composable
fun TransferPanel(onClose: () -> Unit, modifier: Modifier = Modifier) {
    val p = LocalKeyboardPalette.current
    val context = LocalContext.current
    var folderNote by remember { mutableStateOf("") }
    val connected = ClipRuntime.peers.filter { it.trusted && it.connected }
    val target = connected.firstOrNull { it.instanceId == ClipRouting.selectedPeer }
        ?: connected.firstOrNull()

    LaunchedEffect(connected.joinToString { it.instanceId }) {
        if (target != null && target.instanceId != ClipRouting.selectedPeer) {
            ClipRouting.select(target.instanceId)
        }
    }

    fun pick(mode: String) {
        val peer = target
        if (peer == null) {
            ClipRuntime.transferMessage = "Select a paired connected device first"
            return
        }
        TransferActivity.start(context, mode, peer.instanceId)
    }

    fun requirePairing(): Boolean {
        if (hasTrustedTarget(ClipRuntime.peers)) return true
        ClipRuntime.transferMessage = "No paired devices; confirm the 6-digit pairing code in app settings first"
        return false
    }

    fun publish(block: () -> String) {
        if (requirePairing()) ClipRuntime.transferMessage = block()
    }

    Column(modifier = modifier.fillMaxSize().opiPanelBackground(p.panelBg)) {
        PanelHeader("Cross-device transfer", "LAN only · paired devices", onClose)
        Column(
            modifier = Modifier.fillMaxWidth().weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(start = 14.dp, end = 14.dp, bottom = 10.dp),
        ) {
            SectionTitle("Nearby devices")
            if (ClipRuntime.peers.isEmpty()) {
                Hint("Discovering LAN devices… enable transfer on both devices, or use manual IP probe in app settings.")
            } else {
                for (peer in ClipRuntime.peers) {
                    val name = peer.name.ifEmpty { peer.instanceId.take(8) }
                    val state = when {
                        !peer.trusted -> "Not paired"
                        peer.connected -> "Connected"
                        else -> "Connecting…"
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth()
                            .clip(RoundedCornerShape(6.dp))
                            .clickable(
                                enabled = peer.trusted && peer.connected,
                                role = Role.RadioButton,
                            ) { ClipRouting.select(peer.instanceId) }
                            .padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(Modifier.weight(1f)) {
                            Text(name, fontSize = 13.sp, color = p.panelFg)
                            Text(
                                buildString {
                                    append(state)
                                    if (peer.address.isNotEmpty()) append(" · ").append(peer.address)
                                    if (!peer.trusted) append(" · Pair in app settings")
                                },
                                fontSize = 11.sp,
                                color = p.barDimFg,
                            )
                        }
                        if (peer.trusted && peer.connected) {
                            Text(
                                if (peer == target) "Selected ✓" else "Select",
                                fontSize = 12.sp,
                                color = if (peer == target) p.accent else p.barDimFg,
                            )
                        }
                    }
                }
            }

            if (connected.isNotEmpty()) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f)) {
                        Text("Send/receive text/clipboard with selected device only", fontSize = 12.sp, color = p.panelFg)
                        Text(
                            "When off, send to and receive from all paired devices",
                            fontSize = 10.sp,
                            color = p.barDimFg,
                        )
                    }
                    Switch(
                        checked = ClipRouting.onlySelected,
                        onCheckedChange = { ClipRouting.setOnlySelectedMode(it) },
                    )
                }
            }

            HorizontalDivider(Modifier.padding(vertical = 6.dp))
            SectionTitle("Send")
            ActionRow("Photos / videos", "System picker, multiple selection") { pick(TransferActivity.MODE_MEDIA) }
            ActionRow("File", "Any files, multiple selection") { pick(TransferActivity.MODE_FILES) }
            ActionRow("Folder", "Choose a whole folder tree") { pick(TransferActivity.MODE_FOLDER) }
            ActionRow("Text", "Enter text to send") {
                if (requirePairing()) TransferActivity.start(context, TransferActivity.MODE_TEXT)
            }
            ActionRow("Clipboard", "Send plain text from the current system clipboard") {
                publish { ClipRuntime.publishCurrentClipboard(context) }
            }
            if (target == null && connected.isEmpty() && ClipRuntime.peers.isNotEmpty()) {
                Hint("Files/folders/media require a paired connected device.")
            }
            if (ClipRuntime.transferMessage.isNotEmpty()) {
                Hint(ClipRuntime.transferMessage, accent = true)
            }

            if (ClipRuntime.transfers.isNotEmpty()) {
                HorizontalDivider(Modifier.padding(vertical = 6.dp))
                SectionTitle("Transfer history")
                for (transfer in ClipRuntime.transfers) {
                    TransferCard(transfer) { folderNote = it }
                }
                if (ClipRuntime.transfers.any { it.phase.isFinished }) {
                    TextButton(onClick = { ClipRuntime.clearFinishedTransfers() }) { Text("Clear finished") }
                }
            }
            if (folderNote.isNotEmpty()) Hint(folderNote, accent = true)

            HorizontalDivider(Modifier.padding(vertical = 6.dp))
            Hint("Received files are saved to public Download/opi; staged in app storage until import completes.")
        }
    }
}

@Composable
private fun TransferCard(transfer: ClipTransfer, note: (String) -> Unit) {
    val p = LocalKeyboardPalette.current
    val context = LocalContext.current
    Column(
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)
            .border(1.dp, p.barDimFg.copy(alpha = 0.3f), RoundedCornerShape(8.dp))
            .padding(10.dp),
    ) {
        Text(
            (if (transfer.outgoing) "Sent to " else "From ") + transfer.peerName,
            fontSize = 13.sp,
            fontWeight = FontWeight.Bold,
            color = p.panelFg,
        )
        Text(
            "${transfer.files.size} " + UiLang.t("items") + " · " +
                formatTransferBytes(transfer.totalBytes),
            fontSize = 11.sp,
            color = p.barDimFg,
        )
        when (transfer.phase) {
            TransferPhase.OFFERED -> {
                Text("The other device is waiting for you to accept", fontSize = 11.sp, color = p.accent)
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
                val filePart = if (transfer.fileCount > 0) {
                    UiLang.t(" · File ") +
                        "${transfer.fileIndex.coerceAtLeast(0) + 1}/${transfer.fileCount}"
                } else {
                    ""
                }
                Text(
                    "$percent% · ${formatTransferBytes(transfer.transferredBytes)} / " +
                        "${formatTransferBytes(transfer.totalBytes)}$filePart",
                    fontSize = 11.sp,
                    color = p.barDimFg,
                )
                TextButton(onClick = { ClipRuntime.cancelTransfer(transfer.id) }) { Text("Cancel") }
            }
            TransferPhase.COMPLETED -> {
                Text(
                    if (transfer.outgoing) "Sent" else "Received",
                    fontSize = 11.sp,
                    color = p.accent,
                )
                val dir = transfer.savedDir
                if (!transfer.outgoing && !dir.isNullOrEmpty()) {
                    TextButton(onClick = { note(openSavedFolder(context, dir)) }) {
                        Text("Open folder")
                    }
                }
            }
            TransferPhase.FAILED -> Text(
                UiLang.t("Failed: ") + UiLang.t(transfer.reason.ifEmpty { "Unknown reason" }),
                fontSize = 11.sp,
                color = p.accent,
            )
            TransferPhase.CANCELED -> Text("Canceled", fontSize = 11.sp, color = p.barDimFg)
        }
    }
}

@Composable
private fun SectionTitle(text: String) {
    Text(
        text,
        fontSize = 12.sp,
        fontWeight = FontWeight.Bold,
        color = LocalKeyboardPalette.current.panelFg,
        modifier = Modifier.padding(top = 8.dp, bottom = 4.dp),
    )
}

@Composable
private fun Hint(text: String, accent: Boolean = false) {
    val p = LocalKeyboardPalette.current
    Text(
        text,
        fontSize = 11.sp,
        color = if (accent) p.accent else p.barDimFg,
        modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp),
    )
}

@Composable
private fun ActionRow(label: String, hint: String, onClick: () -> Unit) {
    val p = LocalKeyboardPalette.current
    Row(
        modifier = Modifier.fillMaxWidth()
            .clip(RoundedCornerShape(6.dp))
            .background(p.keyBg.copy(alpha = 0.35f))
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, fontSize = 13.sp, color = p.panelFg, modifier = Modifier.weight(1f))
        Text(hint, fontSize = 10.sp, color = p.barDimFg)
    }
}
