// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 宿主 App 的中英语言层。宿主 App 与键盘扩展不共享容器，所以这里按系统语言决定：
// 系统首选语言为中文时显示中文，否则英文。表与键盘端共用 `en-zh.tsv`。

import Foundation

enum HostText {
    private struct Pair {
        let en: String
        let zh: String
    }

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
    private static let isChinese: Bool =
        (Locale.preferredLanguages.first ?? "zh").lowercased().hasPrefix("zh")

    private struct Template {
        let en: String
        let zh: String
        let enParts: [String]
        let zhParts: [String]
    }

    private static let templates: [Template] = pairs.compactMap { pair -> Template? in
        let enParts = pair.en.components(separatedBy: "%s")
        let zhParts = pair.zh.components(separatedBy: "%s")
        guard enParts.count > 1, enParts.count == zhParts.count else { return nil }
        return Template(en: pair.en, zh: pair.zh, enParts: enParts, zhParts: zhParts)
    }.sorted {
        $0.zh.replacingOccurrences(of: "%s", with: "").utf16.count >
            $1.zh.replacingOccurrences(of: "%s", with: "").utf16.count
    }

    private static func capture(_ parts: [String], _ text: String) -> [String]? {
        if parts.count == 1 { return text == parts[0] ? [] : nil }
        guard text.hasPrefix(parts[0]) else { return nil }
        var rest = text.dropFirst(parts[0].count)
        var caps: [String] = []
        for i in 1..<parts.count {
            let part = parts[i]
            if i == parts.count - 1 {
                guard rest.hasSuffix(part) else { return nil }
                let body = rest.dropLast(part.count)
                caps.append(String(body))
                rest = rest[body.endIndex...]
            } else {
                guard let r = rest.range(of: part) else { return nil }
                caps.append(String(rest[..<r.lowerBound]))
                rest = rest[r.upperBound...]
            }
        }
        return caps
    }

    private static func fill(_ template: String, _ caps: [String]) -> String {
        var out = template
        for cap in caps {
            guard let r = out.range(of: "%s") else { break }
            out.replaceSubrange(r, with: cap)
        }
        return out
    }

    static func t(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        if isChinese {
            if let hit = enToZh[text] { return hit }
            for tpl in templates {
                if let caps = capture(tpl.enParts, text) { return fill(tpl.zh, caps) }
            }
            for pair in enPrefixes where text.hasPrefix(pair.en) {
                return pair.zh + String(text.dropFirst(pair.en.count))
            }
            return text
        }
        if let hit = zhToEn[text] { return hit }
        for tpl in templates {
            if let caps = capture(tpl.zhParts, text) { return fill(tpl.en, caps) }
        }
        for pair in zhPrefixes where text.hasPrefix(pair.zh) {
            return pair.en + String(text.dropFirst(pair.zh.count))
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
