// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// iOS 宿主 App 的语音引擎：系统 SFSpeechRecognizer + 本地强制识别。
//
// 用户已确认改用系统 on-device 识别：不再链接 opi_asr/sherpa/onnxruntime，
// 也不下载任何模型。音频只经 AVAudioEngine 的 tap 追加到识别请求，进程退出即丢，
// 不落盘、不上传；`requiresOnDeviceRecognition = true` 禁止服务器回退。
// 识别结果仍由 VoiceService/语音页写入 VoiceResultChannel 回填键盘。

import AVFoundation
import Foundation
import Speech

enum OpiSpeechEvent {
    case partial(String)
    case final(String)
    case error(String)
}

final class OpiSpeechEngine {
    private let audio = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var accepting = false
    private var awaitingFinal = false

    /// 主线程回调；partial 只在录音中发出，final/error 各至多一次。
    var onEvent: ((OpiSpeechEvent) -> Void)?

    var isActive: Bool { accepting || awaitingFinal }

    static func requestSpeechAuthorization(
        completion: @escaping (SFSpeechRecognizerAuthorizationStatus) -> Void
    ) {
        let status = SFSpeechRecognizer.authorizationStatus()
        guard status == .notDetermined else {
            DispatchQueue.main.async { completion(status) }
            return
        }
        SFSpeechRecognizer.requestAuthorization { newStatus in
            DispatchQueue.main.async { completion(newStatus) }
        }
    }

    /// 成功返回 nil；失败返回给用户看的文案。回调在主线程同步或异步调用。
    func start(language: String, completion: @escaping (String?) -> Void) {
        guard !isActive else {
            completion(HostText.t("Recognizing, please wait"))
            return
        }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            completion(HostText.t("No speech recognition permission"))
            return
        }
        guard let recognizer = Self.recognizer(for: language) else {
            completion(HostText.t("Speech recognition is not supported for the selected language"))
            return
        }
        guard recognizer.supportsOnDeviceRecognition else {
            completion(HostText.t("On-device speech recognition is not supported on this device or language; download dictation languages in Settings and retry."))
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement, options: [])
            try session.setActive(true)
        } catch {
            completion(HostText.t("Cannot enable microphone: \(error.localizedDescription)"))
            return
        }
        let input = audio.inputNode
        let format = input.inputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            stopAudio()
            completion(HostText.t("Microphone unavailable"))
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.taskHint = .dictation
        self.request = request
        accepting = true
        awaitingFinal = false
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async { self?.handle(result: result, error: error) }
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        tapInstalled = true
        audio.prepare()
        do {
            try audio.start()
        } catch {
            cancel()
            completion(HostText.t("Cannot open microphone: \(error.localizedDescription)"))
            return
        }
        completion(nil)
    }

    /// 停止采集并等待系统给出最终结果；超时由语音页取消。
    func stop() {
        guard accepting else { return }
        accepting = false
        awaitingFinal = true
        // 先停采集/拆 tap，再 endAudio，避免音频线程在结束之后继续 append。
        stopAudio()
        request?.endAudio()
    }

    /// 立即取消并清理；可重复调用。
    func cancel() {
        accepting = false
        awaitingFinal = false
        task?.cancel()
        task = nil
        stopAudio()
        request?.endAudio()
        request = nil
    }

    private func handle(result: SFSpeechRecognitionResult?, error: Error?) {
        if let result {
            let text = result.bestTranscription.formattedString
            if result.isFinal {
                let wasActive = accepting || awaitingFinal
                finishState()
                if wasActive { onEvent?(.final(text)) }
                return
            }
            if accepting { onEvent?(.partial(text)) }
        }
        if let error, accepting || awaitingFinal {
            finishState()
            onEvent?(.error(error.localizedDescription))
        }
    }

    private func finishState() {
        accepting = false
        awaitingFinal = false
        task = nil
        request = nil
        stopAudio()
    }

    private func stopAudio() {
        if audio.isRunning { audio.stop() }
        if tapInstalled {
            audio.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        try? AVAudioSession.sharedInstance().setActive(
            false, options: .notifyOthersOnDeactivation
        )
    }

    private static func recognizer(for language: String) -> SFSpeechRecognizer? {
        let locale: Locale
        switch language {
        case "zh": locale = Locale(identifier: "zh-CN")
        case "en": locale = Locale(identifier: "en-US")
        default: locale = Locale.current
        }
        return SFSpeechRecognizer(locale: locale)
    }
}
