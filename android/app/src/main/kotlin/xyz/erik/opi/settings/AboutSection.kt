// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import xyz.erik.opi.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import kotlinx.coroutines.launch
import xyz.erik.opi.BuildConfig

/**
 * 设置页「关于」一节（2026-10-15，用户裁决「移动端：增加关于按钮，主要是项目简介、版本、
 * 版权、项目地址、博客地址」）。形式与 [DictSection] / [WubiSection] 两节一致：单独文件
 * + `SettingsScreen` 里一行调用（别把那页顶破 500 行）。
 *
 * 文案**不自编**，每条都有落点（要改就去改源头，别只改这里）：
 * · 简介 —— `README.md` 的「🎯 项目定位」段与二级标题（两句都逐字抄，去掉 markdown 加粗）；
 * · 版本 —— `android/app/build.gradle.kts` 的 `versionName`，经 `BuildConfig.VERSION_NAME`
 *   读到（**不写死字面量**，理由见 [AboutSectionTest] 的头注）；
 * · 版权 —— README「📄 许可证」段 + 各源文件 SPDX 头的 `2026-2027 erik.xyz`；
 *   2026-10-15 用户裁决「合并：只留关于节」⇒ 设置页尾那行独立的版权行（2026-10-09
 *   裁决加的）已删，**版权只在本节出现**；这里是它唯一的落点。
 * · 项目地址 —— `scripts/nfpm.yaml` 的 `homepage`（README 里**没有**仓库地址）；
 * · 博客地址 —— 用户 2026-10-15 给的原话（`https://erik.xyz`）。
 *
 * ⚠️ **引擎没有版本出口**：JNI 注册表（`crates/opi-ffi/src/jni.rs` 的 `RegisterNatives`）
 * 与 C ABI（`crates/opi-ffi/src/cabi.rs`）里都没有 version 一项 —— 所以这里只报 App 版本，
 * 并把「读不到」如实写出来，不编一个引擎版本。
 */
internal const val ABOUT_INTRO =
    "opi (Open People Input) is a back-to-basics, multi-platform input method for everyone." +
        "Open People Input is open, simple and cross-platform," +
        "dedicated to an input experience free from interruption, surveillance and lock-in."

/** 项目地址（同 `scripts/nfpm.yaml` 的 `homepage`；锁步门禁 `AboutSectionTest`）。 */
internal const val ABOUT_PROJECT_URL = "https://github.com/erikwang2013/opi"

/** 博客地址（用户 2026-10-15 给定）。 */
internal const val ABOUT_BLOG_URL = "https://erik.xyz"

/** 官网主页（用户 2026-10-20 给定）。 */
internal const val ABOUT_HOME_URL = "https://opi.erik.xyz"

/** 隐私政策（2026-10-28 用户给定站点页面）。 */
internal const val ABOUT_PRIVACY_URL = "https://opi.erik.xyz/privacy/index.html"

@Composable
internal fun AboutSection(toast: (String) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var update by remember { mutableStateOf<UpdateState>(UpdateState.Idle) }
    var creditsOpen by remember { mutableStateOf(false) }
    // 打开设置页即后台检测一次（IO 线程，UI 不等它）。手动检测才报失败原因。
    val check: suspend (Boolean) -> Unit = { manual ->
        update = UpdateState.Checking
        update = checkForUpdate(BuildConfig.VERSION_NAME, manual)
    }
    LaunchedEffect(Unit) { check(false) }
    HorizontalDivider()
    ListItem(
        headlineContent = { Text("About") },
        supportingContent = { Text(ABOUT_INTRO) },
    )
    ListItem(
        headlineContent = { Text("Version") },
        supportingContent = {
            Column {
                Text("v${BuildConfig.VERSION_NAME}")
                Text(
                    "The engine ships with this app (libopi_ffi.so) and exposes no separate version to the app." +
                        " — only the app version above.",
                    style = MaterialTheme.typography.bodySmall,
                )
            }
        },
    )
    ListItem(
        headlineContent = { Text("Update") },
        supportingContent = {
            Column {
                Text(updateStatusText(update, BuildConfig.VERSION_NAME))
                val newer = update as? UpdateState.Newer
                if (newer != null) {
                    UpdateDownloadControls(
                        update = newer,
                        accent = MaterialTheme.colorScheme.primary,
                        dim = MaterialTheme.colorScheme.onSurfaceVariant,
                        onOpenBrowser = { url -> openExternal(context, url, toast) },
                        onNote = toast,
                    )
                }
                if (update != UpdateState.Checking) {
                    TextButton(onClick = { scope.launch { check(true) } }) {
                        Text("Check for updates")
                    }
                }
            }
        },
    )
    ListItem(
        headlineContent = { Text("Copyright") },
        supportingContent = {
            Text("© 2026-2027 erik.xyz · code under the MIT license (full text in the repository LICENSE); dictionary data is licensed separately from the code")
        },
    )
    ListItem(
        headlineContent = { Text("Emoji data") },
        supportingContent = {
            Text("Emoji from OpenMoji (CC BY-SA 4.0); kaomoji from rime_kaomoji_dict (MIT); opi stickers/icons are proprietary project assets and require a license for commercial use")
        },
    )
    LinkItem("Homepage", ABOUT_HOME_URL, toast)
    LinkItem("GitHub project", ABOUT_PROJECT_URL, toast)
    LinkItem("Blog", ABOUT_BLOG_URL, toast)
    LinkItem("Privacy policy", ABOUT_PRIVACY_URL, toast)
    // 开源致谢（2026-11-02）：文案在 `Credits.kt`，键盘内关于面板读同一份。
    ListItem(
        modifier = Modifier.clickable { creditsOpen = !creditsOpen },
        headlineContent = { Text("Open-source credits") },
        supportingContent = {
            if (creditsOpen) {
                Column {
                    OPEN_SOURCE_CREDITS.forEach { section ->
                        Text(section.title, style = MaterialTheme.typography.titleSmall)
                        section.items.forEach { item ->
                            Text("· " + UiLang.t(item), style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            } else {
                Text("Tap to expand: Rust/crates, dictionary data, platforms, emoji, speech, and LocalSend credits")
            }
        },
        trailingContent = { TextButton(onClick = { creditsOpen = !creditsOpen }) { Text(if (creditsOpen) "Collapse" else "Expand") } },
    )
}

/**
 * 一行可点的外链：整行即按钮（`role = Button` ⇒ 读屏会报「按钮」+ 行内容），
 * `onClickLabel` 给动作一个名字。**不显示 URL**（2026-10-31 用户裁决）：链接文字
 * 就是入口，地址只在点按后交给浏览器。
 */
@Composable
private fun LinkItem(label: String, url: String, toast: (String) -> Unit) {
    val context = LocalContext.current
    ListItem(
        modifier = Modifier.clickable(role = Role.Button, onClickLabel = "Open link") {
            openExternal(context, url, toast)
        },
        headlineContent = { Text(label) },
        supportingContent = { Text("Tap to open") },
    )
}

/**
 * 交给系统「打开链接」（浏览器或能接该 scheme 的 App）。设备上没有任何能接的应用时
 * `startActivity` 抛 [ActivityNotFoundException] —— 吞掉并给可见反馈（Snackbar），
 * 别让设置页崩在「点了下地址」上。
 *
 * ⚠️ **不用 `resolveActivity` 预判**：API 30+ 的包可见性会让它在有浏览器时也返回 null
 * （那就成了「明明能开却说开不了」），而 `startActivity` 本身不受该限制。
 * 这里的 context 是 Activity（`SettingsActivity` 直接 setContent），无需 NEW_TASK。
 */
private fun openExternal(context: Context, url: String, toast: (String) -> Unit) {
    // 2026-11-04 用户要求：隐私政策在应用内打开，不跳系统浏览器。
    if (url == ABOUT_PRIVACY_URL) {
        context.startActivity(
            Intent(context, PrivacyActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        return
    }
    try {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
    } catch (_: ActivityNotFoundException) {
        toast(UiLang.t("No app can open the link: ") + url)
    }
}
