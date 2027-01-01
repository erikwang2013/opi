// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · macOS 上未运行 · 本机仅做 `swiftc -frontend -parse`
//
// OpiSettingsPhrases.swift —— 设置窗「高级」页：自定义短语（中文/英文两套，2026-10-24）。
//
// 两套在页内切换，文件、开关、引擎表完全独立。
// 数据流与 Android 设置页同一条：**先写宿主文件 → 再改 UI → 再推引擎**。
// 写盘失败 = 什么都没变；推引擎失败只提示（文件是唯一真源，进程重启会重推）。
// 设置窗与输入法在同一个 IMK 进程里，所以这里 push 后下一次按键就能看到短语，
// 不需要重启输入法。

import AppKit
import UniformTypeIdentifiers

extension OpiSettingsWindow {

    // ---------- 高级 ----------

    func buildAdvanced() {
        let kind = phraseKind
        // 打开/重建本页时从磁盘读一次并重推引擎（设置页即「重载」入口）。
        let state = OpiCustomPhraseStore.shared.loadAndPush(kind)
        phraseState = state
        let phrases = state.phrases
        let pageCount = OpiCustomPhraseCodec.pageCount(phrases.count)
        let page = OpiCustomPhraseCodec.clampPage(phrasePage, total: phrases.count)
        phrasePage = page

        label("Advanced", y: 8, size: 18, bold: true)
        let lang = kind == .chinese ? "Chinese" : "English"
        let hint = kind == .chinese
            ? "Chinese phrases match only on Chinese keyboards (Pinyin/9-key/14-key)"
            : "English phrases match only on English keyboards"
        note(OpiText.t("Custom phrases: after you type the full shortcut, the phrase is ranked first; changes on this page apply immediately.")
             + OpiText.t(hint) + OpiText.t("; file: ") + kind.displayPath + OpiText.t("."),
             y: 34, height: 34)
        label("Custom phrases", y: 72, size: 14, bold: true)
        popup(["Chinese", "English"], x: 120, y: 67, w: 110,
              selected: kind.rawValue,
              action: #selector(phraseKindChanged(_:)))

        checkbox(String(format: OpiText.t("Enable %@ custom phrases"), OpiText.t(lang)),
                 y: 98, on: state.enabled, action: #selector(phraseEnabledChanged(_:)))

        label(String(format: OpiText.t("%d entries"), phrases.count),
              x: 0, y: 128, w: 140, size: 13)
        if phrases.count >= OpiCustomPhraseCodec.maxPhrases {
            label(String(format: OpiText.t("Limit reached (maximum %d entries)"),
                         OpiCustomPhraseCodec.maxPhrases),
                  x: 150, y: 128, w: 300, size: 12, color: .systemOrange)
        }
        let add = button("Add", x: contentWidth - 70, y: 122, w: 70,
                         action: #selector(addPhrase))
        add.isEnabled = phrases.count < OpiCustomPhraseCodec.maxPhrases

        var cursor: CGFloat = 162
        if phrases.isEmpty {
            label("No phrases yet. Click Add in the top-right corner, or import from below.", y: cursor,
                  size: 12, color: .secondaryLabelColor)
            cursor += 36
        } else {
            for (offset, phrase) in OpiCustomPhraseCodec.pageSlice(phrases, page: page).enumerated() {
                let y = cursor + CGFloat(offset) * 30
                label(phrase.trigger, x: 0, y: y + 4, w: 100, size: 12, bold: true)
                let text = label(phrase.text, x: 110, y: y + 4,
                                 w: contentWidth - 110 - 170, size: 12)
                text.toolTip = phrase.text
                let row = page * OpiCustomPhraseCodec.pageSize + offset
                button("Edit", x: contentWidth - 158, y: y - 4, w: 72,
                       action: #selector(editPhrase(_:)), tag: row)
                button("Delete", x: contentWidth - 80, y: y - 4, w: 72,
                       action: #selector(deletePhrase(_:)), tag: row)
            }
            cursor += CGFloat(min(phrases.count - page * OpiCustomPhraseCodec.pageSize,
                                  OpiCustomPhraseCodec.pageSize)) * 30 + 10
            let prev = button("‹ Previous", x: 0, y: cursor, w: 90,
                              action: #selector(phrasePrevPage))
            prev.isEnabled = page > 0
            label(String(format: OpiText.t("Page %d of %d"), page + 1, pageCount),
                  x: 100, y: cursor + 5, w: 140, size: 12, color: .secondaryLabelColor)
            let next = button("Next ›", x: 250, y: cursor, w: 90,
                              action: #selector(phraseNextPage))
            next.isEnabled = page < pageCount - 1
            cursor += 46
        }

        label("Import & export", y: cursor, size: 14, bold: true)
        cursor += 26
        note("Import supports JSON / TSV / CSV / shortcut=phrase / shortcut space phrase; duplicate shortcuts use the newly imported value, and one invalid entry rejects the whole import.",
             y: cursor, height: 34)
        cursor += 42
        button("Import…", x: 0, y: cursor, w: 110, action: #selector(importPhrases))
        popup(["JSON", "TSV", "CSV", "shortcut=phrase"], x: 140, y: cursor - 3, w: 120,
              selected: phraseExportFormat,
              action: #selector(phraseExportFormatChanged(_:)))
        button("Export…", x: 272, y: cursor, w: 110, action: #selector(exportPhrases))
        cursor += 40
        note("JSON carries version 1 and can be re-imported as-is; line-based formats do not preserve newlines inside phrases.",
             y: cursor, height: 20)

        setPageHeight(cursor + 40)
    }

    // ---------- 短语页动作 ----------

    @objc func phraseKindChanged(_ sender: NSPopUpButton) {
        phraseKind = OpiCustomPhraseKind(rawValue: sender.indexOfSelectedItem) ?? .chinese
        phrasePage = 0
        rebuildPage()
    }

    @objc func phraseEnabledChanged(_ sender: NSButton) {
        applyPhraseState(OpiCustomPhraseState(enabled: sender.state == .on,
                                              phrases: phraseState.phrases),
                         kind: phraseKind)
    }

    /// 一次变更的唯一落点：先存盘 → 改内存/UI → 推引擎。返回 nil = 已保存。
    @discardableResult
    private func applyPhraseState(_ state: OpiCustomPhraseState,
                                  kind: OpiCustomPhraseKind) -> String? {
        if let error = OpiCustomPhraseStore.shared.save(state, kind: kind) {
            alert("Save failed", info: error)
            rebuildPage()
            return error
        }
        phraseState = state
        phrasePage = OpiCustomPhraseCodec.clampPage(phrasePage, total: state.phrases.count)
        if let error = OpiCustomPhraseStore.shared.push(state, kind: kind) {
            alert("Saved, but the engine rejected it", info: error)
        }
        rebuildPage()
        return nil
    }

    @objc func addPhrase() {
        guard phraseState.phrases.count < OpiCustomPhraseCodec.maxPhrases else {
            alert(String(format: OpiText.t("Limit reached (maximum %d entries)"),
                          OpiCustomPhraseCodec.maxPhrases))
            return
        }
        guard let phrase = promptPhrase(title: "Add phrase", initial: nil,
                                        existing: phraseState.phrases) else { return }
        applyPhraseState(OpiCustomPhraseState(enabled: phraseState.enabled,
                                              phrases: phraseState.phrases + [phrase]),
                         kind: phraseKind)
    }

    @objc func editPhrase(_ sender: NSButton) {
        guard phraseState.phrases.indices.contains(sender.tag) else { return }
        var others = phraseState.phrases
        others.remove(at: sender.tag)
        guard let phrase = promptPhrase(title: "Edit phrase",
                                        initial: phraseState.phrases[sender.tag],
                                        existing: others) else { return }
        var next = phraseState.phrases
        next[sender.tag] = phrase
        applyPhraseState(OpiCustomPhraseState(enabled: phraseState.enabled, phrases: next),
                         kind: phraseKind)
    }

    @objc func deletePhrase(_ sender: NSButton) {
        guard phraseState.phrases.indices.contains(sender.tag) else { return }
        let phrase = phraseState.phrases[sender.tag]
        let confirm = NSAlert()
        confirm.messageText = String(format: OpiText.t("Delete phrase “%@”?"), phrase.trigger)
        confirm.informativeText = OpiText.t("Only this entry will be deleted and cannot be restored.")
        confirm.addButton(withTitle: OpiText.t("Delete"))
        confirm.addButton(withTitle: OpiText.t("Cancel"))
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        var next = phraseState.phrases
        next.remove(at: sender.tag)
        applyPhraseState(OpiCustomPhraseState(enabled: phraseState.enabled, phrases: next),
                         kind: phraseKind)
    }

    @objc func phrasePrevPage() {
        phrasePage = max(0, phrasePage - 1)
        rebuildPage()
    }

    @objc func phraseNextPage() {
        phrasePage += 1
        rebuildPage()
    }

    @objc func phraseExportFormatChanged(_ sender: NSPopUpButton) {
        phraseExportFormat = max(0, min(3, sender.indexOfSelectedItem))
    }

    /// 新增/编辑弹窗。校验与导入共用 Codec 的规则；重复字母（大小写不敏感）在这里挡。
    private func promptPhrase(title: String, initial: OpiCustomPhrase?,
                              existing: [OpiCustomPhrase]) -> OpiCustomPhrase? {
        var trigger = initial?.trigger ?? ""
        var text = initial?.text ?? ""
        while true {
            let alertPanel = NSAlert()
            alertPanel.messageText = OpiText.t(title)
            alertPanel.informativeText = OpiText.t("The shortcut must contain English letters only (case-insensitive); the phrase appears after you type the full shortcut.")
            alertPanel.addButton(withTitle: OpiText.t("Save"))
            alertPanel.addButton(withTitle: OpiText.t("Cancel"))
            let box = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 56))
            let triggerField = NSTextField(frame: NSRect(x: 0, y: 30, width: 280, height: 24))
            triggerField.placeholderString = String(
                format: OpiText.t("Shortcut (a–z, up to %d letters)"), OpiCustomPhraseCodec.maxTriggerLength
            )
            triggerField.stringValue = trigger
            let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
            textField.placeholderString = OpiText.t("Phrase")
            textField.stringValue = text
            box.addSubview(triggerField)
            box.addSubview(textField)
            alertPanel.accessoryView = box
            guard alertPanel.runModal() == .alertFirstButtonReturn else { return nil }

            trigger = triggerField.stringValue.trimmingCharacters(in: .whitespaces)
            text = textField.stringValue.trimmingCharacters(in: .whitespaces)
            if trigger.isEmpty {
                alert("Shortcut cannot be empty")
            } else if !OpiCustomPhraseCodec.validTrigger(trigger) {
                alert("Shortcut must contain English letters only (a–z)")
            } else if trigger.count > OpiCustomPhraseCodec.maxTriggerLength {
                alert(String(format: OpiText.t("Shortcut can contain at most %d letters"),
                             OpiCustomPhraseCodec.maxTriggerLength))
            } else if text.isEmpty {
                alert("Phrase cannot be empty")
            } else if existing.contains(where: { $0.trigger == trigger.lowercased() }) {
                alert(String(format: OpiText.t("The shortcut “%@” is already used by another phrase"),
                             trigger.lowercased()))
            } else {
                return OpiCustomPhrase(trigger: trigger.lowercased(), text: text)
            }
        }
    }

    // ---------- 导入 / 导出 ----------

    @objc func importPhrases() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = true
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        picker.title = OpiText.t("Choose phrase file (JSON / TSV / CSV / shortcut=phrase)")
        guard picker.runModal() == .OK, let url = picker.url else { return }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            alert("Cannot read file", info: error.localizedDescription)
            return
        }
        guard data.count <= OpiCustomPhraseCodec.maxImportBytes else {
            alert("Import failed", info: "File exceeds 1 MB")
            return
        }
        guard let raw = String(data: data, encoding: .utf8) else {
            alert("Import failed", info: "File is not UTF-8 text")
            return
        }

        switch OpiCustomPhraseCodec.decode(raw) {
        case let .invalid(reason):
            alert("Import failed", info: reason)
        case let .ok(imported, _):
            let merged = OpiCustomPhraseCodec.merge(existing: phraseState.phrases,
                                                    imported: imported)
            guard merged.phrases.count <= OpiCustomPhraseCodec.maxPhrases else {
                alert("Import failed",
                      info: String(format: OpiText.t("Merged result exceeds the limit (maximum %d entries, currently %d)"),
                                   OpiCustomPhraseCodec.maxPhrases, merged.phrases.count))
                return
            }
            let state = OpiCustomPhraseState(enabled: phraseState.enabled,
                                             phrases: merged.phrases)
            guard applyPhraseState(state, kind: phraseKind) == nil else { return }
            alert("Import complete",
                  info: String(format: OpiText.t("%d added, %d updated"),
                               merged.added, merged.updated))
        }
    }

    @objc func exportPhrases() {
        let format = max(0, min(3, phraseExportFormat))
        let extensions = ["json", "tsv", "csv", "txt"]
        let base = phraseKind == .chinese ? "opi-custom-phrases" : "opi-custom-phrases-en"
        let picker = NSSavePanel()
        picker.nameFieldStringValue = "\(base).\(extensions[format])"
        if let type = UTType(filenameExtension: extensions[format]) {
            picker.allowedContentTypes = [type]
        }
        guard picker.runModal() == .OK, let url = picker.url else { return }

        let text: String
        switch format {
        case 0: text = OpiCustomPhraseCodec.canonicalJSON(phraseState.phrases)
        case 1: text = OpiCustomPhraseCodec.tsv(phraseState.phrases)
        case 2: text = OpiCustomPhraseCodec.csv(phraseState.phrases)
        default: text = OpiCustomPhraseCodec.equalsText(phraseState.phrases)
        }
        do {
            try Data(text.utf8).write(to: url, options: [.atomic])
            alert("Exported", info: url.path)
        } catch {
            alert("Export failed", info: error.localizedDescription)
        }
    }
}
