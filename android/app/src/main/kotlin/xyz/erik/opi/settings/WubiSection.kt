// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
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
import androidx.compose.ui.unit.dp

/**
 * 设置页「五笔」一节（2026-10-14，M4 第二波）。六键：方案 / 风格 / 混输进入方式 /
 * 候选个数 / 回车 / 自动上屏。
 *
 * 三件事各自钉在别处，这里只做编排（与 [DictSection] 同一分工）：
 * · 名字表与「名字 → FFI 整数码」换算在 `WubiNames.kt`（锁步门禁 `WubiNamesLockstepTest`
 *   现读 `engine_wubi.rs` 比对）；
 * · **方案**（86/98）决定装哪张码表 —— 落点是 `EngineLoader.load`（读偏好、按方案装
 *   一张），本节只存偏好 + 提示「重启生效」；
 * · 其余五键即时推引擎（[ImePreferences.applyWubiSettings]）。
 *
 * ⚠️ 两条如实写、不许写成「已生效」：
 * · **回车行为**：引擎侧判据已接线（`Engine::enter_action`，fcitx5 / Windows 已消费），
 *   **Android 的 JNI 出口尚未接** —— 文案如实写「等待接线」，不写「已生效」；
 * · **键面字根 / 输入预览**：五笔键面显示每键字根（最多 4 个），顶部预览把键入的码串换成
 *   字根组合（`keyboard/WubiRoots.kt`）—— 两者跟着五笔态自动出现，本节不摆开关。
 */
@Composable
internal fun WubiSection(prefs: ImePreferences, toast: (String) -> Unit) {
    var plan by remember { mutableStateOf(prefs.wubiPlan) }
    var style by remember { mutableStateOf(prefs.wubiStyle) }
    var mixedEntry by remember { mutableStateOf(prefs.wubiMixedEntry) }
    var limit by remember { mutableStateOf(prefs.wubiCandidateLimit) }
    var returnStyle by remember { mutableStateOf(prefs.wubiReturn) }
    var autoCommit by remember { mutableStateOf(prefs.wubiAutoCommit) }
    // ⚠️ 必须是 remember 状态：普通局部变量每次重组都回到 null ⇒ dialog 永远不弹。
    var pending by remember { mutableStateOf<String?>(null) }

    fun push() {
        prefs.wubiStyle = style
        prefs.wubiMixedEntry = mixedEntry
        prefs.wubiCandidateLimit = limit
        prefs.wubiReturn = returnStyle
        prefs.wubiAutoCommit = autoCommit
        prefs.applyWubiSettings()
    }

    HorizontalDivider()
    ListItem(
        headlineContent = { Text("Wubi") },
        supportingContent = { Text("Input scheme / style / special habits; applies when pinyin method is Wubi") },
        trailingContent = {
            TextButton(onClick = { pending = "plan" }) { Text(UiLang.t("Scheme ") + plan) }
        },
    )
    ListItem(
        headlineContent = { Text("Input style") },
        supportingContent = { Text("Pure Wubi only returns table candidates; Wubi+Pinyin puts table and pinyin candidates in one list") },
        trailingContent = { TextButton(onClick = { pending = "style" }) { Text(style) } },
    )
    ListItem(
        headlineContent = { Text("Mixed input entry") },
        supportingContent = { Text("Only applies to Wubi+Pinyin: with Z key entry, z-code words cannot be typed (as-is)") },
        trailingContent = { TextButton(onClick = { pending = "entry" }) { Text(mixedEntry) } },
    )
    ListItem(
        headlineContent = { Text("Candidate count") },
        supportingContent = { Text("Maximum candidates shown in the Wubi list") },
        trailingContent = { TextButton(onClick = { pending = "limit" }) { Text("$limit") } },
    )
    ListItem(
        headlineContent = { Text("Enter key (when buffer is not empty)") },
        supportingContent = {
            Text("This version only stores the setting: desktop (fcitx5 / Windows) already follows it; Android Enter handling awaits wiring (until then Enter keeps existing behavior: select first candidate)")
        },
        trailingContent = { TextButton(onClick = { pending = "return" }) { Text(returnStyle) } },
    )
    ListItem(
        headlineContent = { Text("Auto-commit unique 4-code") },
        supportingContent = { Text("Auto-commit when four codes are complete and there is only one candidate (multiple words with the same code are not auto-committed)") },
        trailingContent = {
            Switch(
                checked = autoCommit,
                onCheckedChange = { v ->
                    autoCommit = v
                    push()
                    toast(if (v) "Unique 4-code auto-commit: on" else "Unique 4-code auto-commit: off")
                },
            )
        },
    )

    val options: List<String>? = when (pending) {
        "plan" -> WUBI_PLAN_NAMES
        "style" -> WUBI_STYLE_NAMES
        "entry" -> WUBI_MIXED_ENTRY_NAMES
        "limit" -> WUBI_CANDIDATE_LIMIT_CHOICES.map { it.toString() }
        "return" -> WUBI_RETURN_NAMES
        else -> null
    }
    if (options != null) {
        AlertDialog(
            onDismissRequest = { pending = null },
            title = { Text("Wubi · select") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    for (opt in options) {
                        val current = when (pending) {
                            "plan" -> plan
                            "style" -> style
                            "entry" -> mixedEntry
                            "limit" -> limit.toString()
                            else -> returnStyle
                        }
                        TextButton(onClick = {
                            when (pending) {
                                "plan" -> {
                                    plan = opt
                                    prefs.wubiPlan = opt
                                    // 码表在启动时按方案装 —— 这里如实说清生效时机。
                                    toast(
                                        UiLang.t("Scheme set to ") + opt +
                                            UiLang.t(": the table loads on next input-method start"),
                                    )
                                }
                                "style" -> {
                                    style = opt
                                    push()
                                }
                                "entry" -> {
                                    mixedEntry = opt
                                    push()
                                }
                                "limit" -> {
                                    limit = opt.toInt()
                                    push()
                                }
                                else -> {
                                    returnStyle = opt
                                    push()
                                }
                            }
                            pending = null
                        }) { Text(if (opt == current) "✓ $opt" else opt) }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { pending = null }) { Text("Close") } },
        )
    }

    // 五笔的「词库」入口复用词库一节（五笔码表随包分发、属于系统库那一档；
    // 用户导入 tsv 走上面的「词库」节）—— 这里只留一句指引，不再摆第二个列表。
    ListItem(
        headlineContent = { Text("Wubi dictionaries") },
        supportingContent = {
            Text(
                "The Wubi tables (86/98) ship with the installer as system dictionaries; import custom dictionaries via the Dictionaries section above" +
                    "(imported layers also participate in Wubi candidates)",
            )
        },
    )
    // 五笔态键面显示每键字根，输入预览显示字根组合（无需开关，这里只留一句指引）。
    Text(
        "The Wubi keycap shows the roots for each key; the top preview shows the main-root combination while typing (e.g. wq → Ren Jin).",
        style = MaterialTheme.typography.bodySmall,
        modifier = Modifier.padding(horizontal = 16.dp),
    )
}
