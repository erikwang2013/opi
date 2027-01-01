// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 「属性设置」窗口（Compose 自绘；配色沿用项目色 —— 宣纸白底、青、朱砂）。
//!
//! **布局 = 左分类导航 + 右内容 + 底部状态行**（2026-10-12 用户裁决「设置页面布局和
//! 功能参考主流输入法」；此前是单列长滚动）。页集合见 [SettingsTab]：每页的内容在
//! SettingsPages.kt，**只列引擎真的支持的开关**。
//!
//! 交互模型不变：**改一下就落盘 + 通知 IME**（不像桌面软件那样要再点「确定」）——
//! 参照对象正是主流输入法那类输入的属性设置：开关拨完即生效，底部只如实显示结果。
//! Linux 走 `ReloadAddonConfig`（即那条实测有效的路，`fcitx5-remote -r` **不是**，
//! 见 Settings.kt 的 notifyFcitxReload）；Windows 走控制面 `reload` 让 TSF 立即重读，
//! 候选进程没起时退回下次激活。
//!
//! 本窗在**两个宿主**里都跑：`--settings` 模式（单独进程）与状态栏的「设置」按钮
//! （状态栏进程内开一个窗，见 StatusBar.kt）—— 所以别在这里假设自己是整个应用。
//!
//! 本窗还会开**符号页/表情页**（「符号与表情」页那两个按钮）：那是同一个 SymbolWindow
//! （见 SymbolsPage.kt），上屏走 desktopSymbolCommit —— 与状态栏那边同一条：
//! Linux 靠 opi-ctl，Windows 走控制面 → 候选窗进程 broker → TSF（ControlPlane.kt）。

package xyz.erik.opi.candidate

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.AlertDialog
import androidx.compose.material.Divider
import androidx.compose.material.Switch
import androidx.compose.material.SwitchDefaults
import androidx.compose.material.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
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
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import xyz.erik.opi.pet.OpiPet
import xyz.erik.opi.pet.PetMood

// ---------- 配色（与 docs/opi-pet.svg 同一套） ----------
// internal：SettingsPages.kt 共用（一个窗的两半）。
internal val Paper = Color(0xFFFBFAF6) // 宣纸白
internal val Ink = Color(0xFF22272E) // 正文
internal val Muted = Color(0xFF6B7671) // 次级文字
internal val Teal = Color(0xFF2E8B80) // 青（开关选中）
internal val Hairline = Color(0xFFE3E8E6) // 分隔线

// 导航列底色/选中态：比宣纸白略深一档，选中 = 白底 + 青色左条（主流输入法那类设置页的做法）。
private val NavBg = Color(0xFFF1F3F1)
private val NavSelBg = Color(0xFFFBFAF6)

/** 一页：导航项。**顺序 = 展示序**（与主流输入法一致的排法：常用在前、关于在最后）。 */
internal enum class SettingsTab(val label: String) {
    COMMON("Common"),
    KEYS("Keys"),
    APPEARANCE("Appearance"),
    STATUSBAR("Status bar"),
    SYMBOLS("Symbols & emoji"),
    // 词库页（2026-10-14）：两平台都出（目录推导分平台，页本身同构，见 Dicts.kt）。
    DICTS("Dictionaries"),
    // 五笔页（2026-10-14，M4 第二波）：两平台都出 —— 六键**两端读侧都认**
    // （fcitx5 的 opi_config.h / TSF 的 settings.rs），没有「一半平台够不着」的键。
    WUBI("Wubi"),
    // 跨设备传输（2026-11-01 剪贴板，2026-11-02 扩展文件传输）：默认关；宿主在
    // `--statusbar` 常驻进程里，本页通过本机回环控制面读状态/发命令（ClipControl.kt）。
    CLIP("Cross-device transfer"),
    // 语音输入（2026-11-02；2026-11-03 默认开）：语言 auto/zh/en + 两个离线模型下载。
    SPEECH("Speech"),
    // 高级页（2026-10-24）：中英两套自定义短语。真源是两平台同一条数据目录下的
    // `custom_phrases.json` / `custom_phrases_en.json`（见 CustomPhraseStore.kt），
    // 两端 IME 各自重读。
    ADVANCED("Advanced"),
    ABOUT("About"),
}

/**
 * 纯函数：本平台该出哪些页。**2026-10-22 起两平台同集**：Windows 的 `ShiftToggle`
 * 读侧（`crates/tsf-opi/src/settings.rs`）已接通、皮肤也由候选窗/状态栏跟随，按键与
 * 外观两页不再是「点不动的开关」。`windows` 参数保留只为调用点形状稳定。
 */
internal fun settingsTabs(@Suppress("UNUSED_PARAMETER") windows: Boolean): List<SettingsTab> =
    SettingsTab.entries

// ---------- 小部件 ----------

/** 一行开关：左说明、右 Switch。`onChange` 由调用方负责落盘 + 提示。 */
@Composable
internal fun SettingRow(
    title: String,
    hint: String,
    checked: Boolean,
    onChange: (Boolean) -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 15.sp, color = Ink)
            Text(hint, fontSize = 12.sp, color = Muted)
        }
        Switch(
            checked = checked,
            onCheckedChange = onChange,
            colors = SwitchDefaults.colors(checkedThumbColor = Color.White, checkedTrackColor = Teal),
        )
    }
}

/** 一行动作：左说明、右按钮（开窗这类不是开关的动作）。 */
@Composable
internal fun ActionRow(title: String, hint: String, onClick: () -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 15.sp, color = Ink)
            Text(hint, fontSize = 12.sp, color = Muted)
        }
        Box(
            modifier = Modifier
                .border(1.dp, Teal)
                .clickable(onClick = onClick)
                .padding(horizontal = 14.dp, vertical = 6.dp),
        ) {
            Text(title.removePrefix("Open"), fontSize = 13.sp, color = Teal)
        }
    }
}

@Composable
internal fun SectionTitle(text: String) {
    Spacer(Modifier.height(14.dp))
    Text(text, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Teal)
    Divider(color = Hairline)
}

// ---------- 主体 ----------

/** 设置窗主体。状态在本地；每次改动立刻 `saveSettings` 并把结果写进底部状态行。 */
@Composable
fun SettingsWindow() {
    var s by remember { mutableStateOf(loadSettings()) }
    UiLang.init(s.uiLanguage)
    var status by remember {
        mutableStateOf(
            if (settingsPath() == desktopSettingsPath()) {
                UiLang.t("Config file: ") + settingsPath()
            } else {
                UiLang.t("Config file: ") + desktopSettingsPath() + UiLang.t("; fcitx5: ") + settingsPath()
            },
        )
    }
    var tab by remember { mutableStateOf(SettingsTab.COMMON) }
    // 符号页/表情页：null = 关；false = 符号；true = 表情（initialEmoji）。
    var symbolWin by remember { mutableStateOf<Boolean?>(null) }
    // 更新检测（2026-10-22 用户裁决）：打开设置自动检测一次；「关于」页可手动再测；
    // 发现新版本在内容区顶部出一条可关闭的横幅。网络失败静默（不打扰输入）。
    var update by remember { mutableStateOf<UpdateCheck?>(null) }
    var updateChecking by remember { mutableStateOf(false) }
    var addonMissing by remember { mutableStateOf(false) }
    // 按**版本号**记「已关闭」：关掉 1.21.1 的横幅后，同一会话里手动检测出 1.22.0
    // 仍应再弹一次（旧布尔会永久压住后续版本的横幅，review 2026-10-22）。
    var dismissedUpdate by remember { mutableStateOf<String?>(null) }
    // 语音引擎提示（2027-01-01）：引擎不再随包内置；安装/升级后首次打开若未安装则问一次，
    // 选 Not now 记版本不再打扰（可在「语音」页手动下载）。
    var enginePrompt by remember { mutableStateOf(false) }
    // 应用内下载（2026-10-31）：进程级单例，切页/关设置窗再开仍是同一个下载。
    val updateDownloader = SharedUpdateDownloader

    // 打开设置就意味着「用户在看/要调状态栏」：条该显示却没人拉起 ⇒ 直接拉一支
    // （2026-10-10 用户报障「设置里开了、实际没出现」的根因：装包后没重登录，
    // autostart 没跑；而设置窗原先**不拉起任何东西**）。只跑一次，失败进状态行。
    LaunchedEffect(Unit) {
        // 拉条进程 = fork/exec（还带一次锁文件探测）：挪到 IO，规矩与状态栏那边一致
        // —— 别在组合线程上碰进程与文件（2026-10-13 EDT 取证轮）。
        statusBarGuard("settings window start status bar") {
            withContext(Dispatchers.IO) { ensureStatusBarRunning(s.statusbar) }?.let { status = it }
        }
        addonMissing = probeAddonMissing()
        // 内置词库首启种子已挪到 `main()`（2026-11-08）：候选窗/状态栏进程不打开
        // 设置也要用到高频词库；种子函数本身仍是 Dicts.kt 的 seedBundledDict。
    }

    val scope = rememberCoroutineScope()
    // 落盘串行锁：从前拨一下 = EDT 同步写完；挪到 IO 后并发来自协程，锁保住「写在前、
    // 状态行在后」的旧次序（否则连拨两下可能后写先落，文件停在前一个值上）。
    val saveLock = remember { Mutex() }

    /** 检测更新（自动/手动同一入口）。网络在 IO 上跑，绝不阻塞设置窗。 */
    fun triggerUpdateCheck(manual: Boolean = false) {
        if (updateChecking) return
        updateChecking = true
        scope.launch {
            try {
                val result = withContext(Dispatchers.IO) { checkForUpdate() }
                // 自动检测失败不打扰：保留上一次成功结论；只有手点「检测更新」才显示原因。
                update = if (!manual && result is UpdateCheck.Failed) update else result
            } catch (e: CancellationException) {
                throw e
            } catch (t: Throwable) {
                logStatusBarCrash("Update check", t)
                if (manual) update = UpdateCheck.Failed("Internal error: ${t.javaClass.simpleName}")
            } finally {
                updateChecking = false
            }
        }
    }
    // 弹窗发起的引擎下载在本页底部如实反馈完成/失败（进度仍在语音页）。
    val engineDownloadState = SpeechEnginePack.state
    LaunchedEffect(engineDownloadState) {
        status = when (engineDownloadState) {
            is SpeechEnginePack.State.Running -> UiLang.t("Downloading speech engine…")
            SpeechEnginePack.State.Done -> UiLang.t("Speech engine downloaded")
            is SpeechEnginePack.State.Failed ->
                UiLang.t("Download failed: ") + UiLang.t(engineDownloadState.message)
            SpeechEnginePack.State.Idle -> status
        }
    }
    // 用户裁决（2026-10-22）：打开设置时自动检测一次；发现新版本走顶部横幅。
    LaunchedEffect(Unit) { triggerUpdateCheck() }
    LaunchedEffect(Unit) {
        if (SpeechEnginePack.supported() && !SpeechEnginePack.ready() &&
            !SpeechEnginePack.promptDismissed()
        ) {
            enginePrompt = true
        }
    }

    fun apply(next: OpSettings) {
        // 候选字号（2026-10-14）：**只在改这一档时**才写 classicui.conf —— 每次保存都写会
        // 在无关开关上把用户手改的 Font= 盖回（契约见 ClassicUiFont.kt）。Windows 没有
        // fcitx5：字号只写 settings.ini，由候选窗 1s 轮询跟随（CandidateWindow.kt）。
        val old = s
        val fontChanged = next.candidateFont != old.candidateFont
        val skinChanged = next.skin != old.skin
        s = next
        // ⚠️ saveSettings 里是文件写 + `notifyFcitxReload`（busctl 那条 `waitFor` **无超时**，
        // 2026-10-13 实抓 EDT 停在那里）—— 整个保存挪出组合线程；拨开关仍然即时可见（s
        // 已先写），状态行晚一步出现。措辞与状态栏的换肤提示共用一份（saveStatusMessage）。
        scope.launch {
            saveLock.withLock {
                try {
                    val live = withContext(Dispatchers.IO) { saveSettingsDelta(old, next) }
                    var msg = UiLang.t(saveStatusMessage(live))
                    if (fontChanged && !isWindows()) {
                        // classicui 那条 = 文件写 + ReloadAddonConfig 子进程，同样挪到 IO
                        // （与状态栏那边的纪律一致；失败的措辞与 saveStatusMessage 同调）。
                        val uiOk = withContext(Dispatchers.IO) { applyClassicUiFont(next.candidateFont) }
                        msg += if (uiOk) {
                            UiLang.t("; candidate font size written to classicui.conf and reloaded")
                        } else {
                            UiLang.t("; candidate font size written to classicui.conf, but fcitx5 reload could not be notified (not running? restart the input method to apply)")
                        }
                    } else if (fontChanged) {
                        // Windows：候选窗与状态栏都 1s 轮询 settings.ini（同一套同步机制）。
                        msg += UiLang.t("; candidate font size saved; the candidate window will follow within 1 second")
                    }
                    if (skinChanged && isWindows()) {
                        msg += UiLang.t("; candidate window and status bar will follow the new skin within 1 second")
                    }
                    status = msg
                } catch (e: CancellationException) {
                    throw e
                } catch (t: Throwable) {
                    // 磁盘满/权限/子进程异常：设置窗继续活着，状态行说人话，栈进崩溃日志。
                    // 未落盘的乐观值必须回滚 —— 状态栏只读 settings.ini，留着 UI 会与真实行为分叉。
                    logStatusBarCrash("settings save", t)
                    s = withContext(Dispatchers.IO) {
                        runCatching { loadSettings() }.getOrDefault(s)
                    }
                    status = UiLang.t("Save failed: ") + t.javaClass.simpleName +
                        UiLang.t(" (see status-bar crash log for details)")
                }
            }
        }
    }

    Row(Modifier.fillMaxSize().sceneBackdrop(s.background, Paper, Ink, Teal, 0.42f)) {
        NavColumn(tab) { tab = it }
        Column(Modifier.weight(1f).fillMaxHeight()) {
            if (addonMissing) AddonMissingBanner { addonMissing = false }
            // 新版本横幅（2026-10-22 用户裁决）：只在检测到更新时出现，可关闭；
            // 不挡任何页 —— 它在这条右栏的顶部，页面在它下面滚动。
            (update as? UpdateCheck.Available)?.let { available ->
                if (dismissedUpdate != available.latest) {
                    UpdateBanner(
                        latest = available.latest,
                        onOpenAbout = { tab = SettingsTab.ABOUT },
                    ) {
                        dismissedUpdate = available.latest
                    }
                }
            }
            Column(
                Modifier.weight(1f).fillMaxWidth()
                    .verticalScroll(rememberScrollState()).padding(horizontal = 22.dp, vertical = 6.dp),
            ) {
                LanguageRow(s.uiLanguage) { lang ->
                    if (lang != s.uiLanguage) {
                        val next = s.copy(uiLanguage = lang)
                        UiLang.init(lang)
                        apply(next)
                        status = if (lang == "en") "Interface language: English" else "Interface language: Chinese"
                    }
                }
                when (tab) {
                    SettingsTab.COMMON -> CommonPage(s, ::apply) { status = it }
                    SettingsTab.KEYS -> KeysPage(s, ::apply)
                    SettingsTab.APPEARANCE -> AppearancePage(s, ::apply)
                    SettingsTab.STATUSBAR -> StatusBarPage(s, ::apply) { status = it }
                    SettingsTab.SYMBOLS -> SymbolsPage(
                        onOpenSymbols = { symbolWin = false },
                        onOpenEmoji = { symbolWin = true },
                    )
                    // 尾 lambda 写进括号里：DictsPage 的最后一个参数是 dir（带缺省），
                    // 尾 lambda 只绑「最后一个参数是函数类型」的位置。
                    SettingsTab.DICTS -> DictsPage(s, ::apply, { status = it })
                    SettingsTab.WUBI -> WubiPage(s, ::apply)
                    SettingsTab.CLIP -> ClipPage(s, ::apply) { status = it }
                    SettingsTab.SPEECH -> SpeechPage(s, ::apply) { status = it }
                    SettingsTab.ADVANCED -> {
                        CustomPhrasesPage { status = it }
                        CustomPhrasesPage(english = true) { status = it }
                    }
                    SettingsTab.ABOUT -> AboutPage(
                        status = status,
                        update = update,
                        checking = updateChecking,
                        onCheckUpdate = { triggerUpdateCheck(manual = true) },
                        downloader = updateDownloader,
                    )
                }
            }
            // 底部状态行：拨完任何开关都能立刻看到结果（此前它在「关于」页里，换个页就看不见了）。
            Row(
                modifier = Modifier.fillMaxWidth().height(28.dp).background(NavBg)
                    .padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(status, fontSize = 11.sp, color = Muted, maxLines = 1)
            }
        }
    }
    symbolWin?.let { emoji ->
        CompositionLocalProvider(LocalPageScene provides s.background) {
            SymbolWindow(
                onCommit = ::desktopSymbolCommit,
                onClose = { symbolWin = null },
                initialEmoji = emoji,
            )
        }
    }
    if (enginePrompt) {
        AlertDialog(
            onDismissRequest = {
                SpeechEnginePack.dismissPrompt()
                enginePrompt = false
            },
            title = { Text("Speech engine not installed") },
            text = {
                Text(
                    UiLang.t("Download the speech engine (about ") +
                        "${SpeechEnginePack.approxMb()}" +
                        UiLang.t(
                            " MB) to use offline voice input? Choose Not now to skip; you can still download it later in Settings → Speech.",
                        ),
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    enginePrompt = false
                    SpeechEnginePack.download()
                    status = UiLang.t("Downloading speech engine…")
                }) { Text("Download") }
            },
            dismissButton = {
                TextButton(onClick = {
                    SpeechEnginePack.dismissPrompt()
                    enginePrompt = false
                }) { Text("Not now") }
            },
        )
    }
}

/**
 * 新版本横幅：一句话 + 「查看更新」+ 关闭。出现在右栏顶部（所有页都看得见）。
 * 2026-10-31 起不再跳浏览器：按钮切到「关于」页，那里有全量/热更新下载与进度。
 */
@Composable
private fun UpdateBanner(latest: String, onOpenAbout: () -> Unit, onDismiss: () -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth()
            .background(Color(0xFFEAF4F2))
            .border(1.dp, Teal.copy(alpha = 0.35f))
            .padding(horizontal = 14.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            UiLang.t("New version available v") + latest + UiLang.t(" (current v") + OPI_VERSION + ")",
            fontSize = 12.sp, color = Ink,
        )
        Spacer(Modifier.weight(1f))
        Text(
            "View update",
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            color = Teal,
            modifier = Modifier.clickable(onClick = onOpenAbout),
        )
        Spacer(Modifier.width(14.dp))
        Text(
            "×",
            fontSize = 15.sp,
            color = Muted,
            modifier = Modifier.clickable(onClick = onDismiss),
        )
    }
}

/** 左导航列：顶部小欧 + 标题，中间分类，底部版本与版权。 */
@Composable
private fun NavColumn(selected: SettingsTab, onSelect: (SettingsTab) -> Unit) {
    Column(Modifier.width(180.dp).fillMaxHeight().background(NavBg)) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(start = 14.dp, top = 14.dp, end = 10.dp, bottom = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            OpiPet(mood = PetMood.IDLE, size = 44.dp, animate = true) // 起侧壁刻 OPI；设置页常驻动效
            Spacer(Modifier.width(8.dp))
            Column {
                Text("Opi", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Ink)
                Text("Settings", fontSize = 11.sp, color = Muted)
            }
        }
        for (t in settingsTabs(isWindows())) {
            val on = t == selected
            Row(
                modifier = Modifier.fillMaxWidth()
                    .background(if (on) NavSelBg else Color.Transparent)
                    .clickable { onSelect(t) }
                    .padding(start = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                // 青色左条：选中标记（比整行反色轻，与主流输入法那类设置页一致）
                Box(
                    Modifier.width(3.dp).height(20.dp)
                        .background(if (on) Teal else Color.Transparent),
                )
                Text(
                    t.label,
                    modifier = Modifier.padding(start = 11.dp, top = 9.dp, bottom = 9.dp),
                    fontSize = 14.sp,
                    fontWeight = if (on) FontWeight.Bold else FontWeight.Normal,
                    color = if (on) Teal else Ink,
                )
            }
        }
        Spacer(Modifier.weight(1f))
        Column(Modifier.fillMaxWidth().padding(start = 17.dp, bottom = 12.dp)) {
            // OPI_VERSION 是构建时生成的（build.gradle.kts 的 opiAppVersion）——
            // 此前这里写死过 "1.4.0"，到 1.6.0 就成了假话，单一来源才不会再漂。
            Text("Back to basics: a multi-platform input method for everyone", fontSize = 10.sp, color = Muted)
            Text("v$OPI_VERSION · © 2026-2027 erik.xyz", fontSize = 10.sp, color = Muted)
        }
    }
}
