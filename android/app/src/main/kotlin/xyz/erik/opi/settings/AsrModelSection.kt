// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import xyz.erik.opi.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.asr.AsrBundled
import xyz.erik.opi.asr.AsrDownloadState
import xyz.erik.opi.asr.AsrEngine
import xyz.erik.opi.asr.AsrEngineDownloader
import xyz.erik.opi.asr.AsrModelDownloader
import xyz.erik.opi.asr.AsrModels

/**
 * 离线语音模型（不随 APK 分发）。SenseVoice 中英混识，Whisper 仅英文高精度；
 * 两者都依赖同一个 silero VAD。下载到 `filesDir/asr`，逐文件校验 SHA-256。
 */
@Composable
internal fun AsrModelSection(prefs: ImePreferences) {
    if (!AsrModels.abiSupported()) {
        ListItem(
            headlineContent = { Text("Offline voice input") },
            supportingContent = { Text("Unsupported device ABI (arm64-v8a / x86_64 only)") },
        )
        HorizontalDivider()
        return
    }
    val context = LocalContext.current
    val download = AsrModelDownloader.state
    val busy = download is AsrDownloadState.Running
    val vadReady = AsrModels.vadReady(context)

    ListItem(
        headlineContent = { Text("Offline voice input") },
        supportingContent = {
            Text("Long-press Space to record; recognition runs entirely on-device. The speech engine and models are not bundled in any package; download them below with SHA-256 verification.")
        },
    )

    // 语音引擎（原生库）：不随包内置（2027-01-01），设置页按需下载。
    val engineState = AsrEngineDownloader.state
    val engineReady = AsrEngine.ready(context)
    val engineRunning = engineState as? AsrEngineDownloader.State.Running
    val engineFailed = engineState as? AsrEngineDownloader.State.Failed
    ListItem(
        headlineContent = { Text("Speech engine") },
        supportingContent = {
            Column {
                Text(
                    when {
                        AsrEngine.bundled() -> "Bundled"
                        engineReady -> UiLang.t("Downloaded · about ") +
                            AsrEngine.mb(AsrEngine.APPROX_BYTES)
                        else -> UiLang.t("Not downloaded · about ") +
                            AsrEngine.mb(AsrEngine.APPROX_BYTES) +
                            UiLang.t(" · Wi-Fi recommended")
                    },
                )
                if (engineRunning != null) {
                    LinearProgressIndicator(
                        progress = {
                            if (engineRunning.total > 0) {
                                engineRunning.received.toFloat() / engineRunning.total
                            } else {
                                0f
                            }
                        },
                        modifier = Modifier.fillMaxWidth().height(4.dp),
                    )
                    Text(
                        "${engineRunning.received * 100 / engineRunning.total.coerceAtLeast(1)}%",
                        fontSize = 12.sp,
                    )
                }
                if (engineFailed != null) {
                    Text(
                        UiLang.t(engineFailed.message),
                        color = MaterialTheme.colorScheme.error,
                        fontSize = 12.sp,
                    )
                }
                if (!engineReady && engineRunning == null) {
                    Text(
                        UiLang.t("Download the speech engine first (about ") +
                            "${AsrEngine.APPROX_BYTES / 1_048_576}" +
                            UiLang.t(" MB), then the models."),
                        fontSize = 12.sp,
                    )
                }
            }
        },
        trailingContent = {
            when {
                AsrEngine.bundled() -> Text("Bundled")
                engineReady -> Text("Ready")
                else -> TextButton(
                    onClick = { AsrEngineDownloader.download(context) },
                    enabled = !busy && engineRunning == null,
                ) { Text(if (engineRunning != null) "Downloading" else "Download") }
            }
        },
    )

    for (pack in AsrModels.packs) {
        val ready = AsrModels.packReady(context, pack)
        val bundled = !ready && AsrBundled.ready(context, pack)
        val running = (download as? AsrDownloadState.Running)?.takeIf { it.packId == pack.id }
        val failed = (download as? AsrDownloadState.Failed)?.takeIf { it.packId == pack.id }
        ListItem(
            headlineContent = { Text(pack.title) },
            supportingContent = {
                Column {
                    Text(
                        when {
                            ready -> UiLang.t("Ready · ") + AsrModels.mb(pack.bytes + AsrModels.VAD_BYTES)
                            bundled -> UiLang.t("Bundled · prepared automatically on first long-press of Space")
                            else -> UiLang.t("Not downloaded · about ") +
                                AsrModels.mb(pack.bytes + AsrModels.VAD_BYTES) +
                                UiLang.t(" · Wi-Fi recommended")
                        },
                    )
                    Text("SHA-256 ${pack.sha256.take(16)}…", fontSize = 12.sp)
                    if (!vadReady) Text("The first download includes about 0.6 MB VAD model", fontSize = 12.sp)
                    if (running != null) {
                        LinearProgressIndicator(
                            progress = {
                                if (running.total > 0) {
                                    running.received.toFloat() / running.total
                                } else {
                                    0f
                                }
                            },
                            modifier = Modifier.fillMaxWidth().height(4.dp),
                        )
                        Text(
                            "${running.received * 100 / running.total.coerceAtLeast(1)}%",
                            fontSize = 12.sp,
                        )
                    }
                    if (failed != null) {
                        Text(
                            UiLang.t(failed.message),
                            color = MaterialTheme.colorScheme.error,
                            fontSize = 12.sp,
                        )
                    }
                }
            },
            trailingContent = {
                when {
                    ready -> Text("Ready")
                    bundled -> Text("Bundled")
                    else -> TextButton(
                        onClick = { AsrModelDownloader.download(context, pack.id) },
                        enabled = !busy && engineReady,
                    ) { Text(if (running != null) "Downloading" else "Download") }
                }
            },
        )
    }
    Text(
        text = "The engine follows the input mode: Chinese/Traditional uses SenseVoice; English Pro uses Whisper, other English uses SenseVoice. Switching mode switches the engine.",
        fontSize = 12.sp,
        modifier = Modifier.fillMaxWidth().padding(16.dp),
    )
    Text(
        text = "Models live in the app-private files/asr directory and are removed on uninstall; each file is SHA-256 verified before use.",
        fontSize = 12.sp,
        modifier = Modifier.fillMaxWidth().padding(16.dp),
    )
    HorizontalDivider()
}
