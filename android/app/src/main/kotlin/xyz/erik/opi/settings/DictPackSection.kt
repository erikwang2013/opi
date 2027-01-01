// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import xyz.erik.opi.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * 基础包的可选词库下载入口（2026-11-01 三档打包）。普通/完整包已随安装包提供，
 * 这一节显示「随包提供」；基础包下载后解压到 filesDir，重开键盘即可用。
 */
@Composable
internal fun DictPackSection() {
    val context = LocalContext.current
    val installed = remember(DictPack.state) { DictPack.installed(context) }
    val baseBundled = remember {
        runCatching { context.assets.open("luna.opid").use { true } }.getOrDefault(false)
    }
    // 基础包从 2026-11-04 起随包带拼音主词库，但仍需下载扩展词库；只有整套
    // 词库都在 assets 里（普通/完整包）才算「随安装包提供」。
    val packaged = remember {
        DictPack.FILES.all { name ->
            runCatching { context.assets.open(name).use { true } }.getOrDefault(false)
        }
    }
    val state = DictPack.state
    val running = state as? DictPack.State.Running
    val failed = state as? DictPack.State.Failed

    ListItem(
        headlineContent = { Text("Dictionary package") },
        supportingContent = {
            Column {
                Text(
                    when {
                        installed -> "Installed · pinyin main dictionary / Traditional / stroke / Wubi / rare-character index"
                        packaged -> "Bundled · pinyin main dictionary / Traditional / stroke / Wubi / rare-character index"
                        baseBundled -> UiLang.t("Extra dictionaries not installed · about ") +
                            "${DictPack.mb(DictPack.BYTES)}" + " MB · " +
                            UiLang.t("Includes Traditional, stroke, Wubi and rare-character index (pinyin main dictionary is bundled)")
                        else -> UiLang.t("Not installed · about ") +
                            "${DictPack.mb(DictPack.BYTES)}" + " MB · " +
                            UiLang.t("Includes pinyin main dictionary, Traditional, stroke, Wubi and rare-character index")
                    },
                )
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
                }
                if (failed != null) {
                    Text(
                        UiLang.t("Download failed: ") + UiLang.t(failed.message),
                        color = MaterialTheme.colorScheme.error,
                        fontSize = 12.sp,
                    )
                }
            }
        },
        trailingContent = {
            when {
                installed -> Text("Installed")
                packaged -> Text("Bundled")
                else -> TextButton(
                    onClick = { DictPack.download(context) },
                    enabled = running == null,
                ) { Text(if (running != null) "Downloading" else "Download") }
            }
        },
    )
    HorizontalDivider()
}
