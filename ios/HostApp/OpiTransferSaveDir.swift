// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// iOS 接收目录规则（从 OpiTransferService 拆出守 500 行）：
// 沙盒里只能落在 Documents/opi 下，用户可再填一层相对子目录。

import Foundation

func opiTransferSaveSubdir() -> String {
    (UserDefaults.standard.string(forKey: "TransferSaveSubdir") ?? "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

/// nil = 可用。禁止 . / .. 与反斜杠转义。
func opiTransferSaveSubdirError(_ raw: String) -> String? {
    let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return nil }
    if t.count > 80 { return "Subfolder must be at most 80 characters" }
    let norm = t.replacingOccurrences(of: "\\", with: "/")
        .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    if norm.isEmpty { return nil }
    if norm.split(separator: "/").contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) {
        return "Subfolder cannot contain . or .."
    }
    return nil
}

func opiTransferSetSaveSubdir(_ raw: String) -> String? {
    if let error = opiTransferSaveSubdirError(raw) { return error }
    UserDefaults.standard.set(
        raw.trimmingCharacters(in: .whitespacesAndNewlines),
        forKey: "TransferSaveSubdir"
    )
    return nil
}

/// 默认接收：已配对设备发来的传输直接保存到接收目录（UserDefaults 键 `TransferAutoAccept`）。
func opiTransferAutoAccept() -> Bool {
    UserDefaults.standard.bool(forKey: "TransferAutoAccept")
}

func opiTransferSetAutoAccept(_ on: Bool) {
    UserDefaults.standard.set(on, forKey: "TransferAutoAccept")
}

/// 传输总开关（UserDefaults 键 `TransferEnabled`；默认关，与 macOS 一致）。
func opiTransferEnabled() -> Bool {
    UserDefaults.standard.bool(forKey: "TransferEnabled")
}

func opiTransferSetEnabled(_ on: Bool) {
    UserDefaults.standard.set(on, forKey: "TransferEnabled")
}

extension OpiTransferService {
    /// 接受/拒绝后立刻离开待确认态，防止再点一次把进行中的传输判失败。
    func markTransferResponded(id: String, accept: Bool) {
        withLock {
            guard let i = transfersCache.firstIndex(where: { $0.id == id }),
                  transfersCache[i].state == .waiting else { return }
            transfersCache[i].state = accept ? .active : .canceled
            transfersCache[i].message = accept ? "" : "Canceled"
        }
    }

    func rollbackTransferAccept(id: String) {
        withLock {
            guard let i = transfersCache.firstIndex(where: { $0.id == id }),
                  transfersCache[i].state == .active else { return }
            transfersCache[i].state = .waiting
            transfersCache[i].message = "Waiting for confirmation"
        }
    }
}
