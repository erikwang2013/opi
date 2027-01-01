// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import xyz.erik.opi.i18n.UiLang
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import xyz.erik.opi.i18n.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import xyz.erik.opi.BuildConfig
import xyz.erik.opi.keyboard.LocalKeyboardPalette
import xyz.erik.opi.settings.ABOUT_BLOG_URL
import xyz.erik.opi.settings.ABOUT_HOME_URL
import xyz.erik.opi.settings.ABOUT_INTRO
import xyz.erik.opi.settings.ABOUT_PRIVACY_URL
import xyz.erik.opi.settings.ABOUT_PROJECT_URL
import xyz.erik.opi.settings.OPEN_SOURCE_CREDITS
import xyz.erik.opi.settings.PrivacyActivity
import xyz.erik.opi.settings.UpdateDownloadControls
import xyz.erik.opi.settings.UpdateState
import xyz.erik.opi.settings.checkForUpdate
import xyz.erik.opi.settings.updateStatusText

/**
 * **关于面板**（2026-10-15 用户裁决「关于给移动端键盘功能区加个入口」）。
 *
 * 为什么另开面板而不是跳设置页：设置页里那一节（`settings/AboutSection.kt`，同日落地）
 * 要先进设置、再滑到底 —— 用户要的是**功能区里的一个入口**，点开即看。文案与常量
 * **复用同一份**（`ABOUT_INTRO` / `ABOUT_PROJECT_URL` / `ABOUT_BLOG_URL`，
 * 版本经 `BuildConfig.VERSION_NAME`）—— 面板里一个字的正文都不自编，改文案去改源头。
 *
 * 形态与皮肤/输入模式面板同一套（左上返回箭头 + 标题行，[ImeState.backToLetters]）。
 * 内容比键区高 ⇒ 本面板**自己可滚动**（与设置页那个滚动缺陷同族的坑，别省这一步）。
 */
@Composable
fun AboutPanel(onClose: () -> Unit, modifier: Modifier = Modifier) {
    val p = LocalKeyboardPalette.current
    val context = LocalContext.current
    // 打不开链接时的就地反馈（IME 里没有 Snackbar 宿主；设置页那边走 toast，
    // 这里就把话写在面板里，别静默）。
    var note by remember { mutableStateOf("") }
    var creditsOpen by remember { mutableStateOf(false) }
    Column(modifier = modifier.fillMaxSize().opiPanelBackground(p.panelBg)) {
        PanelHeader("About", "", onClose)
        Column(
            modifier = Modifier.fillMaxWidth().weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(start = 14.dp, end = 14.dp, bottom = 10.dp),
        ) {
            Para(ABOUT_INTRO)
            Head("Version")
            Para("v${BuildConfig.VERSION_NAME}")
            UpdateSection()
            Head("Copyright")
            Para("© 2026-2027 erik.xyz · code under the MIT license (full text in the repository LICENSE); dictionary data is licensed separately from the code")
            Head("Emoji data")
            Para("Emoji from OpenMoji (CC BY-SA 4.0); kaomoji from rime_kaomoji_dict (MIT); opi stickers/icons are proprietary project assets and require a license for commercial use")
            Head("Links")
            Link("Homepage") { note = openExternal(context, ABOUT_HOME_URL) }
            Link("GitHub project") { note = openExternal(context, ABOUT_PROJECT_URL) }
            Link("Blog") { note = openExternal(context, ABOUT_BLOG_URL) }
            Link("Privacy policy") { note = openExternal(context, ABOUT_PRIVACY_URL) }
            if (note.isNotEmpty()) {
                Text(note, fontSize = 11.sp, color = p.accent, modifier = Modifier.padding(top = 6.dp))
            }
            Head("Open-source credits")
            Link(if (creditsOpen) "Hide open-source credits" else "Show open-source credits (Rust/crates, dictionaries, platforms, emoji, speech, LocalSend)") {
                creditsOpen = !creditsOpen
            }
            if (creditsOpen) {
                OPEN_SOURCE_CREDITS.forEach { section ->
                    Para(UiLang.t("[") + UiLang.t(section.title) + UiLang.t("]"))
                    section.items.forEach { Para("· " + UiLang.t(it)) }
                }
            }
        }
    }
}

/**
 * **更新**一节（关于面板与齿轮设置面板共用，2026-10-23「移动端要有更新提示、检测版本」）：
 * 进入面板即静默检测一次（失败仍只显示当前版本），手动检测才显示失败原因。
 * 只 GET 官网 `version.json`、不携带用户数据（见 `settings/VersionCheck.kt`）。
 */
@Composable
internal fun UpdateSection() {
    val p = LocalKeyboardPalette.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var state by remember { mutableStateOf<UpdateState>(UpdateState.Idle) }
    var note by remember { mutableStateOf("") }
    val check: suspend (Boolean) -> Unit = { manual ->
        state = UpdateState.Checking
        state = checkForUpdate(BuildConfig.VERSION_NAME, manual)
    }
    LaunchedEffect(Unit) { check(false) }
    Column(Modifier.fillMaxWidth()) {
        Head("Update")
        Para(updateStatusText(state, BuildConfig.VERSION_NAME), accent = state is UpdateState.Newer)
        val newer = state as? UpdateState.Newer
        if (newer != null) {
            UpdateDownloadControls(
                update = newer,
                accent = p.accent,
                dim = p.barDimFg,
                onOpenBrowser = { url -> note = openExternal(context, url) },
                onNote = { note = it },
            )
        }
        if (state != UpdateState.Checking) {
            Link("Check for updates", "Check for updates") { scope.launch { check(true) } }
        }
        if (note.isNotEmpty()) {
            Text(note, fontSize = 11.sp, color = p.accent, modifier = Modifier.padding(top = 6.dp))
        }
    }
}

/** 小标题（与设置页那节的 headline 同义，这里只为省纵向空间用一行小字）。 */
@Composable
private fun Head(text: String) {
    val p = LocalKeyboardPalette.current
    Text(
        text,
        fontSize = 12.sp,
        fontWeight = FontWeight.Bold,
        color = p.panelFg,
        modifier = Modifier.padding(top = 8.dp),
    )
}

/** 正文一行；[accent] 用于「发现新版本」这类要看见的状态。 */
@Composable
private fun Para(text: String, accent: Boolean = false) {
    val p = LocalKeyboardPalette.current
    Text(text, fontSize = 12.sp, color = if (accent) p.accent else p.panelFg)
}

/**
 * 可点的一行：外链把**完整地址**写出来（读屏读得到、开不了也看得见）；
 * 「前往下载」「检测更新」这类动作直接写动作名。
 */
@Composable
private fun Link(text: String, onClickLabel: String = "Open link", onClick: () -> Unit) {
    val p = LocalKeyboardPalette.current
    Text(
        text,
        fontSize = 12.sp,
        color = p.accent,
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(6.dp))
            .clickable(role = Role.Button, onClickLabel = onClickLabel) { onClick() }
            .padding(vertical = 4.dp),
    )
    Spacer(Modifier.height(2.dp))
}

/**
 * 交给系统打开链接；返回**给用户看的一句反馈**（空串 = 成功）。
 *
 * ⚠️ 与设置页那份（`settings/AboutSection.kt` 的 `openExternal`）有一处**必须不同**：
 * 这里的 context 是 **Service**（IME），从 Service 起 Activity 要 `NEW_TASK`，
 * 少了它就抛 `AndroidRuntimeException`（不是 ActivityNotFound，下面那个 catch 接不住）。
 */
private fun openExternal(context: Context, url: String): String {
    // 2026-11-04 用户要求：隐私政策在应用内打开，不跳系统浏览器。
    if (url == ABOUT_PRIVACY_URL) {
        return try {
            context.startActivity(
                Intent(context, PrivacyActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            ""
        } catch (t: Throwable) {
            UiLang.t("Cannot open privacy policy: ") + "${t.message ?: t.javaClass.simpleName}"
        }
    }
    return try {
        context.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        ""
    } catch (_: ActivityNotFoundException) {
        UiLang.t("No app can open the link: ") + url
    }
}
