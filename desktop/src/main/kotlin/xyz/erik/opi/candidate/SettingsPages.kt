// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 设置窗的**各页内容**（壳见 SettingsWindow.kt；2026-10-12 用户裁决「布局和功能参考
//! 主流输入法」——左分类导航 + 右内容的拆分之一）。
//!
//! 每页只列**引擎真的支持的开关**（本窗既有原则）：页里没有的东西不是「忘了」，
//! 是引擎还没有那个旋钮 —— 摆上来就是假承诺。「关于」页里那句自述必须跟着页集合走。
//!
//! 平台分叉：**2026-10-22 起两平台同页集**。Windows 的 `ShiftToggle` 读侧已接通
//! （`crates/tsf-opi/src/settings.rs`）；皮肤由候选窗/状态栏 1s 轮询跟随；候选字号
//! 由候选窗按三档缩放（`CandidateWindow.kt` 的 `candidateFontScale`）。页面里只保留
//! **文案**的平台差异（改的是 fcitx5 classicui 还是小欧候选窗）。

package xyz.erik.opi.candidate

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

// ---------- 常用 ----------

/** Linux 首装提示：fcitx5 未加载 OPI 插件（未重启或未加入输入法组）时显示。 */
@Composable
internal fun AddonMissingBanner(onDismiss: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 22.dp, vertical = 4.dp)
            .background(Color(0xFFFFF3F1)).border(1.dp, Color(0xFFD9534F))
            .padding(10.dp),
    ) {
        Text(
            "OPI is not loaded in fcitx5. Restart fcitx5 (or log out and back in), then add 小欧输入法 to the fcitx5 input method group. Typing will not work until you do this.",
            fontSize = 12.sp, color = Color(0xFF8B1E1E),
        )
        Text(
            "Close",
            modifier = Modifier.clickable(onClick = onDismiss).padding(top = 6.dp),
            fontSize = 12.sp, color = Teal, fontWeight = FontWeight.SemiBold,
        )
    }
}

/** 探测 fcitx5 是否加载了 OPI 插件（Linux；Windows 恒 false）。 */
internal suspend fun probeAddonMissing(): Boolean {
    if (isWindows()) return false
    val st = statusBarGuard("settings window probe fcitx5 addon") {
        withContext(Dispatchers.IO) { readImeStateOrNull(1500L) }
    }
    return st == null
}

@Composable
internal fun CommonPage(s: OpSettings, apply: (OpSettings) -> Unit, status: (String) -> Unit) {
    SectionTitle("General")
    SettingRow(
        "Learning (remember chosen words)",
        "Off: stop counting word frequency; learned words remain (use Clear user words below to delete them)",
        s.learn,
    ) { apply(s.copy(learn = it)) }
    ClearUserWordsRow(status)
    SettingRow(
        "Chinese punctuation",
        "Auto-convert Chinese punctuation and paired quotes (independent of the full-width switch)",
        s.chinesePunct,
    ) { apply(s.copy(chinesePunct = it)) }
    SectionTitle("Input")
    // 模糊音**逐对多选**（2026-10-13 用户裁决「可多选类似 z=zh」）：逐组一开关；
    // 全不勾 = 全关（同时写下 Fuzzy=False 的兼容投影）。名字表见 FUZZY_PAIR_NAMES
    // （锁步门禁在 SettingsTest 钉住与引擎 fuzzy.rs 同序同名）。
    SettingRow(
        "Fuzzy pairs",
        "Master switch: on selects every pair, off clears them; fine-tune below. Config key FuzzyPairs",
        s.fuzzyPairSet().isNotEmpty(),
    ) { on ->
        apply(s.copy(fuzzyPairs = if (on) FUZZY_PAIR_NAMES.joinToString(",") else "", fuzzy = on))
    }
    val checked = s.fuzzyPairSet()
    for (name in FUZZY_PAIR_NAMES) {
        val (a, b) = name.split('/')
        SettingRow("　$a ↔ $b", "", name in checked) { apply(s.toggleFuzzyPair(name)) }
    }
    SettingRow(
        "Abbreviated pinyin",
        "Initials: nh → hello, zg → China",
        s.jianpin,
    ) { apply(s.copy(jianpin = it)) }
    SettingRow("Smart association", "Suggest common continuations after a word; off by default. Config key Association", s.association) {
        apply(s.copy(association = it))
    }
    // 表情页「自有」（2026-10-20，缺省关）：开 = 表情页顶栏出现小欧贴纸子页。
    SettingRow(
        "Show own stickers in emoji",
        "Show Opi stickers category on the emoji page (hidden by default); tapping still copies the GIF/PNG image",
        s.showOwn,
    ) { apply(s.copy(showOwn = it)) }
    SettingRow(
        "Typo correction",
        "Adjacent-key typos, extra or missing letters still produce candidates (e.g. nihap → nihao); config key Correction",
        s.correction,
    ) { apply(s.copy(correction = it)) }
    SectionTitle("Pinyin method")
    Text(
        "Full pinyin (type the full syllable sequence) or Shuangpin (one key per final; see the table); config key PinyinMethod",
        fontSize = 12.sp, color = Muted,
    )
    Spacer(Modifier.height(8.dp))
    // 名字表 = SCHEME_NAMES（与引擎 `Scheme::name` 同集合同序，锁步门禁在 SettingsTest）。
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        for (name in SCHEME_NAMES) {
            LayoutChip(name, name == s.pinyinMethod) { apply(s.copy(pinyinMethod = name)) }
        }
    }
    Spacer(Modifier.height(10.dp))
    Text(
        "Shuangpin layout (applies when Pinyin method is Shuangpin); config key ShuangpinLayout",
        fontSize = 12.sp, color = Muted,
    )
    Spacer(Modifier.height(8.dp))
    // 名字表 = SHUANGPIN_LAYOUT_NAMES（与引擎生成表同序同名，锁步门禁在 SettingsTest）。
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        for (name in SHUANGPIN_LAYOUT_NAMES) {
            LayoutChip(name, name == s.shuangpinLayout) { apply(s.copy(shuangpinLayout = name)) }
        }
    }
}

/**
 * 一枚选择 chip（拼音方式 / 双拼布局共用；选中 = 青边青字，同皮肤卡的选中表达）。
 *
 * ⚠️ 这里**不放键位对照图**：本窗不链接引擎（`desktop/` 只用 JNA 碰 X11），画键位图
 * 就得在 Kotlin 里抄一份 26 键表 —— 那是「两处写必漂」的第二份数据（门禁只能事后
 * 抓漂，抓不到「抄错一行」的语义错）。键位图的正确做法是从引擎导一张表出来（新
 * ABI 出口）再画，属未排期项，别在这里起手抄表。
 */
@Composable
internal fun LayoutChip(name: String, selected: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .border(
                width = if (selected) 2.dp else 1.dp,
                color = if (selected) Teal else Hairline,
            )
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp),
    ) {
        Text(name, fontSize = 13.sp, color = if (selected) Teal else Ink)
    }
}

// ---------- 按键 ----------

@Composable
internal fun KeysPage(s: OpSettings, apply: (OpSettings) -> Unit) {
    SectionTitle("Toggle key")
    SettingRow(
        "Tap Shift to switch Chinese/English",
        "Modifier combos (Shift+letter) and long-press do not trigger; config key ShiftToggle",
        s.shiftToggle,
    ) { apply(s.copy(shiftToggle = it)) }
    SectionTitle("Fixed hotkeys (not editable yet)")
    Spacer(Modifier.height(6.dp))
    for ((key, what) in fixedHotkeys(isWindows())) {
        Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
            Text(key, fontSize = 13.sp, color = Ink, modifier = Modifier.width(120.dp))
            Text(what, fontSize = 13.sp, color = Muted)
        }
    }
    Spacer(Modifier.height(8.dp))
    // 如实说：这些键位判在插件里（Windows = tsf-opi；Linux = fcitx5 addon），
    // 本轮没做成可配置。
    Text(
        "Hotkeys are handled in the input-method plugin; this window only displays them. Changing them currently requires code changes and recompiling the plugin.",
        fontSize = 12.sp, color = Muted,
    )
}

/**
 * 固定热键表（按平台）。真源：Windows = `crates/tsf-opi/src/vk.rs` 的
 * `mode_hotkey`/`fullwidth_hotkey` + `tsf_shift.rs`；Linux = `opi_mode.h` 与
 * `opi_fcitx5.cpp` 的常量点。`internal` 供 SettingsTest 钉住两个平台各自的表。
 */
internal fun fixedHotkeys(windows: Boolean): List<Pair<String, String>> =
    if (windows) FIXED_HOTKEYS_WINDOWS else FIXED_HOTKEYS_LINUX

private val FIXED_HOTKEYS_WINDOWS = listOf(
    "Shift tap" to "Chinese ⇄ English (tap only; not on modifiers or long-press)",
    "Ctrl+'" to "English ⇄ Pinyin",
    "Ctrl+\\" to "Symbols ⇄ Pinyin",
    "Shift+Space" to "Full-width ⇄ Half-width",
)

private val FIXED_HOTKEYS_LINUX = listOf(
    "Shift tap" to "Chinese ⇄ English (tap only; not on modifiers or long-press)",
    "Ctrl+'" to "English ⇄ Pinyin",
    "Ctrl+\\" to "Symbols ⇄ Pinyin",
    "Ctrl+Shift+F" to "Simplified ⇄ Traditional",
    "Shift+Space" to "Full-width ⇄ Half-width",
    "Ctrl+Shift+Z" to "Symbols panel (conflicts with editor Redo; known issue)",
)

// ---------- 外观 ----------

@Composable
internal fun AppearancePage(s: OpSettings, apply: (OpSettings) -> Unit) {
    val windows = isWindows()
    SectionTitle("Skin")
    Spacer(Modifier.height(8.dp))
    // 2026-10-31 用户裁决：动态背景就是皮肤；纯色皮肤也并回同一张列表（默认清爽）。
    SceneSkinPicker(
        selectedScene = s.background,
        selectedSkin = s.skin,
        onSelectScene = { theme ->
            apply(s.copy(background = theme, skin = theme.defaultSkin()))
        },
        onSelectSkin = { skin -> apply(s.copy(background = null, skin = skin)) },
    )
    Spacer(Modifier.height(7.dp))
    Text(
        if (windows) {
            "11 solid colours + 19 dynamic skins: solid skins change colours only; dynamic skins change illustration and colours together; the candidate window and status bar follow within 1 second, and clicking the status-bar logo cycles them in order."
        } else {
            "11 solid colours + 19 dynamic skins: solid skins change colours only; dynamic skins change illustration and colours together; also written to the global fcitx5 theme, and clicking the status-bar logo cycles them in order."
        },
        fontSize = 12.sp, color = Muted,
    )
    SectionTitle("Candidate font size")
    Spacer(Modifier.height(8.dp))
    // 三档名表 = CLASSIC_UI_FONT_CHOICES 的键（名字 ↔ pango 描述的唯一映射在
    // ClassicUiFont.kt）。Linux 改这一档 ⇒ 把 Font= 写进 classicui.conf 并重载；
    // Windows ⇒ 只写 settings.ini，候选窗 1s 轮询按 candidateFontScale 缩放字号表。
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        for (name in CLASSIC_UI_FONT_NAMES) {
            LayoutChip(name, name == s.candidateFont) { apply(s.copy(candidateFont = name)) }
        }
    }
    Spacer(Modifier.height(7.dp))
    // 措辞不许比实现承诺得多：Linux 只在「改这一档」时才写，手改只在下次改档时被盖回
    // （ClassicUiFontTest 钉行为）；Windows 是候选窗每次读配置。
    Text(
        if (windows) {
            "Applies to the Opi candidate window (pinyin / candidates / numbers / paging): small = base ×0.83, medium = base, large = base ×1.17; follows within 1 second after saving (status-bar font size unchanged)."
        } else {
            "Changes the fcitx5 candidate panel (classicui) font, affecting all input methods: small = Sans 10 (fcitx5 default), medium = Sans 12, large = Sans 14. The choice is written to the Font= line in fcitx5's classicui.conf (default path ~/.config/fcitx5/conf/classicui.conf; written only when this setting changes, overwriting any manual edit)."
        },
        fontSize = 12.sp, color = Muted,
    )
}

// ---------- 状态栏 ----------

@Composable
internal fun StatusBarPage(s: OpSettings, apply: (OpSettings) -> Unit, status: (String) -> Unit) {
    val scope = rememberCoroutineScope()
    SectionTitle("Floating bar")
    SettingRow(
        "Show floating status bar",
        "Turning it off hides the whole bar (the process keeps running; turn it back on to show it); once hidden you cannot reach settings from the bar — use “Opi Input Method” in the app menu to return here",
        !s.statusbar.hidden,
    ) {
        val next = s.copy(statusbar = s.statusbar.copy(hidden = !it))
        apply(next)
        // 拨回「显示」时立刻拉起（拨到隐藏不用管 —— 隐藏的语义是「进程还在跑，只是不显示」）
        // ⚠️ 拉起 = fork/exec + 锁文件探测：挪到 IO（2026-10-13 EDT 取证轮），
        // 与设置窗首次拉起那条同规矩；开关本身已即时可见（apply 先写 s）。
        scope.launch {
            withContext(Dispatchers.IO) { ensureStatusBarRunning(next.statusbar) }?.let(status)
        }
    }
    SectionTitle("Key size")
    Text(
        UiLang.t("Current ") + "${s.statusbar.scale}%" +
            UiLang.t(". Uniformly scales all buttons on the bar (including en/pro, en26 keycaps) and their spacing; base 30dp (Windows multiplies by ") +
            "$WINDOWS_BAR_FACTOR" +
            UiLang.t(" compact factor); config key StatusBarScale.") +
            UiLang.t("The status bar is a separate process that polls every second; changes usually apply in 1–2 seconds without restarting."),
        fontSize = 12.sp, color = Muted,
    )
    Spacer(Modifier.height(8.dp))
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        for (p in STATUS_BAR_SCALE_CHOICES) {
            LayoutChip("$p%", p == s.statusbar.scale) {
                apply(s.copy(statusbar = s.statusbar.copy(scale = statusBarScalePercent(p))))
            }
        }
    }
    SectionTitle("Bar buttons (always shown)")
    // 只列有动作的按钮 —— 与条上同一份判定（statusButtonWired），两处各判一次必然漂移。
    for (b in StatusBarButton.entries.filter { statusButtonWired(it, isWindows()) }) {
        SettingRow(b.label, b.hint, s.statusbar.resident(b)) {
            apply(s.copy(statusbar = s.statusbar.with(b, it)))
        }
    }
    Text(
        "These switches are stored in the config file (Linux = fcitx5 addon config, Windows = settings.ini). ⚠️ Whether fcitx5's own config tool clears these keys when saving other options is unverified.",
        fontSize = 12.sp, color = Muted,
    )
}

// ---------- 符号与表情（2026-10-12：用户裁决「设置中增加符号、表情选择」）----------

@Composable
internal fun SymbolsPage(onOpenSymbols: () -> Unit, onOpenEmoji: () -> Unit) {
    // 打开的窗 = 状态栏「符号」按钮同一个 SymbolWindow（大页面、可翻页），只是入口在这里。
    // 上屏通路也是同一条（desktopSymbolCommit：Linux = opi-ctl insert、Windows = 控制面 commit）。
    SectionTitle("Symbols")
    ActionRow(
        "Open symbols",
        "22 categories, 12×6 per page, swipe left/right to page; tapping inserts the symbol into the focused field",
    ) { onOpenSymbols() }
    SectionTitle("Emoji")
    ActionRow(
        "Open emoji",
        "Common OpenMoji groups (smileys/people/animals/plants/…/symbols); tap the category bar to jump, tap an emoji to insert",
    ) { onOpenEmoji() }
    Spacer(Modifier.height(8.dp))
    Text(
        "Inserting requires a focused input field in the current app (Linux via fcitx5, Windows via TSF); when nothing is focused, the page shows the failure reason.",
        fontSize = 12.sp, color = Muted,
    )
    Text(
        "The emoji table is shared with the engine (data/raw/emoji.tsv, copied at build time); symbol tables are in the system data directory (e.g. /usr/share/opi/ or the XDG data directories).",
        fontSize = 12.sp, color = Muted,
    )
}

// ---------- 关于 ----------

@Composable
internal fun AboutPage(
    status: String,
    update: UpdateCheck? = null,
    checking: Boolean = false,
    onCheckUpdate: () -> Unit = {},
    downloader: UpdateDownloader? = null,
) {
    val uriHandler = LocalUriHandler.current
    var creditsOpen by remember { mutableStateOf(false) }
    var privacyOpen by remember { mutableStateOf(false) }
    Spacer(Modifier.height(6.dp))
    Text("opi (Open People Input) · multi-platform IME", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Ink)
    Spacer(Modifier.height(4.dp))
    Text(status, fontSize = 12.sp, color = Muted)

    // 版本与更新检测（2026-10-22 用户裁决）。当前版本 = 构建时生成的 OPI_VERSION。
    SectionTitle("Version")
    Text("Current version: v$OPI_VERSION", fontSize = 13.sp, color = Ink)
    Spacer(Modifier.height(6.dp))
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(
            updateLabel(update, checking),
            fontSize = 12.sp,
            color = if (update is UpdateCheck.Available) SymAccent else Muted,
            modifier = Modifier.weight(1f),
        )
        Text(
            if (checking) "Checking…" else "Check for updates",
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            color = if (checking) Muted else SymAccent,
            modifier = if (checking) Modifier else Modifier.clickable(onClick = onCheckUpdate),
        )
    }
    if (update is UpdateCheck.Available) {
        if (downloader != null) {
            UpdateDownloadSection(downloader, update) { url ->
                runCatching { uriHandler.openUri(url) }
            }
        } else {
            // 离屏/无下载器场景（测试、预览）保留旧的外链兜底。
            Text(
                "Go to downloads",
                fontSize = 12.sp,
                color = SymAccent,
                modifier = Modifier.clickable {
                    runCatching { uriHandler.openUri(update.download) }
                },
            )
        }
    }
    Spacer(Modifier.height(8.dp))
    LinkLine("Homepage", "https://opi.erik.xyz")
    LinkLine("GitHub project", "https://github.com/erikwang2013/opi")
    LinkLine("Blog", "https://erik.xyz")
    LinkLine("Privacy policy", PRIVACY_URL, onClick = { privacyOpen = true })
    Spacer(Modifier.height(10.dp))
    // 一句话说明「为什么只有这几页」——主流输入法那套有十几页，我们引擎现在只有这几个真旋钮；
    // 把引擎没有的开关摆上来就是假承诺（宁可少一页，不做点不动的开关）。
    Text(
        "This window lists only switches the engine actually supports (Common / Keys / Appearance / Status bar / Symbols & emoji / Dictionaries). Search, cloud dictionaries, and key customization will be added once the engine supports them.",
        fontSize = 12.sp, color = Muted,
    )
    Spacer(Modifier.height(10.dp))
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Code MIT licensed · open source", fontSize = 12.sp, color = Muted)
        // 版权行（2026-10-09 用户裁决「页面增加版权」）。
        Text("© 2026-2027 erik.xyz", fontSize = 12.sp, color = Muted)
    }
    Spacer(Modifier.height(6.dp))
    Text(
        "Emoji data OpenMoji (CC BY-SA 4.0) · Kaomoji rime_kaomoji_dict (MIT) · Opi stickers/icons are proprietary project assets; commercial use requires a license",
        fontSize = 12.sp, color = Muted,
    )
    // 开源致谢（2026-11-02）：文案在 Credits.kt，设置窗口整体可滚动。
    Spacer(Modifier.height(10.dp))
    Text(
        if (creditsOpen) "Hide open-source credits" else "Show open-source credits (Rust/crates, dictionaries, platforms, emoji, speech, LocalSend)",
        fontSize = 13.sp, fontWeight = FontWeight.Bold, color = SymAccent,
        modifier = Modifier.clickable { creditsOpen = !creditsOpen },
    )
    if (creditsOpen) {
        OPEN_SOURCE_CREDITS.forEach { section ->
            Spacer(Modifier.height(6.dp))
            Text(UiLang.t(section.title), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Ink)
            section.items.forEach { Text("· " + UiLang.t(it), fontSize = 12.sp, color = Muted) }
        }
    }
    if (privacyOpen) PrivacyWindow(onClose = { privacyOpen = false })
}

/** 关于页的外链一行：隐私政策走应用内窗口，其余点击交系统浏览器。 */
@Composable
private fun LinkLine(label: String, url: String, onClick: (() -> Unit)? = null) {
    val uriHandler = LocalUriHandler.current
    Text(
        label,
        fontSize = 12.sp,
        color = SymAccent,
        modifier = Modifier.clickable {
            if (onClick != null) onClick() else runCatching { uriHandler.openUri(url) }
        },
    )
}
