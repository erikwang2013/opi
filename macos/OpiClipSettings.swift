// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 本机（Linux）没有 Swift 编译器，未编译；由 apple.yml 真编译。
//
// OpiClipSettings.swift —— 设置窗「剪贴板」页（语义对照桌面 ClipPage.kt）。
// 只显示元数据：设备、在线/信任状态、待确认 SAS、最近来源、错误。
// **不显示剪贴板文本**；状态全部经 OpiClipService 的快照（不碰 FFI 句柄）。

import AppKit

extension OpiSettingsWindow {

    func buildClipboard() {
        let clip = OpiClipService.shared
        // 事件/后台状态变化时重画本页（别的页不动）。
        clip.onChange = { [weak self] in
            guard let self, self.page == .clip else { return }
            self.rebuildPage()
        }

        setPageHeight(720)
        label("Cross-device clipboard", y: 8, size: 18, bold: true)
        note("Sync plain-text clipboard over the same LAN: LAN discovery + encrypted sessions. Off by default; both ends must show the same 6-digit confirmation code when pairing. Remote content is written only to the clipboard and never pasted automatically.",
             y: 34, height: 40)

        let state = clip.isEnabled
            ? (clip.isRunning ? OpiText.t("Running") : OpiText.t("Starting or failed"))
            : OpiText.t("Stopped")
        label(OpiText.t("This device: ") + "\(clip.deviceName) · \(state)", y: 82, size: 12,
              color: .secondaryLabelColor)

        var y: CGFloat = 106
        let error = clip.lastErrorText
        if !error.isEmpty {
            label(OpiText.t("Error: ") + OpiText.t(error), y: y, size: 12, color: .systemRed)
            y += 24
        }
        if let source = clip.lastSourceText {
            label(OpiText.t("Last source: ") + source
                  + OpiText.t(" (written to this device's clipboard; not pasted automatically)"),
                  y: y, size: 12, color: .systemTeal)
            y += 26
        }

        checkbox("Enable cross-device clipboard (off by default)", y: y, on: clip.isEnabled,
                 action: #selector(clipEnableChanged(_:)))
        y += 40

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

        label("Discovered devices", y: y, size: 14, bold: true)
        y += 26
        let peers = clip.peers
        if peers.isEmpty {
            note("No devices found yet. Make sure both devices are on the same LAN and have this switch on; macOS 15+ requests Local Network permission on first listen.", y: y, height: 34)
            y += 40
        } else {
            for peer in peers {
                let name = peer.name.isEmpty ? "Unnamed device" : peer.name
                label(name, y: y, size: 13)
                let meta = "\(String(peer.id.prefix(8))) · "
                    + OpiText.t(peer.connected ? "Online" : "Offline")
                    + " · " + OpiText.t(peer.trusted ? "Trusted" : "Not paired")
                label(meta, y: y + 18, size: 11, color: .secondaryLabelColor)
                let action = button(peer.trusted ? "Revoke" : "Pair",
                                    x: contentWidth - 110, y: y + 4, w: 100,
                                    action: #selector(clipPeerAction(_:)))
                action.toolTip = peer.id // 列表可能刷新，按 ID 而不是下标操作
                action.isEnabled = peer.trusted || peer.connected
                y += 44
            }
        }
        button("Refresh devices", y: y + 2, w: 110, action: #selector(clipRefresh(_:)))
        y += 44

        label("Stop all", y: y, size: 14, bold: true)
        y += 24
        note("Turn the switch off and release the listener. Paired devices keep their trust and work again when you turn it back on.",
             y: y, height: 20)
        button("Stop sharing", y: y + 24, w: 120, action: #selector(clipStopAll(_:)))
        y += 66

        label("Security & network", y: y, size: 14, bold: true)
        y += 24
        let notes = [
            "· Off by default; when enabled it communicates only on the LAN (LAN discovery + encrypted sessions).",
            "· Pairing requires both ends to verify the same 6-digit code; remote content is written to the clipboard only and never pasted automatically.",
            "· Clipboard content is never recorded and no history is kept; the state file stores only device identity and the trust table.",
            "· On first listen the system asks for Local Network permission; if denied, the feature is unavailable until you allow it in System Settings.",
        ]
        for line in notes {
            note(line, y: y, height: 20)
            y += 20
        }
        setPageHeight(y + 16)
    }

    // MARK: - 动作

    @objc func clipEnableChanged(_ sender: NSButton) {
        OpiClipService.shared.setEnabled(sender.state == .on)
        rebuildPage()
    }

    /// tag = index * 2 + 1（信任）/ index * 2（拒绝）。
    @objc func clipPairAnswer(_ sender: NSButton) {
        OpiClipService.shared.respondPending(at: sender.tag / 2, accept: sender.tag % 2 == 1)
        rebuildPage()
    }

    @objc func clipPeerAction(_ sender: NSButton) {
        guard let id = sender.toolTip else { return }
        if OpiClipService.shared.peers.first(where: { $0.id == id })?.trusted == true {
            OpiClipService.shared.forget(id)
        } else {
            OpiClipService.shared.pair(id)
        }
        rebuildPage()
    }

    @objc func clipRefresh(_ sender: Any?) {
        OpiClipService.shared.refresh()
        rebuildPage()
    }

    @objc func clipStopAll(_ sender: NSButton) {
        OpiClipService.shared.stopAll()
        rebuildPage()
    }
}
