// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.keyboard

/**
 * 五笔 86 每键的键面字根（最多 4 个代表字根；首字为主字根，输入预览用）。
 *
 * 键面放不下该键全部字根（如 G 有王旁青头戋五一）⇒ 取最常用的前几个；
 * 完整字根表仍以码表与口诀为准。
 * shortcut: 只录 86 字根；切到 98 方案时个别键位不同，需要时再补 98 表。
 */
internal val WUBI86_KEY_ROOTS: Map<Char, String> = mapOf(
    'q' to "金勺儿夕", 'w' to "人八亻", 'e' to "月彡乃用", 'r' to "白手斤扌", 't' to "禾竹攵彳",
    'y' to "言文方广", 'u' to "立辛六门", 'i' to "水氵小", 'o' to "火业灬米", 'p' to "之宀辶礻",
    'a' to "工戈艹七", 's' to "木丁西", 'd' to "大犬三羊", 'f' to "土士二干", 'g' to "王五一戋",
    'h' to "目具上止", 'j' to "日早刂虫", 'k' to "口川", 'l' to "田甲四车",
    'x' to "纟弓匕幺", 'c' to "又巴马厶", 'v' to "女刀九臼", 'b' to "子耳了也", 'n' to "已己尸心", 'm' to "山由贝几",
)

/**
 * 五笔 86 每键**全部字根**（长按选字根弹层用，2027-01-01）。
 * 比键面提示的 4 个代表字根更全；每键 ≤9 个，横向弹层在 360dp 屏上也放得下。
 * 与 iOS `ModeKeySymbols.wubiAllKeyRoots`、鸿蒙 `WubiRoots.WUBI86_ALL_ROOTS` 同步。
 */
internal val WUBI86_ALL_ROOTS: Map<Char, String> = mapOf(
    'q' to "金钅勺儿夕犭勹鱼氏", 'w' to "人八亻癶", 'e' to "月彡乃用豕爫豸舟",
    'r' to "白手斤扌龵", 't' to "禾竹攵彳丿夂",
    'y' to "言讠文方广亠丶", 'u' to "立辛六门疒丷丬", 'i' to "水氵小⺌兴",
    'o' to "火灬业米", 'p' to "之辶宀冖廴礻衤",
    'a' to "工戈艹匚七廾廿", 's' to "木丁西朩", 'd' to "大犬三羊古石厂丆ナ",
    'f' to "土士二干十寸雨革", 'g' to "王五一戋龶",
    'h' to "目具上止卜虍皮", 'j' to "日曰早刂虫リ", 'k' to "口川卄",
    'l' to "田甲囗四车力皿",
    'x' to "纟弓匕幺母", 'c' to "又巴马厶", 'v' to "女刀九臼彐",
    'b' to "子耳了也阝卩凵", 'n' to "已己巳尸心忄羽乙", 'm' to "山由贝冂几",
)

/** 每键主字根（键面字根首字，输入预览用）。 */
internal val WUBI86_MAIN_ROOTS: Map<Char, String> =
    WUBI86_KEY_ROOTS.mapValues { it.value.take(1) }

/** 键字母 → 键面字根；非 a-z（或 z 万能键）→ null。 */
internal fun wubiRootFor(letter: Char): String? =
    WUBI86_MAIN_ROOTS[letter.lowercaseChar()]

/** 单字符键面的字根提示（QwertyKeyboard 用）；返回该键的全部代表字根。 */
internal fun wubiRootHint(letter: String): String? =
    letter.firstOrNull()?.let { WUBI86_KEY_ROOTS[it.lowercaseChar()] }

/** 键字母 → 该键全部字根（长按选择用）；非 a-z 或 z → 空表。 */
internal fun wubiAllRoots(letter: String): List<String> =
    letter.firstOrNull()?.let { ch ->
        WUBI86_ALL_ROOTS[ch.lowercaseChar()]?.map { it.toString() }
    } ?: emptyList()

/**
 * 把五笔码串逐键换成字根并用空格分隔（输入预览用）；认不得的字符原样保留。
 * [rootOverrides] = 长按选根记录（buffer 下标 → 字根）：只在该位置字母确属此键时生效。
 */
internal fun wubiRootsText(code: String, rootOverrides: Map<Int, String> = emptyMap()): String =
    code.mapIndexed { index, ch ->
        rootOverrides[index]?.takeIf { it in wubiAllRoots(ch.toString()) }
            ?: wubiRootFor(ch)
            ?: ch.toString()
    }.joinToString(" ")
