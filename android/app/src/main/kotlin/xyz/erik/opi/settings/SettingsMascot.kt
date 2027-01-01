// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 设置页顶部的小欧报到（2026-11-03 从 SettingsScreen.kt 拆出守 500 行）。

package xyz.erik.opi.settings

import androidx.compose.material3.ListItem
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import xyz.erik.opi.i18n.Text
import xyz.erik.opi.pet.OpiPet
import xyz.erik.opi.pet.petMood

@Composable
internal fun SettingsMascot(dictionaryDegraded: Boolean, learner: Boolean) {
    // 优先级：**降级 > 睡着**（petMood 里 dictionaryDegraded 在链首，是有意的）。
    // 断天线说的是「引擎坏了」，比「我不记事」紧急，也不该让用户以为自己关过什么开关。
    ListItem(
        leadingContent = {
            OpiPet(
                mood = petMood(
                    buffer = "",
                    candidateCount = 0,
                    learnerEnabled = learner,
                    dictionaryDegraded = dictionaryDegraded,
                ),
                size = 72.dp,
            )
        },
        headlineContent = { Text("Open People Input") },
        supportingContent = {
            Text(
                when {
                    dictionaryDegraded -> "Opi's dictionary is not installed — it only knows a few dozen common words now"
                    learner -> "Opi is awake — it remembers every word you choose"
                    else -> "Opi is asleep — it does not learn words and does not go online"
                },
            )
        },
    )
}
