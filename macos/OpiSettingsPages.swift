// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 已由 Apple CI 编译 · 从未上机运行
//
// OpiSettingsPages.swift —— 设置窗的常用 / 按键 / 外观 / 状态栏 / 符号与表情页。

import AppKit

extension OpiSettingsWindow {

    /// 设置页 popup 的显示顺序（与 `OpiScheme` 的线上编码无关）。
    /// 计算属性：Swift 扩展不能加存储属性。
    static var schemeChoices: [OpiScheme] {
        [.full, .shuangpin, .nine, .fourteen, .stroke, .wubi]
    }

    // ---------- 常用 ----------

    func buildCommon() {
        setPageHeight(560)
        let engine = OpiEngine.shared
        label("Common", y: 8, size: 18, bold: true)
        note("Input preferences: changes apply immediately; saved values are restored from UserDefaults on restart. The Rust engine is the source of truth for defaults, not this page.",
             y: 34)

        checkbox("Learning (remember selected words)", y: 82, on: engine.learnerEnabled(),
                 action: #selector(learnChanged(_:)))
        let punctBox = checkbox("Chinese punctuation (full-width marks)", y: 108,
                                on: engine.chinesePunctEnabled(),
                                action: #selector(punctChanged(_:)))
        punctBox.frame.size.width = 240
        checkbox("Full-width characters", x: 260, y: 108, on: engine.fullwidthState(),
                 action: #selector(fullwidthChanged(_:)))
        checkbox("Fuzzy pinyin", y: 134, on: engine.fuzzyEnabled(),
                 action: #selector(fuzzyMasterChanged(_:)))

        let names = engine.fuzzyPairNames()
        if names.isEmpty {
            note("(fuzzy-pair names unavailable: engine not loaded)", x: 24, y: 164, height: 20)
        } else {
            let mask = Int(engine.fuzzyPairsMask())
            for (i, name) in names.enumerated() {
                let b = checkbox(name, x: 24 + CGFloat(i % 2) * 220,
                                 y: 160 + CGFloat(i / 2) * 26,
                                 on: mask & (1 << i) != 0,
                                 action: #selector(fuzzyPairChanged(_:)), tag: i)
                b.frame.size.width = 200
            }
        }

        let after = 160 + CGFloat(max(1, (names.count + 1) / 2)) * 26 + 6
        checkbox("Abbreviated pinyin", x: 24, y: after, on: engine.jianpinEnabled(),
                 action: #selector(jianpinChanged(_:)))
        checkbox("Typo correction", x: 260, y: after, on: engine.correctionEnabled(),
                 action: #selector(correctionChanged(_:)))
        let assoc = checkbox("Smart association (suggest common continuations after commit; off by default)", y: after + 26,
                             on: OpiSettingsStore.association,
                             action: #selector(associationChanged(_:)))
        assoc.frame.size.width = 360
        let brackets = checkbox("Auto-pair brackets (on by default)", x: 380, y: after + 26,
                                on: OpiSettingsStore.bracketPairing,
                                action: #selector(bracketPairingChanged(_:)))
        brackets.frame.size.width = 320
        brackets.toolTip = OpiText.t("Typing ( inserts ) and leaves the cursor in between; falls back to plain input when the host cannot move the cursor.")

        let schemeY = after + 68
        label("Input scheme", x: 0, y: schemeY, w: 90, size: 12)
        let current = engine.currentScheme()
        let idx = Self.schemeChoices.firstIndex(of: current) ?? 0
        let scheme = popup(Self.schemeChoices.map { $0.title }, x: 96, y: schemeY - 3,
                           w: 150, selected: idx, action: #selector(schemeChanged(_:)))
        for (i, value) in Self.schemeChoices.enumerated() where !engine.isSchemeAvailable(value) {
            scheme.menu?.item(at: i)?.isEnabled = false
            scheme.menu?.item(at: i)?.toolTip =
                OpiText.t(value.title) + " " + OpiText.t("dictionary not loaded")
        }

        label("Shuangpin layout", x: 270, y: schemeY, w: 80, size: 12)
        popup(OpiShuangpinLayout.names, x: 356, y: schemeY - 3, w: 160,
              selected: engine.shuangpinLayout(), action: #selector(layoutChanged(_:)))
        note("9/14-key and stroke are input schemes (not skins); they are disabled here and in the menu when the Wubi table is missing. Per-pair fuzzy pinyin overrides the master switch; selecting none = off.",
             y: schemeY + 38)
    }

    // ---------- 按键 ----------

    func buildKeys() {
        setPageHeight(520)
        label("Keys", y: 8, size: 18, bold: true)
        note("Hardware shortcuts are fixed in InputController.swift (same table as Linux/Windows); this page is read-only.",
             y: 34)
        let rows = [
            "⌃ '        English ⇄ Pinyin",
            "⌃ \\        Pinyin ⇄ symbol mode",
            "⇧ Space   Full width ⇄ half width",
            "⌃ ⇧ F      Simplified ⇄ Traditional",
            "⌃ ⇧ Z      Open symbols panel",
        ]
        for (i, text) in rows.enumerated() {
            label(text, y: 78 + CGFloat(i) * 28, size: 13)
        }

        label("Virtual keyboard", y: 78 + CGFloat(rows.count) * 28 + 24, size: 14, bold: true)
        note("A self-drawn NSPanel; key taps go straight to the engine (no synthetic system key events): no Accessibility permission, no focus stealing, hardware keyboard unaffected.",
             y: 78 + CGFloat(rows.count) * 28 + 50, height: 34)
        button("Open virtual keyboard…", y: 78 + CGFloat(rows.count) * 28 + 90, w: 150,
               action: #selector(openKeyboard))
        note("Layouts: 26 / 9 / 14 / stroke; the 9-key layout includes a 123 number panel. With an empty buffer, ⌫ only deletes the input buffer, never characters in the host document (IMK exposes no delete API).",
             y: 78 + CGFloat(rows.count) * 28 + 128, height: 34)
        note("“Shift tap toggles Chinese/English” (ShiftToggle): wired up (2026-10-28, claims flagsChanged via recognizedEvents); hosts that do not send modifier events (iTerm / VS Code) still need ⌃ '.",
             y: 78 + CGFloat(rows.count) * 28 + 166, height: 40)
    }

    @objc func openKeyboard() {
        OpiKeyboardPanel.shared.show()
    }

    // ---------- 外观 ----------

    func buildAppearance() {
        setPageHeight(560)
        label("Appearance", y: 8, size: 18, bold: true)
        note("11 solid palettes + 19 dynamic illustrations: solids change colors only, dynamic themes change both art and colors. Applies only to OPI-drawn panels (status bar, virtual keyboard, emoji/sticker panels); system candidates and the settings window keep the macOS appearance.",
             y: 34, height: 34)

        label("Skin", y: 84, size: 13)
        let all = OpiSkinChoice.all
        popup(all.map { $0.title }, x: 96, y: 79, w: 180,
              selected: all.firstIndex(of: OpiTheme.currentChoice) ?? 0,
              action: #selector(skinChanged(_:)))
        label(OpiText.t("Current: ") + OpiText.t(OpiTheme.currentChoice.title),
              x: 290, y: 84, w: 160, size: 12, color: .secondaryLabelColor)
        if let scene = OpiTheme.scene, let img = scene.image {
            let iv = NSImageView(frame: NSRect(x: 470, y: 62, width: 220, height: 124))
            iv.image = img
            iv.imageScaling = .scaleProportionallyUpOrDown
            iv.wantsLayer = true
            iv.layer?.cornerRadius = 6
            iv.layer?.masksToBounds = true
            iv.layer?.borderWidth = 1
            iv.layer?.borderColor = NSColor.separatorColor.cgColor
            host?.addSubview(iv)
        }

        let palette = OpiTheme.palette
        let colors = [palette.bg, palette.fg, palette.hover, palette.line, palette.accent]
        let names = ["Background", "Text", "Hover", "Border", "Accent"]
        for (i, color) in colors.enumerated() {
            let box = NSView(frame: NSRect(x: 96 + CGFloat(i) * 44, y: 118, width: 34, height: 34))
            box.wantsLayer = true
            box.layer?.backgroundColor = color.cgColor
            box.layer?.borderColor = NSColor.separatorColor.cgColor
            box.layer?.borderWidth = 1
            box.layer?.cornerRadius = 5
            host?.addSubview(box)
            label(names[i], x: 96 + CGFloat(i) * 44, y: 154, w: 40, size: 10,
                  color: .secondaryLabelColor)
        }

        checkbox("Dark mode (use dark panels when the skin is “Keep”)", y: 194, on: OpiTheme.darkPanels,
                 action: #selector(darkChanged(_:)))
        checkbox("Elder mode (high-contrast monochrome panels, highest priority)", y: 220, on: OpiTheme.elderPanels,
                 action: #selector(elderChanged(_:)))
        note("Dark/Elder are local display modes on macOS (same origin as Android/Harmony); Linux desktop has neither.",
             y: 252, height: 34)
        note("Candidate font size: Linux controls it via classicui Font; macOS IMKCandidates accepts neither font size nor skin settings, so it is marked unavailable.",
             y: 294, height: 40)
        button("Preview in status bar", y: 348, w: 150, action: #selector(previewStatusBar))
        note("You can also cycle skins by clicking the status-bar logo (same as Linux).", y: 382, height: 20)
    }

    @objc func skinChanged(_ sender: NSPopUpButton) {
        let all = OpiSkinChoice.all
        guard all.indices.contains(sender.indexOfSelectedItem) else { return }
        OpiTheme.select(all[sender.indexOfSelectedItem])
        OpiTheme.notifyChanged()
        rebuildPage()
    }

    @objc func darkChanged(_ sender: NSButton) {
        OpiTheme.darkPanels = sender.state == .on
        OpiTheme.notifyChanged()
        rebuildPage()
    }

    @objc func elderChanged(_ sender: NSButton) {
        OpiTheme.elderPanels = sender.state == .on
        OpiTheme.notifyChanged()
        rebuildPage()
    }

    @objc func previewStatusBar() {
        if OpiStatusBar.shared.isActive {
            OpiStatusBar.shared.refresh()
        } else {
            alert("The status bar only appears while the opi input source is active", info: "Switch to the opi input method and click again; this was an explicit requirement on 2026-10-21.")
        }
    }

    // ---------- 状态栏 ----------

    func buildStatusBar() {
        setPageHeight(560)
        let bar = OpiBarSettings.load()
        label("Status bar", y: 8, size: 18, bold: true)
        note("The floating status bar appears only while the opi input source is active (IMK Activate/Deactivate). The “Show status bar” menu item shares this setting.",
             y: 34, height: 34)

        checkbox("Show status bar", y: 82, on: !bar.hidden,
                 action: #selector(statusMasterChanged(_:)))

        label("Persistent buttons", y: 118, size: 13, bold: true)
        let choices = OpiBarButton.allCases
        for (i, choice) in choices.enumerated() {
            let x = CGFloat(i % 2) * 250
            let y = 148 + CGFloat(i / 2) * 30
            let b = checkbox(choice.label, x: x, y: y, on: choice.resident(bar),
                             action: #selector(statusButtonChanged(_:)), tag: choice.rawValue)
            b.frame.size.width = 220
            b.toolTip = OpiText.t(choice.hint)
            if choice == .mode {
                b.isEnabled = false
                b.state = .on
                b.toolTip = OpiText.t("The mode button is always persistent (Linux has no StatusBarMode= key)")
            }
            if choice == .enpro {
                b.toolTip = OpiText.t("englishpro has no control surface on macOS: the button is shown but its action is disabled; you can hide it here")
            }
        }

        let scaleY = 148 + CGFloat((choices.count + 1) / 2) * 30 + 12
        label("Scale", x: 0, y: scaleY, w: 60, size: 12)
        let scaleIndex = OpiBarMetrics.scaleChoices.firstIndex(of: bar.scale) ?? 2
        popup(OpiBarMetrics.scaleChoices.map { "\($0)%" }, x: 64, y: scaleY - 3,
              w: 100, selected: scaleIndex, action: #selector(statusScaleChanged(_:)))
        note("ENPRO: macOS has no fcitx5 englishpro control surface — the feature is not faked; the button is disabled and explained. VK is off by default (same as Linux StatusBarVk=False).",
             y: scaleY + 38, height: 40)
    }

    @objc func statusMasterChanged(_ sender: NSButton) {
        var s = OpiBarSettings.load()
        s.hidden = sender.state == .off
        s.save()
        notifySettingsChanged()
    }

    @objc func statusButtonChanged(_ sender: NSButton) {
        guard let button = OpiBarButton(rawValue: sender.tag) else { return }
        var s = OpiBarSettings.load()
        s.setResident(button, sender.state == .on)
        s.save()
        notifySettingsChanged()
    }

    @objc func statusScaleChanged(_ sender: NSPopUpButton) {
        let choices = OpiBarMetrics.scaleChoices
        guard choices.indices.contains(sender.indexOfSelectedItem) else { return }
        var s = OpiBarSettings.load()
        s.scale = choices[sender.indexOfSelectedItem]
        s.save()
        notifySettingsChanged()
    }

    // ---------- 符号与表情 ----------

    func buildSymbols() {
        setPageHeight(500)
        label("Symbols & emoji", y: 8, size: 18, bold: true)
        label(OpiSymbolPanel.catalogSummary(), y: 42)
        label(OpiEmojiPanel.catalogSummary(), y: 66)

        button("Open symbols panel…", y: 104, w: 140, action: #selector(openSymbols))
        button("Open emoji & stickers…", x: 150, y: 104, w: 150, action: #selector(openEmoji))
        note("Symbols: 22 category tabs + 12×6 grid + search; tapping a symbol inserts it and keeps the panel open. Emoji: Chinese groups/search, 12×6; kaomoji 6×6.",
             y: 144, height: 40)

        let showOwn = checkbox("Show the Stickers page (ShowOwn, off by default)", y: 196,
                               on: OpiSettingsStore.showOwn,
                               action: #selector(showOwnChanged(_:)))
        showOwn.frame.size.width = 300
        note("The stickers page uses shared/pet (PNG+GIF). Tapping a sticker writes the PNG+TIFF and original GIF to the clipboard and prompts ⌘V to paste; no synthetic key events and no Accessibility permission.",
             y: 228, height: 40)
        note("Emoji/kaomoji data ships with the app (data/raw/emoji.tsv, kaomoji.tsv); sticker mapping ships with the app (pet-map.tsv + stickers/, stickers-gif/). Missing files make the panel show as empty and log the reason.",
             y: 276, height: 40)
        note("Symbol-panel controls use the system appearance and do not follow skins; the status bar, virtual keyboard and emoji/sticker panels do.",
             y: 324, height: 34)
    }

    @objc func showOwnChanged(_ sender: NSButton) {
        OpiSettingsStore.showOwn = sender.state == .on
        notifySettingsChanged()
        rebuildPage()
    }

    @objc func openSymbols() { OpiSymbolPanel.shared.show() }

    @objc func openEmoji() { OpiEmojiPanel.shared.show() }

    // ---------- 常用页动作 ----------

    @objc func learnChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setLearner(on)
        OpiSettingsStore.set("Learn", on)
    }

    @objc func punctChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setChinesePunct(on)
        OpiSettingsStore.set("ChinesePunct", on)
        notifySettingsChanged()
    }

    /// 全角只有 toggle 出口（没有 setter），按当前状态决定是否翻。
    @objc func fullwidthChanged(_ sender: NSButton) {
        let want = sender.state == .on
        if OpiEngine.shared.fullwidthState() != want {
            _ = OpiEngine.shared.toggleFullwidth()
        }
        OpiClientHub.shared.refreshState()
    }

    @objc func fuzzyMasterChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setFuzzy(on)
        OpiSettingsStore.set("Fuzzy", on)
        // 总开关优先：清掉逐对覆盖，否则下次启动逐对值会把总开关盖回去。
        OpiSettingsStore.remove("FuzzyPairs")
        rebuildPage()
    }

    @objc func fuzzyPairChanged(_ sender: NSButton) {
        guard sender.tag >= 0, sender.tag < 32 else { return }
        let engine = OpiEngine.shared
        let names = engine.fuzzyPairNames()
        let mask = Int(engine.fuzzyPairsMask()) ^ (1 << sender.tag)
        let selected = names.enumerated().compactMap {
            mask & (1 << $0.offset) != 0 ? $0.element : nil
        }
        engine.setFuzzyPairs(selected)
        OpiSettingsStore.set("FuzzyPairs", selected.joined(separator: ","))
        OpiSettingsStore.set("Fuzzy", !selected.isEmpty)
        rebuildPage()
    }

    @objc func jianpinChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setJianpin(on)
        OpiSettingsStore.set("Jianpin", on)
    }

    @objc func correctionChanged(_ sender: NSButton) {
        let on = sender.state == .on
        OpiEngine.shared.setCorrection(on)
        OpiSettingsStore.set("Correction", on)
    }

    @objc func associationChanged(_ sender: NSButton) {
        OpiSettingsStore.association = sender.state == .on
        OpiClientHub.shared.refreshState()
    }

    @objc func bracketPairingChanged(_ sender: NSButton) {
        OpiSettingsStore.bracketPairing = sender.state == .on
        BracketPairing.shared.reset() // 关掉后不再跟踪已有的那一对
    }

    @objc func schemeChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard Self.schemeChoices.indices.contains(index) else { return }
        let scheme = Self.schemeChoices[index]
        guard OpiEngine.shared.isSchemeAvailable(scheme) else {
            alert(OpiText.t(scheme.title) + " " + OpiText.t("dictionary not loaded"),
                  info: OpiText.t("Put the matching .opid in the bundle’s Resources/dicts/ or ~/Library/Application Support/opi/."))
            rebuildPage()
            return
        }
        OpiSettingsStore.applyScheme(scheme)
        OpiClientHub.shared.refreshState()
        rebuildPage()
    }

    @objc func layoutChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard OpiShuangpinLayout.names.indices.contains(index) else { return }
        OpiEngine.shared.setShuangpinLayout(index)
        OpiSettingsStore.set("ShuangpinLayout", index)
    }
}
