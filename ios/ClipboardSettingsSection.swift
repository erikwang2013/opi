// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 设置面板里的「跨设备剪贴板」节（iOS 降级版）。
//
// 只做四件事：开关、对端列表（撤销/配对）、待确认 SAS（信任/拒绝）、状态/限制说明。
// 真正的内核生命周期在 `KeyboardClipboard.swift`（只在键盘可见时运行）；本视图
// 只读快照、调 `OpiClipboard` 的公开方法，不碰 FFI、不碰句柄。
//
// 未配置 App Group 时，配对记录落在扩展私有目录（见 `OpiClipboard.dataDirectory`），
// 卸载/系统清理后需要重新配对 —— 这条在界面上写清楚，不让用户以为是 bug。

import UIKit

final class ClipboardSettingsSection: UIView {
    private let statusLabel = UILabel()
    private let sourceLabel = UILabel()
    private let errorLabel = UILabel()
    private let toggle = UISwitch()
    private let transferToggle = UISwitch()
    private let nameField = UITextField()
    private let root = UIStackView()
    private let dynamic = UIStackView()
    private var noteLabels: [UILabel] = []
    private var palette: KeyboardPalette = .light
    private var observer: NSObjectProtocol?

    init() {
        super.init(frame: .zero)

        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.numberOfLines = 0
        sourceLabel.font = .systemFont(ofSize: 10)
        sourceLabel.numberOfLines = 0
        sourceLabel.isHidden = true
        errorLabel.font = .systemFont(ofSize: 10)
        errorLabel.textColor = .systemRed
        errorLabel.numberOfLines = 0
        errorLabel.isHidden = true

        let labels = UIStackView(arrangedSubviews: [statusLabel, sourceLabel, errorLabel])
        labels.axis = .vertical
        labels.spacing = 1

        toggle.accessibilityLabel = OpiText.t("Enable cross-device clipboard")
        toggle.setContentHuggingPriority(.required, for: .horizontal)
        toggle.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            OpiClipboard.shared.setEnabled(self.toggle.isOn)
            self.refresh()
        }, for: .valueChanged)

        let switchRow = UIStackView(arrangedSubviews: [labels, toggle])
        switchRow.axis = .horizontal
        switchRow.alignment = .center
        switchRow.spacing = 10

        // 传输开关只控制工具条图标显隐：键盘扩展不能后台跑传输，点图标跳宿主 App。
        let transferLabel = UILabel()
        transferLabel.text = OpiText.t("Show cross-device transfer icon in the toolbar (off by default)")
        transferLabel.font = .systemFont(ofSize: 13)
        transferLabel.numberOfLines = 0
        transferToggle.accessibilityLabel = OpiText.t("Show cross-device transfer icon in the toolbar")
        transferToggle.setContentHuggingPriority(.required, for: .horizontal)
        transferToggle.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            KeyboardPreferences.transferEnabled = self.transferToggle.isOn
            NotificationCenter.default.post(name: .opiTransferChanged, object: nil)
        }, for: .valueChanged)
        let transferRow = UIStackView(arrangedSubviews: [transferLabel, transferToggle])
        transferRow.axis = .horizontal
        transferRow.alignment = .center
        transferRow.spacing = 10

        nameField.text = OpiClipboard.shared.customDeviceName
        nameField.placeholder = OpiText.t("Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name")
        nameField.borderStyle = .roundedRect
        nameField.font = .systemFont(ofSize: 12)
        nameField.autocapitalizationType = .none
        nameField.autocorrectionType = .no
        nameField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let saveName = makeAction("Save name") { [weak self] in
            guard let self else { return }
            if let error = OpiClipboard.shared.setDeviceName(self.nameField.text ?? "") {
                self.errorLabel.text = OpiText.t(error)
                self.errorLabel.isHidden = false
            } else {
                self.refresh()
                self.errorLabel.text = OpiText.t("Device name saved")
                self.errorLabel.isHidden = false
            }
        }
        let nameRow = UIStackView(arrangedSubviews: [nameField, saveName])
        nameRow.axis = .horizontal
        nameRow.spacing = 8
        nameRow.alignment = .center

        dynamic.axis = .vertical
        dynamic.spacing = 4

        let refreshButton = makeAction("Refresh devices") { OpiClipboard.shared.refresh() }
        let stopButton = makeAction("Stop sharing") {
            OpiClipboard.shared.setEnabled(false)
        }
        let actions = UIStackView(arrangedSubviews: [refreshButton, stopButton])
        actions.axis = .horizontal
        actions.distribution = .fillEqually
        actions.spacing = 8

        root.addArrangedSubview(switchRow)
        root.addArrangedSubview(nameRow)
        root.addArrangedSubview(transferRow)
        root.addArrangedSubview(dynamic)
        root.addArrangedSubview(actions)
        root.axis = .vertical
        root.spacing = 6
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: leadingAnchor),
            root.trailingAnchor.constraint(equalTo: trailingAnchor),
            root.topAnchor.constraint(equalTo: topAnchor),
            root.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        addNote("Runs only while the keyboard is visible; syncing stops when it is dismissed. iOS extensions cannot run in the background.")
        addNote("Transfers cannot run in the background in a keyboard extension: turning on the switch above only adds a toolbar entry; tapping it opens the host app's transfer page, where discovery and transfer run.")
        addNote("Received text appears as a top hint; it is inserted only when you tap Insert and is never written to the clipboard automatically.")
        addNote("Tap the clipboard icon in the toolbar to send; reading the local clipboard may trigger the system paste prompt.")
        addNote("Networking and clipboard reads require Full Access in system settings; the feature is unavailable without it.")
        addNote("Without an App Group, pairing records live in the extension's private directory and are lost after reinstalling or system cleanup, so you must pair again.")

        observer = NotificationCenter.default.addObserver(
            forName: .opiClipChanged, object: nil, queue: .main
        ) { [weak self] _ in self?.refresh() }

        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used: programmatic layout") }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func applyTheme(_ p: KeyboardPalette) {
        palette = p
        statusLabel.textColor = p.panelFg
        sourceLabel.textColor = p.barDimFg
        toggle.onTintColor = p.accent
        transferToggle.onTintColor = p.accent
        noteLabels.forEach { $0.textColor = p.barDimFg }
        refresh() // 动态行里的按钮用色板建，换肤后重建一次
    }

    // MARK: - 快照

    func refresh() {
        let clip = OpiClipboard.shared
        toggle.isOn = clip.isEnabled
        transferToggle.isOn = KeyboardPreferences.transferEnabled
        if !clip.isEnabled {
            statusLabel.text = OpiText.t("Off (default)")
        } else if clip.isRunning {
            statusLabel.text = OpiText.t("Sharing · runs while the keyboard is visible")
        } else {
            statusLabel.text = OpiText.t("On · starts when the keyboard is visible")
        }
        if let source = clip.lastSourceText, !source.isEmpty {
            sourceLabel.text = OpiText.t("Last source: ") + source
            sourceLabel.isHidden = false
        } else {
            sourceLabel.isHidden = true
        }
        let error = clip.lastErrorText
        errorLabel.text = OpiText.t(error)
        errorLabel.isHidden = error.isEmpty

        dynamic.arrangedSubviews.forEach { $0.removeFromSuperview() }
        addPendingRows(clip.pendingPairings)
        addPeerRows(clip.peers)
    }

    private func addPendingRows(_ pending: [OpiClipPendingInfo]) {
        guard !pending.isEmpty else { return }
        dynamic.addArrangedSubview(heading("Pairing pending · match the 6-digit code on both devices"))
        for (index, item) in pending.enumerated() {
            let name = item.name.isEmpty ? String(item.id.prefix(8)) : item.name
            let title = UILabel()
            title.text = "\(name) · \(item.sas)"
            title.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            title.numberOfLines = 0
            title.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let accept = makeAction("Trust") {
                OpiClipboard.shared.respondPairing(at: index, accept: true)
            }
            let reject = makeAction("Reject") {
                OpiClipboard.shared.respondPairing(at: index, accept: false)
            }
            accept.accessibilityLabel = String(format: OpiText.t("Trust %@"), name)
            reject.accessibilityLabel = String(format: OpiText.t("Reject %@"), name)
            let row = UIStackView(arrangedSubviews: [title, accept, reject])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 6
            dynamic.addArrangedSubview(row)
        }
    }

    private func addPeerRows(_ peers: [OpiClipPeerInfo]) {
        guard !peers.isEmpty else {
            dynamic.addArrangedSubview(heading("No devices found yet (same LAN and Local Network permission required)"))
            return
        }
        dynamic.addArrangedSubview(heading("Nearby devices"))
        for peer in peers.prefix(8) {
            let name = peer.name.isEmpty ? String(peer.id.prefix(8)) : peer.name
            let title = UILabel()
            title.text = name
            title.font = .systemFont(ofSize: 12)
            title.lineBreakMode = .byTruncatingTail
            let detail = UILabel()
            detail.text = OpiText.t(peer.trusted ? "Trusted" : "Not paired") + " · "
                + OpiText.t(peer.connected ? "Online" : "Offline") + " · \(peer.address)"
            detail.font = .systemFont(ofSize: 9)
            detail.textColor = palette.barDimFg
            detail.lineBreakMode = .byTruncatingMiddle
            let labels = UIStackView(arrangedSubviews: [title, detail])
            labels.axis = .vertical
            labels.spacing = 1
            labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
            let action = makeAction(peer.trusted ? "Revoke" : "Pair") {
                if peer.trusted {
                    OpiClipboard.shared.forget(peer.id)
                } else {
                    OpiClipboard.shared.pair(peer.id)
                }
            }
            action.accessibilityLabel = String(
                format: OpiText.t(peer.trusted ? "Revoke trust for %@" : "Pair with %@"), name
            )
            let row = UIStackView(arrangedSubviews: [labels, action])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8
            dynamic.addArrangedSubview(row)
        }
    }

    // MARK: - 控件

    private func heading(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = OpiText.t(text)
        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = palette.barDimFg
        label.numberOfLines = 0
        return label
    }

    private func makeAction(_ title: String, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(OpiText.t(title), for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        b.setTitleColor(palette.accent, for: .normal)
        b.backgroundColor = palette.keySurface(palette.keyBg)
        b.layer.cornerRadius = 6
        b.contentEdgeInsets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func addNote(_ text: String) {
        let label = UILabel()
        label.text = OpiText.t(text)
        label.font = .systemFont(ofSize: 10)
        label.textColor = palette.barDimFg
        label.numberOfLines = 0
        noteLabels.append(label)
        root.addArrangedSubview(label)
    }
}
