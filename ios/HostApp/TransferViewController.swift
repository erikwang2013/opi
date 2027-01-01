// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · Linux 无 Swift/UIKit 编译器，未编译；由 apple.yml 真编译。
// 宿主 App 的跨设备传输页（iOS）；发现/收发在 OpiTransferService，本文件只做界面。
// 能力边界：只在 App 前台运行；未配置 App Group 时信任表不与键盘扩展共享。
import UIKit
import UniformTypeIdentifiers
final class TransferViewController: UIViewController, UIDocumentPickerDelegate {

    enum PickerKind {
        case files
        case folder
        case media
    }
    let service = OpiTransferService.shared
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    var selectedPeerId: String?
    private var lastOfferedId: String?
    override func viewDidLoad() {
        super.viewDidLoad()
        title = HostText.t("Cross-device transfer")
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: HostText.t("Refresh"), style: .plain, target: self, action: #selector(refreshTapped))
        buildScroll()
        service.onChange = { [weak self] in
            guard let self, self.isViewLoaded, self.view.window != nil else { return }
            self.reload()
        }
        service.onIncomingOffer = { [weak self] transfer in
            guard let self, self.isViewLoaded, self.view.window != nil else { return }
            self.presentOffer(transfer)
        }
        startServiceIfEnabled(); restoreRoutingState()
        reload()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startServiceIfEnabled(); restoreRoutingState()
        reload()
    }
    private func buildScroll() {
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.addSubview(stack)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(
                equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(
                equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32),
        ])
    }
    // MARK: - 重画
    func reload() {
        if hasActiveTextInput() { return }
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        addStatusCard()
        addDeviceNameCard()
        addSaveDirCard()
        addDeviceCard()
        addSendCard()
        addPendingCard()
        addTransferCard()
        addNotes()
    }
    private func addStatusCard() {
        var views: [UIView] = []
        let state = HostText.t(service.isRunning ? "Running" : "Stopped")
        views.append(makeLabel(
            HostText.t("This device: ") + "\(service.deviceName) · " + state, style: .body))
        let error = service.lastErrorText
        if !error.isEmpty {
            let label = makeLabel(HostText.t("Error: ") + HostText.t(error), style: .footnote)
            label.textColor = .systemRed
            views.append(label)
        }
        let enabled = UISwitch()
        enabled.isOn = opiTransferEnabled()
        enabled.addTarget(self, action: #selector(transferEnabledChanged(_:)), for: .valueChanged)
        views.append(makeRow([makeLabel("Enable cross-device transfer", style: .body), enabled], equal: false))
        views.append(makeNote("Turning it off stops discovery and transfer; when the app goes to the background the system suspends it and transfers may be interrupted."))
        addCard(views)
    }
    private func addDeviceNameCard() {
        let field = UITextField()
        field.text = service.customDeviceName
        field.placeholder = HostText.t("Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name")
        field.borderStyle = .roundedRect
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.clearButtonMode = .whileEditing
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let save = makeSmallButton("Save name") { [weak self, weak field] in
            guard let self, let field else { return }
            if let error = self.service.setDeviceName(field.text ?? "") {
                self.alert(error)
            } else {
                field.resignFirstResponder()
                OpiTransferRoutingState.shared.apply(to: self.service)
                self.reload()
            }
        }
        addCard([
            makeLabel("Device name", style: .headline),
            makeRow([field, save], equal: false),
            makeNote("Nearby devices see this name; Chinese, English letters, digits, - _; renaming restarts transfer automatically."),
        ])
    }
    private func addDeviceCard() {
        var views: [UIView] = [makeLabel("Nearby devices", style: .headline)]
        let peers = service.peers
        if peers.isEmpty {
            views.append(makeNote(
                "No devices found yet. Make sure both devices are on the same LAN, are paired, and Local Network access is allowed."))
        } else {
            for peer in peers {
                let name = peer.name.isEmpty ? String(peer.id.prefix(8)) : peer.name
                let title = makeLabel(name, style: .body)
                let meta = makeLabel(
                    "\(String(peer.id.prefix(8))) · "
                        + (peer.connected ? "Online" : "Offline") + " · "
                        + (peer.trusted ? "Trusted" : "Not paired"), style: .caption1)
                meta.textColor = .secondaryLabel
                let labels = UIStackView(arrangedSubviews: [title, meta])
                labels.axis = .vertical
                labels.spacing = 2
                labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
                let action = makeSmallButton(peer.trusted ? "Revoke" : "Pair") { [weak self] in
                    guard let self else { return }
                    if peer.trusted {
                        self.service.forget(peer.id)
                    } else {
                        self.service.pair(peer.id)
                    }
                    self.reload()
                }
                let row = UIStackView(arrangedSubviews: [labels, action])
                row.axis = .horizontal
                row.alignment = .center
                row.spacing = 8
                views.append(row)
            }
        }
        addCard(views)
    }
    private func addSendCard() {
        var views: [UIView] = [makeLabel("Send", style: .headline)]
        let sendable = service.peers.filter { $0.trusted && $0.connected }
        if let selected = selectedPeerId, !sendable.contains(where: { $0.id == selected }) {
            // 只和选中设备收发时保留目标（离线期间不改发别人，也不退化成广播）。
            if !OpiTransferRoutingState.shared.onlySelected {
                selectedPeerId = nil
                OpiTransferRoutingState.shared.peerId = ""
                OpiTransferRoutingState.shared.apply(to: service)
            }
        }
        let targetName = sendable.first { $0.id == selectedPeerId }?.name ?? ""
        let target = makeButton(
            "Send to: " + (targetName.isEmpty ? "Choose device" : targetName),
            filled: false) { [weak self] in
            self?.showTargetMenu()
        }
        target.isEnabled = !sendable.isEmpty
        views.append(target)
        let fileRow = makeRow([
            makeButton("Files…") { [weak self] in self?.showPicker(.files) },
            makeButton("Folder…") { [weak self] in self?.showPicker(.folder) },
            makeButton("Media…") { [weak self] in self?.showPicker(.media) },
        ])
        let textRow = makeRow([
            makeButton("Send text…") { [weak self] in self?.sendTextTapped() },
            makeButton("Send clipboard") { [weak self] in self?.sendClipboardTapped() },
        ])
        views.append(fileRow)
        views.append(textRow)
        for button in fileRow.arrangedSubviews.compactMap({ $0 as? UIButton }) {
            button.isEnabled = !sendable.isEmpty
        }
        let trustedCount = service.peers.filter { $0.trusted }.count
        for button in textRow.arrangedSubviews.compactMap({ $0 as? UIButton }) {
            button.isEnabled = trustedCount > 0
        }
        installRoutingToggle(in: &views)
        addCard(views)
    }
    private func addPendingCard() {
        let pending = service.pendingPairings
        guard !pending.isEmpty else { return }
        var views: [UIView] = [makeLabel("Pairing confirmation", style: .headline)]
        views.append(makeNote("Check that both devices show the same 6-digit code before trusting."))
        for item in pending {
            let name = item.name.isEmpty ? String(item.id.prefix(8)) : item.name
            let label = makeLabel("\(name) · \(item.sas)", style: .title3)
            label.font = .monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
            let accept = makeSmallButton("Trust") { [weak self] in
                self?.service.respondPairing(id: item.id, accept: true)
                self?.reload()
            }
            let reject = makeSmallButton("Reject") { [weak self] in
                self?.service.respondPairing(id: item.id, accept: false)
                self?.reload()
            }
            let row = makeRow([label, accept, reject], equal: false)
            views.append(row)
        }
        addCard(views)
    }
    private func addTransferCard() {
        var views: [UIView] = [makeLabel("Active and recent transfers", style: .headline)]
        let transfers = service.transfers
        if transfers.isEmpty {
            views.append(makeNote("No transfers yet. Incoming requests are shown here first and saved only after confirmation."))
        } else {
            for item in transfers {
                views.append(makeTransferRow(item))
            }
            if transfers.contains(where: { $0.state.isFinished }) {
                views.append(makeButton("Clear finished", filled: false) { [weak self] in
                    self?.service.clearFinished()
                    self?.reload()
                })
            }
        }
        addCard(views)
    }
    private func makeTransferRow(_ item: HostTransfer) -> UIView {
        let who = item.peerName.isEmpty ? String(item.peerId.prefix(8)) : item.peerName
        let direction = item.outgoing ? "Send → " : "Receive ← "
        let title = makeLabel(direction + who + " · " + HostText.t(item.state.title), style: .body)
        if item.state == .failed {
            title.textColor = .systemRed
        } else if item.state == .done {
            title.textColor = .systemGreen
        }
        var rows: [UIView] = [title]
        var detail: [String] = []
        if item.fileCount > 0 { detail.append("\(item.fileCount) " + HostText.t("items")) }
        if item.totalBytes > 0 {
            if item.state == .active {
                detail.append(OpiTransferLimits.bytes(item.transferredBytes) + " / "
                              + OpiTransferLimits.bytes(item.totalBytes))
            } else {
                detail.append(OpiTransferLimits.bytes(item.totalBytes))
            }
        }
        if !item.message.isEmpty { detail.append(HostText.t(item.message)) }
        if !detail.isEmpty {
            let label = makeLabel(detail.joined(separator: " · "), style: .caption1)
            label.textColor = .secondaryLabel
            rows.append(label)
        }
        if item.state == .active || item.state == .waiting {
            let progress = UIProgressView(progressViewStyle: .default)
            progress.progress = Float(item.progress)
            rows.append(progress)
        }
        var actions: [UIButton] = []
        if item.isIncomingOffer {
            actions.append(makeSmallButton("Receive") { [weak self] in
                self?.service.respondTransfer(id: item.id, accept: true)
                self?.reload()
            })
            actions.append(makeSmallButton("Reject") { [weak self] in
                self?.service.respondTransfer(id: item.id, accept: false)
                self?.reload()
            })
        } else if item.state == .active || item.state == .waiting {
            actions.append(makeSmallButton("Cancel") { [weak self] in
                self?.service.cancelTransfer(id: item.id)
                self?.reload()
            })
        } else if item.state == .done, !item.outgoing,
                  service.savedURL(for: item) != nil {
            actions.append(makeSmallButton("Open") { [weak self] in
                self?.shareSaved(item)
            })
        }
        if !actions.isEmpty { rows.append(makeRow(actions)) }
        let box = UIStackView(arrangedSubviews: rows)
        box.axis = .vertical
        box.spacing = 4
        return box
    }
    private func addNotes() {
        var views: [UIView] = [makeLabel("Notes", style: .headline)]
        let notes = [
            "Communicate only with paired/trusted devices; without an App Group this page and the keyboard extension have separate trust tables.",
            "At most 128 entries per transfer (including folders), 2 GiB per file, 8 GiB total; validated up front after selection.",
            "Text and clipboard go to all trusted devices by default; turning on “selected device only” exchanges only with the selected device and never pastes automatically.",
            "Received files are saved to the app's Documents/opi/<first 8 chars of transfer ID>; view them in Files → On My iPhone → Opi Input Method, then share to open when done.",
            "iOS suspends the app when it goes to the background: keep this page in the foreground or transfers may be interrupted.",
        ]
        for line in notes { views.append(makeNote(line)) }
        addCard(views)
    }
    // MARK: - 动作
    @objc private func refreshTapped() {
        service.refreshPeers()
        reload()
    }
    private func showTargetMenu() {
        let sendable = service.peers.filter { $0.trusted && $0.connected }
        guard !sendable.isEmpty else { return }
        let alert = UIAlertController(title: HostText.t("Send to"), message: nil,
                                      preferredStyle: .actionSheet)
        for peer in sendable {
            let name = peer.name.isEmpty ? String(peer.id.prefix(8)) : peer.name
            alert.addAction(UIAlertAction(title: name, style: .default) { [weak self] _ in
                self?.selectedPeerId = peer.id
                OpiTransferRoutingState.shared.peerId = peer.id
                if let self { OpiTransferRoutingState.shared.apply(to: self.service) }
                self?.reload()
            })
        }
        alert.addAction(UIAlertAction(title: HostText.t("Cancel"), style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY,
                                    width: 1, height: 1)
        }
        present(alert, animated: true)
    }
    private func sendTextTapped() {
        let box = UIAlertController(
            title: HostText.t("Send text"),
            message: HostText.t("Sends through trusted devices' clipboard channel (up to 256 KiB); never pastes automatically. For long text, copy first and send the clipboard instead."),
            preferredStyle: .alert)
        box.addTextField { field in
            field.placeholder = HostText.t("Enter text")
            field.autocapitalizationType = .none
        }
        box.addAction(UIAlertAction(title: HostText.t("Cancel"), style: .cancel))
        box.addAction(UIAlertAction(title: HostText.t("Send"), style: .default) { [weak self, weak box] _ in
            guard let self else { return }
            let text = box?.textFields?.first?.text ?? ""
            if let error = self.service.sendText(text) { self.alert(error) }
            self.reload()
        })
        present(box, animated: true)
    }
    private func sendClipboardTapped() {
        if let error = service.sendClipboard() {
            alert(error)
        } else {
            alert(HostText.t("Clipboard text sent"))
        }
        reload()
    }
    private func presentOffer(_ transfer: HostTransfer) {
        guard lastOfferedId != transfer.id, presentedViewController == nil else { return }
        lastOfferedId = transfer.id
        let who = transfer.peerName.isEmpty ? String(transfer.peerId.prefix(8)) : transfer.peerName
        let count = transfer.fileCount > 0 ? transfer.fileCount : transfer.files.count
        let size = OpiTransferLimits.bytes(transfer.totalBytes)
        let message = HostText.t("From ") + who + "\n\(count)" + HostText.t(" items · ")
            + "\(size)\n" + HostText.t("Saved to the app's Documents/opi after accepting.")
        let box = UIAlertController(title: HostText.t("Incoming transfer request"), message: message,
                                    preferredStyle: .alert)
        box.addAction(UIAlertAction(title: HostText.t("Receive"), style: .default) { [weak self] _ in
            self?.service.respondTransfer(id: transfer.id, accept: true)
            self?.reload()
        })
        box.addAction(UIAlertAction(title: HostText.t("Reject"), style: .destructive) { [weak self] _ in
            self?.service.respondTransfer(id: transfer.id, accept: false)
            self?.reload()
        })
        present(box, animated: true)
    }

    private func shareSaved(_ transfer: HostTransfer) {
        guard let url = service.savedURL(for: transfer) else { return }
        let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let pop = share.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY,
                                    width: 1, height: 1)
        }
        present(share, animated: true)
    }

    func alert(_ message: String) {
        let box = UIAlertController(title: nil, message: HostText.t(message), preferredStyle: .alert)
        box.addAction(UIAlertAction(title: HostText.t("OK"), style: .default))
        present(box, animated: true)
    }

    // MARK: - 控件

    func addCard(_ views: [UIView]) {
        let inner = UIStackView(arrangedSubviews: views)
        inner.axis = .vertical
        inner.spacing = 8
        inner.translatesAutoresizingMaskIntoConstraints = false
        let card = UIView()
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 12
        card.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            inner.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            inner.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            inner.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(card)
    }

    func makeRow(_ views: [UIView], equal: Bool = true) -> UIStackView {
        let row = UIStackView(arrangedSubviews: views)
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        if equal { row.distribution = .fillEqually }
        return row
    }

    private func makeButton(_ title: String, filled: Bool = true,
                            action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(HostText.t(title), for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        b.titleLabel?.adjustsFontForContentSizeCategory = true
        b.titleLabel?.numberOfLines = 0
        b.titleLabel?.textAlignment = .center
        if filled {
            b.backgroundColor = .systemBlue
            b.setTitleColor(.white, for: .normal)
        } else {
            b.backgroundColor = .tertiarySystemFill
            b.setTitleColor(.label, for: .normal)
        }
        b.layer.cornerRadius = 9
        b.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    func makeSmallButton(_ title: String,
                                 action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(HostText.t(title), for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .callout)
        b.backgroundColor = .tertiarySystemFill
        b.layer.cornerRadius = 7
        b.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        b.setContentHuggingPriority(.required, for: .horizontal)
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    func makeLabel(_ text: String, style: UIFont.TextStyle) -> UILabel {
        let label = UILabel()
        label.text = HostText.t(text)
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    func makeNote(_ text: String) -> UILabel {
        let label = makeLabel(text, style: .footnote)
        label.textColor = .secondaryLabel
        return label
    }
}
