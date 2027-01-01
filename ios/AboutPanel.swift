// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 关于面板（2026-10-20，2026-10-21 从 `KeyboardPanels.swift` 搬出）。
// 搬出的理由与 `KeyboardCandidateBar.swift` 相同：主文件顶着 500 行源码门禁，
// 而设置面板还要往那边加表头/性能改动。
//
// 文案**不自编**：简介/版权/表情数据/三个地址逐字来自
// `android/.../settings/AboutSection.kt` 与 `ime/AboutPanel.kt`；App 版本读 appex 的
// `CFBundleShortVersionString`（`scripts/apple/package-ios.sh` 写入），引擎版本读
// `opi_engine_version`（2026-10-28 起），两者不一致时并列显示。
//
// ⚠️ 本机无 UIKit，只在 Apple CI 真编译；从未上机运行。

import UIKit

/// 关于面板。文案与 Android `AboutPanel.kt` / `settings/AboutSection.kt` **同一份**。
///
/// 链接处理：键盘扩展**可能不被允许**直接打开 URL（`extensionContext.open` 的
/// 行为系统版本相关，且没有宿主 App 的 URL scheme 可兜底）。所以点地址时
/// **先复制到剪贴板**再尝试打开 —— 打不开也不会变成「点了没反应」。
final class AboutPanel: UIView {
    var onClose: (() -> Void)?
    var onOpenURL: ((String) -> Void)?

    private static let intro = "opi (Open People Input) is a back-to-basics, multi-platform input method for everyone."
        + "Open People Input is open, simple and cross-platform,"
        + "dedicated to an input experience free from interruption, surveillance and lock-in."
    private static let homeURL = "https://opi.erik.xyz"
    private static let projectURL = "https://github.com/erikwang2013/opi"
    private static let blogURL = "https://erik.xyz"
    private static let privacyURL = "https://opi.erik.xyz/privacy/index.html"

    private let header = KeyboardPanelHeader(
        title: OpiText.t("About"), hint: "", backTitle: "‹ " + OpiText.t("Back")
    )
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let updateView = UpdateStatusView()
    private var paragraphLabels: [UILabel] = []
    private var headingLabels: [UILabel] = []
    private var linkButtons: [UIButton] = []
    private var noteLabel: UILabel?
    private let creditsToggle = UIButton(type: .system)
    private let creditsStack = UIStackView()

    init() {
        super.init(frame: .zero)
        header.onBack = { [weak self] in self?.onClose?() }
        updateView.onOpenDownload = { [weak self] url in self?.onOpenURL?(url) }
        stack.axis = .vertical
        stack.spacing = 4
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
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -28),
        ])
        buildContent()
        applyTheme(.light)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used: programmatic layout") }

    func applyTheme(_ p: KeyboardPalette) {
        backgroundColor = p.panelBg
        header.applyTheme(p)
        updateView.applyTheme(p)
        paragraphLabels.forEach { $0.textColor = p.panelFg }
        headingLabels.forEach { $0.textColor = p.panelFg }
        linkButtons.forEach { $0.setTitleColor(p.accent, for: .normal) }
        noteLabel?.textColor = p.barDimFg
    }

    private func buildContent() {
        addParagraph(Self.intro)
        addHeading("Voice input")
        addParagraph(
            "Tap the microphone button in the keyboard toolbar to open the Opi app voice page; recognition uses iOS on-device capabilities and audio is processed in memory only, never written to disk or uploaded. Results are inserted automatically when returning to the keyboard; clipboard fallback requires Full Access (except App Group builds)."
        )
        addHeading("Version")
        // 2026-10-28 起有引擎版本出口（`opi_engine_version`）。两者本应相等
        // （同一次打包写入），**不相等就两个都显示** —— 那正是要暴露的漂移。
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "Unknown"
        let engineVersion = OpiEngine.engineVersion()
        if engineVersion.isEmpty || engineVersion == appVersion {
            addParagraph("v\(appVersion) " + OpiText.t("(engine bundled with the app; same version)"))
        } else {
            addParagraph("App v\(appVersion) · " + OpiText.t("Engine")
                + " v\(engineVersion) " + OpiText.t("(they differ; please report it)"))
        }
        stack.addArrangedSubview(updateView)
        addHeading("Copyright")
        addParagraph("© 2026-2027 erik.xyz · code under the MIT license (full text in the repository LICENSE); dictionary data is licensed separately from the code")
        addHeading("Emoji data")
        addParagraph(
            "Emoji from OpenMoji (CC BY-SA 4.0); kaomoji from rime_kaomoji_dict (MIT); opi stickers/icons are proprietary project assets and require a license for commercial use"
        )
        // 开源致谢（2026-11-02，2026-11-03 折叠）：条目在 Credits.swift，面板本身可滚动。
        addHeading("Links")
        addLink("Homepage", Self.homeURL)
        addLink("GitHub project", Self.projectURL)
        addLink("Blog", Self.blogURL)
        addLink("Privacy policy", Self.privacyURL)
        let note = UILabel()
        note.text = OpiText.t(
            "Tapping a link copies the address to the clipboard first, then tries to open the browser; the keyboard extension may not be allowed to open links, so you can paste into a browser."
        )
        note.font = .systemFont(ofSize: 11)
        note.numberOfLines = 0
        noteLabel = note
        stack.addArrangedSubview(note)
        creditsToggle.contentHorizontalAlignment = .left
        creditsToggle.setTitle(OpiText.t("Show open-source credits"), for: .normal)
        creditsToggle.addTarget(self, action: #selector(toggleCredits), for: .touchUpInside)
        linkButtons.append(creditsToggle)
        stack.addArrangedSubview(creditsToggle)
        creditsStack.axis = .vertical
        creditsStack.spacing = 4
        creditsStack.isHidden = true
        for section in OpiCredits.sections {
            let head = UILabel()
            head.text = "[" + OpiText.t(section.title) + "]"
            head.font = .boldSystemFont(ofSize: 12)
            head.numberOfLines = 0
            headingLabels.append(head)
            creditsStack.addArrangedSubview(head)
            for item in section.items {
                let label = UILabel()
                label.text = "· " + OpiText.t(item)
                label.font = .systemFont(ofSize: 12)
                label.numberOfLines = 0
                paragraphLabels.append(label)
                creditsStack.addArrangedSubview(label)
            }
        }
        stack.addArrangedSubview(creditsStack)
    }

    @objc private func toggleCredits() {
        creditsStack.isHidden.toggle()
        creditsToggle.setTitle(
            OpiText.t(creditsStack.isHidden ? "Show open-source credits" : "Hide open-source credits"), for: .normal
        )
    }

    private func addHeading(_ text: String) {
        let label = UILabel()
        label.text = OpiText.t(text)
        label.font = .boldSystemFont(ofSize: 12)
        label.numberOfLines = 0
        headingLabels.append(label)
        stack.addArrangedSubview(label)
    }

    private func addParagraph(_ text: String) {
        let label = UILabel()
        label.text = OpiText.t(text)
        label.font = .systemFont(ofSize: 12)
        label.numberOfLines = 0
        paragraphLabels.append(label)
        stack.addArrangedSubview(label)
    }

    private func addLink(_ title: String, _ url: String) {
        let b = UIButton(type: .system)
        b.setTitle(OpiText.t(title), for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12)
        b.contentHorizontalAlignment = .left
        b.contentEdgeInsets = UIEdgeInsets(top: 2, left: 0, bottom: 2, right: 0)
        b.accessibilityLabel = OpiText.t("Open") + " \(OpiText.t(title))"
        b.addAction(UIAction { [weak self] _ in self?.onOpenURL?(url) }, for: .touchUpInside)
        linkButtons.append(b)
        stack.addArrangedSubview(b)
    }
}
