// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 键盘扩展的传输设备名规则（从 KeyboardClipboard 拆出守 500 行）：
// 只允许中文、英文字母、数字、短横线（- －）和下划线（_ ＿）；系统默认名先清洗。

import Foundation
import UIKit

func opiKeyboardValidDeviceName(_ text: String) -> Bool {
    if text.isEmpty || text.utf8.count > 64 { return false }
    return text.unicodeScalars.allSatisfy { scalar in
        let v = scalar.value
        return (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
            || v == 0x2D || v == 0xFF0D || v == 0x5F || v == 0xFF3F
            || (v >= 0x3400 && v <= 0x4DBF) || (v >= 0x4E00 && v <= 0x9FFF)
            || (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x20000 && v <= 0x2FA1F)
    }
}

func opiKeyboardDeviceNameError(_ text: String) -> String? {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return nil }
    if t.utf8.count > 64 { return "Up to 64 bytes (about 21 Chinese characters)" }
    if !opiKeyboardValidDeviceName(t) {
        return "Use only Chinese characters, ASCII letters, digits, hyphens (-) and underscores (_); spaces and other symbols are not allowed"
    }
    return nil
}

private func opiKeyboardSanitizeDeviceName(_ raw: String) -> String {
    var out = ""
    var bytes = 0
    for scalar in raw.unicodeScalars {
        let v = scalar.value
        let allowed = (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
            || v == 0x2D || v == 0xFF0D || v == 0x5F || v == 0xFF3F
            || (v >= 0x3400 && v <= 0x4DBF) || (v >= 0x4E00 && v <= 0x9FFF)
            || (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x20000 && v <= 0x2FA1F)
        if !allowed { continue }
        let n = String(scalar).utf8.count
        if bytes + n > 64 { break }
        out.unicodeScalars.append(scalar)
        bytes += n
    }
    return out
}

func opiKeyboardLocalDeviceName() -> String {
    let custom = (UserDefaults.standard.string(forKey: "DeviceName") ?? "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if opiKeyboardValidDeviceName(custom) { return custom }
    let clean = opiKeyboardSanitizeDeviceName(UIDevice.current.name)
    return clean.isEmpty ? "iPhone" : clean
}
