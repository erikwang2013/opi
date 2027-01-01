// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 本机（Linux）没有 Swift 编译器，未编译；由 apple.yml 真编译。
//
// OpiTransferSettings.swift —— 设置窗「传输」页（macOS）。
// 发现/发送/进度全部来自 OpiClipService 快照；FFI 只在 OpiClipRunner 的线程上调用。
// 会话与信任表与剪贴板共用，但传输开关独立（默认关）。

import AppKit
import UniformTypeIdentifiers

extension OpiSettingsWindow {

    func buildTransfer() {
        let clip = OpiClipService.shared
        clip.onChange = { [weak self] in
            guard let self, self.page == .transfer, !self.transferFieldFocused() else { return }
            self.rebuildPage()
        }

        let previousTarget = transferTargetPopup?.selectedItem?.representedObject as? String
        transferTargetPopup = nil
        setPageHeight(760)
        label("Cross-device transfer", y: 8, size: 18, bold: true)
        note("Send and receive files, folders, media, text, and plain-text clipboard over the same LAN. Sent only to paired/trusted online devices; pairing codes must match on both ends. Off by default.",
             y: 34, height: 40)

        let state = clip.isTransferEnabled
            ? (clip.isRunning ? OpiText.t("Running") : OpiText.t("Starting or failed"))
            : OpiText.t("Stopped")
        label(OpiText.t("This device: ") + "\(clip.deviceName) · \(state)", y: 82, size: 12,
              color: .secondaryLabelColor)
        var y: CGFloat = 106
        let nameField = NSTextField(frame: NSRect(x: 0, y: y, width: 220, height: 24))
        nameField.stringValue = clip.customDeviceName
        nameField.placeholderString = OpiText.t("Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name")
        host?.addSubview(nameField)
        transferNameField = nameField
        button("Save name", x: 230, y: y, w: 100, action: #selector(transferDeviceNameSaved(_:)))
        label(OpiText.t("Chinese characters, ASCII letters, digits, - - _ _; renaming restarts transfer automatically"),
              x: 340, y: y + 2, size: 11, color: .secondaryLabelColor)
        y += 34
        let dirField = NSTextField(frame: NSRect(x: 0, y: y, width: 300, height: 24))
        dirField.stringValue = clip.transferSaveDir
        dirField.placeholderString = OpiText.t("Absolute path; leave empty for ~/Downloads/opi")
        host?.addSubview(dirField)
        transferSaveDirField = dirField
        button("Choose folder…", x: 310, y: y, w: 100, action: #selector(transferSaveDirPick(_:)))
        button("Save folder", x: 410, y: y, w: 100, action: #selector(transferSaveDirSaved(_:)))
        y += 26
        note("Received files are saved here (each transfer gets a subfolder named after the first 8 chars of its ID); empty = ~/Downloads/opi. “Choose folder…” is equivalent to entering an absolute path.", y: y, height: 34)
        y += 40
        checkbox("Receive by default (transfers from paired devices are saved directly to the receive folder)", y: y,
                 on: clip.transferAutoAccept,
                 action: #selector(transferAutoAcceptChanged(_:)))
        y += 36
        let error = clip.lastErrorText
        if !error.isEmpty {
            label(OpiText.t("Error: ") + OpiText.t(error), y: y, size: 12, color: .systemRed)
            y += 24
        }

        checkbox("Enable cross-device transfer (off by default)", y: y, on: clip.isTransferEnabled,
                 action: #selector(transferEnableChanged(_:)))
        y += 36

        let pending = clip.pendingPairings
        if !pending.isEmpty {
            label("Pairing confirmation", y: y, size: 14, bold: true)
            y += 26
            for (index, item) in pending.enumerated() {
                let who = item.name.isEmpty ? OpiText.t("Unnamed device") : item.name
                label(who + (item.incoming ? OpiText.t(" requests pairing") : OpiText.t(" pairing")),
                      y: y, size: 13)
                label(item.sas, y: y + 18, size: 24, bold: true, color: .systemTeal)
                button("Trust", x: 240, y: y + 14, w: 90,
                       action: #selector(clipPairAnswer(_:)), tag: index * 2 + 1)
                button("Reject", x: 338, y: y + 14, w: 90,
                       action: #selector(clipPairAnswer(_:)), tag: index * 2)
                y += 58
            }
            note("Confirm that the other device shows the same 6-digit code before trusting it.", y: y, height: 20)
            y += 26
        }

        label("Nearby devices", y: y, size: 14, bold: true)
        y += 24
        let peers = clip.peers
        if peers.isEmpty {
            note("No devices found yet. Make sure both devices are on the same LAN and have transfer enabled; macOS 15+ requests Local Network permission on first listen.", y: y, height: 34)
            y += 40
        } else {
            for peer in peers {
                let name = peer.name.isEmpty ? OpiText.t("Unnamed device") : peer.name
                label(name, y: y, size: 13)
                let meta = "\(String(peer.id.prefix(8))) · "
                    + OpiText.t(peer.connected ? "Online" : "Offline")
                    + " · " + OpiText.t(peer.trusted ? "Trusted" : "Not paired")
                label(meta, y: y + 18, size: 11, color: .secondaryLabelColor)
                let action = button(peer.trusted ? "Revoke" : "Pair",
                                    x: contentWidth - 110, y: y + 4, w: 100,
                                    action: #selector(clipPeerAction(_:)))
                action.toolTip = peer.id
                action.isEnabled = peer.trusted || peer.connected
                y += 44
            }
        }
        button("Refresh devices", y: y + 2, w: 110, action: #selector(clipRefresh(_:)))
        y += 44

        label("Send to", y: y, size: 14, bold: true)
        y += 26
        let sendable = peers.filter { $0.trusted && $0.connected }
        var titles = sendable.map { peer -> String in
            let name = peer.name.isEmpty ? OpiText.t("Unnamed device") : peer.name
            return name + " · " + OpiText.t("Online")
        }
        if titles.isEmpty { titles = [OpiText.t("No paired online devices")] }
        let target = popup(titles, x: 0, y: y, w: 320, selected: 0,
                           action: #selector(transferTargetChanged(_:)))
        for (index, peer) in sendable.enumerated() {
            target.menu?.item(at: index)?.representedObject = peer.id
        }
        let persistedTarget = previousTarget
            ?? UserDefaults.standard.string(forKey: "OpiClipSelectedPeer")
        if let persistedTarget, let index = sendable.firstIndex(where: { $0.id == persistedTarget }) {
            target.selectItem(at: index)
        }
        target.isEnabled = !sendable.isEmpty
        transferTargetPopup = target
        y += 38

        checkbox("Send/receive text/clipboard with selected device only", y: y,
                 on: UserDefaults.standard.bool(forKey: "OpiClipOnlySelected"),
                 action: #selector(transferOnlySelectedChanged(_:)))
        y += 36
        applyTextRoutes()

        let canSend = !sendable.isEmpty && clip.isTransferEnabled
        sendButton("Choose files…", y: y, x: 0, action: #selector(transferPickFiles(_:)),
                   enabled: canSend)
        sendButton("Choose folder…", y: y, x: 130, action: #selector(transferPickFolder(_:)),
                   enabled: canSend)
        sendButton("Choose media…", y: y, x: 260, action: #selector(transferPickMedia(_:)),
                   enabled: canSend)
        y += 34
        sendButton("Send text…", y: y, x: 0, action: #selector(transferSendText(_:)),
                   enabled: clip.isTransferEnabled)
        sendButton("Send clipboard", y: y, x: 130, w: 120,
                   action: #selector(transferSendClipboard(_:)), enabled: clip.isTransferEnabled)
        y += 42
        note("Text and clipboard go to all trusted devices by default; check “selected device only” to exchange only with the selected device. Files/folders use the transfer channel and go only to the device selected above.",
             y: y, height: 34)
        y += 42

        label("Active and recent transfers", y: y, size: 14, bold: true)
        y += 24
        let transfers = clip.transfers
        if transfers.isEmpty {
            note("No transfers yet. Incoming requests appear here first and are saved only after confirmation.", y: y, height: 20)
            y += 28
        } else {
            for item in transfers {
                y = transferRow(item, y: y)
            }
            button("Clear finished", y: y, w: 110, action: #selector(transferClear(_:)))
            y += 38
        }

        label("Notes", y: y, size: 14, bold: true)
        y += 24
        let notes = [
            "· Communicate only with paired/trusted devices; the trust table lives in the core and is shared with the clipboard page.",
            "· At most 128 entries per transfer (including folders), 2 GiB per file, 8 GiB total; validated up front after selection.",
            "· Received transfers are saved under “Receive folder”/<first 8 chars of transfer ID> (default ~/Downloads/opi); click “Open” when done.",
            "· Keep the settings process running during transfers; cancel also notifies the peer.",
        ]
        for line in notes {
            note(line, y: y, height: 20)
            y += 20
        }
        setPageHeight(y + 16)
    }

    // MARK: - 控件

    @discardableResult
    private func sendButton(_ title: String, y: CGFloat, x: CGFloat, w: CGFloat = 120,
                            action: Selector, enabled: Bool) -> NSButton {
        let b = button(title, x: x, y: y, w: w, action: action)
        b.isEnabled = enabled
        return b
    }

    /// 一条传输：状态 + 进度条 + 取消/接收/拒绝/打开。
    private func transferRow(_ item: OpiTransfer, y: CGFloat) -> CGFloat {
        let who = item.peerName.isEmpty ? OpiText.t("Unknown device") : item.peerName
        let direction = item.outgoing ? OpiText.t("Send → ") : OpiText.t("Receive ← ")
        let color: NSColor = item.state == .failed ? .systemRed
            : item.state == .done ? .systemGreen : .labelColor
        label(direction + who + " · " + OpiText.t(item.state.title),
              y: y, w: contentWidth - 230, size: 13, color: color)

        if item.state == .active || item.state == .waiting {
            let bar = NSProgressIndicator(
                frame: NSRect(x: 0, y: y + 22, width: contentWidth - 230, height: 8))
            bar.style = .bar
            if item.totalBytes == 0 || item.state == .waiting {
                bar.isIndeterminate = true
                bar.startAnimation(nil)
            } else {
                bar.minValue = 0
                bar.maxValue = 1
                bar.doubleValue = item.progress
            }
            host?.addSubview(bar)
        }

        var detail: [String] = []
        if item.fileCount > 0 {
            if item.state == .active {
                detail.append(String(format: OpiText.t("Item %d/%d"), min(item.fileIndex + 1, item.fileCount), item.fileCount))
            } else {
                detail.append(String(format: OpiText.t("%d items"), item.fileCount))
            }
        }
        if item.totalBytes > 0 {
            if item.state == .active {
                detail.append(OpiTransferLimits.bytes(item.transferredBytes) + " / "
                              + OpiTransferLimits.bytes(item.totalBytes))
            } else {
                detail.append(OpiTransferLimits.bytes(item.totalBytes))
            }
        }
        if !item.message.isEmpty { detail.append(OpiText.t(item.message)) }
        label(detail.joined(separator: " · "), y: y + 34, w: contentWidth - 230,
              size: 11, color: .secondaryLabelColor)

        if item.isIncomingOffer {
            let accept = button("Receive", x: contentWidth - 110, y: y, w: 100,
                                action: #selector(transferAccept(_:)))
            accept.toolTip = item.id
            let reject = button("Reject", x: contentWidth - 218, y: y, w: 100,
                                action: #selector(transferReject(_:)))
            reject.toolTip = item.id
        } else if item.state == .active || item.state == .waiting {
            let cancel = button("Cancel", x: contentWidth - 110, y: y, w: 100,
                                action: #selector(transferCancel(_:)))
            cancel.toolTip = item.id
        } else if item.state == .done, !item.outgoing, item.savedDir != nil {
            let open = button("Open", x: contentWidth - 110, y: y, w: 100,
                              action: #selector(transferOpen(_:)))
            open.toolTip = item.id
        }
        return y + 58
    }

    // MARK: - 动作

    @objc func transferDeviceNameSaved(_ sender: Any?) {
        guard let field = transferNameField else { return }
        if let error = OpiClipService.shared.setDeviceName(field.stringValue) {
            alert(error)
        }
        rebuildPage()
    }

    @objc func transferSaveDirSaved(_ sender: Any?) {
        guard let field = transferSaveDirField else { return }
        if let error = OpiClipService.shared.setTransferSaveDir(field.stringValue) {
            alert(error)
        }
        rebuildPage()
    }

    @objc func transferSaveDirPick(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        transferSaveDirField?.stringValue = url.path
        if let error = OpiClipService.shared.setTransferSaveDir(url.path) {
            alert(error)
        }
        rebuildPage()
    }

    @objc func transferEnableChanged(_ sender: NSButton) {
        OpiClipService.shared.setTransferEnabled(sender.state == .on)
        rebuildPage()
    }

    @objc func transferAutoAcceptChanged(_ sender: NSButton) {
        OpiClipService.shared.transferAutoAccept = sender.state == .on
    }

    /// 正在编辑名称/目录输入框时跳过 onChange 的整页重建（否则进度事件会清掉输入与焦点）。
    private func transferFieldFocused() -> Bool {
        host?.window?.firstResponder is NSText
    }

    @objc func transferTargetChanged(_ sender: NSPopUpButton) {
        if let peer = sender.selectedItem?.representedObject as? String {
            UserDefaults.standard.set(peer, forKey: "OpiClipSelectedPeer")
        }
        applyTextRoutes()
    }

    @objc func transferOnlySelectedChanged(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: "OpiClipOnlySelected")
        applyTextRoutes()
    }

    private func applyTextRoutes() {
        let only = UserDefaults.standard.bool(forKey: "OpiClipOnlySelected")
        guard only else {
            OpiClipService.shared.setTextRoutes(peerId: "")
            return
        }
        let peer = UserDefaults.standard.string(forKey: "OpiClipSelectedPeer") ?? ""
        // 未选设备时用占位 id 阻断（空串 = 全部已配对设备，不能拿来「关闭」）。
        OpiClipService.shared.setTextRoutes(
            peerId: peer.isEmpty ? "00000000000000000000000000000000" : peer)
    }

    @objc func transferPickFiles(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        sendChosen(panel.urls)
    }

    @objc func transferPickFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        guard panel.runModal() == .OK else { return }
        sendChosen(panel.urls)
    }

    @objc func transferPickMedia(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .movie, .audio]
        guard panel.runModal() == .OK else { return }
        sendChosen(panel.urls)
    }

    private func sendChosen(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard let peerId = transferTargetPopup?.selectedItem?.representedObject as? String else {
            alert("Select a paired online device first")
            return
        }
        if let error = OpiClipService.shared.sendFiles(urls, to: peerId) {
            alert(error)
        } else {
            OpiStatusBar.shared.showNotice(OpiText.t("Transfer submitted"))
        }
        rebuildPage()
    }

    @objc func transferSendText(_ sender: Any?) {
        let box = NSAlert()
        box.messageText = OpiText.t("Send text")
        box.informativeText = OpiText.t(
            "Sends through trusted devices' clipboard channel (up to 256 KiB); never pastes automatically.")
        box.addButton(withTitle: OpiText.t("Send"))
        box.addButton(withTitle: OpiText.t("Cancel"))
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 420, height: 120))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: 420, height: 120))
        text.isRichText = false
        text.font = .systemFont(ofSize: 13)
        scroll.documentView = text
        box.accessoryView = scroll
        box.window.initialFirstResponder = text
        guard box.runModal() == .alertFirstButtonReturn else { return }
        if let error = OpiClipService.shared.sendText(text.string) {
            alert(error)
        } else {
            OpiStatusBar.shared.showNotice(OpiText.t("Text sent"))
        }
        rebuildPage()
    }

    @objc func transferSendClipboard(_ sender: Any?) {
        if let error = OpiClipService.shared.sendClipboardText() {
            alert(error)
        } else {
            OpiStatusBar.shared.showNotice(OpiText.t("Clipboard text sent"))
        }
        rebuildPage()
    }

    @objc func transferAccept(_ sender: NSButton) {
        guard let id = sender.toolTip else { return }
        OpiClipService.shared.respondTransfer(id: id, accept: true)
        rebuildPage()
    }

    @objc func transferReject(_ sender: NSButton) {
        guard let id = sender.toolTip else { return }
        OpiClipService.shared.respondTransfer(id: id, accept: false)
        rebuildPage()
    }

    @objc func transferCancel(_ sender: NSButton) {
        guard let id = sender.toolTip else { return }
        OpiClipService.shared.cancelTransfer(id: id)
        rebuildPage()
    }

    @objc func transferOpen(_ sender: NSButton) {
        guard let id = sender.toolTip,
              let item = OpiClipService.shared.transfers.first(where: { $0.id == id }) else {
            return
        }
        OpiClipService.shared.openSavedDir(for: item)
    }

    @objc func transferClear(_ sender: Any?) {
        OpiClipService.shared.clearFinishedTransfers()
        rebuildPage()
    }
}
