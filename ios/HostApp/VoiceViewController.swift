// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 宿主 App 的语音页：系统 SFSpeechRecognizer 本地识别 → 回填键盘。
//
// 键盘扩展不请求麦克风、不创建识别任务（用户确认的方案）。键盘的麦克风按钮通过
// `opi-voice://record` 打开本页；识别完成把文本写进 VoiceResultChannel
// （App Group 或带前缀的 UIPasteboard），键盘下次可见时插入。
//
// 音频只在内存里经 AVAudioEngine tap 追加到识别请求，不落盘；请求设置
// `requiresOnDeviceRecognition = true`，没有服务器回退。
// ⚠️ 本机无 iOS SDK，未真机验证；以 Apple CI 编译 + 真机重签测试为准。

import AVFoundation
import Speech
import UIKit

final class VoiceViewController: UIViewController {

    private let autoStart: Bool
    private let service = VoiceService.shared

    let scroll = UIScrollView()
    let stack = UIStackView()
    let statusLabel = UILabel()
    let detailLabel = UILabel()
    let micButton = UIButton(type: .system)
    let languageControl = UISegmentedControl(items: [HostText.t("Auto"), HostText.t("Chinese"), HostText.t("English")])
    let resultView = UITextView()

    private var recording = false
    private var awaitingFinal = false
    private var starting = false
    private var didAutoStart = false
    private var finishTimeout: DispatchWorkItem?
    private var sessionActive: Bool { recording || awaitingFinal }

    init(autoStart: Bool) {
        self.autoStart = autoStart
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used: programmatic UI") }
    deinit {
        NotificationCenter.default.removeObserver(self)
        finishTimeout?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = HostText.t("Voice input")
        view.backgroundColor = .systemGroupedBackground
        buildScroll()
        buildContent()
        languageControl.selectedSegmentIndex = index(for: service.preferredLanguage)
        languageControl.addTarget(self, action: #selector(languageChanged), for: .valueChanged)
        service.engine.onEvent = { [weak self] event in self?.handle(event) }
        NotificationCenter.default.addObserver(
            self, selector: #selector(appBackgrounded),
            name: UIApplication.didEnterBackgroundNotification, object: nil
        )
        statusLabel.text = HostText.t("System on-device speech recognition")
        detailLabel.text = HostText.t("Recognition runs on-device; audio is processed in memory only, never written to disk or uploaded.")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        VoiceResultChannel.restoreClipboardIfConsumed()
        guard autoStart, !didAutoStart else { return }
        didAutoStart = true
        beginRecordingIfReady()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        abortSession(message: HostText.t("Recording canceled"))
    }

    // MARK: - 权限与录音

    @objc func toggleRecording() {
        if sessionActive {
            if recording { stopAndFinish() }
        } else if !starting {
            beginRecordingIfReady()
        }
    }

    private func beginRecordingIfReady() {
        guard !sessionActive, !starting else { return }
        starting = true
        micButton.isEnabled = false
        service.preferredLanguage = selectedLanguage
        statusLabel.text = HostText.t("Requesting speech recognition permission…")
        detailLabel.text = HostText.t("First use requests speech recognition and microphone permissions.")
        OpiSpeechEngine.requestSpeechAuthorization { [weak self] status in
            guard let self, self.starting else { return }
            switch status {
            case .authorized:
                self.requestMicrophone()
            case .denied:
                self.failStart(HostText.t("No speech recognition permission: allow Speech Recognition for Opi Input Method in Settings."))
            case .restricted:
                self.failStart(HostText.t("Speech recognition is restricted by Screen Time or a device policy."))
            case .notDetermined:
                self.failStart(HostText.t("Speech recognition permission was not granted; please retry."))
            @unknown default:
                self.failStart(HostText.t("Speech recognition permission status is unknown."))
            }
        }
    }

    private func requestMicrophone() {
        guard starting else { return }
        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            startAudio()
        case .denied:
            failStart(HostText.t("No microphone permission: allow Microphone for Opi Input Method in Settings."))
        case .undetermined:
            session.requestRecordPermission { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.starting else { return }
                    if granted {
                        self.startAudio()
                    } else {
                        self.failStart(
                            HostText.t("No microphone permission: allow Microphone for Opi Input Method in Settings.")
                        )
                    }
                }
            }
        @unknown default:
            startAudio()
        }
    }

    private func startAudio() {
        statusLabel.text = HostText.t("Starting…")
        detailLabel.text = HostText.t("Please wait.")
        // start 在主线程同步回调；guard 防页面在权限/启动之间被关闭后误开录音。
        service.engine.start(language: selectedLanguage) { [weak self] error in
            guard let self, self.starting else { return }
            self.starting = false
            self.micButton.isEnabled = true
            if let error {
                self.failStart(error)
                return
            }
            self.recording = true
            self.awaitingFinal = false
            self.resultView.text = ""
            self.micButton.setTitle(HostText.t("Stop & Recognize"), for: .normal)
            self.statusLabel.text = HostText.t("Listening…")
            self.detailLabel.text = HostText.t("Tap “Stop & Recognize” when finished.")
        }
    }

    private func stopAndFinish() {
        guard recording else { return }
        recording = false
        awaitingFinal = true
        service.engine.stop()
        statusLabel.text = HostText.t("Transcribing…")
        detailLabel.text = HostText.t("Please wait.")
        micButton.isEnabled = false
        scheduleFinishTimeout()
    }

    private func scheduleFinishTimeout() {
        finishTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.awaitingFinal else { return }
            self.showError(HostText.t("Recognition timed out; please retry."))
        }
        finishTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: work)
    }

    private func failStart(_ message: String) {
        starting = false
        micButton.isEnabled = true
        micButton.setTitle(HostText.t("Retry recording"), for: .normal)
        statusLabel.text = HostText.t("Speech recognition unavailable")
        detailLabel.text = HostText.t(message)
    }

    // MARK: - 事件

    private func handle(_ event: OpiSpeechEvent) {
        switch event {
        case .partial(let text):
            guard !text.isEmpty else { return }
            resultView.text = text
        case .final(let text):
            finish(with: text.trimmingCharacters(in: .whitespacesAndNewlines))
        case .error(let message):
            showError(message)
        }
    }

    private func finish(with text: String) {
        recording = false
        awaitingFinal = false
        starting = false
        finishTimeout?.cancel()
        finishTimeout = nil
        micButton.isEnabled = true
        micButton.setTitle(HostText.t("Record again"), for: .normal)
        guard !text.isEmpty else {
            statusLabel.text = HostText.t("No speech detected")
            detailLabel.text = HostText.t("Move closer to the microphone and speak more slowly, then retry.")
            return
        }
        resultView.text = text
        VoiceResultChannel.store(text)
        statusLabel.text = HostText.t("Inserted into the keyboard")
        detailLabel.text = HostText.t("Return to the input screen; the keyboard inserts it automatically when shown.")
            + HostText.t("If it was not inserted, long-press here to copy.")
    }

    private func showError(_ message: String) {
        recording = false
        awaitingFinal = false
        starting = false
        finishTimeout?.cancel()
        finishTimeout = nil
        service.engine.cancel()
        micButton.isEnabled = true
        micButton.setTitle(HostText.t("Retry recording"), for: .normal)
        statusLabel.text = HostText.t("Speech recognition failed")
        detailLabel.text = HostText.t(message)
    }

    @objc private func appBackgrounded() {
        abortSession(message: HostText.t("Recording canceled"))
    }

    private func abortSession(message: String) {
        guard sessionActive || starting else { return }
        recording = false
        awaitingFinal = false
        starting = false
        finishTimeout?.cancel()
        finishTimeout = nil
        service.engine.cancel()
        micButton.isEnabled = true
        micButton.setTitle(HostText.t("Record again"), for: .normal)
        statusLabel.text = message
        detailLabel.text = HostText.t("Tap “Record again” when needed.")
    }

    // MARK: - 语言

    private var selectedLanguage: String {
        switch languageControl.selectedSegmentIndex {
        case 1: return "zh"
        case 2: return "en"
        default: return "auto"
        }
    }

    private func index(for language: String) -> Int {
        switch language {
        case "zh": return 1
        case "en": return 2
        default: return 0
        }
    }

    @objc private func languageChanged() {
        service.preferredLanguage = selectedLanguage
        if sessionActive || starting {
            detailLabel.text = HostText.t("Language switched; the next recording uses the selected language.")
        }
    }
}
