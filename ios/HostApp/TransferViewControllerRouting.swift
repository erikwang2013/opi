// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 传输页的 UI 小助手（从 TransferViewController.swift 拆出守 500 行）：
// 输入框聚焦时跳过整页重建、以及文件选择器。

import UIKit
import UniformTypeIdentifiers

extension TransferViewController {
    /// 任一词输入框正在编辑（含字段编辑器 NSTextView）→ onChange 触发的重建跳过，保留输入与焦点。
    func hasActiveTextInput() -> Bool {
        func scan(_ v: UIView) -> Bool {
            if let field = v as? UITextField, field.isFirstResponder { return true }
            if let text = v as? UITextView, text.isFirstResponder { return true }
            return v.subviews.contains(where: scan)
        }
        return scan(view)
    }

    func showPicker(_ kind: PickerKind) {
        guard selectedPeerId != nil else {
            alert("Select a paired online device first")
            return
        }
        let types: [UTType]
        switch kind {
        case .files: types = [.item]
        case .folder: types = [.folder]
        case .media: types = [.image, .movie, .audio]
        }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: types, asCopy: false)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        guard !urls.isEmpty, let peerId = selectedPeerId else { return }
        if let error = service.sendFiles(urls, to: peerId) {
            alert(error)
        }
        reload()
    }
}
