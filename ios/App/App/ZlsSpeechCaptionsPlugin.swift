// 在溧水 iOS 原生实时字幕插件（系统 Speech 框架，零付费插件）
//
// 设计约束（与安卓 sherpa 本机字幕对齐的网页契约）：
// - JS 侧 www/ios-bridge.js 默认关闭（localStorage zls-ios-speech=1 才开启），
//   关闭时本插件永远不会被调用，不抢麦、不弹权限。
// - 只在用户已上麦 / 已进 AI 语音对话时由网页调用 start，stop 时立即释放。
// - 不主动改 AVAudioSession 类别：WebRTC 通话已是 playAndRecord 时原样保留，
//   只挂 AVAudioEngine tap 旁路采音，避免打断语音房/通话的声音。
//   仅当当前类别不是 playAndRecord（例如 AI 对话还没开麦）才临时设置，
//   stop 时恢复原类别。绝不在 stop 时 setActive(false)，免得挂断通话声音。
// - 中文 zh-CN；设备支持端上识别时优先端上（requiresOnDeviceRecognition），
//   不支持则走系统在线识别（plain 模式不强制端上，供网页看门狗降级重试）。
// - SFSpeech 单任务约 1 分钟上限：50 秒主动轮换任务；停顿 1.5 秒把当前
//   partial 作为 final 发出并轮换，网页公屏字幕才有"一句话"落点。
//
// 真机验证点（无 Xcode 环境未编译验证，见 iOS-真机验证清单.md）：
// 1. 语音房上麦后开启字幕，WebRTC 声音是否仍正常、tap 是否采得到人声
//    （WKWebView getUserMedia 与 AVAudioEngine 同占输入是最大不确定点）。
// 2. 首次开启时麦克风 + 语音识别两个系统弹窗文案与顺序。
// 3. 切后台/锁屏/来电中断后字幕是否停、回前台网页看门狗能否重启。
// 4. 蓝牙耳机、听筒/扬声器切换时 tap 格式变化是否报错。
import AVFoundation
import Capacitor
import Speech
import UIKit

@objc(ZlsSpeechCaptionsPlugin)
public class ZlsSpeechCaptionsPlugin: CAPInstancePlugin, CAPBridgedPlugin {
    public let identifier = "ZlsSpeechCaptionsPlugin"
    public let jsName = "ZlsSpeechCaptions"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "checkPermissions", returnType: "promise"),
        CAPPluginMethod(name: "requestPermissions", returnType: "promise"),
        CAPPluginMethod(name: "start", returnType: "promise"),
        CAPPluginMethod(name: "stop", returnType: "promise"),
        CAPPluginMethod(name: "openAppSettings", returnType: "promise")
    ]

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var mode = "room"          // room=语音房字幕 / ai=AI语音对话
    private var plain = false
    private var running = false
    private var generation = 0         // 轮换/停止后丢弃旧任务回调
    private var lastPartial = ""
    private var lastFinal = ""
    private var silenceTimer: Timer?
    private var rotateTimer: Timer?
    private var savedCategory: AVAudioSession.Category?
    private var savedMode: AVAudioSession.Mode = .default
    private var savedOptions: AVAudioSession.CategoryOptions = []
    private var interruptionObserver: NSObjectProtocol?

    // MARK: - 权限

    @objc public override func checkPermissions(_ call: CAPPluginCall) {
        call.resolve(permissionState())
    }

    @objc public override func requestPermissions(_ call: CAPPluginCall) {
        requestAllPermissions { [weak self] _ in
            call.resolve(self?.permissionState() ?? [:])
        }
    }

    private func permissionState() -> [String: Any] {
        let speech: String
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: speech = "granted"
        case .denied, .restricted: speech = "denied"
        default: speech = "prompt"
        }
        let mic: String
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted: mic = "granted"
        case .denied: mic = "denied"
        default: mic = "prompt"
        }
        return [
            "speech": speech,
            "microphone": mic,
            "recognizerAvailable": recognizer?.isAvailable ?? false,
            "supportsOnDevice": recognizer?.supportsOnDeviceRecognition ?? false
        ]
    }

    private func requestAllPermissions(_ done: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async { done(false) }
                return
            }
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async { done(granted) }
            }
        }
    }

    // MARK: - 启停

    @objc func start(_ call: CAPPluginCall) {
        let wantMode = call.getString("mode") ?? "room"
        let wantPlain = call.getBool("plain") ?? false
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.running && self.mode == wantMode {
                call.resolve(["started": true, "already": true])
                return
            }
            guard let recognizer = self.recognizer else {
                self.emitError(code: 12)
                call.reject("这台手机的语音识别不支持中文", "LOCALE_UNSUPPORTED")
                return
            }
            guard recognizer.isAvailable else {
                self.emitError(code: 11)
                call.reject("语音识别服务暂时不可用", "RECOGNIZER_UNAVAILABLE")
                return
            }
            self.requestAllPermissions { granted in
                guard granted else {
                    self.emitError(code: 9)
                    call.reject("麦克风或语音识别权限没打开", "PERMISSION_DENIED")
                    return
                }
                self.mode = wantMode
                self.plain = wantPlain
                do {
                    try self.beginCapture()
                    call.resolve(["started": true])
                } catch {
                    self.teardownCapture(restoreSession: true)
                    self.emitError(code: 5)
                    call.reject("字幕识别启动出错: \(error.localizedDescription)", "START_FAILED")
                }
            }
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            self?.teardownCapture(restoreSession: true)
            call.resolve(["stopped": true])
        }
    }

    @objc func openAppSettings(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:]) { ok in
                    call.resolve(["opened": ok])
                }
            } else {
                call.resolve(["opened": false])
            }
        }
    }

    // MARK: - 采音与识别

    private func beginCapture() throws {
        teardownCapture(restoreSession: false)
        generation += 1
        lastPartial = ""
        lastFinal = ""

        let session = AVAudioSession.sharedInstance()
        if session.category != .playAndRecord {
            savedCategory = session.category
            savedMode = session.mode
            savedOptions = session.categoryOptions
            try session.setCategory(.playAndRecord, mode: .voiceChat,
                                    options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        } else {
            savedCategory = nil // 通话已在用，不动类别/模式，不抢麦
        }
        try session.setActive(true, options: [])

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            throw NSError(domain: "ZlsSpeech", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "麦克风输入格式不可用"])
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }
        audioEngine.prepare()
        try audioEngine.start()
        running = true
        observeInterruptions()
        startTask(generation: generation)
        notifyListeners("captionStatus", data: ["status": "listening", "mode": mode])
    }

    private func startTask(generation gen: Int) {
        guard running, gen == generation, let recognizer = recognizer else { return }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = plain ? .unspecified : .dictation
        if !plain && recognizer.supportsOnDeviceRecognition {
            req.requiresOnDeviceRecognition = true
        }
        request = req
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            guard let self = self, gen == self.generation, self.running else { return }
            if let result = result {
                let text = result.bestTranscription.formattedString
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    if result.isFinal {
                        self.emitFinal(text)
                        self.rotateTask()
                    } else {
                        self.lastPartial = text
                        self.notifyListeners("caption", data: [
                            "text": text, "isFinal": false, "mode": self.mode
                        ])
                        self.armSilenceTimer()
                    }
                } else if result.isFinal {
                    self.rotateTask()
                }
            }
            if let error = error {
                let nsError = error as NSError
                // 203/216/301 多为任务被取消或无语音，静默轮换，不打扰用户
                if [203, 216, 301].contains(nsError.code) {
                    self.rotateTask()
                } else {
                    self.emitError(code: 8)
                    self.rotateTask(delay: 1.0)
                }
            }
        }
        armRotateTimer()
    }

    private func rotateTask(delay: TimeInterval = 0) {
        guard running else { return }
        generation += 1
        let gen = generation
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        lastPartial = ""
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.startTask(generation: gen)
            }
        } else {
            startTask(generation: gen)
        }
    }

    private func emitFinal(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean != lastFinal else { return }
        lastFinal = clean
        lastPartial = ""
        silenceTimer?.invalidate()
        notifyListeners("caption", data: ["text": clean, "isFinal": true, "mode": mode])
    }

    private func armSilenceTimer() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            guard let self = self, self.running, !self.lastPartial.isEmpty else { return }
            self.emitFinal(self.lastPartial)
            self.rotateTask()
        }
    }

    private func armRotateTimer() {
        rotateTimer?.invalidate()
        // SFSpeech 单任务约 1 分钟上限，50 秒主动轮换；有未发 partial 先落 final
        rotateTimer = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { [weak self] _ in
            guard let self = self, self.running else { return }
            if !self.lastPartial.isEmpty { self.emitFinal(self.lastPartial) }
            self.rotateTask()
        }
    }

    private func teardownCapture(restoreSession: Bool) {
        generation += 1
        running = false
        silenceTimer?.invalidate(); silenceTimer = nil
        rotateTimer?.invalidate(); rotateTimer = nil
        task?.cancel(); task = nil
        request?.endAudio(); request = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
            interruptionObserver = nil
        }
        if restoreSession, let category = savedCategory {
            // 只恢复自己改过的类别；不 setActive(false)，通话声音不受影响
            try? AVAudioSession.sharedInstance().setCategory(category, mode: savedMode, options: savedOptions)
            savedCategory = nil
        }
    }

    private func observeInterruptions() {
        if interruptionObserver != nil { return }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            // 来电等中断：停字幕并告知网页，通话本身交给系统/WebRTC
            self.teardownCapture(restoreSession: true)
            self.emitError(code: 11)
        }
    }

    private func emitError(code: Int) {
        notifyListeners("captionError", data: ["code": code, "mode": mode])
    }
}
