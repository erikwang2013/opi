// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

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
        if (!granted) toast("未授予通知权限：共享仍会运行，但通知不可见")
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
            toast("已停止跨设备剪贴板")
        } else {
            toast("已关闭剪贴板开关（文件传输仍保持运行）")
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
            toast("已停止跨设备传输")
        } else {
            toast("已关闭传输入口；剪贴板共享仍在运行")
        }
    }

    ListItem(
        headlineContent = { Text("Cross-device clipboard") },
        supportingContent = { Text("同一局域网内已配对设备之间共享纯文本；默认关闭") },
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
                        "运行中 · $device · ${local?.let { "${it.ip}/${it.prefix}" } ?: "无局域网 IPv4"}" +
                            " · 发现报文 ${status?.beaconsSent ?: 0} 发 / ${status?.beaconsReceived ?: 0} 收"
                    ClipRuntime.running ->
                        "运行中 · ${local?.let { "${it.ip}/${it.prefix}" } ?: "无局域网 IPv4"}" +
                            " · 发现报文 ${status?.beaconsSent ?: 0} 发 / ${status?.beaconsReceived ?: 0} 收"
                    enabled -> "Enabled; starting core…"
                    else -> "Off: no clipboard listening and no network access"
                },
            )
        },
        trailingContent = { Switch(checked = enabled, onCheckedChange = ::setEnabled) },
    )

    ListItem(
        headlineContent = { Text("开启跨设备传输") },
        supportingContent = {
            Text(
                when {
                    transfer -> "工具条齿轮前已显示传输入口 · 文件/文件夹/媒体/文本/剪贴板"
                    else -> "默认关闭；开启后键盘工具条出现传输入口，与剪贴板共用已配对设备"
                },
            )
        },
        trailingContent = { Switch(checked = transfer, onCheckedChange = ::setTransfer) },
    )

    var nameDraft by remember { mutableStateOf(prefs.clipDeviceName) }
    ListItem(
        headlineContent = { Text("设备名称") },
        supportingContent = {
            Column {
                Text("附近设备看到的名字：${ClipRuntime.status?.deviceName ?: "…"}")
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
                            toast(if (nameDraft.isBlank()) "已恢复系统默认设备名" else "Device name saved")
                        }
                    }) { Text("Save name") }
                    if (nameDraft.isNotEmpty()) {
                        TextButton(onClick = {
                            nameDraft = ""
                            prefs.clipDeviceName = ""
                            if (enabled || transfer) ClipRuntime.restart(context)
                            toast("已恢复系统默认设备名")
                        }) { Text("恢复默认") }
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
                    else "来自 ${ClipRuntime.lastSource}",
                )
            },
        )
    }
    if (ClipRuntime.lastError.isNotEmpty()) {
        ListItem(
            headlineContent = { Text("跨设备剪贴板错误") },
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
            supportingContent = { Text("默认自动连接：发现到同版本 opi 设备后自动配对并建立会话，多台设备可同时连接") },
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
                        TextButton(onClick = { ClipRuntime.pairStart(peer.instanceId) }) { Text("手动配对") }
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
                    "· 默认关闭；开启后只在同一局域网同步纯文本/文件。\n" +
                        "· 新版本默认自动配对（TOFU）：发现即连接，多台设备可同时在线；旧版仍走 6 位数字核对。\n" +
                        "· 远端内容只写入本机剪贴板，不自动粘贴；不记录剪贴板内容，状态文件只存设备与开关。",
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
                    toast("已停止跨设备剪贴板与传输")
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
                    Text("与「$name」核对下面这组数字。两台设备显示完全相同才允许配对。")
                    Text(
                        text = prompt.sas.chunked(3).joinToString(" "),
                        fontSize = 34.sp,
                        fontWeight = FontWeight.Bold,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(vertical = 16.dp),
                    )
                    Text("数字不一致说明可能存在中间人，务必拒绝。", fontSize = 12.sp)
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
            title = { Text("移除配对设备") },
            text = { Text("「$name」将立即断开，之后需要重新核对数字才能再同步。") },
            confirmButton = {
                TextButton(onClick = {
                    confirmForget = null
                    ClipRuntime.forgetPeer(peer.instanceId)
                    toast("已移除「$name」")
                }) { Text("Remove") }
            },
            dismissButton = {
                TextButton(onClick = { confirmForget = null }) { Text("Cancel") }
            },
        )
    }
}
