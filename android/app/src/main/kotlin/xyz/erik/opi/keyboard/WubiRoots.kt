// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

/**
 * 五笔 86 每键的主字根（键面提示与输入预览共用）。
 *
 * 一键有多个字根，键面放不下全部 ⇒ 取该键最常用的代表字根；完整字根表仍以码表为准。
 * shortcut: 只录 86 主字根；切到 98 方案时个别键位不同，需要时再补 98 表。
 */
internal val WUBI86_MAIN_ROOTS: Map<Char, String> = mapOf(
    'q' to "金", 'w' to "人", 'e' to "月", 'r' to "白", 't' to "禾",
    'y' to "言", 'u' to "立", 'i' to "水", 'o' to "火", 'p' to "之",
    'a' to "工", 's' to "木", 'd' to "大", 'f' to "土", 'g' to "王",
    'h' to "目", 'j' to "日", 'k' to "口", 'l' to "田",
    'x' to "纟", 'c' to "又", 'v' to "女", 'b' to "子", 'n' to "已", 'm' to "山",
)

/** 键字母 → 主字根；非 a-z（或 z 万能键）→ null。 */
internal fun wubiRootFor(letter: Char): String? =
    WUBI86_MAIN_ROOTS[letter.lowercaseChar()]

/** 单字符键面的字根提示（QwertyKeyboard 用）。 */
internal fun wubiRootHint(letter: String): String? =
    letter.firstOrNull()?.let(::wubiRootFor)

/** 把五笔码串逐键换成主字根并用空格分隔（输入预览用）；认不得的字符原样保留。 */
internal fun wubiRootsText(code: String): String =
    code.map { wubiRootFor(it) ?: it.toString() }.joinToString(" ")
