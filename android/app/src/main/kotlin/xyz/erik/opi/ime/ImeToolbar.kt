// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.ime

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import xyz.erik.opi.i18n.Text as I18nText
import xyz.erik.opi.keyboard.LocalKeyboardPalette
import xyz.erik.opi.keyboard.OpiIcons
import xyz.erik.opi.pet.OpiPet
import xyz.erik.opi.pet.PetMood

/** 工具条高度（dp）：计入 ImeScreen 的列布局，不占键盘权重行。
 * 40（原 36）：2026-10-09 起小欧并入本行（用户裁决「入口要和 logo 图标在一行，
 * 放在 logo 后面」），给 28dp 的它留出上下呼吸。 */
const val IME_TOOLBAR_HEIGHT_DP = 44

// —— 工具条自适应尺寸（纯函数，ImeToolbarSizingTest 门禁） ——

/** 右侧固定功能图标数量（表情/皮肤/输入模式/键盘模式/设置/关于/收起）。 */
private const val TOOLBAR_BASE_ICON_COUNT = 7

/** 传输图标（齿轮前）只在偏好开启时加入；数量参与均分宽度计算。 */
internal fun toolbarIconCount(transferEnabled: Boolean): Int =
    TOOLBAR_BASE_ICON_COUNT + if (transferEnabled) 1 else 0

/**
 * 图标之外固定占用的宽度（dp）：小欧 28+6+2 = 36，英文空闲的「中」键约 27（按 40 预留，
 * 避免中英切换时整行图标跳一下）。
 */
private const val TOOLBAR_RESERVED_DP = 76f

/**
 * 每枚图标的尺寸（dp）：按工具条宽度均分剩余空间并钳在 26–40。
 *
 * 40dp 是既有视觉尺寸；320dp 屏上 `(320-76)/7 = 34.9`，最右「收起键盘」不再被裁；
 * 再窄（分屏/自由窗口）最多缩到 26dp，仍保留可点面积。
 */
internal fun toolbarIconSizeDp(
    toolbarWidthDp: Float,
    iconCount: Int = TOOLBAR_BASE_ICON_COUNT,
): Float = ((toolbarWidthDp - TOOLBAR_RESERVED_DP) / iconCount).coerceIn(26f, 40f)

/**
 * 键盘顶部工具条（2026-10-09，对齐主流移动输入法）：**入口全部用图标** ——
 * 表情直达、皮肤面板、输入模式面板、键盘模式面板。数据都是**外部状态 + 回调**
 * （无内部业务状态）。
 *
 * **输入模式/键盘模式自 2026-10-09 起不再用 DropdownMenu 弹框**（用户裁决
 * 「做成像选择皮肤的功能」）：点图标切 [ImeState.View.INPUT_MODE] /
 * [ImeState.View.KEYBOARD_MODE]，面板形态与皮肤/表情同一套（面板占键区、
 * 右上角关闭）—— 弹框那两个只盖一小块的浮层退役。
 *
 * **全角/半角月相按钮已移除**（用户裁决 2026-10-13「移动端功能区不需要全角、半角
 * 切换功能」）：月相两态图标（`OpiIcons.MoonFull/MoonHalf`）一并撤掉。
 * **引擎能力保留**（本条只管 UI 入口）：`EngineController.fullwidth` 仍是直传点
 * 宽化（`EngineController.fullwidthize`，英文直传与数字直提在用）的开关，桌面
 * 状态栏也仍在用同一引擎能力（`opi_toggle_fullwidth` 出口）—— 别把能力当死代码清。
 */
@Composable
fun ImeToolbar(
    currentMode: InputMode,
    keyboardModes: KeyboardModes,
    /** 小欧的表情（由 ImeScreen 按引擎状态算好；本组件不碰引擎）。 */
    petMood: PetMood,
    /** 是否英文模式：英文空闲时工具条显示隐藏「中」键。 */
    inEnglish: Boolean,
    /** 切回中文/拼音（隐藏「中」键）：与中/繁/英循环的英→中同一条腿。 */
    onSwitchToChinese: () -> Unit,
    onOpenEmoji: () -> Unit,
    onOpenSkin: () -> Unit,
    onOpenInputMode: () -> Unit,
    onOpenKeyboardMode: () -> Unit,
    /** 跨设备传输（2026-11-02）：偏好开启时才显示图标。 */
    transferEnabled: Boolean,
    onOpenTransfer: () -> Unit,
    /** 设置页（2026-10-22：IME 里直达系统设置，不必绕桌面图标）。 */
    onOpenSettings: () -> Unit,
    /** 关于面板（2026-10-15 用户裁决「关于给移动端键盘功能区加个入口」）。 */
    onOpenAbout: () -> Unit,
    /** 收起键盘（2026-10-10 用户裁决：功能按钮区最右侧加关闭键盘图标）——
     * 服务层注入 requestHideSelf。 */
    onCloseKeyboard: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val p = LocalKeyboardPalette.current
    BoxWithConstraints(
        modifier = modifier.fillMaxWidth().height(IME_TOOLBAR_HEIGHT_DP.dp)
            .background(p.toolbarBg.copy(alpha = TOOLBAR_SCENE_ALPHA)),
    ) {
        // 320dp：7×40 + 小欧 36 + 英文「中」≈ 343 > 320，最右的收起键会被裁掉。
        // 按剩余宽度收缩图标（26–40dp），这一行在任意宽度都不溢出。
        val iconSize = toolbarIconSizeDp(maxWidth.value, toolbarIconCount(transferEnabled)).dp
        Row(
            modifier = Modifier.fillMaxSize(),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            // 小欧在最左（2026-10-09 用户裁决：入口与 logo 同行、在其后）。它此前站在
            // 候选栏槽位的待命位 —— 移到本行后那个槽位空闲时就是空的（不多画东西）。
            OpiPet(mood = petMood, size = 28.dp, modifier = Modifier.padding(start = 6.dp))
            Spacer(Modifier.width(2.dp))
            ToolbarIcon(OpiIcons.Emoji, "Emoji", iconSize) { onOpenEmoji() }
            ToolbarIcon(OpiIcons.Palette, "Skin", iconSize) { onOpenSkin() }
            ToolbarIcon(OpiIcons.InputMode, UiLang.t("Input mode, current ") + UiLang.t(currentMode.label), iconSize) {
                onOpenInputMode()
            }
            ToolbarIcon(
                OpiIcons.KeyboardMode,
                UiLang.t("Keyboard mode") + if (keyboardModes.anyOn) UiLang.t(", some enabled") else "",
                iconSize,
            ) { onOpenKeyboardMode() }
            // 跨设备传输（2026-11-02 用户要求）：放在齿轮前，仅设置开关开启时出现。
            if (transferEnabled) {
                ToolbarIcon(OpiIcons.Transfer, "Cross-device transfer", iconSize) { onOpenTransfer() }
            }
            // 设置（2026-10-22）：在「关于」之前；关于面板的原入口保留。
            ToolbarIcon(OpiIcons.Gear, "Settings", iconSize) { onOpenSettings() }
            // 关于（2026-10-15 用户裁决「功能区的入口」）：压在功能组最右、收起键盘之前。
            ToolbarIcon(OpiIcons.Info, "About", iconSize) { onOpenAbout() }
            // 收起键盘压在**最右**（用户裁决「功能按钮区域最右侧」）：弹性空白把它推到头。
            // 图标 = 向下折角（2026-10-10 用户裁决「不要用 x」——✕ 是关闭语义）。
            Spacer(Modifier.weight(1f))
            if (inEnglish) ChineseHiddenButton(onSwitchToChinese)
            ToolbarIcon(OpiIcons.KeyboardHide, "Hide keyboard", iconSize) { onCloseKeyboard() }
        }
    }
}

/** 隐藏「中」键：英文空闲工具条与英文候选栏共用的低存在感切回中文出口。 */
@Composable
private fun ChineseHiddenButton(onClick: () -> Unit) {
    val p = LocalKeyboardPalette.current
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(6.dp))
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 7.dp, vertical = 5.dp)
            .semantics { contentDescription = UiLang.t("Switch to Chinese") },
        contentAlignment = Alignment.Center,
    ) {
        Text(UiLang.t("CN"), fontSize = 13.sp, color = p.toolbarFg.copy(alpha = 0.35f))
    }
}

/**
 * 图标按钮：尺寸由 [toolbarIconSizeDp] 给出。用 Box + clickable 而不是 Material IconButton ——
 * M3 的最小交互尺寸会让 40dp 的 IconButton 实际占 48dp（窄屏多占 56dp，正好是 320dp
 * 溢出的一部分），这里需要精确到 dp 的槽位。
 */
@Composable
private fun ToolbarIcon(
    icon: ImageVector,
    description: String,
    size: Dp,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(size)
            .clip(RoundedCornerShape(8.dp))
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            icon,
            contentDescription = UiLang.t(description),
            tint = LocalKeyboardPalette.current.toolbarFg,
        )
    }
}

/** 面板头（皮肤/输入模式/键盘模式/关于共用）：返回箭头**单独一行**，标题/提示下一行。 */
@Composable
internal fun PanelHeader(title: String, hint: String, onBack: () -> Unit) {
    val p = LocalKeyboardPalette.current
    Column(modifier = Modifier.fillMaxWidth().padding(start = 2.dp, end = 10.dp, top = 2.dp)) {
        IconButton(onClick = onBack, modifier = Modifier.size(40.dp)) {
            Icon(OpiIcons.ArrowBack, contentDescription = UiLang.t("Back"), tint = p.toolbarFg)
        }
        Row(
            modifier = Modifier.fillMaxWidth().padding(start = 8.dp, bottom = 2.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            I18nText(title, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = p.panelFg)
            if (hint.isNotEmpty()) {
                Spacer(Modifier.width(10.dp))
                I18nText(
                    hint, modifier = Modifier.weight(1f), fontSize = 11.sp, color = p.barDimFg,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

/**
 * 面板里的一枚选项（文字 chip）：选中 = 强调色描边 + 粗体 + 行尾 ✓ ——
 * 与旧弹框菜单的「行尾 ✓」同一套视觉语言，换了容器而已。
 * [role] 用来分「单选」（输入模式、单手）与「复选」（繁体/悬浮/…开关）。
 */
@Composable
private fun PanelChip(
    label: String,
    selected: Boolean,
    description: String,
    role: Role,
    onClick: () -> Unit,
) {
    val p = LocalKeyboardPalette.current
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(sceneSurface(p.keyBg))
            .border(
                width = if (selected) 2.dp else 1.dp,
                color = if (selected) p.accent else p.barDimFg.copy(alpha = 0.35f),
                shape = RoundedCornerShape(8.dp),
            )
            .clickable(onClick = onClick)
            .semantics {
                this.role = role
                contentDescription = UiLang.t(description)
            }
            .padding(horizontal = 14.dp, vertical = 9.dp),
    ) {
        I18nText(
            if (selected) "$label ✓" else label,
            fontSize = 13.sp,
            color = if (selected) p.accent else p.panelFg,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
        )
    }
}

/** 面板选项区的排布（FlowRow 折行 + 可滚动：窄屏/长辈模式字号下都不裁项）。 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun PanelChips(content: @Composable () -> Unit) {
    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 6.dp)
            .verticalScroll(rememberScrollState()),
    ) {
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) { content() }
    }
}

/**
 * 输入模式面板（2026-10-09 用户裁决「移动端输入模式打开做成像选择皮肤的功能，
 * 不要现在的弹框」）。选中即换：走 [ImeState.selectInputMode]，由它收尾
 * （面板项回键面、生僻字回浏览面板）—— 所以**不自动关**这件事由选择本身完成。
 */
@Composable
fun InputModePanel(
    current: InputMode,
    onSelect: (InputMode) -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier.fillMaxSize().opiPanelBackground(LocalKeyboardPalette.current.panelBg)) {
        PanelHeader("Input mode", "Tap to switch", onClose)
        PanelChips {
            for (m in InputMode.entries) {
                PanelChip(
                    label = m.label,
                    selected = m == current,
                    description = UiLang.t("Input mode ") + UiLang.t(m.label) + if (m == current) UiLang.t(", selected") else "",
                    role = Role.RadioButton,
                ) { onSelect(m) }
            }
        }
    }
}

/**
 * 键盘模式面板（同上）。**点选项不关面板** —— 键盘模式常常要连开两三个
 * （比如「暗光 + 单手」），每点一次都收起再展开是把常用路径变长（原弹框的注释
 * 原样保留其理由）；关闭走右上角，与皮肤面板同一条。
 * 繁体是**引擎模式**（不在 [KeyboardModes] 里），由宿主传入单独的回调。
 */
@Composable
fun KeyboardModePanel(
    traditional: Boolean,
    keyboardModes: KeyboardModes,
    onToggleTraditional: () -> Unit,
    onUpdate: (KeyboardModes) -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier.fillMaxSize().opiPanelBackground(LocalKeyboardPalette.current.panelBg)) {
        PanelHeader("Keyboard mode", "Multiple can be on; tap again to turn off", onClose)
        PanelChips {
            // —— 繁体：引擎模式开关（与「中/繁/英」键同一条路） ——
            PanelChip(
                label = "Traditional mode",
                selected = traditional,
                description = UiLang.t("Traditional mode") + if (traditional) UiLang.t(", on") else "",
                role = Role.Checkbox,
                onClick = onToggleTraditional,
            )
            // —— 单手：三选一（关 / 左手 / 右手） ——
            for (hand in KeyboardModes.OneHand.entries) {
                val label = when (hand) {
                    KeyboardModes.OneHand.OFF -> "One-handed mode: off"
                    KeyboardModes.OneHand.LEFT -> "One-handed mode: left"
                    KeyboardModes.OneHand.RIGHT -> "One-handed mode: right"
                }
                PanelChip(
                    label = label,
                    selected = keyboardModes.oneHand == hand,
                    description = UiLang.t(label) + if (keyboardModes.oneHand == hand) UiLang.t(", selected") else "",
                    role = Role.RadioButton,
                ) { onUpdate(keyboardModes.copy(oneHand = hand)) }
            }
            PanelChip(
                "Floating mode",
                keyboardModes.floating,
                UiLang.t("Floating mode") + if (keyboardModes.floating) UiLang.t(", on") else "",
                Role.Checkbox,
            ) { onUpdate(keyboardModes.copy(floating = !keyboardModes.floating)) }
            PanelChip(
                "Gaming mode",
                keyboardModes.game,
                UiLang.t("Gaming mode") + if (keyboardModes.game) UiLang.t(", on") else "",
                Role.Checkbox,
            ) { onUpdate(keyboardModes.copy(game = !keyboardModes.game)) }
            PanelChip(
                "Dark mode",
                keyboardModes.dark,
                UiLang.t("Dark mode") + if (keyboardModes.dark) UiLang.t(", on") else "",
                Role.Checkbox,
            ) { onUpdate(keyboardModes.copy(dark = !keyboardModes.dark)) }
            PanelChip(
                "Elder mode",
                keyboardModes.elder,
                UiLang.t("Elder mode") + if (keyboardModes.elder) UiLang.t(", on") else "",
                Role.Checkbox,
            ) { onUpdate(keyboardModes.copy(elder = !keyboardModes.elder)) }
        }
    }
}
