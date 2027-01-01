// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 「词库」页里的基础包词库包下载卡（2026-11-03 从语音页移来）。
//! 语音引擎/模型只属于语音页；词库包只属于词库页。

package xyz.erik.opi.candidate

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun DictPackSection() {
    val dictState = DictPack.state
    val dictInstalled = remember(dictState) { DictPack.installed() }
    val dictPackaged = remember { DictPack.packaged() }
    val dictRunning = dictState as? DictPack.State.Running
    val dictFailed = dictState as? DictPack.State.Failed

    Column(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
        SectionTitle("Basic package dictionaries")
        Text(
            when {
                dictInstalled -> "Downloaded: pinyin main dictionary / Traditional / stroke / Wubi / rare-character index (restart input method to apply)."
                dictPackaged -> "This package already includes all dictionaries; no download needed."
                else -> UiLang.t("The Basic package contains only app code without dictionaries. Download is about ") +
                    "${DictPack.mb(DictPack.BYTES)}" + UiLang.t(" MB, extracted to ") +
                    "${DictPack.installRoot()}" + UiLang.t("; restart the input method to apply.")
            },
            fontSize = 12.sp, color = Muted,
        )
        if (dictRunning != null) {
            Text(
                UiLang.t("Downloading ") +
                    "${dictRunning.received * 100 / dictRunning.total.coerceAtLeast(1)}%" +
                    " (${dictRunning.received / 1_048_576} / ${dictRunning.total / 1_048_576} MB)",
                fontSize = 12.sp, color = Ink,
            )
        }
        if (dictFailed != null) {
            Text(
                UiLang.t("Download failed: ") + UiLang.t(dictFailed.message),
                fontSize = 12.sp, color = Color(0xFFB3261E),
            )
        }
        if (!dictInstalled && !dictPackaged) {
            TextButton(enabled = dictRunning == null, onClick = { DictPack.download() }) {
                Text(
                    if (dictRunning != null) "Downloading" else "Download dictionary package (includes pinyin main dictionary)",
                    color = Teal, fontWeight = FontWeight.SemiBold,
                )
            }
        }
    }
}
