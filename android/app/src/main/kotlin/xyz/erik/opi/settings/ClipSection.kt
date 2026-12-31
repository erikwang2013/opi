// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ListItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import xyz.erik.opi.i18n.Text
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.clip.ClipPeer
import xyz.erik.opi.clip.ClipRuntime
import xyz.erik.opi.clip.ClipSyncService
import xyz.erik.opi.clip.clipLocalAddress
import xyz.erik.opi.clip.deviceNameError

/**
 * 设置页「跨设备剪贴板」一节（2026-11-01）。**默认关闭**：只有用户在这里打开，
 * 才拉起内核线程与 connectedDevice 前台服务。
 *
 * 配对安全：本页只展示内核算出的 6 位 SAS，必须用户手动点「数字一致，允许」；
 * 关掉对话框 = 拒绝。没有任何自动信任路径。设备名/指纹只用于识别，不是信任依据
 * （信任依据是 Noise 握手 + SAS）。
 */
@Composable
internal fun ClipSection(prefs: ImePreferences, toast: (String) -> Unit) {
    val context = LocalContext.current
    var enabled by remember { mutableStateOf(prefs.clipEnabled) }
    var transfer by remember { mutableStateOf(prefs.transferEnabled) }
    var confirmForget by remember { mutableStateOf<ClipPeer?>(null) }
    var manualIp by remember { mutableStateOf("") }
    // 通知栏「停止」也会关掉偏好；内核运行状态变化时把开关同步回来。
    LaunchedEffect(ClipRuntime.running) {
        enabled = prefs.clipEnabled
        transfer = prefs.transferEnabled
    }
    val notificationPermission = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        // 拒绝不阻止服务：Android 13+ 只是不显示前台服务通知。
        if (!granted) toast("Notification permission not granted: sharing still runs, but notifications are hidden")
    }

    fun setEnabled(on: Boolean) {
        enabled = on
        prefs.clipEnabled = on
        if (on) {
            ClipRuntime.start(context)
            ClipSyncService.start(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        } else if (!prefs.transferEnabled) {
            ClipRuntime.stop(context)
            ClipSyncService.stop(context)
            toast("Cross-device clipboard stopped")
        } else {
            toast("Clipboard switched off (file transfer keeps running)")
        }
    }

    // 跨设备传输（2026-11-02）：与剪贴板共用同一内核；任一开关开启都保持运行。
    fun setTransfer(on: Boolean) {
        transfer = on
        prefs.transferEnabled = on
        if (on) {
            ClipRuntime.start(context)
            ClipSyncService.start(context)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        } else if (!prefs.clipEnabled) {
            ClipRuntime.stop(context)
            ClipSyncService.stop(context)
            toast("Cross-device transfer stopped")
        } else {
            toast("Transfer entry disabled; clipboard sharing keeps running")
        }
    }

    ListItem(
        headlineContent = { Text("Cross-device clipboard") },
        supportingContent = { Text("Share plain text between paired devices on the same LAN; off by default") },
    )
    ListItem(
        headlineContent = { Text("Enable cross-device clipboard") },
        supportingContent = {
            val device = ClipRuntime.status?.deviceName.orEmpty()
            val local = remember { clipLocalAddress(context) }
            val status = ClipRuntime.status
            Text(
                when {
                    ClipRuntime.running && device.isNotEmpty() ->
                        UiLang.t("Running · ") + "$device · " +
                            (local?.let { "${it.ip}/${it.prefix}" } ?: UiLang.t("No LAN IPv4")) +
                            UiLang.t(" · discovery packets: ") +
                            "${status?.beaconsSent ?: 0}" + UiLang.t(" sent / ") +
                            "${status?.beaconsReceived ?: 0}" + UiLang.t(" received")
                    ClipRuntime.running ->
                        UiLang.t("Running · ") +
                            (local?.let { "${it.ip}/${it.prefix}" } ?: UiLang.t("No LAN IPv4")) +
                            UiLang.t(" · discovery packets: ") +
                            "${status?.beaconsSent ?: 0}" + UiLang.t(" sent / ") +
                            "${status?.beaconsReceived ?: 0}" + UiLang.t(" received")
                    enabled -> "Enabled; starting core…"
                    else -> "Off: no clipboard listening and no network access"
                },
            )
        },
        trailingContent = { Switch(checked = enabled, onCheckedChange = ::setEnabled) },
    )

    ListItem(
        headlineContent = { Text("Enable cross-device transfer") },
        supportingContent = {
            Text(
                when {
                    transfer -> "Transfer entry shown before the toolbar gear · files/folders/media/text/clipboard"
                    else -> "Off by default; when enabled a transfer entry appears in the keyboard toolbar, sharing paired devices with the clipboard"
                },
            )
        },
        trailingContent = { Switch(checked = transfer, onCheckedChange = ::setTransfer) },
    )

    var nameDraft by remember { mutableStateOf(prefs.clipDeviceName) }
    ListItem(
        headlineContent = { Text("Device name") },
        supportingContent = {
            Column {
                Text(UiLang.t("Nearby devices see this name: ") + (ClipRuntime.status?.deviceName ?: "…"))
                OutlinedTextField(
                    value = nameDraft,
                    onValueChange = { nameDraft = it },
                    singleLine = true,
                    label = { Text("Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name") },
                    modifier = Modifier.fillMaxWidth(),
                )
                deviceNameError(nameDraft)?.let { Text(it, color = androidx.compose.ui.graphics.Color.Red) }
                Row {
                    TextButton(onClick = {
                        val err = deviceNameError(nameDraft)
                        if (err != null) {
                            toast(err)
                        } else {
                            prefs.clipDeviceName = nameDraft.trim()
                            if (enabled || transfer) ClipRuntime.restart(context)
                            toast(if (nameDraft.isBlank()) "Restored system default device name" else "Device name saved")
                        }
                    }) { Text("Save name") }
                    if (nameDraft.isNotEmpty()) {
                        TextButton(onClick = {
                            nameDraft = ""
                            prefs.clipDeviceName = ""
                            if (enabled || transfer) ClipRuntime.restart(context)
                            toast("Restored system default device name")
                        }) { Text("Restore default") }
                    }
                }
            }
        },
    )

    if (enabled || transfer) {
        val fingerprint = ClipRuntime.status?.fingerprint
        if (!fingerprint.isNullOrEmpty()) {
            ListItem(
                headlineContent = { Text("Local fingerprint") },
                supportingContent = { Text(fingerprint.chunked(4).joinToString(" ")) },
            )
        }
        ListItem(
            headlineContent = { Text("Last received") },
            supportingContent = {
                // 只显示来源设备，不显示内容（剪贴板内容不落到任何 UI 文案/日志）。
                Text(
                    if (ClipRuntime.lastSource.isEmpty()) "Nothing received yet"
                    else UiLang.t("From ") + ClipRuntime.lastSource,
                )
            },
        )
    }
    if (ClipRuntime.lastError.isNotEmpty()) {
        ListItem(
            headlineContent = { Text("Cross-device clipboard error") },
            supportingContent = { Text(ClipRuntime.lastError) },
        )
    }
    if (ClipRuntime.lastPairing.isNotEmpty()) {
        ListItem(
            headlineContent = { Text("Pairing status") },
            supportingContent = { Text(ClipRuntime.lastPairing) },
        )
    }

    if (enabled || transfer) {
        ListItem(
            headlineContent = { Text("Nearby devices") },
            supportingContent = { Text("Auto-connect by default: same-version Opi devices pair and connect automatically when discovered; multiple devices can connect at once") },
        )
        if (ClipRuntime.peers.isEmpty()) {
            ListItem(
                headlineContent = { Text("Discovering LAN devices…") },
                supportingContent = { Text("Enable this feature on both devices for automatic discovery; if the router blocks broadcasts, use Manual connect below.") },
            )
        }
        ListItem(
            headlineContent = { Text("Manual connect") },
            supportingContent = { Text("If auto-discovery is blocked by the router or firewall, enter the LAN IP shown on the other device's settings.") },
        )
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
            OutlinedTextField(
                value = manualIp,
                onValueChange = { manualIp = it },
                singleLine = true,
                label = { Text("Peer IP (e.g. 192.168.1.5)", fontSize = 12.sp) },
                modifier = Modifier.weight(1f),
            )
            TextButton(
                enabled = manualIp.isNotBlank(),
                onClick = {
                    val ip = manualIp.trim()
                    if (!Regex("""^\d{1,3}(\.\d{1,3}){3}$""").matches(ip)) {
                        toast("Invalid IP address")
                    } else {
                        ClipRuntime.probe(ip)
                        toast("Probe sent; the peer will appear under Nearby devices if online.")
                    }
                },
            ) { Text("Probe") }
        }
        for (peer in ClipRuntime.peers) {
            HorizontalDivider()
            val name = peer.name.ifEmpty { peer.instanceId.take(8) }
            ListItem(
                headlineContent = { Text(name) },
                supportingContent = {
                    Text(
                        buildString {
                            append(if (peer.trusted) "Paired" else "Not paired")
                            append(" · ")
                            append(if (peer.connected) "Connected" else "Disconnected")
                            if (peer.address.isNotEmpty()) append(" · ").append(peer.address)
                        },
                    )
                },
                trailingContent = {
                    if (peer.trusted) {
                        TextButton(onClick = { confirmForget = peer }) { Text("Remove") }
                    } else {
                        TextButton(onClick = { ClipRuntime.pairStart(peer.instanceId) }) { Text("Pair manually") }
                    }
                },
            )
        }
        HorizontalDivider()
        TransferSettingsSection(toast)
        HorizontalDivider()
        ListItem(
            headlineContent = { Text("Security & network") },
            supportingContent = {
                Text(
                    UiLang.t("· Off by default; when enabled it syncs plain text and files only within the same LAN.") + "\n" +
                        UiLang.t("· New versions auto-pair by default (TOFU): discovery connects automatically and multiple devices can be online at once; older versions still verify a 6-digit code.") + "\n" +
                        UiLang.t("· Remote content is written only to the local clipboard and never pasted automatically; clipboard content is not logged, and the state file stores only devices and switches."),
                )
            },
        )
        ListItem(
            headlineContent = { Text("Stop sharing") },
            supportingContent = { Text("Disconnect all sessions and stop LAN listening immediately.") },
            trailingContent = {
                TextButton(onClick = {
                    enabled = false
                    transfer = false
                    prefs.clipEnabled = false
                    prefs.transferEnabled = false
                    ClipRuntime.stop(context)
                    ClipSyncService.stop(context)
                    toast("Cross-device clipboard and transfer stopped")
                }) { Text("Stop") }
            },
        )
    }

    ClipRuntime.pairingPrompt?.let { prompt ->
        val name = prompt.name.takeIf { it.isNotEmpty() }
            ?: ClipRuntime.peers.firstOrNull { it.instanceId == prompt.instanceId }
                ?.name?.takeIf { it.isNotEmpty() }
            ?: prompt.instanceId.take(8)
        AlertDialog(
            // 返回键/点外面 = 拒绝；不可能「什么都不做」地把配对悬着。
            onDismissRequest = { ClipRuntime.pairConfirm(prompt.instanceId, accept = false) },
            title = { Text("Verify pairing code") },
            text = {
                Column {
                    Text(
                        UiLang.t("Device: ") + name +
                            UiLang.t(" — verify this code on both devices; pair only if identical."),
                    )
                    Text(
                        text = prompt.sas.chunked(3).joinToString(" "),
                        fontSize = 34.sp,
                        fontWeight = FontWeight.Bold,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(vertical = 16.dp),
                    )
                    Text("Different numbers may indicate a man-in-the-middle attack; be sure to reject.", fontSize = 12.sp)
                }
            },
            confirmButton = {
                TextButton(onClick = { ClipRuntime.pairConfirm(prompt.instanceId, accept = true) }) {
                    Text("Numbers match — allow")
                }
            },
            dismissButton = {
                TextButton(onClick = { ClipRuntime.pairConfirm(prompt.instanceId, accept = false) }) {
                    Text("Reject")
                }
            },
        )
    }

    confirmForget?.let { peer ->
        val name = peer.name.ifEmpty { peer.instanceId.take(8) }
        AlertDialog(
            onDismissRequest = { confirmForget = null },
            title = { Text("Remove paired device") },
            text = {
                Text(
                    UiLang.t("Remove \"") + name +
                        UiLang.t(" — it will disconnect immediately; verify the numbers again to sync later."),
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    confirmForget = null
                    ClipRuntime.forgetPeer(peer.instanceId)
                    toast(UiLang.t("Removed device: ") + name)
                }) { Text("Remove") }
            },
            dismissButton = {
                TextButton(onClick = { confirmForget = null }) { Text("Cancel") }
            },
        )
    }
}
