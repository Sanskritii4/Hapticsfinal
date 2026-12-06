import AVFoundation
import Combine
import Speech

// Turns a spoken place name into text for the search box.
final class SpeechInput: ObservableObject {
    @Published var text = ""
    @Published var listening = false
    @Published var note = ""
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-IN"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func toggle() {
        if listening { stop() } else { begin() }
    }

    private func begin() {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else {
                    self.note = "Speech permission denied"
                    return
                }
                AVAudioApplication.requestRecordPermission { ok in
                    DispatchQueue.main.async {
                        if ok { self.startEngine() } else { self.note = "Microphone permission denied" }
                    }
                }
            }
        }
    }

    nonisolated private func installTap(on node: AVAudioInputNode, request req: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: node.outputFormat(forBus: 0)) { buffer, _ in
            req.append(buffer)
        }
    }

    private func startEngine() {
        guard let recognizer, recognizer.isAvailable else {
            note = "Speech not available"
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            // Privacy: keep the audio on the phone whenever the device can do that.
            if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
            request = req
            let input = engine.inputNode
            input.removeTap(onBus: 0)
            installTap(on: input, request: req)
            engine.prepare()
            try engine.start()
            text = ""
            listening = true
            note = "Listening… tap the mic again when done"
            task = recognizer.recognitionTask(with: req) { [weak self] result, error in
                DispatchQueue.main.async {
                    if let r = result { self?.text = r.bestTranscription.formattedString }
                    if error != nil { self?.stop() }
                }
            }
        } catch {
            note = "Microphone error"
        }
    }

    func stop() {
        guard listening else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()   // keep the words heard so far, then end recognition
        task = nil
        request = nil
        // Hand the audio session back so haptics and other sounds work normally again.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        listening = false
        note = ""
    }
}
