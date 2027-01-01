// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 「跨设备传输」设置页：设备/配对状态 + 文件、文件夹、媒体、文本、剪贴板发送。
//!
//! 宿主的真实状态（对端、SAS 待确认、最近来源、传输进度、FFI 加载失败）全部来自本机
//! 回环控制面（ClipControl.kt）；本页不碰 FFI 句柄，也不显示剪贴板文本 —— 只显示元数据。
//!
//! 隐藏操作：Wayland/GNOME 没有后台全局监听，页面会明说，并提供「发送当前剪贴板」。
//! Windows 防火墙：安装器按程序放行全部网络类型；页面只展示排查提示。

package xyz.erik.opi.candidate

import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private val WarnRed = Color(0xFFB3261E)

/** 等宿主控制面就绪（刚 spawn 的状态栏进程要 ~1s）。 */
private suspend fun awaitClipHost(timeoutMs: Long = 2500): ClipStatus? {
    val deadline = System.currentTimeMillis() + timeoutMs
    while (System.currentTimeMillis() < deadline) {
        val st = withContext(Dispatchers.IO) { ClipClient.status() }
        if (st != null) return st
        delay(150)
    }
    return null
}

@Composable
internal fun ClipPage(s: OpSettings, apply: (OpSettings) -> Unit, report: (String) -> Unit) {
    val scope = rememberCoroutineScope()
    val localMode = remember { currentClipMode() }
    var status by remember { mutableStateOf<ClipStatus?>(null) }
    var probed by remember { mutableStateOf(false) }
    var manualIp by remember { mutableStateOf("") }

    // 1s 一次；页面离开组合即取消。宿主可能在另一个进程，没有事件通道。
    LaunchedEffect(Unit) {
        while (true) {
            status = withContext(Dispatchers.IO) { ClipClient.status() }
            probed = true
            delay(1000)
        }
    }
    var deviceNameDraft by remember { mutableStateOf(s.clipDeviceName) }
    LaunchedEffect(s.clipDeviceName) { deviceNameDraft = s.clipDeviceName }
    SectionTitle("Local device name")
    Text(
        UiLang.t("Nearby devices see this name: ") + (status?.deviceName ?: "…") +
            UiLang.t(" (Chinese, English letters, digits, - _)"),
        fontSize = 12.sp, color = Muted,
    )
    Row(verticalAlignment = Alignment.CenterVertically) {
        ImeTextField(
            value = deviceNameDraft,
            onValueChange = { deviceNameDraft = it },
            label = "Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name",
            modifier = Modifier.weight(1f),
        )
        Spacer(Modifier.width(8.dp))
        ClipButton("Save name", enabled = true) {
            val err = deviceNameError(deviceNameDraft)
            if (err != null) {
                report(err)
            } else {
                val next = deviceNameDraft.trim()
                apply(s.copy(clipDeviceName = next))
                report(if (next.isEmpty()) "Restored system default device name" else "Device name saved: $next")
            }
        }
    }
    Spacer(Modifier.height(8.dp))

    fun toggle(on: Boolean) {
        apply(s.copy(clipEnabled = on))
        if (!on) {
            report("Turning off cross-device transfer…")
            scope.launch {
                withContext(Dispatchers.IO) { ClipClient.setEnabled(false) }
                report("Cross-device transfer disabled")
            }
            return
        }
        report("Starting cross-device transfer…")
        scope.launch {
            val spawnErr = withContext(Dispatchers.IO) {
                if (statusBarRunning()) null else spawnStatusBar()
            }
            if (spawnErr != null) {
                report(spawnErr)
                return@launch
            }
            val st = awaitClipHost()
            status = st
            if (st == null) {
                report("Switch saved; host is not running. Tap “Start host” to retry")
                return@launch
            }
            val ok = withContext(Dispatchers.IO) { ClipClient.setEnabled(true) }
            report(
                if (ok) {
                    "Enabled: can send files/text; clipboard text syncs automatically only with trusted devices"
                } else {
                    "Host did not accept the enable command"
                },
            )
        }
    }

    fun startHost() {
        report("Starting host…")
        scope.launch {
            val err = withContext(Dispatchers.IO) {
                if (statusBarRunning()) null else spawnStatusBar()
            }
            if (err != null) {
                report(err)
                return@launch
            }
            val st = awaitClipHost()
            status = st
            if (st == null) {
                report("Host start timed out; check that the app can be launched from the command line")
            } else {
                withContext(Dispatchers.IO) { ClipClient.setEnabled(s.clipEnabled) }
                report("Host is running and following the switch")
            }
        }
    }

    fun stopAll() {
        apply(s.copy(clipEnabled = false))
        report("Stopped sharing (paired devices kept)")
        scope.launch { withContext(Dispatchers.IO) { ClipClient.stop() } }
    }

    fun pair(peer: String) {
        scope.launch {
            val ok = withContext(Dispatchers.IO) { ClipClient.pair(peer) }
            report(if (ok) "Pairing started; verify the 6-digit code on both devices" else "Pairing command was not delivered to the host")
        }
    }

    fun confirm(peer: String, accept: Boolean) {
        scope.launch {
            val ok = withContext(Dispatchers.IO) { ClipClient.confirm(peer, accept) }
            if (!ok) report("Pairing confirmation was not delivered to the host")
        }
    }

    fun forget(peer: String) {
        scope.launch {
            val ok = withContext(Dispatchers.IO) { ClipClient.forget(peer) }
            report(if (ok) "Trust revoked for this device" else "Revoke command was not delivered to the host")
        }
    }

    fun sendClipboard() {
        scope.launch {
            val text = withContext(Dispatchers.IO) { readLocalClipboardText() }
            if (text.isNullOrEmpty()) {
                report("No text in the local clipboard")
                return@launch
            }
            if (clipTextTooLarge(text)) {
                report("Text exceeds the 256 KiB limit and was not sent")
                return@launch
            }
            val ok = withContext(Dispatchers.IO) { ClipClient.sendText(text) }
            report(
                if (ok) {
                    UiLang.t("Sent ") + text.length + UiLang.t(" characters (content not shown or logged)")
                } else {
                    "Send failed: host is not running"
                },
            )
        }
    }

    val st = status
    val mode = st?.mode ?: localMode
    val running = st?.running == true

    SectionTitle("Cross-device transfer")
    SettingRow(
        "Enable cross-device transfer",
        "Off by default. When enabled, files/folders/media/text can be sent to paired devices; text copied on this device syncs automatically only with trusted devices. Remote content is written only to the local clipboard and is never pasted automatically. Config key ClipEnabled",
        s.clipEnabled,
    ) { toggle(it) }

    when {
        !probed -> Text("Connecting to host…", fontSize = 12.sp, color = Muted)
        st == null -> {
            Text(
                "Host is not running. The clipboard core lives in the status-bar daemon (`--statusbar`); this settings window does not start the core itself.",
                fontSize = 12.sp, color = Muted,
            )
            Spacer(Modifier.height(6.dp))
            ClipButton("Start host", enabled = true) { startHost() }
        }
        else -> {
            val localIp = remember { localLanAddress() }
            val addr = st.advertiseIp?.let { "${it}/${st.advertisePrefix ?: "-"}" }
                ?: localIp?.let {
                    UiLang.t("%s/%s (%s)")
                        .replaceFirst("%s", it.ip)
                        .replaceFirst("%s", it.prefix.toString())
                        .replaceFirst("%s", it.iface)
                } ?: "Not found"
            Text(
                UiLang.t("This device: ") + "${st.deviceName} · " +
                    UiLang.t(if (running) "Running" else if (st.enabled) "Starting" else "Stopped") +
                    UiLang.t(" · LAN address: ") + addr +
                    UiLang.t(" · discovery packets: ") + "${st.beaconsSent}" + UiLang.t(" sent / ") + "${st.beaconsReceived}" + UiLang.t(" received") +
                    UiLang.t(" · listen mode: ") + UiLang.t(if (mode == ClipMode.MANUAL) "manual (Wayland)" else "polling"),
                fontSize = 12.sp, color = Muted,
            )
            if (s.clipEnabled && !st.enabled) {
                Text("Switch saved; the host will follow within 1 second.", fontSize = 12.sp, color = Muted)
            }
            st.ffiError?.let { ErrorLine(it) }
            st.lastError?.let { ErrorLine(it) }
            st.lastSource?.let {
                Spacer(Modifier.height(4.dp))
                Text(
                    UiLang.t("Last source: ") + it + UiLang.t(" (written to this device's clipboard; not pasted automatically)"),
                    fontSize = 12.sp, color = Teal,
                )
            }
        }
    }

    if (mode == ClipMode.MANUAL) {
        SectionTitle("Manual send (Wayland)")
        Text(
            "GNOME/Wayland does not allow background processes to monitor the clipboard globally, so there is no automatic send here. Copy text and press the button below; whether remote content can be written to the local clipboard depends on desktop permission.",
            fontSize = 12.sp, color = Muted,
        )
        Spacer(Modifier.height(6.dp))
        ClipButton("Send current clipboard", enabled = running) { sendClipboard() }
    }

    val pending = st?.pending.orEmpty()
    if (pending.isNotEmpty()) {
        SectionTitle("Pairing confirmation")
        for (p in pending) {
            PairingCard(
                pending = p,
                name = p.name.takeIf { it.isNotEmpty() } ?: displayName(p.instanceId, emptyMap(), st?.peers.orEmpty()),
                enabled = running,
            ) { accept -> confirm(p.instanceId, accept) }
        }
    }

    SectionTitle("Nearby devices")
    when {
        st == null -> Text("Once the host is running, devices found on the same LAN will be listed here.", fontSize = 12.sp, color = Muted)
        st.peers.isEmpty() -> Text(
            "Discovering LAN devices… enable this feature on both devices to discover and connect automatically (multiple devices can be online at once); " +
                UiLang.t("If the router blocks broadcasts, use Manual connect below and enter the peer IP.") +
                UiLang.t("On Windows, make sure the installer's program-scoped firewall rule is enabled."),
            fontSize = 12.sp, color = Muted,
        )
        else -> for (p in st.peers) {
            PeerRow(
                peer = p,
                canControl = running,
                onPair = { pair(p.instanceId) },
                onForget = { forget(p.instanceId) },
            )
        }
    }

    if (s.clipEnabled && st != null) {
        TransferPage(
            status = st,
            report = report,
            saveDir = s.transferSaveDir,
            onSaveDir = { apply(s.copy(transferSaveDir = it)) },
            autoAccept = s.transferAutoAccept,
            onAutoAccept = { apply(s.copy(transferAutoAccept = it)) },
        )
    }

    SectionTitle("Manual connect")
    Text(
        "If auto-discovery is blocked by the router or firewall, enter the LAN IP shown on the other device's settings; the peer replies automatically.",
        fontSize = 12.sp, color = Muted,
    )
    Row(verticalAlignment = Alignment.CenterVertically) {
        ImeTextField(
            value = manualIp,
            onValueChange = { manualIp = it },
            label = "Peer IP (e.g. 192.168.1.5)",
            modifier = Modifier.weight(1f),
        )
        Spacer(Modifier.width(8.dp))
        ClipButton(
            label = "Probe",
            enabled = running && manualIp.isNotBlank(),
        ) {
            scope.launch {
                val ok = withContext(Dispatchers.IO) { ClipClient.probe(manualIp.trim()) }
                report(if (ok) "Probe sent; an online peer will appear under Nearby devices" else "Probe command was not delivered to the host")
            }
        }
    }
    Spacer(Modifier.height(6.dp))

    SectionTitle("Stop sharing")
    Text(
        "Turn the switch off and release the listener. Paired devices keep their trust and work again when you turn it back on.",
        fontSize = 12.sp, color = Muted,
    )
    Spacer(Modifier.height(6.dp))
    ClipButton("Stop sharing", enabled = s.clipEnabled || running) { stopAll() }

    SectionTitle("Security & network")
    Text("· Off by default; when enabled it communicates only on the LAN (LAN discovery + encrypted sessions).", fontSize = 12.sp, color = Muted)
    Text("· Paired devices reconnect automatically; new devices require both sides to confirm the same 6-digit code. Auto-trusting unknown LAN devices is disabled. Files are sent only to paired devices; remote content is written only to the clipboard and never pasted automatically.", fontSize = 12.sp, color = Muted)
    Text("· Received files are saved to Downloads/opi by default; choose a folder or enter an absolute path under “Receive folder”; clipboard content is never recorded and the state file stores only devices and switches.", fontSize = 12.sp, color = Muted)
    if (isWindows()) {
        Text(
            "· The Windows installer adds a program-scoped inbound firewall rule for opi.exe on private/domain networks only (LAN discovery and encrypted sessions)." +
                UiLang.t("If it still cannot connect, check in Windows Security that the rule is enabled."),
            fontSize = 12.sp, color = Muted,
        )
    } else {
        Text(
            "· If ufw/firewalld is enabled, allow program inbound LAN connections.",
            fontSize = 12.sp, color = Muted,
        )
    }
}

@Composable
internal fun ClipButton(label: String, enabled: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .border(1.dp, if (enabled) Teal else Hairline)
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp),
    ) {
        Text(label, fontSize = 12.sp, color = if (enabled) Teal else Muted)
    }
}

@Composable
private fun ErrorLine(text: String) {
    Spacer(Modifier.height(4.dp))
    Text(text, fontSize = 12.sp, color = WarnRed, maxLines = 8)
}

@Composable
private fun PeerRow(
    peer: ClipPeer,
    canControl: Boolean,
    onPair: () -> Unit,
    onForget: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(
                peer.name.ifBlank { "Unnamed device" },
                fontSize = 14.sp, color = Ink,
            )
            Text(
                buildString {
                    append(peer.instanceId.take(8))
                    append(UiLang.t(if (peer.connected) " · online" else " · offline"))
                    append(UiLang.t(if (peer.trusted) " · trusted" else " · unpaired"))
                    if (peer.address.isNotBlank()) append(" · ").append(peer.address.take(48))
                },
                fontSize = 11.sp, color = Muted,
            )
        }
        if (peer.trusted) {
            ClipButton("Revoke", enabled = canControl) { onForget() }
        } else {
            ClipButton("Pair", enabled = canControl) { onPair() }
        }
    }
}

@Composable
private fun PairingCard(
    pending: ClipPending,
    name: String,
    enabled: Boolean,
    onAnswer: (Boolean) -> Unit,
) {
    Column(
        Modifier.fillMaxWidth().padding(vertical = 6.dp)
            .border(1.dp, Teal.copy(alpha = 0.45f)).padding(14.dp),
    ) {
        Text(
            if (pending.incoming) name + UiLang.t(" requests pairing")
            else UiLang.t("Pairing with ") + name,
            fontSize = 14.sp, color = Ink, fontWeight = FontWeight.Bold,
        )
        Text(
            pending.sas,
            fontSize = 30.sp, color = Teal, fontWeight = FontWeight.Bold,
        )
        Text(
            "Confirm that the other device shows the same 6-digit code before trusting it.",
            fontSize = 12.sp, color = Muted,
        )
        Spacer(Modifier.height(8.dp))
        Row {
            ClipButton("Trust", enabled = enabled) { onAnswer(true) }
            Spacer(Modifier.width(10.dp))
            ClipButton("Reject", enabled = enabled) { onAnswer(false) }
        }
    }
}
