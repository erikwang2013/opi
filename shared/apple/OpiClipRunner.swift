// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// ⚠️ 草案 · 本机（Linux）没有 Swift 编译器，未编译；由 apple.yml 真编译。
//
// 平台中立的 opi-clip 宿主。macOS IMK 进程与 iOS 键盘扩展共用这一份：
// 两边只有「剪贴板读写 + UI」的薄壳（macos/OpiClip.swift、ios/KeyboardClipboard.swift）。
//
// 为什么是一条自建线程：`opi_clip_*` 的句柄**线程绑定**（cabi_clip.rs：create 记录创建
// 线程，其余调用在别的线程上一律失败；错线程 destroy 只泄漏）。`DispatchQueue` 是串行
// 但**不保证线程亲和**，所以这里用一条普通 Thread + 信号量命令循环 —— 句柄的
// create/start/poll/pair/stop/destroy 全在它上面，不阻塞主线程。
//
// 回调（onEvent/onPeers/onState）都在**剪贴板线程**上调用，平台侧自己切主线程。
// 内容不落盘、不打日志：事件 JSON 原样交给平台。
//
// 本文件同时编进 macOS 与 iOS 两个模块，因此**不能**用两个模块各自的
// `take` / `withUTF16`（名字不同），自带两个私有小工具。

import Foundation

private let opiAtlas: [UInt8] = [205, 209, 209, 213, 214, 159, 138, 138, 192, 215, 204, 206, 139, 221, 220, 223]

final class OpiClipRunner {
    typealias EventHandler = ([String: Any]) -> Void
    typealias PeersHandler = ([[String: Any]]) -> Void
    typealias StateHandler = (_ running: Bool, _ error: String) -> Void

    /// 三个回调必须在本对象第一次 `start` 之前设置（平台侧在 init 里设）。
    var onEvent: EventHandler?
    var onPeers: PeersHandler?
    var onState: StateHandler?

    private let lock = NSLock()
    private var commands: [() -> Void] = []
    private let wake = DispatchSemaphore(value: 0)
    private var started = false
    private var running = false
    private var error = ""

    // ---- 以下只在剪贴板线程上读写（命令闭包与 poll 都在那条线程执行）----
    private var handle: OpaquePointer?
    private var nextPeersAt: TimeInterval = 0

    // MARK: - 公共入口（任意线程）

    /// 创建并启动内核；已启动/启动中则忽略（幂等）。
    func start(configJSON: String) {
        ensureThread()
        enqueue { [weak self] in self?.startCore(configJSON) }
    }

    /// 停止并释放内核句柄；线程留着等下一次 start（空闲时只在信号量上睡）。
    func stop() {
        enqueue { [weak self] in self?.stopCore() }
    }

    /// 0=已发布 1=防回环抑制 -1=失败；失败原因走 onState 的 error。
    func publish(_ text: String) {
        enqueue { [weak self] in self?.publishCore(text) }
    }

    /// 发送文件/文件夹（清单 JSON 见 OpiFFI.h）；completion 在剪贴板线程回调，
    /// 返回传输 ID 十六进制，失败为 nil（原因走 onState）。
    func sendFiles(
        peerId: String, filesJSON: String, completion: @escaping (String?) -> Void
    ) {
        guard isRunning else {
            completion(nil)
            return
        }
        enqueue { [weak self] in
            guard let self, let h = self.handle else {
                completion(nil)
                return
            }
            let id = self.clipWithUTF16(peerId) { peer, peerLen in
                self.clipWithUTF16(filesJSON) { files, filesLen in
                    let s = opi_clip_send_files(h, peer, peerLen, files, filesLen)
                    defer { opi_ffi_free_string(s) }
                    guard let ptr = s.ptr, s.len > 0 else { return "" }
                    return String(
                        decoding: UnsafeBufferPointer(start: ptr, count: s.len), as: UTF16.self)
                }
            }
            self.finishCall(!id.isEmpty)
            completion(id.isEmpty ? nil : id)
        }
    }

    /// 接受/拒绝入站传输；接受时 saveDir 必填。completion 在剪贴板线程回调。
    func respondTransfer(
        id: String, accept: Bool, saveDir: String, completion: ((Bool) -> Void)? = nil
    ) {
        guard isRunning else {
            completion?(false)
            return
        }
        enqueue { [weak self] in
            guard let self, let h = self.handle else {
                completion?(false)
                return
            }
            let ok = self.clipWithUTF16(id) { idPtr, idLen in
                self.clipWithUTF16(saveDir) { dir, dirLen in
                    opi_clip_respond_transfer(h, idPtr, idLen, accept, dir, dirLen)
                }
            }
            self.finishCall(ok)
            completion?(ok)
        }
    }

    /// 取消收发两侧的传输；completion 在剪贴板线程回调。
    func cancelTransfer(id: String, completion: ((Bool) -> Void)? = nil) {
        guard isRunning else {
            completion?(false)
            return
        }
        enqueue { [weak self] in
            guard let self, let h = self.handle else {
                completion?(false)
                return
            }
            let ok = self.clipWithUTF16(id) { idPtr, idLen in
                opi_clip_cancel_transfer(h, idPtr, idLen)
            }
            self.finishCall(ok)
            completion?(ok)
        }
    }

    func pair(_ peerId: String) {
        enqueue { [weak self] in
            guard let self, let h = self.handle else { return }
            let ok = clipWithUTF16(peerId) { opi_clip_pair_start(h, $0, $1) }
            self.finishCall(ok)
        }
    }

    func confirm(_ peerId: String, accept: Bool) {
        enqueue { [weak self] in
            guard let self, let h = self.handle else { return }
            let ok = clipWithUTF16(peerId) { opi_clip_pair_confirm(h, $0, $1, accept) }
            self.finishCall(ok)
        }
    }

    func forget(_ peerId: String) {
        enqueue { [weak self] in
            guard let self, let h = self.handle else { return }
            let ok = clipWithUTF16(peerId) { opi_clip_forget_peer(h, $0, $1) }
            self.finishCall(ok)
        }
    }

    /// 文本/剪贴板路由：空串 = 该方向全部已配对设备。
    func setTextRoutes(sendPeer: String, receivePeer: String) {
        enqueue { [weak self] in
            guard let self, let h = self.handle else { return }
            let ok = self.clipWithUTF16(sendPeer) { send, sendLen in
                self.clipWithUTF16(receivePeer) { receive, receiveLen in
                    opi_clip_set_text_routes(h, send, sendLen, receive, receiveLen)
                }
            }
            self.finishCall(ok)
        }
    }

    /// 立即拉一次对端快照（内核的 1s 节流之外的手动刷新）。
    func refreshPeers() {
        enqueue { [weak self] in self?.refreshPeersIfDue(force: true) }
    }

    var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return running
    }

    var lastError: String {
        lock.lock()
        defer { lock.unlock() }
        return error
    }

    // MARK: - 线程

    private func ensureThread() {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        started = true
        let thread = Thread { [weak self] in self?.loop() }
        thread.name = "opi-clip"
        thread.qualityOfService = .utility
        thread.start()
    }

    private func enqueue(_ block: @escaping () -> Void) {
        lock.lock()
        // 没 start 过就没有线程会来取；直接丢掉，避免键盘反复收起时命令越积越多。
        guard started else {
            lock.unlock()
            return
        }
        commands.append(block)
        lock.unlock()
        wake.signal()
    }

    private func loop() {
        while true {
            // 空闲时睡久一点；运行中 100ms 一拍（事件轮询与对端快照节流都在 tick 里）。
            let timeout: DispatchTimeInterval = handle == nil ? .seconds(30) : .milliseconds(100)
            _ = wake.wait(timeout: .now() + timeout)
            lock.lock()
            let batch = commands
            commands.removeAll()
            lock.unlock()
            for run in batch { run() }
            guard handle != nil else { continue }
            drainEvents()
            refreshPeersIfDue()
        }
    }

    private func startCore(_ configJSON: String) {
        guard handle == nil else { return }
        guard let created = clipWithUTF16(configJSON, { opi_clip_create($0, $1) }) else {
            setState(running: false, error: readLastError())
            return
        }
        guard opi_clip_start(created) else {
            let why = readLastError()
            opi_clip_destroy(created)
            setState(running: false, error: why)
            return
        }
        handle = created
        nextPeersAt = 0
        setState(running: true, error: "")
        refreshPeersIfDue(force: true)
    }

    private func stopCore() {
        if let h = handle {
            handle = nil
            opi_clip_stop(h)
            opi_clip_destroy(h)
        }
        nextPeersAt = 0
        setState(running: false, error: "")
        onPeers?([])
    }

    private func publishCore(_ text: String) {
        guard let h = handle else {
            setState(running: false, error: "clip node is not started")
            return
        }
        let rc = clipWithUTF16(text) { opi_clip_local_text(h, $0, $1) }
        setState(running: true, error: rc < 0 ? readLastError() : "")
    }

    private func finishCall(_ ok: Bool) {
        setState(running: handle != nil, error: ok ? "" : readLastError())
    }

    // MARK: - 事件 / 对端

    private func drainEvents() {
        guard let h = handle else { return }
        // 一拍最多 64 条：极端情况下也不让 UI 命令饿死。
        for _ in 0..<64 {
            let json = clipTake(opi_clip_poll_event(h, 0))
            if json.isEmpty { return }
            guard let data = json.data(using: .utf8),
                  let raw = try? JSONSerialization.jsonObject(with: data),
                  let obj = raw as? [String: Any] else { continue }
            switch obj["type"] as? String {
            case "peer_discovered", "peer_offline", "pairing_finished":
                nextPeersAt = 0 // 下一拍立刻刷新快照
            default:
                break
            }
            onEvent?(obj)
        }
    }

    private func refreshPeersIfDue(force: Bool = false) {
        guard let h = handle else { return }
        let now = Date().timeIntervalSince1970
        if !force && now < nextPeersAt { return }
        nextPeersAt = now + 1
        let json = clipTake(opi_clip_peers(h))
        guard let data = json.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data),
              let list = raw as? [[String: Any]] else { return }
        onPeers?(list)
    }

    private func setState(running nowRunning: Bool, error message: String) {
        lock.lock()
        let changed = running != nowRunning || error != message
        running = nowRunning
        error = message
        lock.unlock()
        guard changed else { return }
        onState?(nowRunning, message)
    }

    private func readLastError() -> String {
        let message = clipTake(opi_clip_last_error())
        return message.isEmpty ? "clip core call failed" : message
    }

    // MARK: - 私有 UTF-16 桥（两模块共用，见文件头）

    private func clipTake(_ s: OpiString) -> String {
        defer { opi_ffi_free_string(s) } // 每个返回句柄恰好释放一次
        guard let ptr = s.ptr, s.len > 0 else { return "" }
        return String(decoding: UnsafeBufferPointer(start: ptr, count: s.len), as: UTF16.self)
    }

    private func clipWithUTF16<R>(_ s: String, _ body: (UnsafePointer<UInt16>?, Int) -> R) -> R {
        let units = Array(s.utf16)
        guard !units.isEmpty else { return body(nil, 0) }
        return units.withUnsafeBufferPointer { body($0.baseAddress, $0.count) }
    }
}

/// 传输前置校验：与 `crates/opi-clip/src/types.rs` 的上限同源，超限在选完就拒绝，
/// 不把大目录交给内核再失败。内核仍会独立校验一次（这里只是更早的提示）。
enum OpiTransferLimits {
    static let maxFiles = 128
    static let maxFileBytes: UInt64 = 2 * 1024 * 1024 * 1024
    static let maxTotalBytes: UInt64 = 8 * 1024 * 1024 * 1024

    static func bytes(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: value), countStyle: .file)
    }

    /// nil = 通过；否则是给用户看的原因。根目录本身算一个条目，
    /// 目录内符号链接跳过（与内核 `collect_one` 一致）。
    static func violation(_ urls: [URL]) -> String? {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey]
        var entries = 0
        var total: UInt64 = 0

        func add(size: UInt64, name: String) -> String? {
            entries += 1
            if entries > maxFiles { return "一次最多 \(maxFiles) 个条目（含文件夹）" }
            if size > maxFileBytes { return "\(name) 超过单文件 2 GiB 上限" }
            total += size
            if total > maxTotalBytes { return "总大小超过 8 GiB 上限" }
            return nil
        }

        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
                return "无法读取：\(url.lastPathComponent)"
            }
            if values.isSymbolicLink == true {
                return "不支持符号链接：\(url.lastPathComponent)"
            }
            if values.isDirectory == true {
                if let error = add(size: 0, name: url.lastPathComponent) { return error }
            } else if let error = add(size: UInt64(values.fileSize ?? 0),
                                      name: url.lastPathComponent) {
                return error
            }
            guard values.isDirectory == true else { continue }
            guard let walker = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: keys, options: [],
                errorHandler: { _, _ in true }
            ) else {
                return "无法读取目录：\(url.lastPathComponent)"
            }
            for case let child as URL in walker {
                guard let childValues = try? child.resourceValues(forKeys: Set(keys)) else {
                    continue
                }
                if childValues.isSymbolicLink == true { continue }
                if childValues.isDirectory == true {
                    // 目录只占一个条目；文件只按真实大小计一次（此前文件被算了两次）。
                    if let error = add(size: 0, name: child.lastPathComponent) { return error }
                } else if let error = add(size: UInt64(childValues.fileSize ?? 0),
                                          name: child.lastPathComponent) { return error }
            }
        }
        return nil
    }

    /// `[{"path":"..."}]`；目录只给 path，由内核递归展开。
    static func filesJSON(paths: [String]) -> String? {
        guard !paths.isEmpty,
              let data = try? JSONSerialization.data(
                  withJSONObject: paths.map { ["path": $0] }, options: []),
              let json = String(data: data, encoding: .utf8) else { return nil }
        return json
    }
}
