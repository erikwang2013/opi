// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 26/14 键的符号提示与浮层条目（2026-10-24）。
//
// 单列一个文件的理由：`InputModes.swift` 顶着 500 行门禁，而这里只是
// **参考图 aa/cc/bb 的逐键数据** + 两个小构造器，不含布局/引擎判断。
//
// ⚠️ 本机无 UIKit，只在 Apple CI 真编译；提示表是手抄参考图，从未上机核对。

import UIKit

extension ModeKeyTables {

    /// 26 键符号提示：空格分隔的「键+提示」对（两者都是单字符）。
    /// 提示取自参考图 aa（英文）/ cc（拼音）；拼音只覆盖 h/j 两个引号。
    /// 别拆成三个数组按行拼 —— 键位表一改就会静默漂。
    static let symbolHints = "q` w= e+ r$ t… y\" u^ i[ o] p| a~ s! d@ f# g% h' j& k* l? z( x) c- v- b: n; m/"

    /// 拼音 26 键的引号提示（英文 26 键仍是 ' 与 &，见参考图 aa）。
    static let pinyinHintOverrides: [Character: String] = ["h": "“", "j": "”"]

    /// 五笔 86 每键键面字根（最多 4 个代表字根，首字为主字根；与 Android `keyboard/WubiRoots.kt` 同步）。
    static let wubiKeyRoots: [Character: String] = [
        "q": "金勺儿夕", "w": "人八亻", "e": "月彡乃用", "r": "白手斤扌", "t": "禾竹攵彳",
        "y": "言文方广", "u": "立辛六门", "i": "水氵小", "o": "火业灬米", "p": "之宀辶礻",
        "a": "工戈艹七", "s": "木丁西", "d": "大犬三羊", "f": "土士二干", "g": "王五一戋",
        "h": "目具上止", "j": "日早刂虫", "k": "口川", "l": "田甲四车",
        "x": "纟弓匕幺", "c": "又巴马厶", "v": "女刀九臼", "b": "子耳了也", "n": "已己尸心", "m": "山由贝几",
    ]

    /// 五笔 86 每键**全部字根**（长按选字根弹层用，2027-01-01；与 Android
    /// `keyboard/WubiRoots.kt` 的 WUBI86_ALL_ROOTS 同步）。
    static let wubiAllKeyRoots: [Character: String] = [
        "q": "金钅勺儿夕犭勹鱼氏", "w": "人八亻癶", "e": "月彡乃用豕爫豸舟",
        "r": "白手斤扌龵", "t": "禾竹攵彳丿夂",
        "y": "言讠文方广亠丶", "u": "立辛六门疒丷丬", "i": "水氵小⺌兴",
        "o": "火灬业米", "p": "之辶宀冖廴礻衤",
        "a": "工戈艹匚七廾廿", "s": "木丁西朩", "d": "大犬三羊古石厂丆ナ",
        "f": "土士二干十寸雨革", "g": "王五一戋龶",
        "h": "目具上止卜虍皮", "j": "日曰早刂虫リ", "k": "口川卄",
        "l": "田甲囗四车力皿",
        "x": "纟弓匕幺母", "c": "又巴马厶", "v": "女刀九臼彐",
        "b": "子耳了也阝卩凵", "n": "已己巳尸心忄羽乙", "m": "山由贝冂几",
    ]

    /// 每键主字根（键面字根首字，输入预览用）。
    static let wubiMainRoots: [Character: String] =
        wubiKeyRoots.mapValues { String($0.prefix(1)) }

    /// 键字母 → 键面字根（全部代表字根）；非 a-z（或 z 万能键）→ nil。
    static func wubiRootHint(for key: Character) -> String? {
        let lower = String(key).lowercased()
        guard lower.count == 1, let ch = lower.first else { return nil }
        return wubiKeyRoots[ch]
    }

    /// 键字母 → 该键全部字根（长按选择弹层）；非 a-z 或 z → 空表。
    static func wubiAllRoots(for key: Character) -> [String] {
        let lower = String(key).lowercased()
        guard lower.count == 1, let ch = lower.first, let all = wubiAllKeyRoots[ch] else {
            return []
        }
        return all.map { String($0) }
    }

    /// 键字母 → 主字根（输入预览用）；非 a-z（或 z 万能键）→ nil。
    static func wubiMainRoot(for key: Character) -> String? {
        let lower = String(key).lowercased()
        guard lower.count == 1, let ch = lower.first else { return nil }
        return wubiMainRoots[ch]
    }

    /// 某个字母键的符号提示。找不到 → 空串（浮层里不摆空项）。
    static func symbolHint(for key: Character, english: Bool) -> String {
        if !english, let override = pinyinHintOverrides[key] { return override }
        for token in symbolHints.split(separator: " ") {
            let chars = Array(token)
            if chars.count == 2, chars[0] == key { return String(chars[1]) }
        }
        return ""
    }

    /// 26 键字母键：`badge` = 右上角数字（拼音顶行 Q–P）；其余字母头顶放符号提示；
    /// 五笔态头顶放该键字根（不画数字角标）。浮层中间项保持符号/数字（不把字根当输入）。
    ///
    /// 发送的始终是**小写**码点（大小写归引擎的 ⇧ 状态机，见 `letterRows` 注释）。
    /// 浮层 = [大写, 符号/数字, 小写]，与键面提示一致；**默认中间项**
    /// （符号提示 / 拼音顶行的数字 —— Android `qwertyAlternatives` 同序）。
    static func letterSpec(
        _ letter: Character, english: Bool, badge: String? = nil, wubi: Bool = false
    ) -> KeySpec {
        let lower = String(letter).lowercased()
        let upper = lower.uppercased()
        let display = english ? lower : upper
        let symbol = symbolHint(for: letter, english: english)
        let hint = wubi ? (wubiRootHint(for: letter) ?? "") : symbol
        // 拼音顶行有数字角标时不再画符号提示（参考图 cc；与 Android cornerHint 同）。
        // 五笔：角标传 nil、头顶画该键字根（多字，按字数缩小字号避免窄键溢出）。
        let head = badge == nil ? hint : ""
        let label = head.isEmpty ? display : "\(head)\n\(display)"
        let headScale: CGFloat
        switch head.count {
        case 4...: headScale = 0.30
        case 3: headScale = 0.34
        case 2: headScale = 0.42
        default: headScale = 0.62
        }
        let scales: [CGFloat] = head.isEmpty ? [1] : [headScale, 1]
        let kv = lower.unicodeScalars.first.map { OpiKey.printable($0) } ?? 0
        // 五笔态长按/上滑弹层：该键全部字根；选中进入字根组合匹配（不直接上屏）。
        if wubi {
            let roots = wubiAllRoots(for: letter).map {
                KeyPopupItem($0, value: String(letter).lowercased(), direct: false, wubiRoot: true)
            }
            return KeySpec(
                label, keyval: kv, fallback: .text(lower),
                fontSize: 22, lineScales: scales, cornerHint: nil,
                popupItems: roots, popupDefaultIndex: 0
            )
        }
        let middle = badge ?? symbol
        let items = middle.isEmpty
            ? [KeyPopupItem(upper, direct: true), KeyPopupItem(lower)]
            : [KeyPopupItem(upper, direct: true), KeyPopupItem(middle, direct: true), KeyPopupItem(lower)]
        return KeySpec(
            label, keyval: kv, fallback: .text(lower),
            fontSize: 22, lineScales: scales, cornerHint: badge,
            popupItems: items, popupDefaultIndex: items.count == 3 ? 1 : 0
        )
    }

    /// 14 键两字母键（参考图 bb）：`badge`（数字）或 `symbol`（符号）显示在字母上方。
    /// 键面字母大写；发送**首个字母的小写码点**（协议约束见 `fourteenKeyRows`）。
    /// 浮层**所有键都有**（2026-10-25 用户裁决，Android `fourteenAlternatives` 同）：
    /// [大写对, 数字或符号, 小写对]，**默认中间项**；提交值大小写两项是协议首字母。
    static func fourteenPair(
        _ pair: String, badge: String? = nil, symbol: String? = nil
    ) -> KeySpec {
        let upper = pair.uppercased()
        let lower = pair.lowercased()
        let head = badge ?? symbol
        let label = head.map { "\($0)\n\(upper)" } ?? upper
        let scales: [CGFloat] = head == nil ? [1] : [0.62, 1]
        let kv = lower.unicodeScalars.first.map { OpiKey.printable($0) } ?? 0
        var items: [KeyPopupItem] = []
        if let head {
            items = [
                // 大写项直接原样上屏：显示 `QW` 就上屏 `QW`。
                KeyPopupItem(upper, direct: true),
                KeyPopupItem(head, direct: true),
                KeyPopupItem(lower, value: String(lower.prefix(1))),
            ]
        }
        return KeySpec(
            label, keyval: kv, fallback: .text(pair),
            fontSize: 22, lineScales: scales,
            popupItems: items, popupDefaultIndex: items.isEmpty ? 0 : 1
        )
    }
}

/// 五笔码串 → 字根组合（空格分隔；长按选根优先）；未知字符原样保留（Android `wubiRootsText` 同款）。
func wubiRootsText(_ code: String, rootOverrides: [Int: String] = [:]) -> String {
    code.enumerated().map { index, ch in
        if let chosen = rootOverrides[index], ModeKeyTables.wubiAllRoots(for: ch).contains(chosen) {
            return chosen
        }
        return ModeKeyTables.wubiMainRoot(for: ch) ?? String(ch)
    }.joined(separator: " ")
}
