// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页的中英语言层（2026-11-02）。只翻译设置窗里的页面，菜单与键面保持原样。
//
// 翻译表 `shared/i18n/en-zh.tsv`（英文键 <TAB> 中文）由打包脚本放进 Resources；
// 双向查表：英文界面把旧中文串/数据值译成英文，中文界面把英文键译回中文。

import Foundation

enum OpiText {
    static let languageKey = "OpiUiLanguage"

    private struct Pair {
        let en: String
        let zh: String
    }

    /// 进程启动时定一次：切换后当前会话保持原语言，重启才换（与弹窗承诺一致）。
    static let isEnglish: Bool = UserDefaults.standard.string(forKey: languageKey) == "en"

    private static let pairs: [Pair] = load()
    private static let zhToEn: [String: String] = pairs.reduce(into: [:]) { $0[$1.zh] = $1.en }
    private static let enToZh: [String: String] = pairs.reduce(into: [String: String]()) { acc, pair in
        if acc[pair.en] == nil && hasAsciiLetter(pair.en) { acc[pair.en] = pair.zh }
    }
    private static let zhPrefixes: [Pair] = pairs
        .filter { $0.zh.utf16.count >= 2 }
        .sorted { $0.zh.utf16.count > $1.zh.utf16.count }
    private static let enPrefixes: [Pair] = pairs
        .filter { $0.en.utf16.count >= 2 && hasAsciiLetter($0.en) }
        .sorted { $0.en.utf16.count > $1.en.utf16.count }

    static func t(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        if isEnglish {
            if let hit = zhToEn[text] { return hit }
            for pair in zhPrefixes where text.hasPrefix(pair.zh) {
                return pair.en + String(text.dropFirst(pair.zh.count))
            }
            return text
        }
        if let hit = enToZh[text] { return hit }
        for pair in enPrefixes where text.hasPrefix(pair.en) {
            return pair.zh + String(text.dropFirst(pair.en.count))
        }
        return text
    }

    private static func hasAsciiLetter(_ s: String) -> Bool {
        s.unicodeScalars.contains { ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) }
    }

    private static func load() -> [Pair] {
        guard let url = Bundle.main.url(forResource: "en-zh", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        var out: [Pair] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("#") { continue }
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let en = String(line[..<tab])
            let zh = String(line[line.index(after: tab)...])
            if !en.isEmpty && !zh.isEmpty { out.append(Pair(en: en, zh: zh)) }
        }
        return out
    }
}
