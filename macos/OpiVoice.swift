// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// OpiVoice.swift —— macOS 进程内语音输入（2026-11-02）。
//
// 与 iOS 不同，输入法进程可以自己开麦克风：AVAudioEngine 采集 → AVAudioConverter
// 转 16 kHz 单声道 PCM16 → crates/opi-asr 的 C ABI（macos/OpiAsrFFI.h 声明）。
// 识别结果走 `OpiClientHub.commit`（与符号面板同一条上屏通道）。
//
// 生命周期：activateServer/启动时后台预热已存在的模型（不阻塞 UI）；点状态栏
// 麦克风才下载/录音。音频只在内存里，不落盘、不写日志；错误只进状态栏。
//
// 线程：状态与 UI 都在 main；ASR 的 create/load/finish/cancel 串行在 voice 队列；
// `feed_pcm` 由音频线程直接调用（C ABI 允许，除 destroy 外可跨线程）。destroy
// 只发生在 voice 队列（OpiAsrHandle 的 deinit），且此时没有录音。

import AppKit
import AVFoundation

enum OpiVoiceState {
    case idle
    case downloading
    case loading
    case recording
    case transcribing
    case error
}

/// opi-asr 的薄桥。句柄由 Rust 分配，destroy 必须最后调用且不能与其它调用并发。
final class OpiVoice {
    static let shared = OpiVoice()

    /// true = 用户点过麦克风；normal 包第一次点击会顺带下载模型。
    static var enabled: Bool {
        get { OpiSettingsStore.bool("VoiceEnabled", default: true) }
        set { OpiSettingsStore.set("VoiceEnabled", newValue) }
    }

    /// 当前输入模式对应的引擎（与 Rust 的 zh/auto -> SenseVoice、en -> Whisper 同判）。
    static var engine: OpiVoiceEngine {
        OpiEngine.shared.mode() == .english ? .whisper : .sensevoice
    }

    private let queue = DispatchQueue(label: "xyz.erik.opi.voice", qos: .utility)
    private let audio = AVAudioEngine()
    private var handle: OpiAsrHandle?
    private var loadedEngine: OpiVoiceEngine?
    private var converter: AVAudioConverter?
    private var tapInstalled = false
    private var captureLock = NSLock()
    private var capturing = false
    private var pollTimer: Timer?
    private var timeoutTimer: Timer?
    private var cancelLock = NSLock()
    private var downloadGeneration = 0
    private var lastProgressAt = Date.distantPast
    /// 连续听写已上屏的 VAD 段数；final 不再重复整段。
    private var segmentsCommitted = 0
    /// 预热加载期间用户点了麦克风：加载完成后自动开始录音。
    private var pendingStart = false
    private var loadingQuiet = false

    private(set) var state: OpiVoiceState = .idle
    private(set) var progress: Double = 0
    private(set) var lastError = ""

    private init() {}

    // ---------- 状态栏文案 ----------

    var badge: String? {
        switch state {
        case .idle: return nil
        case .downloading: return "\(Int((progress * 100).rounded()))"
        case .loading, .transcribing: return "..."
        case .recording: return "●"
        case .error: return "!"
        }
    }

    var tooltip: String {
        switch state {
        case .idle:
            if !lastError.isEmpty {
                return OpiText.t("Voice input unavailable: ") + OpiText.t(lastError) + OpiText.t("; click to retry")
            }
            if OpiVoiceModels.readyRoot(OpiVoice.engine) == nil {
                let bytes = OpiVoice.engine.files.reduce(Int64(0)) { $0 + $1.size } + OpiVoiceModels.vad.size
                let mb = Int((bytes + 1024 * 1024 - 1) / (1024 * 1024))
                return OpiText.t("Voice input: click to download the model and enable (about ") + "\(mb)" + OpiText.t(" MB, on-device)")
            }
            return OpiText.t("Voice input: click to start recording")
        case .downloading: return OpiText.t("Downloading speech model ") + "\(Int(progress * 100))%" + OpiText.t(": click to cancel")
        case .loading: return OpiText.t("Loading speech model, please wait")
        case .recording: return OpiText.t("Recording: click to stop, Option-click to cancel")
        case .transcribing: return OpiText.t("Transcribing: click to cancel")
        case .error: return OpiText.t("Voice input error: ") + OpiText.t(lastError) + OpiText.t("; click to retry")
        }
    }

    // ---------- 预热 / 生命周期 ----------

    /// 输入源激活或进程启动时调用。只预热已经存在的模型；normal 包的下载由
    /// 用户第一次点麦克风触发，不在激活时偷偷跑流量。
    func prewarmIfNeeded() {
        guard state == .idle else { return }
        let engine = OpiVoice.engine
        guard let root = OpiVoiceModels.readyRoot(engine) else { return }
        if handle != nil, loadedEngine == engine { return }
        load(engine: engine, root: root, quiet: true) { _ in }
    }

    /// 输入源失焦时取消正在进行的录音/识别（隐私优先；下载不受影响）。
    func inputDeactivated() {
        if state == .recording || state == .transcribing { cancelSession() }
    }

    // ---------- 状态栏动作 ----------

    func toggle(cancel: Bool = false) {
        if Thread.isMainThread { handleToggle(cancel) }
        else { DispatchQueue.main.async { self.handleToggle(cancel) } }
    }

    private func handleToggle(_ cancel: Bool) {
        switch state {
        case .recording:
            if cancel { cancelSession() } else { stopRecording() }
        case .transcribing:
            cancelSession()
        case .downloading:
            _ = bumpDownloadGeneration() // 旧下载的进度/完成回调全部作废
            state = .idle
            progress = 0
            refreshBar()
        case .loading:
            if loadingQuiet { pendingStart = true }
            OpiStatusBar.shared.showNotice("Speech model loading, please wait")
        case .idle, .error:
            state = .idle
            lastError = ""
            begin()
        }
    }

    private func begin() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            prepareAndRecord()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted { self.prepareAndRecord() }
                    else { self.fail("Microphone permission denied: System Settings → Privacy & Security → Microphone") }
                }
            }
        case .denied, .restricted:
            fail("Microphone permission is off: System Settings → Privacy & Security → Microphone")
        @unknown default:
            fail("Cannot obtain microphone permission")
        }
    }

    private func prepareAndRecord() {
        OpiVoice.enabled = true
        let engine = OpiVoice.engine
        if let root = OpiVoiceModels.readyRoot(engine) {
            load(engine: engine, root: root, quiet: false) { [weak self] ok in
                if ok { self?.startRecording() }
            }
            return
        }

        state = .downloading
        progress = 0
        let generation = bumpDownloadGeneration()
        refreshBar()
        queue.async { [weak self] in
            guard let self else { return }
            do {
                let root = try OpiVoiceModels.ensure(
                    engine,
                    isCancelled: { !self.isCurrentGeneration(generation) },
                    progress: { p in self.publish(progress: p, generation: generation) })
                DispatchQueue.main.async {
                    guard self.isCurrentGeneration(generation) else { return }
                    self.state = .idle
                    self.progress = 1
                    self.refreshBar()
                    OpiStatusBar.shared.showNotice("Speech model ready; click the microphone to start")
                    self.load(engine: engine, root: root, quiet: true) { _ in }
                }
            } catch OpiVoiceError.cancelled {
                DispatchQueue.main.async {
                    guard self.isCurrentGeneration(generation) else { return }
                    self.state = .idle
                    self.progress = 0
                    self.refreshBar()
                }
            } catch {
                DispatchQueue.main.async {
                    guard self.isCurrentGeneration(generation) else { return }
                    self.fail("Failed to download speech model: \(error.localizedDescription)")
                }
            }
        }
    }

    /// 后台建句柄并装载模型。quiet = 预热：失败只留可读状态（tooltip），不弹提示。
    private func load(engine: OpiVoiceEngine, root: URL, quiet: Bool, completion: @escaping (Bool) -> Void) {
        guard state == .idle else { completion(false); return }
        if handle != nil, loadedEngine == engine { completion(true); return } // 复用句柄，不等重载
        guard let config = Self.configJSON(engine: engine, root: root) else {
            if quiet { lastError = "Failed to generate speech configuration" } else { fail("Failed to generate speech configuration") }
            completion(false)
            return
        }
        state = .loading
        loadingQuiet = quiet
        pendingStart = false
        refreshBar()
        queue.async { [weak self] in
            guard let self else { return }
            let old = self.handle
            do {
                let new = try OpiAsrHandle(configJSON: config)
                let rc = new.loadModel()
                guard rc == 0 else {
                    throw OpiVoiceError.message("Failed to load speech model: \(new.lastError())")
                }
                self.handle = new
                self.loadedEngine = engine
                _ = old?.cancel()
                DispatchQueue.main.async {
                    let autoStart = self.pendingStart
                    self.pendingStart = false
                    self.loadingQuiet = false
                    self.state = .idle
                    self.lastError = ""
                    self.refreshBar()
                    completion(true)
                    if autoStart { self.begin() }
                }
            } catch {
                DispatchQueue.main.async {
                    self.pendingStart = false
                    self.loadingQuiet = false
                    self.state = .idle
                    if quiet {
                        self.lastError = error.localizedDescription
                        self.refreshBar()
                    } else {
                        self.fail(error.localizedDescription)
                    }
                    completion(false)
                }
            }
        }
    }

    // ---------- 录音 ----------

    private func startRecording() {
        guard let handle else { fail("Speech engine not ready"); return }
        let rc = handle.start()
        guard rc == 0 else { fail("Failed to start speech engine (\(rc))"); return }
        do {
            try startAudio()
        } catch {
            _ = handle.cancel()
            fail("Failed to start microphone: \(error.localizedDescription)")
            return
        }
        segmentsCommitted = 0
        state = .recording
        lastError = ""
        refreshBar()
        startPolling()
    }

    private func startAudio() throws {
        let input = audio.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw OpiVoiceError.message("No microphone input available")
        }
        guard let outputFormat = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                               sampleRate: 16_000, channels: 1,
                                               interleaved: true),
              let conv = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            throw OpiVoiceError.message("Cannot convert microphone audio to 16 kHz mono")
        }
        conv.primeMethod = .none
        converter = conv
        captureLock.lock(); capturing = true; captureLock.unlock()
        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            self?.feed(buffer)
        }
        tapInstalled = true
        do {
            audio.prepare()
            try audio.start()
        } catch {
            input.removeTap(onBus: 0)
            tapInstalled = false
            converter = nil
            captureLock.lock(); capturing = false; captureLock.unlock()
            throw error
        }
    }

    /// 音频线程入口。convert 的输入块只喂一帧；feed_pcm 非阻塞，队列满就丢。
    private func feed(_ buffer: AVAudioPCMBuffer) {
        captureLock.lock(); let on = capturing; let conv = converter; captureLock.unlock()
        guard on, let conv, let handle else { return }
        let ratio = 16_000.0 / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard capacity > 0, let output = AVAudioPCMBuffer(pcmFormat: conv.outputFormat, frameCapacity: capacity) else { return }
        var error: NSError?
        var supplied = false
        let status = conv.convert(to: output, error: &error) { _, inputStatus in
            if supplied {
                inputStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            inputStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, output.frameLength > 0,
              let samples = output.int16ChannelData?[0] else { return }
        _ = handle.feed(samples, count: Int(output.frameLength))
    }

    private func stopRecording() {
        guard state == .recording else { return }
        state = .transcribing
        refreshBar()
        stopAudio()
        let current = handle
        queue.async { _ = current?.finish() }
        timeoutTimer?.invalidate()
        timeoutTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { [weak self] _ in
            self?.fail("Speech recognition timed out")
        }
    }

    private func cancelSession() {
        invalidateTimers()
        stopAudio()
        state = .idle
        progress = 0
        refreshBar()
        let current = handle
        queue.async { _ = current?.cancel() }
    }

    private func stopAudio() {
        captureLock.lock(); capturing = false; captureLock.unlock()
        if tapInstalled {
            audio.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        audio.stop()
        converter = nil
    }

    // ---------- 事件 ----------

    private func startPolling() {
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func poll() {
        while let event = handle?.poll() {
            switch event["type"] as? String {
            case "segment":
                let text = (event["text"] as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    segmentsCommitted += 1
                    OpiClientHub.shared.commit(text)
                }
            case "final":
                let text = (event["text"] as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                invalidateTimers()
                state = .idle
                lastError = ""
                refreshBar()
                if text.isEmpty {
                    if segmentsCommitted == 0 {
                        OpiStatusBar.shared.showNotice("No speech content detected")
                    }
                } else if segmentsCommitted == 0 {
                    OpiClientHub.shared.commit(text)
                }
                return
            case "error":
                fail("Speech recognition failed: \(event["message"] as? String ?? "Unknown error")")
                return
            default:
                break
            }
        }
    }

    private func invalidateTimers() {
        pollTimer?.invalidate(); pollTimer = nil
        timeoutTimer?.invalidate(); timeoutTimer = nil
    }

    private func fail(_ message: String) {
        invalidateTimers()
        stopAudio()
        state = .error
        lastError = message
        refreshBar()
        OpiStatusBar.shared.showNotice(message)
        let current = handle
        queue.async { _ = current?.cancel() }
    }

    // ---------- 下载进度 ----------

    private func publish(progress value: Double, generation: Int) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.state == .downloading,
                  self.isCurrentGeneration(generation) else { return }
            let now = Date()
            guard now.timeIntervalSince(self.lastProgressAt) >= 0.3 || value >= 0.999 else { return }
            self.lastProgressAt = now
            self.progress = min(max(value, 0), 1)
            self.refreshBar()
        }
    }

    private func bumpDownloadGeneration() -> Int {
        cancelLock.lock(); downloadGeneration += 1
        let value = downloadGeneration
        cancelLock.unlock()
        return value
    }

    private func isCurrentGeneration(_ value: Int) -> Bool {
        cancelLock.lock(); defer { cancelLock.unlock() }
        return downloadGeneration == value
    }

    private func refreshBar() {
        if Thread.isMainThread { OpiStatusBar.shared.refresh() }
        else { DispatchQueue.main.async { OpiStatusBar.shared.refresh() } }
    }

    // ---------- 配置 ----------

    private static func configJSON(engine: OpiVoiceEngine, root: URL) -> String? {
        let config: [String: Any] = [
            "models_dir": root.path,
            "sense_voice_dir": "sensevoice", "whisper_dir": "whisper-small.en",
            "vad_model": "vad/silero_vad.onnx", "language": engine.language,
            "num_threads": min(4, max(2, ProcessInfo.processInfo.activeProcessorCount)),
            "verify_models": true,
            "max_segment_ms": 3000, "vad_min_silence_ms": 500,
            "vad_threshold": 0.5,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: config) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
