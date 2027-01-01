// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 本机（Linux）没有 Swift 编译器，未编译；由 apple.yml 真编译。
//
// 跨设备剪贴板（macOS 宿主）。内核（opi-clip）挂在 IMK 常驻进程里 ——
// C 句柄线程绑定，所有 FFI 调用都在 `OpiClipRunner` 的专用线程上（shared/apple/）。
// 本文件只做三件平台相关的事：
//   1. NSPasteboard changeCount 轮询（~0.5s，只处理纯文本）；
//   2. 收到远端文本后写入本机剪贴板（**不自动粘贴**、不记录内容）；
//   3. 菜单/设置页用的状态快照（对端、待确认 SAS、最近来源、错误）。
//
// 防回环有两道：内核按内容哈希抑制（PublishOutcome::SuppressedLoop），
// 本层写入后把 changeCount 对齐，watcher 不会再把同一份内容发出去。
//
// 开关默认关（UserDefaults 键 `ClipEnabled`）；`applyPersisted()` 在 main.swift 调。
// 隐私：不打印剪贴板内容，日志只有设备名/ID/长度/错误。

import AppKit
import Foundation

struct OpiClipPeer: Equatable {
    let id: String
    let name: String
    let address: String
    let trusted: Bool
    let connected: Bool
}

struct OpiClipPending: Equatable {
    let id: String
    let name: String
    let sas: String
    let incoming: Bool
}

final class OpiClipService {
    static let shared = OpiClipService()
    /// 与 core 的 DEFAULT_DISCOVERY_PORT 一致（crates/opi-clip/src/types.rs）。
    static let discoveryPort = 45888
    /// 与 core 的文本上限一致（UTF-8 字节）。
    private static let maxTextBytes = 256 * 1024

    /// 状态变化（主线程）。设置页用它就地重画；菜单每次打开现读快照。
    var onChange: (() -> Void)?

    let runner = OpiClipRunner()
    let lock = NSLock()
    private var enabled = false
    private var transferEnabled = false
    private var peersCache: [OpiClipPeer] = []
    private var pendingCache: [OpiClipPending] = []
    /// 进行中/已完成的传输（README：UI 只读这份快照，不碰 FFI 句柄）。
    var transferCache: [OpiTransfer] = []
    /// 传输期间要保持打开的安全作用域 URL（iOS 宿主；macOS 通常为空）。
    var transferAccessCache: [String: [URL]] = [:]
    private var running = false
    var errorText = ""
    private var sourceName: String?
    private var pasteboardTimer: Timer?
    private var lastChangeCount = NSPasteboard.general.changeCount

    private init() {
        runner.onEvent = { [weak self] event in self?.handleEvent(event) }
        runner.onPeers = { [weak self] list in self?.handlePeers(list) }
        runner.onState = { [weak self] running, error in self?.handleState(running, error) }
    }

    // MARK: - 快照（主线程读）

    var isEnabled: Bool { enabled }
    var isTransferEnabled: Bool { transferEnabled }
    var isRunning: Bool { withLock { running } }
    var peers: [OpiClipPeer] { withLock { peersCache } }
    var transfers: [OpiTransfer] { withLock { transferCache } }
    var pendingPairings: [OpiClipPending] { withLock { pendingCache } }
    var lastErrorText: String { withLock { errorText } }
    var lastSourceText: String? { withLock { sourceName } }
    var deviceName: String { Self.localDeviceName() }

    /// 用户填的自定义名（空 = 系统默认）。
    var customDeviceName: String { OpiSettingsStore.string("DeviceName", default: "") }

    /// 校验并保存设备名；返回 nil = 成功，非 nil = 给用户看的原因。运行中会重建内核。
    @discardableResult
    func setDeviceName(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = Self.deviceNameError(name) { return error }
        let wasRunning = withLock { running }
        if wasRunning { abortActiveTransfers("Device name changed; transfer restarted"); runner.stop() }
        OpiSettingsStore.set("DeviceName", name)
        if wasRunning {
            runner.start(configJSON: Self.configJSON(deviceName: Self.localDeviceName()))
        }
        onChange?()
        return nil
    }

    // MARK: - 生命周期

    /// main.swift 启动时调用：只按落盘开关决定是否启动，不碰剪贴板内容。
    /// 剪贴板与传输共用同一个内核；任一开关打开就启动节点。
    func applyPersisted() {
        enabled = OpiSettingsStore.bool("ClipEnabled", default: false)
        transferEnabled = OpiSettingsStore.bool("TransferEnabled", default: false)
        guard enabled || transferEnabled else { return }
        lastChangeCount = NSPasteboard.general.changeCount
        runner.start(configJSON: Self.configJSON(deviceName: Self.localDeviceName()))
        if enabled { startPasteboardWatch() }
    }

    func setEnabled(_ on: Bool) {
        guard on != enabled else { return }
        enabled = on
        OpiSettingsStore.set("ClipEnabled", on)
        if on {
            // 从当前计数起算：启动前就存在的剪贴板内容不该被广播。
            lastChangeCount = NSPasteboard.general.changeCount
            runner.start(configJSON: Self.configJSON(deviceName: Self.localDeviceName()))
            startPasteboardWatch()
        } else {
            pasteboardTimer?.invalidate()
            pasteboardTimer = nil
            withLock { sourceName = nil }
            stopIfIdle()
        }
        onChange?()
    }

    /// 传输开关与剪贴板开关共用内核：只开传输时不轮询剪贴板（自动剪贴板仍归剪贴板开关）。
    func setTransferEnabled(_ on: Bool) {
        guard on != transferEnabled else { return }
        transferEnabled = on
        OpiSettingsStore.set("TransferEnabled", on)
        if on {
            runner.start(configJSON: Self.configJSON(deviceName: Self.localDeviceName()))
        } else {
            abortActiveTransfers("Transfer service stopped")
            withLock { pendingCache = []; transferCache = [] }
            stopIfIdle()
        }
        onChange?()
    }

    private func stopIfIdle() {
        guard !enabled, !transferEnabled else { return }
        abortActiveTransfers("Transfer service stopped")
        runner.stop()
        withLock {
            peersCache = []
            pendingCache = []
            transferCache = []
            running = false
            errorText = ""
            sourceName = nil
        }
    }

    /// 「一键停止」= 关两个开关并释放端口；信任表保留（核心负责落盘）。
    func stopAll() {
        enabled = false
        transferEnabled = false
        OpiSettingsStore.set("ClipEnabled", false)
        OpiSettingsStore.set("TransferEnabled", false)
        pasteboardTimer?.invalidate()
        pasteboardTimer = nil
        stopIfIdle()
        onChange?()
    }

    func pair(_ peerId: String) {
        runner.pair(peerId)
    }

    func forget(_ peerId: String) {
        runner.forget(peerId)
        withLock { pendingCache.removeAll { $0.id == peerId } }
        onChange?()
    }

    func refresh() {
        runner.refreshPeers()
    }

    /// 接受/拒绝第 index 条待确认配对（菜单与设置页共用；按下标取当时的快照）。
    func respondPending(at index: Int, accept: Bool) {
        let pending = withLock {
            pendingCache.indices.contains(index) ? pendingCache[index] : nil
        }
        guard let pending else { return }
        runner.confirm(pending.id, accept: accept)
        withLock { pendingCache.removeAll { $0.id == pending.id } }
        onChange?()
    }

    // MARK: - 本机 → 远端（主线程轮询）

    private func startPasteboardWatch() {
        pasteboardTimer?.invalidate()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.pollPasteboard()
        }
        // .common：菜单/设置窗跟踪期间也要跑。
        RunLoop.main.add(timer, forMode: .common)
        pasteboardTimer = timer
    }

    private func pollPasteboard() {
        guard enabled else { return }
        let pasteboard = NSPasteboard.general
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        // 只处理纯文本：图片/文件/HTML 等没有 string 表示就跳过。
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else { return }
        guard text.utf8.count <= Self.maxTextBytes else {
            withLock { errorText = "Local clipboard text exceeds 256 KiB and was not sent" }
            onChange?()
            return
        }
        runner.publish(text)
    }

    // MARK: - 远端 → 本机

    private func receive(_ text: String, fromId id: String) {
        guard enabled else { return } // 关闭瞬间还在队列里的事件不写剪贴板
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let ok = pasteboard.setString(text, forType: .string)
        // 自己写入的回声：直接对齐计数，watcher 不会把同一份内容再发布一次。
        lastChangeCount = pasteboard.changeCount
        // peerName 自己上锁（NSLock 不可重入），先算再进临界区。
        let name = peerName(id)
        withLock {
            sourceName = name
            errorText = ok ? "" : "Received remote text but failed to write it to the local clipboard"
        }
        onChange?()
    }

    // MARK: - Runner 回调（剪贴板线程）

    private func handleEvent(_ event: [String: Any]) {
        guard let type = event["type"] as? String else { return }
        let id = event["instance_id"] as? String ?? ""
        switch type {
        case "clipboard_received":
            guard let text = event["text"] as? String else { return }
            // 写剪贴板必须回主线程（AppKit）。
            DispatchQueue.main.async { [weak self] in self?.receive(text, fromId: id) }
        case "pairing_prompt":
            let sas = event["sas"] as? String ?? ""
            let incoming = event["incoming"] as? Bool ?? false
            let eventName = event["name"] as? String ?? ""
            let name = eventName.isEmpty ? peerName(id) : eventName
            withLock {
                pendingCache.removeAll { $0.id == id }
                pendingCache.append(OpiClipPending(id: id, name: name, sas: sas, incoming: incoming))
            }
            notifyMain()
        case "pairing_finished":
            let trusted = event["trusted"] as? Bool ?? false
            let reason = event["reason"] as? String ?? "Peer rejected or timed out"
            withLock {
                pendingCache.removeAll { $0.id == id }
                errorText = trusted ? "" : "Pairing incomplete: \(reason)"
            }
            notifyMain()
        case "send_failed":
            withLock { errorText = "Send failed: peer offline or session closed" }
            notifyMain()
        case "transfer_offer", "transfer_progress", "transfer_completed",
             "transfer_failed", "transfer_canceled":
            handleTransferEvent(type: type, event: event)
        case "error":
            withLock { errorText = event["message"] as? String ?? "Clipboard core error" }
            notifyMain()
        default:
            break
        }
    }

    private func handlePeers(_ list: [[String: Any]]) {
        let parsed: [OpiClipPeer] = list.compactMap { dict in
            guard let id = dict["instance_id"] as? String else { return nil }
            return OpiClipPeer(
                id: id,
                name: dict["name"] as? String ?? "",
                address: dict["address"] as? String ?? "",
                trusted: dict["trusted"] as? Bool ?? false,
                connected: dict["connected"] as? Bool ?? false
            )
        }.sorted {
            if $0.connected != $1.connected { return $0.connected }
            if $0.trusted != $1.trusted { return $0.trusted }
            return $0.name < $1.name
        }
        let changed = withLock { () -> Bool in
            let peersChanged = parsed != peersCache
            if peersChanged { peersCache = parsed }
            // pairing_prompt 可能早于对端快照到达：用快照补上显示名。
            let named = pendingCache.map { pending in
                let name = parsed.first { $0.id == pending.id }?.name ?? ""
                guard !name.isEmpty, name != pending.name else { return pending }
                return OpiClipPending(
                    id: pending.id, name: name, sas: pending.sas, incoming: pending.incoming)
            }
            let pendingChanged = named != pendingCache
            pendingCache = named
            return peersChanged || pendingChanged
        }
        if changed { notifyMain() }
    }

    private func handleState(_ nowRunning: Bool, _ message: String) {
        let changed = withLock { () -> Bool in
            guard running != nowRunning || errorText != message else { return false }
            running = nowRunning
            errorText = message
            return true
        }
        if changed {
            notifyMain()
            if nowRunning {
                // 内核（重）启动后推一次持久化的定向路由，避免退回广播。
                DispatchQueue.main.async { [weak self] in self?.applyPersistedTextRoutes() }
            }
        }
    }

    /// 启动后按持久化设置推定向路由（onlySelected 且无选中设备 → 占位 id 阻断广播）。
    func applyPersistedTextRoutes() {
        guard UserDefaults.standard.bool(forKey: "OpiClipOnlySelected") else { return }
        let peer = UserDefaults.standard.string(forKey: "OpiClipSelectedPeer") ?? ""
        setTextRoutes(peerId: peer.isEmpty ? "00000000000000000000000000000000" : peer)
    }

    /// 停止/重建内核前：未完成传输标失败并释放安全作用域 URL（旧句柄丢了，等不到终态事件）。
    func abortActiveTransfers(_ reason: String) {
        var changed = false
        withLock {
            for i in transferCache.indices where !transferCache[i].state.isFinished {
                transferCache[i].state = .failed
                transferCache[i].message = reason
                changed = true
            }
        }
        let releases = withLock { () -> [[URL]] in
            let values = Array(transferAccessCache.values)
            transferAccessCache.removeAll()
            return values
        }
        releases.flatMap { $0 }.forEach { $0.stopAccessingSecurityScopedResource() }
        if changed { notifyMain() }
    }

    func notifyMain() {
        DispatchQueue.main.async { [weak self] in self?.onChange?() }
    }

    // MARK: - 工具

    func peerName(_ id: String) -> String {
        withLock {
            let name = peersCache.first { $0.id == id }?.name ?? ""
            return name.isEmpty ? String(id.prefix(8)) : name
        }
    }

    func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    /// 设备名只允许中文、英文字母、数字、短横线（- －）和下划线（_ ＿）（与内核同口径）。
    static func validDeviceName(_ text: String) -> Bool {
        if text.isEmpty || text.utf8.count > 64 { return false }
        return text.unicodeScalars.allSatisfy { scalar in
            let v = scalar.value
            return (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
                || v == 0x2D || v == 0xFF0D || v == 0x5F || v == 0xFF3F
                || (v >= 0x3400 && v <= 0x4DBF) || (v >= 0x4E00 && v <= 0x9FFF)
                || (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x20000 && v <= 0x2FA1F)
        }
    }

    static func deviceNameError(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        if t.utf8.count > 64 { return OpiText.t("Up to 64 bytes (about 21 Chinese characters)") }
        if !validDeviceName(t) {
            return OpiText.t("Use only Chinese characters, ASCII letters, digits, hyphens (-) and underscores (_); spaces and other symbols are not allowed")
        }
        return nil
    }

    private static func sanitizeDeviceName(_ raw: String) -> String {
        var out = ""
        var bytes = 0
        for scalar in raw.unicodeScalars {
            let v = scalar.value
            let allowed = (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
                || v == 0x2D || v == 0xFF0D || v == 0x5F || v == 0xFF3F
                || (v >= 0x3400 && v <= 0x4DBF) || (v >= 0x4E00 && v <= 0x9FFF)
                || (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x20000 && v <= 0x2FA1F)
            if !allowed { continue }
            let n = String(scalar).utf8.count
            if bytes + n > 64 { break }
            out.unicodeScalars.append(scalar)
            bytes += n
        }
        return out
    }

    private static func localDeviceName() -> String {
        let custom = OpiSettingsStore.string("DeviceName", default: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if validDeviceName(custom) { return custom }
        let clean = sanitizeDeviceName(ProcessInfo.processInfo.hostName)
        return clean.isEmpty ? "Mac" : clean
    }

    private static func configJSON(deviceName: String) -> String {
        let object: [String: Any] = [
            "data_dir": OpiEngine.dataDirectory.appendingPathComponent("clip").path,
            "tcp_port": 0,
            "discovery_port": discoveryPort,
            "device_name": deviceName,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let json = String(data: data, encoding: .utf8) else {
            return ""
        }
        return json
    }
}
