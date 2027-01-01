// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 文本/剪贴板定向路由（2026-11-04）：只和选中设备收发。单独成文件守 500 行门禁。

import UIKit

extension OpiTransferService {
    /// 空串 = 全部已配对设备；非空 = 只和该设备收发文本/剪贴板。
    func setTextRoutes(peerId: String) {
        runner.setTextRoutes(sendPeer: peerId, receivePeer: peerId)
    }

    /// 停止/重建内核前：未完成传输标失败并释放安全作用域 URL（旧句柄丢了，等不到终态事件）。
    func abortActiveTransfers(_ reason: String) {
        var changed = false
        withLock {
            for i in transfersCache.indices where !transfersCache[i].state.isFinished {
                transfersCache[i].state = .failed
                transfersCache[i].message = reason
                changed = true
            }
        }
        releaseAllAccess()
        if changed { notifyMain() }
    }
}

final class OpiTransferRoutingState {
    static let shared = OpiTransferRoutingState()
    private let onlyKey = "OpiClipOnlySelected"
    private let peerKey = "OpiClipSelectedPeer"
    /// 只和选中设备收发但还没选设备时推给内核的占位 id（空串在核心里 = 全部设备）。
    static let blockPeerId = "00000000000000000000000000000000"

    var onlySelected: Bool {
        get { UserDefaults.standard.bool(forKey: onlyKey) }
        set { UserDefaults.standard.set(newValue, forKey: onlyKey) }
    }
    var peerId: String {
        get { UserDefaults.standard.string(forKey: peerKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: peerKey) }
    }

    func apply(to service: OpiTransferService) {
        if onlySelected {
            let target = peerId.isEmpty ? Self.blockPeerId : peerId
            service.setTextRoutes(peerId: target)
        } else {
            service.setTextRoutes(peerId: "")
        }
    }
}

extension TransferViewController {
    /// 页面出现/内核重启后：恢复持久化的选中设备并推一次路由。
    func restoreRoutingState() {
        let state = OpiTransferRoutingState.shared
        if selectedPeerId == nil, !state.peerId.isEmpty {
            selectedPeerId = state.peerId
        }
        state.apply(to: service)
    }

    func installRoutingToggle(in views: inout [UIView]) {
        let title = UILabel()
        title.text = HostText.t("Send/receive text/clipboard with selected device only")
        title.font = .preferredFont(forTextStyle: .subheadline)
        title.numberOfLines = 0
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let toggle = UISwitch()
        toggle.isOn = OpiTransferRoutingState.shared.onlySelected
        toggle.addAction(UIAction { [weak self] _ in
            OpiTransferRoutingState.shared.onlySelected = toggle.isOn
            guard let self else { return }
            OpiTransferRoutingState.shared.apply(to: self.service)
        }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [title, toggle])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        views.append(row)
    }
}
