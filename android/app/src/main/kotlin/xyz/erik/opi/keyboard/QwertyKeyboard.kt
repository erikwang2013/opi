// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

import xyz.erik.opi.i18n.UiLang
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import xyz.erik.opi.engine.ShiftState

/**
 * QWERTY 键盘。三种形态（2026-10-24 用户参考图 aa.jpg / cc.jpg）：
 * - 英文 26 键（[showProKey]）：顶部数字行；字母小写 + 上方符号提示；
 *   底行 `!?# 123 , 空格 . 中英 换行`。
 * - 拼音 26 键（[pinyin26]）：无数字行，Q..P 右上角标 1-0；字母大写；
 *   A/Z 行上方符号提示；底行 `符 123 , 空格 。 中英 换行`。
 * - 五笔 26 键（[wubi]，2026-10-24 参考图 ads）：键面同拼音 26 键，第三行最左「拼」
 *   （切拼音 26）、底行空格键面「五笔」；字母键上方小字显示该键字根
 *   （[WUBI86_KEY_ROOTS]），不再显示数字角标/符号提示。
 * - 其它（搜索叠盘等紧凑调用方）：三行字母 + 旧底行 `123 中英 空格 ⌫ ↵`。
 * 字母键长按/上滑出备选弹层：[大写, 符号(拼音 Q 行是数字), 小写]，默认选中小写。
 */
@Composable
fun QwertyKeyboard(
    modifier: Modifier = Modifier,
    onKey: (String) -> Unit,
    onSpace: () -> Unit,
    onBackspace: () -> Unit,
    onEnter: () -> Unit,
    onModeSwitch: () -> Unit,
    onShift: (() -> Unit)? = null,
    onShiftLongPress: (() -> Unit)? = null,
    onNumber: (() -> Unit)? = null,
    onSymbol: (() -> Unit)? = null,
    shiftState: ShiftState? = null,
    modeLabel: String = "CN",
    /** 字母行上方加一行 0-9（英文 26 键；搜索叠盘等其它场景保持关闭）。 */
    showNumberRow: Boolean = false,
    /** 英文 26 键布局：底部 `!?#`+`123`、⌫ 放到第 3 行最右、中英键在句号后。 */
    showProKey: Boolean = false,
    /** 2026-10-24 参考图版英文底行不再有 pro 键；参数保留以兼容现有宿主调用，
     *  pro 入口待宿主侧重新裁决（当前键面上不可达）。 */
    proActive: Boolean = false,
    onProToggle: (() -> Unit)? = null,
    /** 拼音 26 键主盘（无数字行、Q 行数字角标、底行 `符`）。默认按 [onSymbol] 判定：
     *  只有 26 键主盘提供符号入口，搜索叠盘等紧凑调用方保持旧底行。 */
    pinyin26: Boolean = onSymbol != null,
    /** 空格键话筒入口。搜索叠盘等紧凑调用（无 [onSymbol]）不给长按语音：输入的是搜索词。 */
    micSpace: Boolean = onSymbol != null,
    /** 五笔 26 键（2026-10-24 参考图 ads）：第三行最左「拼」、底行空格键面「五笔」；
     *  字母键上方小字显示该键字根（[wubiKeyHint]），没有数字角标。 */
    wubi: Boolean = false,
    /** 五笔态「拼」键：切回拼音 26 键（宿主传 [xyz.erik.opi.ime.ImeState.selectInputMode]）。 */
    onSwitchToPinyin: (() -> Unit)? = null,
    /** 模式键长按（打开输入方案菜单）；null = 不长按。 */
    onModeLongPress: (() -> Unit)? = null,
    /** 长按/上滑选中项：默认走 onKey；宿主可据 [KeyAlternative.direct] 区分直提。 */
    onAlternative: ((KeyAlternative) -> Unit)? = null,
) {
    val shiftActive = shiftState != null && shiftState != ShiftState.OFF
    val englishLayout = showProKey
    val pinyinLayout = !englishLayout && pinyin26
    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        // 横屏矮键区 / 单手窄键区降一档字号，见 [compactKeys]。
        // 英文字号更大（2026-10-19 用户反馈数字/字母键偏小）；数字行压矮、字母行加高，
        // 把多出的一行高度还给字母，而不是让 5 行均分。
        val keyFont = when {
            compactKeys(maxWidth.value, maxHeight.value) -> 16.sp
            showProKey -> 23.sp
            else -> 21.sp
        }
        val rowsToDraw = qwertyRows(showNumberRow, englishLayout)
        Column(modifier = Modifier.fillMaxSize()) {
            rowsToDraw.forEachIndexed { index, row ->
                val rowWeight = when {
                    showProKey && showNumberRow && index == 0 -> 0.7f
                    showProKey -> 1.05f
                    else -> 1f
                }
                Row(modifier = Modifier.weight(rowWeight).fillMaxSize()) {
                    for (ch in row) {
                        when (ch) {
                            SHIFT_LABEL -> KeyButton(
                                qwertyLeadLabel(wubi),
                                modifier = Modifier.weight(1f),
                                // 五笔态这格是「拼」（切拼音 26），不是 ⇧。
                                onTap = if (wubi) onSwitchToPinyin else onShift,
                                onLongPress = if (wubi) null else onShiftLongPress,
                                highlighted = !wubi && shiftActive,
                                fontSize = keyFont,
                                description = if (wubi) "Switch to pinyin keyboard" else null,
                                // SINGLE/LOCK 原本只靠蓝灰底区分：读屏读不到，色觉障碍也分不清
                                stateDescription = if (wubi) null else when (shiftState) {
                                    ShiftState.SINGLE -> "Next letter uppercase"
                                    ShiftState.LOCK -> "Caps lock"
                                    else -> null
                                },
                            )
                            ENTER_LABEL -> KeyButton(
                                ENTER_LABEL,
                                modifier = Modifier.weight(1f),
                                onTap = onEnter,
                                fontSize = keyFont,
                            )
                            BACKSPACE_LABEL -> KeyButton(
                                BACKSPACE_LABEL,
                                modifier = Modifier.weight(1f),
                                onTap = onBackspace,
                                repeatOnLongPress = true,
                                fontSize = keyFont,
                            )
                            else -> {
                                // 26 键字母键（2026-10-24）：键面下方是符号提示 / 拼音数字角标，
                                // 长按或上滑弹 [大写, 符号, 小写]，抬手提交选中项（默认小写）。
                                // 拼音键面固定大写（参考图 cc）；英文仍随 ⇧ 显示大小写 ——
                                // **只改显示**：onKey 送出去的仍是原字符，大小写由 shift 语义
                                // /引擎决定（KeyRouter.handleKey 的英文直传）。
                                val root = if (wubi) wubiRootHint(ch) else null
                                val alternatives = when {
                                    wubi -> wubiRootAlternatives(ch)
                                    englishLayout || pinyinLayout -> qwertyAlternatives(ch, pinyinLayout)
                                    else -> emptyList()
                                }
                                KeyButton(
                                    if (pinyinLayout || shiftActive) ch.uppercase() else ch,
                                    modifier = Modifier.weight(1f),
                                    onTap = { onKey(ch) },
                                    fontSize = keyFont,
                                    hint = qwertyKeyHint(ch, wubi, englishLayout, pinyinLayout),
                                    cornerHint = qwertyCornerHint(ch, wubi, pinyinLayout),
                                    description = root?.let { UiLang.t("Letters ") + ch.uppercase() + UiLang.t(", roots ") + it },
                                    alternatives = alternatives,
                                    defaultAlternative = if (wubi) 0 else QWERTY_ALTERNATIVE_DEFAULT,
                                    onAlternative = onAlternative ?: { onKey(it.value) },
                                )
                            }
                        }
                    }
                }
            }
            Row(modifier = Modifier.weight(if (showProKey) 0.95f else 1f).fillMaxSize()) {
                if (englishLayout || pinyinLayout) {
                    Qwerty26Bottom(
                        keys = qwertyBottomKeys(englishLayout),
                        modeLabel = modeLabel,
                        onKey = onKey,
                        onSpace = onSpace,
                        onEnter = onEnter,
                        onNumber = onNumber,
                        onSymbol = onSymbol,
                        onModeSwitch = onModeSwitch,
                        onModeLongPress = onModeLongPress,
                        spaceLabel = qwertySpaceLabel(wubi),
                        proActive = proActive,
                        onProToggle = onProToggle,
                        keyFont = keyFont,
                        micSpace = micSpace,
                    )
                } else {
                    // 中文/其它键盘保持既有顺序：123 / 中英 / 空格 / ⌫ / ↵。
                    // 123 不挂长按：长按 500ms 吞 tap，导致面板打不开。
                    KeyButton(
                        "123",
                        modifier = Modifier.weight(1f),
                        onTap = onNumber,
                        fontSize = keyFont,
                    )
                    ModeKey(modeLabel, onModeSwitch, keyFont)
                    KeyButton(
                        "Space",
                        modifier = Modifier.weight(3f),
                        onTap = onSpace,
                        mic = micSpace,
                        fontSize = keyFont,
                    )
                    KeyButton(
                        "⌫",
                        modifier = Modifier.weight(1f),
                        onTap = onBackspace,
                        // 按住连续删除；短按仍只删一个（2026-10-23 用户裁决）。
                        repeatOnLongPress = true,
                        fontSize = keyFont,
                    )
                    KeyButton(
                        "↵",
                        modifier = Modifier.weight(1f),
                        onTap = onEnter,
                        fontSize = keyFont,
                    )
                }
            }
        }
    }
}

/** 26 键底行一格；[weight] 是横向权重（空格最宽）。 */
internal data class QwertyBottomKey(val label: String, val weight: Float)

/**
 * 26 键底行（2026-10-24 参考图 aa/cc）：英文 `!?# 123 , 空格 . 中英 换行`，
 * 拼音 `符 123 , 空格 。 中英 换行`。模式键键面固定「中英」（参考图），
 * 当前/目标模式仍走读屏状态描述（[modeLabel]）。
 */
internal fun qwertyBottomKeys(english: Boolean): List<QwertyBottomKey> =
    if (english) {
        listOf(
            QwertyBottomKey("!?#", 1f),
            // 2026-10-25 用户裁决：英文 26 键底行「123」改回「pro」（普通/专业切换）。
            QwertyBottomKey("pro", 1f),
            QwertyBottomKey(",", 1f),
            QwertyBottomKey("Space", 2.5f),
            QwertyBottomKey(".", 1f),
            QwertyBottomKey("CN", 1f),
            QwertyBottomKey("Enter", 1f),
        )
    } else {
        listOf(
            QwertyBottomKey("Sym", 1f),
            QwertyBottomKey("123", 1f),
            QwertyBottomKey(",", 1f),
            QwertyBottomKey("Space", 2.5f),
            QwertyBottomKey("。", 1f),
            QwertyBottomKey("EN", 1f),
            QwertyBottomKey("Enter", 1f),
        )
    }

@Composable
private fun RowScope.Qwerty26Bottom(
    keys: List<QwertyBottomKey>,
    modeLabel: String,
    onKey: (String) -> Unit,
    onSpace: () -> Unit,
    onEnter: () -> Unit,
    onNumber: (() -> Unit)?,
    onSymbol: (() -> Unit)?,
    onModeSwitch: () -> Unit,
    onModeLongPress: (() -> Unit)?,
    /** 空格键键面字（五笔态 =「五笔」，动作仍 [onSpace]）。 */
    spaceLabel: String,
    proActive: Boolean,
    onProToggle: (() -> Unit)?,
    keyFont: TextUnit,
    micSpace: Boolean,
) {
    for (key in keys) {
        when {
            key.label == "!?#" || key.label == "Sym" -> KeyButton(
                key.label,
                modifier = Modifier.weight(key.weight),
                onTap = onSymbol,
                fontSize = keyFont,
            )
            key.label == "pro" -> KeyButton(
                "pro",
                modifier = Modifier.weight(key.weight),
                onTap = onProToggle,
                highlighted = proActive,
                description = "English Pro mode",
                fontSize = keyFont,
            )
            key.label == "123" -> KeyButton(
                key.label,
                modifier = Modifier.weight(key.weight),
                onTap = onNumber,
                fontSize = keyFont,
            )
            key.label == "Space" -> KeyButton(
                spaceLabel,
                modifier = Modifier.weight(key.weight),
                onTap = onSpace,
                // 五笔键面写方案名，动作仍是打空格：读屏按动作念。
                description = if (spaceLabel == "Space") null else "Space",
                mic = micSpace,
                fontSize = keyFont,
            )
            // 2026-10-25：26 键底行模式键按**目标语言**写「中」/「英」，点一次即切
            // （不再走 中→繁→英 三态循环；繁体仍可从长按输入模式面板选）。
            key.label == "CN" || key.label == "EN" -> ModeKey(
                key.label,
                onModeSwitch,
                keyFont,
                onModeLongPress,
                label = key.label,
            )
            key.label == "Enter" -> KeyButton(
                key.label,
                modifier = Modifier.weight(key.weight),
                onTap = onEnter,
                fontSize = keyFont,
            )
            else -> KeyButton(
                key.label,
                modifier = Modifier.weight(key.weight),
                onTap = { onKey(key.label) },
                fontSize = keyFont,
            )
        }
    }
}

@Composable
private fun RowScope.ModeKey(
    modeLabel: String,
    onModeSwitch: () -> Unit,
    keyFont: TextUnit = 21.sp,
    onLongPress: (() -> Unit)? = null,
    /** 键面字；默认按模式动态显示，26 键底行固定「中英」（参考图）。 */
    label: String = modeLabel,
) {
    KeyButton(
        label,
        modifier = Modifier.weight(1f),
        onTap = onModeSwitch,
        onLongPress = onLongPress,
        // 键面字是**点它会切到哪**（2026-10-12 晚裁决，见 ime/ImeScreen.kt 的
        // modeKeyLabelOf）—— 读屏按同一语义念成「切到X」，别念成当前模式。
        stateDescription = when (modeLabel) {
            "CN" -> "Switch to Chinese"
            "Trad" -> "Switch to Traditional Chinese"
            "EN" -> "Switch to English"
            else -> null
        },
        fontSize = keyFont,
    )
}

private val rows = listOf(
    listOf("q", "w", "e", "r", "t", "y", "u", "i", "o", "p"),
    listOf("a", "s", "d", "f", "g", "h", "j", "k", "l"),
    // 退格与大写锁定同一行，退格最右（2026-10-23 用户裁决：与回车互换）。
    listOf("⇧", "z", "x", "c", "v", "b", "n", "m", "⌫"),
)
private val numberRow = listOf("1", "2", "3", "4", "5", "6", "7", "8", "9", "0")

/** 实际渲染的键位行（数字行在字母行上方）。JVM 单测直接核这张表。 */
internal fun qwertyRows(showNumberRow: Boolean, englishLayout: Boolean = false): List<List<String>> {
    // 拼音/英文 26 键的行表同构；englishLayout 仅为既有调用方与测试保留。
    val letters = rows
    return if (showNumberRow) listOf(numberRow) + letters else letters
}

/** 英文 26 键字母键上方的符号提示（aa.jpg）。 */
internal val qwertySymbolHints: Map<String, String> = mapOf(
    "q" to "`", "w" to "=", "e" to "+", "r" to "$", "t" to "…", "y" to "\"", "u" to "^",
    "i" to "[", "o" to "]", "p" to "|",
    "a" to "~", "s" to "!", "d" to "@", "f" to "#", "g" to "%", "h" to "'", "j" to "&",
    "k" to "*", "l" to "?",
    "z" to "(", "x" to ")", "c" to "-", "v" to "-", "b" to ":", "n" to ";", "m" to "/",
)

/** 拼音 26 键的符号提示只在 A/Z 行（cc.jpg）；H/J 是中文引号。 */
internal val pinyinSymbolHints: Map<String, String> =
    qwertySymbolHints.filterKeys { it !in "qwertyuiop" } + mapOf("h" to "“", "j" to "”")

/** 拼音 26 键 Q..P 右上角的数字 1-0。 */
internal val pinyinDigitHints: Map<String, String> =
    "1234567890".mapIndexed { index, digit -> "qwertyuiop"[index].toString() to digit.toString() }.toMap()

/** 字母键上方小字：五笔态 = 该键字根；其余沿用英文/拼音提示表（纯函数，单测钉住）。 */
internal fun qwertyKeyHint(
    ch: String,
    wubi: Boolean,
    englishLayout: Boolean,
    pinyinLayout: Boolean,
): String? = when {
    wubi -> wubiRootHint(ch)
    englishLayout -> qwertySymbolHints[ch]
    pinyinLayout -> pinyinSymbolHints[ch]
    else -> null
}

/** 右上角数字角标：只有非五笔的拼音 26 键 Q..P 有（五笔不放数字）。 */
internal fun qwertyCornerHint(ch: String, wubi: Boolean, pinyinLayout: Boolean): String? =
    if (pinyinLayout && !wubi) pinyinDigitHints[ch] else null

/** 字母键的备选表：[大写, 符号, 小写]；拼音 Q 行的中间项是角标数字。 */
internal fun qwertyAlternatives(ch: String, pinyin: Boolean): List<KeyAlternative> {
    val middle = if (pinyin) pinyinSymbolHints[ch] ?: pinyinDigitHints[ch] else qwertySymbolHints[ch]
    if (middle == null) return emptyList()
    return listOf(
        // 大写/符号(数字) 直接原样上屏；小写进引擎匹配词库。
        KeyAlternative(ch.uppercase(), ch.uppercase(), direct = true),
        KeyAlternative(middle, middle, direct = true),
        KeyAlternative(ch, ch),
    )
}

/** 26 键弹层默认选中小写（与普通点击同义；2027-01-02 改：原默认符号/数字会在长按误放时弹出）。 */
internal const val QWERTY_ALTERNATIVE_DEFAULT = 2

/** 五笔态长按/上滑弹层：该键全部字根；选中进入字根组合匹配（不直接上屏）。 */
internal fun wubiRootAlternatives(ch: String): List<KeyAlternative> =
    wubiAllRoots(ch).map {
        KeyAlternative(it, ch.lowercase(), direct = false, wubiRoot = true)
    }

/** 五笔 26 键的键面字（ads.jpg）：第三行最左「拼」、底行空格键「五笔」；其余态不变。 */
internal fun qwertyLeadLabel(wubi: Boolean): String = if (wubi) "Pin" else SHIFT_LABEL
internal fun qwertySpaceLabel(wubi: Boolean): String = if (wubi) "Wubi" else "Space"

private const val SHIFT_LABEL = "⇧"
private const val ENTER_LABEL = "↵"
private const val BACKSPACE_LABEL = "⌫"
