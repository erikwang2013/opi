// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 已由 Apple CI 编译 · 从未上机运行
//
// OpiSettingsDicts.swift —— 设置窗的词库 / 五笔 / 关于页。

import AppKit
import UniformTypeIdentifiers

extension OpiSettingsWindow {

    // ---------- 词库 ----------

    func buildDicts() {
        setPageHeight(900)
        label("Dictionaries", y: 8, size: 18, bold: true)
        note("Imported TSV files are copied to ~/Library/Application Support/opi/dicts/ and loaded on restart; disabling affects only the engine's in-memory layer and keeps the file. Bundled system dictionaries (luna/trad/stroke) cannot be toggled off; wubi86 uses a separate table loader and is not in this list.",
             y: 34, height: 40)

        button("Import dictionaries…", x: contentWidth - 130, y: 4, w: 120,
               action: #selector(importDict))

        dictEntries = OpiEngine.shared.dictList()
        var cursor: CGFloat = 86
        if dictEntries.isEmpty {
            label("Dictionary information unavailable (engine not loaded?)", y: cursor, size: 12,
                  color: .secondaryLabelColor)
            cursor += 30
        } else {
            for (i, entry) in dictEntries.prefix(12).enumerated() {
                let y = 82 + CGFloat(i) * 34
                label("\(entry.name)  ·  \(entry.count) " + OpiText.t("entries"),
                      x: 0, y: y + 4, w: 300, size: 12)
                if entry.system {
                    label(entry.enabled ? "Bundled" : "Not loaded", x: 310, y: y + 4, w: 70,
                          size: 11, color: .secondaryLabelColor)
                } else {
                    let on = checkbox("Enable", x: 310, y: y, on: entry.enabled,
                                      action: #selector(dictToggle(_:)), tag: i)
                    on.frame.size.width = 70
                    button("Delete", x: 400, y: y - 2, w: 70,
                           action: #selector(dictRemove(_:)), tag: i)
                }
            }
            if dictEntries.count > 12 {
                label("……" + OpiText.t("remaining") + " \(dictEntries.count - 12) "
                      + OpiText.t("entries not shown"), y: 78 + 12 * 34,
                      size: 11, color: .secondaryLabelColor)
            }
            cursor = 82 + CGFloat(min(dictEntries.count, 12)) * 34 + 24
        }

        // ---- 用户词 ----
        label("User words", x: 0, y: cursor, size: 14, bold: true)
        cursor += 30
        note("The engine's user-word list (produced by learning from selections). Export/import uses the engine's native JSON; this layer never parses or rewrites it.",
             y: cursor, height: 34)
        cursor += 42
        button("Export user words…", x: 0, y: cursor, w: 130, action: #selector(exportUserWords))
        button("Import user words…", x: 140, y: cursor, w: 130, action: #selector(importUserWords))
        button("Clear user words…", x: 280, y: cursor, w: 130, action: #selector(clearUserWords))
        cursor += 42

        label("Delete a single word", x: 0, y: cursor + 4, w: 90, size: 12)
        let field = NSTextField(frame: NSRect(x: 96, y: cursor, width: 220, height: 26))
        field.placeholderString = OpiText.t("Enter a word to delete")
        host?.addSubview(field)
        userWordField = field
        button("Delete", x: 326, y: cursor - 1, w: 70,
               action: #selector(removeUserWordClicked))
        note("Only entries in the user-word list are deleted; system and imported dictionaries are unaffected.",
             y: cursor + 34, height: 20)
    }

    @objc func importDict() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = true
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        picker.title = OpiText.t("Choose dictionary TSV (word<TAB>pinyin<TAB>frequency)")
        if let tsv = UTType(filenameExtension: "tsv") { picker.allowedContentTypes = [tsv] }
        guard picker.runModal() == .OK, let src = picker.url else { return }

        let fm = FileManager.default
        let dir = OpiEngine.dictsDirectory
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true,
                                   attributes: nil)
        } catch {
            alert("Cannot create dictionary directory", info: error.localizedDescription)
            return
        }

        let stem = src.deletingPathExtension().lastPathComponent
        // 落盘名固定 `.tsv`：`loadImportedDicts` 按小写扩展名重放，删除也按
        // `<name>.tsv` 找文件 —— 保留原大小写会让「删除后重启又回来」。
        var dst = dir.appendingPathComponent("\(stem).tsv")
        var copied = false
        if src.standardizedFileURL.path != dst.standardizedFileURL.path {
            var n = 2
            while fm.fileExists(atPath: dst.path) {
                dst = dir.appendingPathComponent("\(stem)-\(n).tsv")
                n += 1
            }
            do {
                try fm.copyItem(at: src, to: dst)
                copied = true
            } catch {
                alert("Import failed (copying file)", info: error.localizedDescription)
                return
            }
        }

        let count = OpiEngine.shared.importDict(path: dst.path)
        guard count >= 0 else {
            if copied { try? fm.removeItem(at: dst) }
            alert("Import failed", info: "The file cannot be read or has no valid rows (UTF-8 TSV, three columns: word<TAB>pinyin<TAB>frequency).")
            return
        }
        rebuildPage()
        alert(String(format: OpiText.t("Imported %@"), dst.deletingPathExtension().lastPathComponent),
              info: "\(count) " + OpiText.t("entries"))
    }

    @objc func dictToggle(_ sender: NSButton) {
        guard dictEntries.indices.contains(sender.tag) else { return }
        let entry = dictEntries[sender.tag]
        // 名字含逗号写不进 Linux 同名的逗号分隔名单 —— 拒绝 + 说明，别静默失效。
        guard !entry.name.contains(",") else {
            alert("This name cannot be toggled", info: "Dictionary names containing commas cannot be expressed in the disabled list.")
            rebuildPage()
            return
        }
        guard OpiEngine.shared.setDictEnabled(entry.name, sender.state == .on) else {
            alert("Engine rejected the toggle",
                  info: String(format: OpiText.t("System dictionary or unknown name: %@"), entry.name))
            rebuildPage()
            return
        }
        persistDisabled()
        rebuildPage()
    }

    @objc func dictRemove(_ sender: NSButton) {
        guard dictEntries.indices.contains(sender.tag) else { return }
        let entry = dictEntries[sender.tag]
        guard !entry.system else { return }
        let confirm = NSAlert()
        confirm.messageText = String(format: OpiText.t("Delete dictionary “%@”?"), entry.name)
        confirm.informativeText = String(
            format: OpiText.t("This also deletes %@ and cannot be undone."),
            "\(OpiEngine.dictsDirectory.path)/\(entry.name).tsv"
        )
        confirm.addButton(withTitle: OpiText.t("Delete"))
        confirm.addButton(withTitle: OpiText.t("Cancel"))
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        let file = OpiEngine.dictsDirectory.appendingPathComponent("\(entry.name).tsv")
        let fm = FileManager.default
        if fm.fileExists(atPath: file.path) {
            do {
                try fm.removeItem(at: file)
            } catch {
                alert("Cannot delete file", info: error.localizedDescription)
                return
            }
        }
        if !OpiEngine.shared.removeDict(entry.name) {
            NSLog("opi: the engine did not remove dictionary %@ (file deleted; it will not load after restart)", entry.name)
        }
        persistDisabled()
        rebuildPage()
    }

    func persistDisabled() {
        let disabled = OpiEngine.shared.dictList()
            .filter { !$0.system && !$0.enabled }
            .map { $0.name }
        OpiSettingsStore.setDisabledDicts(Set(disabled))
    }

    // ---------- 用户词 ----------

    @objc func exportUserWords() {
        let json = OpiEngine.shared.exportUserWords()
        guard !json.isEmpty else {
            alert("No user words to export", info: "The engine returned an empty string (dictionary not loaded or user-word list empty).")
            return
        }
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.json]
        picker.nameFieldStringValue = "opi-user-words.json"
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            try json.write(to: url, atomically: true, encoding: .utf8)
            alert("User words exported", info: url.path)
        } catch {
            alert("Export failed", info: error.localizedDescription)
        }
    }

    @objc func importUserWords() {
        let picker = NSOpenPanel()
        picker.canChooseFiles = true
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        picker.allowedContentTypes = [.json]
        picker.title = OpiText.t("Choose user-word JSON")
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let json = try String(contentsOf: url, encoding: .utf8)
            let count = OpiEngine.shared.importUserWords(json: json)
            guard count >= 0 else {
                alert("Import failed", info: "Engine rejected it: invalid JSON / version mismatch / list too large / not loaded.")
                return
            }
            OpiEngine.shared.markUserWordsDirty() // 导入结果也要进自动落盘
            alert("User words imported", info: "\(count) " + OpiText.t("entries"))
        } catch {
            alert("Cannot read file", info: error.localizedDescription)
        }
    }

    @objc func clearUserWords() {
        let confirm = NSAlert()
        confirm.messageText = OpiText.t("Clear user words?")
        confirm.informativeText = OpiText.t("All learned user words will be deleted; system and imported dictionaries are unaffected.")
        confirm.addButton(withTitle: OpiText.t("Clear"))
        confirm.addButton(withTitle: OpiText.t("Cancel"))
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        // 文件删除与内存清空必须串行（内部先取消待落盘），否则防抖保存会把旧词写回。
        if OpiEngine.clearUserWordsAndFile() {
            alert("User words cleared")
        } else {
            alert("Memory cleared, but the user-word file could not be deleted", info: "Old words may return after restart; check file permissions.")
        }
    }

    @objc func removeUserWordClicked() {
        let text = userWordField?.stringValue
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else {
            alert("Enter a word to delete")
            return
        }
        OpiEngine.shared.removeUserWord(text)
        OpiEngine.shared.markUserWordsDirty() // 删除也要落盘
        userWordField?.stringValue = ""
        alert("Deletion requested",
              info: String(format: OpiText.t("If “%@” was in the user-word list, it has been removed."), text))
    }

    // ---------- 五笔 ----------

    func buildWubi() {
        setPageHeight(520)
        let engine = OpiEngine.shared
        let loaded = engine.wubiLoaded
        label("Wubi", y: 8, size: 18, bold: true)
        if loaded {
            note("The wubi86 table is loaded. These controls match Linux by name and meaning; changes apply immediately (the engine clamps out-of-range values without clearing the buffer).",
                 y: 34, height: 34)
        } else {
            note("The wubi86 table is not loaded: the Wubi scheme will produce no candidates. Put wubi86.opid in Resources/dicts/ or ~/Library/Application Support/opi/ and restart. The values below can still be saved.",
                 y: 34, color: .systemOrange, height: 40)
        }

        let style = loaded ? engine.wubiStyle() : OpiSettingsStore.int("WubiStyle", default: 0)
        label("Style", x: 0, y: 92, w: 90, size: 12)
        popup(["Wubi only", "Wubi + Pinyin mixed"], x: 96, y: 87, w: 170,
              selected: style, action: #selector(wubiStyleChanged(_:)))

        let mixed = loaded ? engine.wubiMixedEntry()
            : OpiSettingsStore.int("WubiMixedEntry", default: 0)
        label("Mixing mode", x: 300, y: 92, w: 80, size: 12)
        popup(["Direct letters", "z key"], x: 386, y: 87, w: 130,
              selected: mixed, action: #selector(wubiMixedChanged(_:)))

        let limit = loaded ? engine.wubiCandidateLimit()
            : max(3, min(9, OpiSettingsStore.int("WubiCandidateLimit", default: 5)))
        label("Candidate count", x: 0, y: 136, w: 90, size: 12)
        popup((3...9).map { String($0) }, x: 96, y: 131, w: 90,
              selected: max(0, min(6, limit - 3)),
              action: #selector(wubiLimitChanged(_:)))

        let ret = loaded ? engine.wubiReturnStyle()
            : OpiSettingsStore.int("WubiReturn", default: 0)
        label("Return key", x: 300, y: 136, w: 80, size: 12)
        popup(["Clear buffer", "Commit raw input"], x: 386, y: 131, w: 130,
              selected: ret == 0 ? 0 : 1, action: #selector(wubiReturnChanged(_:)))

        let auto = loaded ? engine.wubiAutoCommit()
            : OpiSettingsStore.bool("WubiAutoCommit", default: true)
        checkbox("Auto-commit a unique candidate", y: 176, on: auto,
                 action: #selector(wubiAutoChanged(_:)))
        note("Auto-commit is on by default; when off, even a unique candidate stays in the bar. The return-key behavior applies only to non-empty Wubi buffers.",
             y: 206, height: 34)

        button("Switch to Wubi", y: 254, w: 130, action: #selector(useWubi))
        note("The Wubi scheme shares one engine instance with Pinyin/Stroke; switching schemes clears the current buffer (engine contract).",
             y: 290, height: 20)
    }

    @objc func wubiStyleChanged(_ sender: NSPopUpButton) {
        let v = sender.indexOfSelectedItem == 1 ? 1 : 0
        OpiEngine.shared.setWubiStyle(v)
        OpiSettingsStore.set("WubiStyle", v)
    }

    @objc func wubiMixedChanged(_ sender: NSPopUpButton) {
        let v = sender.indexOfSelectedItem == 1 ? 1 : 0
        OpiEngine.shared.setWubiMixedEntry(v)
        OpiSettingsStore.set("WubiMixedEntry", v)
    }

    @objc func wubiLimitChanged(_ sender: NSPopUpButton) {
        let v = max(3, min(9, sender.indexOfSelectedItem + 3))
        OpiEngine.shared.setWubiCandidateLimit(v)
        OpiSettingsStore.set("WubiCandidateLimit", v)
    }

    @objc func wubiReturnChanged(_ sender: NSPopUpButton) {
        let v = sender.indexOfSelectedItem == 1 ? 1 : 0
        OpiEngine.shared.setWubiReturnStyle(v)
        OpiSettingsStore.set("WubiReturn", v)
    }

    @objc func wubiAutoChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setWubiAutoCommit(on)
        OpiSettingsStore.set("WubiAutoCommit", on)
    }

    @objc func useWubi() {
        guard OpiEngine.shared.isSchemeAvailable(.wubi) else {
            alert("Wubi table not loaded", info: "Put wubi86.opid in Resources/dicts/ or ~/Library/Application Support/opi/.")
            return
        }
        OpiSettingsStore.applyScheme(.wubi)
        OpiClientHub.shared.refreshState()
        alert("Switched to Wubi")
    }

    // ---------- 关于 ----------

    func buildAbout() {
        setPageHeight(610)
        aboutUpdateLabel = nil
        aboutDownloadButton = nil
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
        label("OPI input method", y: 8, size: 20, bold: true)
        label("macOS · InputMethodKit", y: 40, size: 13)
        label("Version \(version)", y: 66, size: 12, color: .secondaryLabelColor)
        // 窗口里的项目宠物（与状态栏 LOGO、菜单「关于」同一份资源）。
        if let url = Bundle.main.url(forResource: "idle", withExtension: "png",
                                     subdirectory: "pet/stickers"),
           let pet = NSImage(contentsOf: url) {
            let view = NSImageView(frame: NSRect(x: contentWidth - 76, y: 8,
                                                 width: 72, height: 72))
            view.image = pet
            view.imageScaling = .scaleProportionallyUpOrDown
            host?.addSubview(view)
        }

        // 更新检测（2026-10-22）：打开设置自动检测；这里只显示结论并可手动重测。
        aboutUpdateLabel = label(OpiText.t(OpiUpdateChecker.shared.statusText), y: 88, size: 12,
                                 color: .secondaryLabelColor)
        button("Check for updates", x: 0, y: 108, w: 96,
               action: #selector(checkUpdatesManually))
        let download = button("Download latest", x: 104, y: 108, w: 96,
                              action: #selector(openUpdateDownload))
        download.isHidden = OpiUpdateChecker.shared.downloadURL == nil
        aboutDownloadButton = download

        linkLabel("Homepage", url: "https://opi.erik.xyz", y: 150)
        linkLabel("GitHub project", url: "https://github.com/erikwang2013/opi", y: 172)
        linkLabel("Blog", url: "https://erik.xyz", y: 194)
        linkLabel("Privacy policy", url: "https://opi.erik.xyz/privacy/index.html", y: 216)

        label("Draft build: unsigned, not notarized, and not verified on real hardware.", y: 254, size: 12,
              color: .systemOrange)
        note("Linux parity: status bar (logo/language/punctuation/Simplified-Traditional/mode/full-width/on-screen keyboard/symbols/settings), eight settings pages, 12 skins, dark/elder modes, symbols/emoji/kaomoji/stickers, and 26/9/14/stroke custom keyboards.",
             y: 288, height: 40)
        note("Explicitly unavailable: ENPRO (no englishpro control surface on macOS; the status-bar button is disabled); system candidate window skins/font size; with an empty buffer, on-screen-keyboard backspace cannot delete host text. Stickers use the clipboard (PNG+GIF) and never inject ⌘V.",
             y: 338, height: 50)
        note("See macos/README.md for the full gap list and the “most uncertain APIs”.", y: 396, height: 20)

        // 开源致谢（2026-11-02，2026-11-03 折叠）：条目在 Credits.swift；本页按 y
        // 绝对排版，展开时逐条推进光标后把页面高度交回滚动视图。
        var cursor: CGFloat = 440
        button(
            creditsExpanded ? "Hide open-source credits" : "Show open-source credits (Rust/crates, dictionaries, platforms, emoji, speech, LocalSend)",
            x: 0, y: cursor, w: 560, action: #selector(toggleCredits)
        )
        cursor += 30
        if creditsExpanded {
            for section in OpiCredits.sections {
                label(OpiText.t("[") + OpiText.t(section.title) + OpiText.t("]"), y: cursor, size: 12, bold: true)
                cursor += 18
                for item in section.items {
                    let shown = "· " + OpiText.t(item)
                    let height: CGFloat = shown.count > 55 ? 34 : 17
                    note(shown, y: cursor, size: 12, color: .labelColor, height: height)
                    cursor += height + 2
                }
                cursor += 4
            }
        }
        setPageHeight(cursor + 20)
        refreshAboutUpdate()
    }

    @objc func toggleCredits() {
        creditsExpanded.toggle()
        rebuildPage()
    }

    /// 检测结果回来后只改这一行和下载按钮；不在别的页重建控件。
    func refreshAboutUpdate() {
        guard page == .about else { return }
        aboutUpdateLabel?.stringValue = OpiText.t(OpiUpdateChecker.shared.statusText)
        aboutUpdateLabel?.textColor =
            OpiUpdateChecker.shared.downloadURL == nil ? .secondaryLabelColor : .systemOrange
        aboutDownloadButton?.isHidden = OpiUpdateChecker.shared.downloadURL == nil
    }

    @objc func checkUpdatesManually() {
        OpiUpdateChecker.shared.check(manual: true)
    }

    @objc func openUpdateDownload() {
        guard let url = OpiUpdateChecker.shared.downloadURL else { return }
        NSWorkspace.shared.open(url)
    }
}
