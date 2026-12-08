import Foundation
import Speech
import AVFoundation

/// 👂 Ears: on-device speech recognition (Speech framework).
@MainActor
final class Ears: ObservableObject {
    @Published var transcript = ""
    @Published var isListening = false
    @Published var permissionDenied = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    /// Asks for speech-recognition and microphone permission (once).
    func requestPermissions() async -> Bool {
        let speechOK = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        let micOK = await AVAudioApplication.requestRecordPermission()
        permissionDenied = !(speechOK && micOK)
        return speechOK && micOK
    }

    func start() throws {
        task?.cancel()
        task = nil
        transcript = ""

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        self.request = request

        Self.installTap(on: audioEngine.inputNode, feeding: request)
        audioEngine.prepare()
        try audioEngine.start()
        isListening = true

        guard let recognizer else { return }
        task = Self.recognize(with: recognizer, request: request) { [weak self] text in
            Task { @MainActor in self?.transcript = text }
        }
    }

    func stop() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        isListening = false
    }

    // These two run on audio/recognition threads, so they're kept off the main actor.
    nonisolated private static func installTap(on input: AVAudioInputNode,
                                               feeding request: SFSpeechAudioBufferRecognitionRequest) {
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func recognize(with recognizer: SFSpeechRecognizer,
                                              request: SFSpeechAudioBufferRecognitionRequest,
                                              onText: @escaping @Sendable (String) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, _ in
            if let text = result?.bestTranscription.formattedString { onText(text) }
        }
    }
}

/// 🗣️ Voice: the iPhone's built-in text-to-speech.
@MainActor
final class Voice: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func say(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}

/// 🧠 A tiny rule-based "brain" for now — Step 4 replaces it with a real AI model.
enum Brain {
    static func reply(to text: String) -> String {
        let words = Set(text.lowercased().split { !$0.isLetter }.map(String.init))
        if words.isEmpty { return "I didn't catch that. Could you say it again?" }
        if !words.isDisjoint(with: ["hello", "hi", "hey"]) { return "Hi! It's nice to hear your voice." }
        if words.contains("name") { return "I'm your companion. You can give me any name you like!" }
        if words.contains("time") {
            return "It's " + Date.now.formatted(date: .omitted, time: .shortened) + "."
        }
        if !words.isDisjoint(with: ["thanks", "thank"]) { return "You're welcome!" }
        return "You said: \(text)"
    }
}
