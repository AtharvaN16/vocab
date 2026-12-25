import AVFoundation
import Speech

@Observable
final class Dictation {
    private(set) var isRecording = false
    private(set) var transcript = ""
    private(set) var error: String?
    private(set) var level: Float = 0
    private var quiet: Float?
    private var probe = 0

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognition: SFSpeechRecognitionTask?

    func toggle() async {
        if isRecording { stop() } else { await start(in: .english) }
    }

    func start(in language: Language, punctuated: Bool = true) async {
        error = nil
        guard await Self.authorize() else {
            error = "Allow microphone and speech recognition in Settings to dictate."
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.region)), recognizer.isAvailable else {
            error = language.isForeign ? "\(language.name) dictation is not available on this iPhone." : "Dictation isn't available right now."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            request.addsPunctuation = punctuated
            self.request = request

            level = 0
            quiet = nil
            Self.installTap(on: engine.inputNode, feeding: request) { [weak self] decibels in
                guard let self, self.isRecording else { return }
                let heard = self.loudness(decibels)
                self.level += (heard - self.level) * (heard > self.level ? 0.6 : 0.2)
            }
            engine.prepare()
            try engine.start()

            transcript = ""
            isRecording = true
            recognition = Self.recognize(recognizer, request) { [weak self] text, finished in
                guard let self else { return }
                if let text, !text.isEmpty { self.transcript = text }
                if finished { self.stop() }
            }
        } catch {
            self.error = error.localizedDescription
            stop()
            Self.releaseAudio()
        }
    }

    func stop() {
        guard isRecording || engine.isRunning else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        recognition?.finish()
        request = nil
        recognition = nil
        isRecording = false
        level = 0
        Self.releaseAudio()
    }

    private static func releaseAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.soloAmbient, mode: .default)
    }

    nonisolated private static func installTap(on input: AVAudioInputNode,
                                               feeding request: SFSpeechAudioBufferRecognitionRequest,
                                               level: @escaping @MainActor (Float) -> Void) {
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            let heard = decibels(buffer)
            Task { @MainActor in level(heard) }
        }
    }

    private func loudness(_ decibels: Float) -> Float {
        guard decibels > Self.silence else { return 0 }
        let floor = min(decibels, quiet.map { $0 + (decibels - $0) * Self.floorRise } ?? decibels)
        quiet = floor
        probe += 1
        if probe % 10 == 0 { print("[ripple] dB=\(decibels) floor=\(floor)") }
        return min(1, max(0, (decibels - floor - Self.speechStart) / Self.speechRange))
    }

    private static let silence: Float = -90
    private static let floorRise: Float = 0.002
    private static let speechStart: Float = 6
    private static let speechRange: Float = 24

    nonisolated private static func decibels(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -.infinity }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<count { sum += samples[i] * samples[i] }
        return 20 * log10(max(sqrt(sum / Float(count)), 1e-6))
    }

    nonisolated private static func recognize(
        _ recognizer: SFSpeechRecognizer,
        _ request: SFSpeechAudioBufferRecognitionRequest,
        update: @escaping @MainActor (String?, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let finished = error != nil || (result?.isFinal ?? false)
            Task { @MainActor in update(text, finished) }
        }
    }

    nonisolated private static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speech == .authorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}
