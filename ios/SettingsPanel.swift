// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 键盘内设置面板（2026-10-21 用户要求：iOS 安装后要有可用的设置界面）。
//
// 参照实现是 Android `settings/SettingsScreen.kt` + `settings/ImePreferences.kt`；
// iOS 没有可共享的宿主设置（扩展与宿主 App 未配置 App Group），所以**优先**把
// 设置做在键盘里，工具栏齿轮进入。分区按 Android 的可用子集：
//   常用（学习 / 模糊音逐组 / 纠错 / 简拼）
//   按键（中文标点 / 双拼布局；键盘模式有独立面板，这里给跳转）
//   外观（皮肤跳转 / 暗光 / 长辈）
//   符号与表情（表情页「自有」贴纸）
//   关于（版本 / 关于面板跳转 / 存储与不可用项说明）
//
// **只放 C ABI 有读写出口的开关**（见 `OpiEngineSwitches.swift`）；
// 悬浮/游戏/英文专业/五笔 98 在 iOS 上不可用，面板明文标注，不做假开关。
//
// ⚠️ 本机无 UIKit，只在 Apple CI 真编译；从未上机运行。

import UIKit

/// 设置面板。改动**立即生效**（Android 设置页同姿态），不设「保存」按钮。
final class SettingsPanel: UIView {

    var onClose: (() -> Void)?
    var onOpenSkin: (() -> Void)?
    var onOpenKeyboardModes: (() -> Void)?
    var onOpenAbout: (() -> Void)?
    /// 「前往下载」走与关于面板同一条外链路径（控制器先复制再尝试打开）。
    var onOpenURL: ((String) -> Void)?
    /// 引擎开关变了：控制器负责持久化 + 推给引擎。
    var onChange: ((KeyboardSettings) -> Void)?
    /// 暗光/长辈变了：控制器负责持久化 + 换肤。
    var onUpdateModes: ((KeyboardModes) -> Void)?
    /// 「清除用户词库」已确认：控制器清内存 + 落盘副本（`UserWordsStore`）+ 刷新。
    var onClearUserWords: (() -> Void)?

    private enum Toggle: Hashable {
        case learn, fuzzy, jianpin, association, correction, chinesePunct, showOwn, dark, elder
    }

    private let header = KeyboardPanelHeader(
        title: OpiText.t("Settings"), hint: OpiText.t("Changes apply immediately"),
        backTitle: "‹ " + OpiText.t("Back")
    )
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let languageRow = OpiLanguageRow()
    private let wubiSection = WubiSettingsSection()
    private let userWordsSection = UserWordsSection()
    private let clipboardSection = ClipboardSettingsSection()
    private let updateView = UpdateStatusView()
    private var palette: KeyboardPalette = .light

    private var settings = KeyboardSettings()
    private var modes = KeyboardModes()
    private var fuzzyNames: [String] = []
    private var selectedPairs: Set<String> = []

    private var switches: [Toggle: UISwitch] = [:]
    private var pairButtons: [String: UIButton] = [:]
    private var layoutButtons: [String: UIButton] = [:]
    private var headingLabels: [UILabel] = []
    private var detailLabels: [UILabel] = []
    private var navButtons: [UIButton] = []
    private var contentBuilt = false
    private var builtPairNames: [String] = []

    init() {
        super.init(frame: .zero)
        backgroundColor = KeyboardPalette.light.panelBg
        header.onBack = { [weak self] in self?.onClose?() }
        // 五笔节自己持一份副本；这里只挑五个五笔字段回写，别的开关不受影响。
        wubiSection.onChange = { [weak self] s in
            guard let self else { return }
            self.settings.wubiStyle = s.wubiStyle
            self.settings.wubiMixedEntry = s.wubiMixedEntry
            self.settings.wubiCandidateLimit = s.wubiCandidateLimit
            self.settings.wubiReturn = s.wubiReturn
            self.settings.wubiAutoCommit = s.wubiAutoCommit
            self.onChange?(self.settings)
        }
        updateView.onOpenDownload = { [weak self] url in self?.onOpenURL?(url) }
        userWordsSection.onClear = { [weak self] in self?.onClearUserWords?() }

        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.delaysContentTouches = false
        scroll.addSubview(stack)

        for v in [header, scroll] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.topAnchor.constraint(equalTo: topAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 12
            ),
            stack.trailingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -12
            ),
            stack.topAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.topAnchor, constant: 2
            ),
            stack.bottomAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10
            ),
            stack.widthAnchor.constraint(
                equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -24
            ),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used: programmatic layout") }

    // MARK: - 数据入口

    /// 打开面板/状态回推时调用。`fuzzyNames` 变了才重建结构（引擎装载前后
    /// 组名会从空变全 —— 那是唯一下次打开需要重排的情况）。
    func show(settings s: KeyboardSettings, modes m: KeyboardModes, fuzzyNames names: [String]) {
        settings = s
        modes = m
        fuzzyNames = names
        wubiSection.show(settings: s)
        userWordsSection.reset()
        clipboardSection.refresh()
        if !contentBuilt || names != builtPairNames {
            rebuildContent()
        } else {
            resolvePairs()
            refreshControls()
        }
    }

    /// 键盘模式面板改了暗光/长辈后同步开关（设置面板可见时）。
    func updateModes(_ m: KeyboardModes) {
        modes = m
        guard contentBuilt else { return }
        switches[.dark]?.isOn = m.dark
        switches[.elder]?.isOn = m.elder
    }

    // MARK: - 结构

    private func rebuildContent() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switches.removeAll()
        pairButtons.removeAll()
        layoutButtons.removeAll()
        headingLabels.removeAll()
        detailLabels.removeAll()
        navButtons.removeAll()
        builtPairNames = fuzzyNames
        resolvePairs()

        stack.addArrangedSubview(languageRow)
        addSection("Common")
        addSwitchRow("Learning", detail: "Learn word frequencies from your choices", tag: .learn, isOn: settings.learn)
        addSwitchRow("Fuzzy pinyin", detail: "Master switch; on = all pairs, off = per-pair selection disabled",
                     tag: .fuzzy, isOn: settings.fuzzy)
        addPairChips()
        addSwitchRow("Typo correction", detail: "Auto-correct common typos",
                     tag: .correction, isOn: settings.correction)
        addSwitchRow("Abbreviated pinyin", detail: "Initials-only input also produces candidates", tag: .jianpin, isOn: settings.jianpin)
        addSwitchRow("Smart association", detail: "Suggest common continuations after commit (off by default)",
                     tag: .association, isOn: settings.association)

        addSection("User dictionary")
        stack.addArrangedSubview(userWordsSection)
        addNote("User words are stored in this app's container; import/export is not supported.")

        addSection("Keys")
        addSwitchRow(
            "Chinese punctuation", detail: "When off, punctuation keys output ASCII punctuation",
            tag: .chinesePunct, isOn: settings.chinesePunct
        )
        addLayoutChips()
        addNote("Shuangpin layouts apply only when the input mode is Pinyin Shuangpin.")
        addNav("Keyboard modes (one-handed / dark / elder)") { [weak self] in
            self?.onOpenKeyboardModes?()
        }

        addSection("Wubi (86 table)")
        stack.addArrangedSubview(wubiSection)

        addSection("Appearance")
        addNav("Skins (12 palettes)") { [weak self] in self?.onOpenSkin?() }
        addSwitchRow("Dark mode", detail: nil, tag: .dark, isOn: modes.dark)
        addSwitchRow("Elder mode", detail: "Larger text and higher-contrast colors", tag: .elder, isOn: modes.elder)

        addSection("Cross-device clipboard")
        stack.addArrangedSubview(clipboardSection)

        addSection("Symbols & emoji")
        addSwitchRow(
            "Show own stickers on the emoji page", detail: "Same switch as Android/desktop; hidden by default",
            tag: .showOwn, isOn: settings.showOwn
        )
        addNote("Tapping own stickers copies the image to the clipboard; iOS keyboard extensions cannot insert images into the host text field.")

        addSection("About")
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "Unknown"
        addNote(("opi v" + version + " · MIT · © 2026-2027 erik.xyz"))
        stack.addArrangedSubview(updateView)
        addNav("About and links (home / project / blog / privacy policy)") { [weak self] in self?.onOpenAbout?() }
        addNote(
            "Settings are stored only in the keyboard extension's own container. The host app and the keyboard extension share no App Group, so the host app never reads or changes these settings — that is the real behaviour, not a pretend sync."
        )
        addNote(
            "Unavailable: floating / game mode — iOS keyboard extensions cannot control the keyboard window; English Pro mode — the C ABI exposes no switch; Wubi 98 — the table is not bundled on iOS (only 86)."
        )
        contentBuilt = true
        refreshControls()
        // 内容可能在建好之后才第一次构建（面板打开时才 rebuild）：此刻补刷一次
        // 色板，否则深色皮肤下标题/说明是系统黑字，直接看不见。
        applyTheme(palette)
    }

    private func addSection(_ title: String) {
        let label = UILabel()
        label.text = OpiText.t(title)
        label.font = .boldSystemFont(ofSize: 12)
        label.numberOfLines = 0
        headingLabels.append(label)
        stack.addArrangedSubview(label)
    }

    private func addSwitchRow(
        _ title: String, detail: String?, tag: Toggle, isOn: Bool
    ) {
        let titleLabel = UILabel()
        titleLabel.text = OpiText.t(title)
        titleLabel.font = .systemFont(ofSize: 13)
        titleLabel.numberOfLines = 0
        let labels = UIStackView(arrangedSubviews: [titleLabel])
        labels.axis = .vertical
        labels.spacing = 1
        if let detail {
            let d = UILabel()
            d.text = OpiText.t(detail)
            d.font = .systemFont(ofSize: 10)
            d.numberOfLines = 0
            detailLabels.append(d)
            labels.addArrangedSubview(d)
        }
        let sw = UISwitch()
        sw.isOn = isOn
        sw.onTintColor = palette.accent
        sw.setContentHuggingPriority(.required, for: .horizontal)
        sw.setContentCompressionResistancePriority(.required, for: .horizontal)
        sw.accessibilityLabel = OpiText.t(title)
        sw.addAction(UIAction { [weak self] _ in
            guard let self, let on = self.switches[tag]?.isOn else { return }
            self.toggle(tag, on: on)
        }, for: .valueChanged)
        switches[tag] = sw
        let row = UIStackView(arrangedSubviews: [labels, sw])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10
        stack.addArrangedSubview(row)
    }

    private func addPairChips() {
        guard !fuzzyNames.isEmpty else {
            addNote("Engine not loaded; per-pair fuzzy pinyin is unavailable (the master switch is saved and applies once loaded).")
            return
        }
        addChipRows(fuzzyNames, perRow: 4) { [weak self] name in
            guard let self else { return UIButton() }
            let b = self.makeChip(Self.pairTitle(name)) { [weak self] in self?.togglePair(name) }
            self.pairButtons[name] = b
            return b
        }
        stylePairChips()
    }

    private func addLayoutChips() {
        addChipRows(SHUANGPIN_LAYOUT_NAMES, perRow: 3) { [weak self] name in
            guard let self else { return UIButton() }
            let b = self.makeChip(name) { [weak self] in self?.selectLayout(name) }
            self.layoutButtons[name] = b
            return b
        }
        styleLayoutChips()
    }

    /// 固定每行 `perRow` 格的 chip 行；末行不足用透明占位补齐，避免 chip 被拉宽。
    private func addChipRows(
        _ titles: [String], perRow: Int, make: @escaping (String) -> UIButton
    ) {
        var start = 0
        while start < titles.count {
            let end = min(start + perRow, titles.count)
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 6
            row.distribution = .fillEqually
            row.heightAnchor.constraint(equalToConstant: 34).isActive = true
            for title in titles[start..<end] {
                row.addArrangedSubview(make(title))
            }
            if end - start < perRow {
                for _ in 0..<(perRow - (end - start)) {
                    row.addArrangedSubview(UIView())
                }
            }
            stack.addArrangedSubview(row)
            start = end
        }
    }

    private func makeChip(_ title: String, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(OpiText.t(title), for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12)
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.titleLabel?.minimumScaleFactor = 0.7
        b.contentEdgeInsets = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        b.backgroundColor = palette.keySurface(palette.keyBg)
        b.layer.cornerRadius = 7
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func addNav(_ title: String, action: @escaping () -> Void) {
        let b = UIButton(type: .system)
        b.setTitle("\(OpiText.t(title))  ›", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 13)
        b.contentHorizontalAlignment = .left
        b.contentEdgeInsets = UIEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)
        b.setTitleColor(palette.accent, for: .normal)
        b.accessibilityLabel = OpiText.t(title)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        navButtons.append(b)
        stack.addArrangedSubview(b)
    }

    private func addNote(_ text: String) {
        let label = UILabel()
        label.text = OpiText.t(text)
        label.font = .systemFont(ofSize: 10)
        label.numberOfLines = 0
        detailLabels.append(label)
        stack.addArrangedSubview(label)
    }

    // MARK: - 状态

    private func resolvePairs() {
        let raw = settings.fuzzyPairs.split(separator: ",").map {
            String($0).trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
        if raw.isEmpty {
            // 空串 = 回落布尔（Android 同）：总开关开 ⇒ 全部选中。
            selectedPairs = settings.fuzzy ? Set(fuzzyNames) : []
        } else {
            selectedPairs = Set(raw)
        }
    }

    private func refreshControls() {
        switches[.learn]?.isOn = settings.learn
        switches[.fuzzy]?.isOn = settings.fuzzy
        switches[.jianpin]?.isOn = settings.jianpin
        switches[.association]?.isOn = settings.association
        switches[.correction]?.isOn = settings.correction
        switches[.chinesePunct]?.isOn = settings.chinesePunct
        switches[.showOwn]?.isOn = settings.showOwn
        switches[.dark]?.isOn = modes.dark
        switches[.elder]?.isOn = modes.elder
        stylePairChips()
        styleLayoutChips()
    }

    private func toggle(_ tag: Toggle, on: Bool) {
        switch tag {
        case .learn:
            settings.learn = on
        case .fuzzy:
            settings.fuzzy = on
            // 总开关一按就清掉逐组串（Android 合同：空串 ⇒ 回落布尔）。
            settings.fuzzyPairs = ""
            resolvePairs()
            stylePairChips()
        case .jianpin:
            settings.jianpin = on
        case .association:
            settings.association = on
        case .correction:
            settings.correction = on
        case .chinesePunct:
            settings.chinesePunct = on
        case .showOwn:
            settings.showOwn = on
        case .dark:
            modes.dark = on
            onUpdateModes?(modes)
            return
        case .elder:
            modes.elder = on
            onUpdateModes?(modes)
            return
        }
        onChange?(settings)
    }

    private func togglePair(_ name: String) {
        if selectedPairs.contains(name) {
            selectedPairs.remove(name)
        } else {
            selectedPairs.insert(name)
        }
        // 按引擎给的规范次序拼串，保证与 `opi_fuzzy_pair_names()` 同序；
        // 选择集为空 ⇒ 空串（回落布尔 false）。
        let ordered = fuzzyNames.filter { selectedPairs.contains($0) }
        settings.fuzzyPairs = ordered.joined(separator: ",")
        settings.fuzzy = !ordered.isEmpty
        switches[.fuzzy]?.isOn = settings.fuzzy
        stylePairChips()
        onChange?(settings)
    }

    private func selectLayout(_ name: String) {
        settings.shuangpinLayout = name
        styleLayoutChips()
        onChange?(settings)
    }

    // MARK: - 换肤

    func applyTheme(_ p: KeyboardPalette) {
        palette = p
        backgroundColor = p.panelBg
        header.applyTheme(p)
        languageRow.applyTheme(p)
        wubiSection.applyTheme(p)
        userWordsSection.applyTheme(p)
        updateView.applyTheme(p)
        clipboardSection.applyTheme(p)
        guard contentBuilt else { return }
        headingLabels.forEach { $0.textColor = p.barDimFg }
        detailLabels.forEach { $0.textColor = p.barDimFg }
        navButtons.forEach { $0.setTitleColor(p.accent, for: .normal) }
        switches.values.forEach { $0.onTintColor = p.accent }
        stylePairChips()
        styleLayoutChips()
    }

    private func stylePairChips() {
        for (name, button) in pairButtons {
            styleChip(button, title: Self.pairTitle(name), selected: selectedPairs.contains(name))
        }
    }

    /// 引擎组名是 `zh/z` 这种契约串；界面按 Android 的 `a ↔ b` 展示，存储仍用原名。
    private static func pairTitle(_ name: String) -> String {
        name.replacingOccurrences(of: "/", with: " ↔ ")
    }

    private func styleLayoutChips() {
        for (name, button) in layoutButtons {
            styleChip(
                button, title: name,
                selected: name == settings.shuangpinLayout
            )
        }
    }

    /// 与 Android `PanelChip` 同款：键底色 + 强调色描边 + 粗体 + 行尾 ✓。
    private func styleChip(_ b: UIButton, title: String, selected: Bool) {
        b.setTitle(selected ? "\(OpiText.t(title)) ✓" : OpiText.t(title), for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: selected ? .bold : .regular)
        b.setTitleColor(selected ? palette.accent : palette.panelFg, for: .normal)
        b.backgroundColor = palette.keySurface(palette.keyBg)
        b.layer.borderWidth = selected ? 2 : 1
        b.layer.borderColor = (selected
            ? palette.accent
            : palette.barDimFg.withAlphaComponent(0.35)).cgColor
        b.accessibilityTraits = selected ? [.button, .selected] : .button
        b.accessibilityLabel = OpiText.t(title) + (selected ? OpiText.t(", selected") : "")
    }
}
