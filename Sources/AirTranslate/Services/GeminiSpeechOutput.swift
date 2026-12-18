@preconcurrency import AVFAudio
import Foundation

@MainActor
final class GeminiSpeechOutput: NSObject, AVAudioPlayerDelegate {
    private struct QueuedSpeech {
        let text: String
        let model: SpeechSynthesisModel
        let voice: String
        let key: String
    }

    private struct PrefetchedWave {
        let key: String
        let model: SpeechSynthesisModel
        let voice: String
        let task: Task<Data, Error>
    }

    private static let maximumQueuedSegments = 1
    nonisolated private static let endpoint = URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!
    nonisolated private static let decoder = JSONDecoder()
    nonisolated static let defaultVoice = "Kore"

    /// Gemini TTS prebuilt voices with Google's published tone for each.
    nonisolated static let voices: [(name: String, tone: String)] = [
        ("Kore", "Firm"), ("Puck", "Upbeat"), ("Charon", "Informative"), ("Zephyr", "Bright"),
        ("Fenrir", "Excitable"), ("Leda", "Youthful"), ("Orus", "Firm"), ("Aoede", "Breezy"),
        ("Callirrhoe", "Easy-going"), ("Autonoe", "Bright"), ("Enceladus", "Breathy"), ("Iapetus", "Clear"),
        ("Umbriel", "Easy-going"), ("Algieba", "Smooth"), ("Despina", "Smooth"), ("Erinome", "Clear"),
        ("Algenib", "Gravelly"), ("Rasalgethi", "Informative"), ("Laomedeia", "Upbeat"), ("Achernar", "Soft"),
        ("Alnilam", "Firm"), ("Schedar", "Even"), ("Gacrux", "Mature"), ("Pulcherrima", "Forward"),
        ("Achird", "Friendly"), ("Zubenelgenubi", "Casual"), ("Vindemiatrix", "Gentle"), ("Sadachbia", "Lively"),
        ("Sadaltager", "Knowledgeable"), ("Sulafat", "Warm"),
    ]

    nonisolated static func voiceLabel(_ name: String) -> String {
        voices.first { $0.name == name }.map { "\($0.name) — \($0.tone)" } ?? name
    }

    private let session: URLSession
    private var speechVolume: Float = 1
    private var outputDeviceUID: String?
    private var queuedSpeech: [QueuedSpeech] = []
    private var queuedSpeechKeys: Set<String> = []
    private var prefetchedWave: PrefetchedWave?
    private var generation: UInt64 = 0
    private var workerTask: Task<Void, Never>?
    private var player: (any PreparedSpeechClip)?
    private var playbackContinuation: CheckedContinuation<Void, Error>?

    var onFailure: (() -> Void)?

    override init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.httpShouldSetCookies = false
        session = URLSession(
            configuration: configuration,
            delegate: GeminiSpeechOutputRejectRedirects(),
            delegateQueue: nil
        )
        super.init()
    }

    func setVolume(_ volume: Double) {
        speechVolume = Float(min(max(volume, 0), 1))
        player?.volume = speechVolume
    }

    func speak(_ text: String, model: SpeechSynthesisModel, voice: String = GeminiSpeechOutput.defaultVoice) {
        guard model.isGeminiTTS else { return }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        let key = Self.speechKey(trimmedText)
        guard !queuedSpeechKeys.contains(key) else { return }

        if queuedSpeech.count >= Self.maximumQueuedSegments {
            let staleSpeech = queuedSpeech.removeFirst()
            queuedSpeechKeys.remove(staleSpeech.key)
            if prefetchedWave?.key == staleSpeech.key {
                prefetchedWave?.task.cancel()
                prefetchedWave = nil
            }
        }

        let item = QueuedSpeech(text: trimmedText, model: model, voice: voice, key: key)
        queuedSpeech.append(item)
        queuedSpeechKeys.insert(key)
        if player != nil {
            startPrefetchIfNeeded(for: item)
        }
        startWorkerIfNeeded()
    }

    var hasPendingAudio: Bool { workerTask != nil || player != nil }

    func stop() {
        generation &+= 1
        queuedSpeech.removeAll()
        queuedSpeechKeys.removeAll()
        prefetchedWave?.task.cancel()
        prefetchedWave = nil
        workerTask?.cancel()
        workerTask = nil
        player?.clearDelegate()
        player?.stop()
        player = nil
        finishPlayback()
    }

    private func startPrefetchIfNeeded(for item: QueuedSpeech) {
        if let existing = prefetchedWave {
            if existing.key == item.key, existing.model == item.model, existing.voice == item.voice { return }
            existing.task.cancel()
            prefetchedWave = nil
        }
        let session = self.session
        let task = Task {
            try await Self.fetchWave(text: item.text, model: item.model, voice: item.voice, session: session)
        }
        prefetchedWave = PrefetchedWave(key: item.key, model: item.model, voice: item.voice, task: task)
    }

    private func startWorkerIfNeeded() {
        guard workerTask == nil else { return }
        let workerGeneration = generation
        workerTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.processQueuedSpeech(generation: workerGeneration)
            self.finishWorker(generation: workerGeneration)
        }
    }

    private func finishWorker(generation workerGeneration: UInt64) {
        guard generation == workerGeneration else { return }
        workerTask = nil
        if !queuedSpeech.isEmpty {
            startWorkerIfNeeded()
        }
    }

    private func processQueuedSpeech(generation workerGeneration: UInt64) async {
        while !Task.isCancelled,
              generation == workerGeneration,
              !queuedSpeech.isEmpty {
            let request = queuedSpeech.removeFirst()
            do {
                let audioData: Data
                if let prefetchedWave,
                   prefetchedWave.key == request.key,
                   prefetchedWave.model == request.model,
                   prefetchedWave.voice == request.voice {
                    self.prefetchedWave = nil
                    audioData = try await prefetchedWave.task.value
                } else {
                    prefetchedWave?.task.cancel()
                    prefetchedWave = nil
                    audioData = try await Self.fetchWave(
                        text: request.text,
                        model: request.model,
                        voice: request.voice,
                        session: session
                    )
                }
                guard !Task.isCancelled, generation == workerGeneration else {
                    queuedSpeechKeys.remove(request.key)
                    return
                }
                if let next = queuedSpeech.first {
                    startPrefetchIfNeeded(for: next)
                }
                try await play(audioData)
            } catch is CancellationError {
                queuedSpeechKeys.remove(request.key)
                return
            } catch {
                onFailure?()
            }
            queuedSpeechKeys.remove(request.key)
        }
    }

    private func play(_ audioData: Data) async throws {
        try Task.checkCancellation()
        let nextPlayer = try AVAudioPlayer(data: audioData)
        nextPlayer.volume = speechVolume
        nextPlayer.delegate = self
        try SpeechOutputRoute.prepare(nextPlayer, on: outputDeviceUID)
        try await playPrepared(nextPlayer)
    }

    func playPrepared(_ nextPlayer: any PreparedSpeechClip) async throws {
        player = nextPlayer

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            playbackContinuation = continuation
            guard nextPlayer.play() else {
                finishPlayback(reportFailure: true)
                return
            }
        }
    }

    private func finishPlayback(reportFailure: Bool = false) {
        let continuation = playbackContinuation
        playbackContinuation = nil
        player?.clearDelegate()
        player = nil
        if reportFailure {
            continuation?.resume(throwing: GeminiSpeechOutputError.audioPlaybackFailed)
        } else {
            continuation?.resume()
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard self?.player === player else { return }
            self?.finishPlayback(reportFailure: !flag)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard self?.player === player else { return }
            self?.finishPlayback(reportFailure: true)
        }
    }

    private nonisolated static func fetchWave(
        text: String,
        model: SpeechSynthesisModel,
        voice: String,
        session: URLSession
    ) async throws -> Data {
        guard let apiKey = try GeminiAPIKeyStore.readAPIKey(), !apiKey.isEmpty else {
            throw GeminiSpeechOutputError.missingAPIKey
        }
        let request = try makeRequest(text: text, model: model, voice: voice, apiKey: apiKey)

        let (responseData, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw GeminiSpeechOutputError.requestFailed
        }

        return try audioData(fromResponse: responseData)
    }

    /// The WAV audio in an Interactions response: the first audio item in `steps`,
    /// or the older top-level `output_audio`.
    nonisolated static func audioData(fromResponse responseData: Data) throws -> Data {
        let interaction = try decoder.decode(GeminiSpeechInteractionResponse.self, from: responseData)
        let stepAudio = interaction.steps?.lazy
            .flatMap { $0.content ?? [] }
            .first { $0.type == "audio" && $0.data != nil }?.data
        guard let encodedAudio = stepAudio ?? interaction.outputAudio?.data,
              let audioData = Data(base64Encoded: encodedAudio),
              audioData.starts(with: Data("RIFF".utf8)),
              audioData.count > 44 else {
            throw GeminiSpeechOutputError.invalidAudio
        }
        return audioData
    }

    nonisolated static func makeRequest(
        text: String,
        model: SpeechSynthesisModel,
        voice: String = defaultVoice,
        apiKey: String
    ) throws -> URLRequest {
        guard model.isGeminiTTS, let modelID = model.apiModelID else {
            throw GeminiSpeechOutputError.invalidModel
        }
        guard !apiKey.isEmpty, apiKey.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw GeminiSpeechOutputError.missingAPIKey
        }
        let trimmedVoice = voice.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload: [String: Any] = [
            "model": modelID,
            "input": [[
                "type": "user_input",
                "content": [[
                    "type": "text",
                    "text": text
                ]]
            ]],
            "response_format": ["type": "audio"],
            "generation_config": [
                "speech_config": [["voice": trimmedVoice.isEmpty ? Self.defaultVoice : trimmedVoice]]
            ]
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    private static func speechKey(_ text: String) -> String {
        let foldedText = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        var result = String()
        result.reserveCapacity(foldedText.utf8.count)
        var pendingSpace = false
        for scalar in foldedText.unicodeScalars {
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if !result.isEmpty { pendingSpace = true }
            } else {
                if pendingSpace {
                    result.append(" ")
                    pendingSpace = false
                }
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }
}

final class GeminiSpeechOutputRejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // Do not forward the Gemini API key to a redirected host.
        completionHandler(nil)
    }
}

private struct GeminiSpeechInteractionResponse: Decodable {
    let steps: [Step]?
    let outputAudio: OutputAudio?

    enum CodingKeys: String, CodingKey {
        case steps
        case outputAudio = "output_audio"
    }

    struct Step: Decodable {
        let content: [Content]?
    }

    struct Content: Decodable {
        let type: String?
        let data: String?
    }

    struct OutputAudio: Decodable {
        let data: String?
    }
}

private enum GeminiSpeechOutputError: Error {
    case missingAPIKey
    case requestFailed
    case invalidModel
    case invalidAudio
    case audioPlaybackFailed
}

extension GeminiSpeechOutput: @MainActor SpeechOutputRouting {
    func setOutputDevice(uid: String?) {
        guard uid != outputDeviceUID else { return }
        outputDeviceUID = uid
        // Never let a private clip continue on the old speaker. The worker
        // can play subsequent clips on the newly verified route.
        guard let player else { return }
        player.stop()
        finishPlayback()
    }
}
