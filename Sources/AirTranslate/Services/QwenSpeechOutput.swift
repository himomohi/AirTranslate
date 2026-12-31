@preconcurrency import AVFAudio
import Foundation

@MainActor
final class QwenSpeechOutput: NSObject, AVAudioPlayerDelegate {
    private struct QueuedSpeech {
        let text: String
        let voice: String
        let key: String
    }

    private struct PrefetchedWave {
        let key: String
        let voice: String
        let task: Task<Data, Error>
    }

    private static let maximumQueuedSegments = 1
    nonisolated static let maximumResponseBytes = 16 * 1_024 * 1_024
    nonisolated static let endpoint = URL(string: "https://ap-southeast-1.maas.qwencloudapi.com/api/v1/services/audio/tts/SpeechSynthesizer")!
    nonisolated static let sampleRate: UInt32 = 24_000

    private let session: URLSession
    private var speechVolume: Float = 1
    private var outputDeviceUID: String?
    private var queuedSpeech: [QueuedSpeech] = []
    private var queuedSpeechKeys: Set<String> = []
    private var prefetchedWave: PrefetchedWave?
    private var generation: UInt64 = 0
    private var workerTask: Task<Void, Never>?
    private var player: AVAudioPlayer?
    private var playbackContinuation: CheckedContinuation<Void, Error>?

    var onFailure: (() -> Void)?

    var hasPendingAudio: Bool {
        player != nil || workerTask != nil || !queuedSpeech.isEmpty
    }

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
            delegate: QwenSpeechOutputRejectRedirects(),
            delegateQueue: nil
        )
        super.init()
    }

    func setVolume(_ volume: Double) {
        speechVolume = Float(min(max(volume, 0), 1))
        player?.volume = speechVolume
    }

    func setOutputDevice(uid: String?) {
        outputDeviceUID = uid
    }

    func speak(_ text: String, voice: String = SpeechSynthesisModel.defaultQwenTTSVoiceID) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        let selectedVoice = SpeechSynthesisModel.qwenAudio4TTSVoices.contains { $0.id == voice }
            ? voice
            : SpeechSynthesisModel.defaultQwenTTSVoiceID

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

        let item = QueuedSpeech(text: trimmedText, voice: selectedVoice, key: key)
        queuedSpeech.append(item)
        queuedSpeechKeys.insert(key)
        if player != nil {
            startPrefetchIfNeeded(for: item)
        }
        startWorkerIfNeeded()
    }

    func stop() {
        generation &+= 1
        queuedSpeech.removeAll()
        queuedSpeechKeys.removeAll()
        prefetchedWave?.task.cancel()
        prefetchedWave = nil
        workerTask?.cancel()
        workerTask = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        finishPlayback()
    }

    private func startPrefetchIfNeeded(for item: QueuedSpeech) {
        if let existing = prefetchedWave {
            if existing.key == item.key, existing.voice == item.voice { return }
            existing.task.cancel()
            prefetchedWave = nil
        }
        let session = self.session
        let task = Task {
            try await Self.fetchWave(text: item.text, voice: item.voice, session: session)
        }
        prefetchedWave = PrefetchedWave(key: item.key, voice: item.voice, task: task)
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
                   prefetchedWave.voice == request.voice {
                    self.prefetchedWave = nil
                    audioData = try await prefetchedWave.task.value
                } else {
                    prefetchedWave?.task.cancel()
                    prefetchedWave = nil
                    audioData = try await Self.fetchWave(
                        text: request.text,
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
        player?.delegate = nil
        player = nil
        if reportFailure {
            continuation?.resume(throwing: QwenSpeechOutputError.audioPlaybackFailed)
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
        voice: String,
        session: URLSession
    ) async throws -> Data {
        guard let apiKey = try QwenAPIKeyStore.readAPIKey()?.trimmingCharacters(in: .whitespacesAndNewlines),
              !apiKey.isEmpty else {
            throw QwenSpeechOutputError.missingAPIKey
        }
        let request = try makeRequest(text: text, voice: voice, apiKey: apiKey)

        let (bytes, response) = try await session.bytes(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw QwenSpeechOutputError.requestFailed
        }
        if httpResponse.expectedContentLength > Int64(maximumResponseBytes) {
            throw QwenSpeechOutputError.invalidAudio
        }
        var data = Data()
        data.reserveCapacity(httpResponse.expectedContentLength > 0
            ? min(Int(httpResponse.expectedContentLength), maximumResponseBytes)
            : 4_096)
        for try await byte in bytes {
            if data.count >= maximumResponseBytes {
                throw QwenSpeechOutputError.invalidAudio
            }
            data.append(byte)
        }
        return try decodeSSEAudio(data)
    }

    nonisolated static func makeRequest(
        text: String,
        voice: String = SpeechSynthesisModel.defaultQwenTTSVoiceID,
        apiKey: String
    ) throws -> URLRequest {
        guard !apiKey.isEmpty, apiKey.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw QwenSpeechOutputError.missingAPIKey
        }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else {
            throw QwenSpeechOutputError.invalidAudio
        }
        let resolvedVoice = voice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !resolvedVoice.isEmpty else {
            throw QwenSpeechOutputError.invalidAudio
        }
        let payload: [String: Any] = [
            "model": SpeechSynthesisModel.qwenAudio4TTS.rawValue,
            "input": [
                "text": trimmedText,
                "voice": resolvedVoice,
                "format": "pcm",
                "sample_rate": Int(sampleRate),
            ],
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("enable", forHTTPHeaderField: "X-DashScope-SSE")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        return request
    }

    nonisolated static func decodeSSEAudio(_ data: Data) throws -> Data {
        guard data.count <= maximumResponseBytes,
              let text = String(data: data, encoding: .utf8) else {
            throw QwenSpeechOutputError.invalidAudio
        }
        var pcm = Data()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("data:") else { continue }
            let jsonString = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            guard !jsonString.isEmpty,
                  let jsonData = jsonString.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                  let output = object["output"] as? [String: Any],
                  let audio = output["audio"] as? [String: Any],
                  let encoded = audio["data"] as? String,
                  !encoded.isEmpty else { continue }
            guard let chunk = Data(base64Encoded: encoded) else {
                throw QwenSpeechOutputError.invalidAudio
            }
            pcm.append(chunk)
            if pcm.count > maximumResponseBytes {
                throw QwenSpeechOutputError.invalidAudio
            }
        }
        guard !pcm.isEmpty, pcm.count.isMultiple(of: 2) else {
            throw QwenSpeechOutputError.invalidAudio
        }
        return makeWAV(fromPCM16LE: pcm, sampleRate: sampleRate)
    }

    nonisolated static func makeWAV(fromPCM16LE pcm: Data, sampleRate: UInt32 = sampleRate) -> Data {
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)
        let dataSize = UInt32(pcm.count)
        let chunkSize = 36 + dataSize

        var wav = Data(capacity: 44 + pcm.count)
        func appendLE<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: "RIFF".utf8)
        appendLE(chunkSize)
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        appendLE(UInt32(16))
        appendLE(UInt16(1))
        appendLE(channels)
        appendLE(sampleRate)
        appendLE(byteRate)
        appendLE(blockAlign)
        appendLE(bitsPerSample)
        wav.append(contentsOf: "data".utf8)
        appendLE(dataSize)
        wav.append(pcm)
        return wav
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

final class QwenSpeechOutputRejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // Do not forward the Qwen API key to a redirected host.
        completionHandler(nil)
    }
}

enum QwenSpeechOutputError: Error, Equatable {
    case missingAPIKey
    case requestFailed
    case invalidAudio
    case audioPlaybackFailed
}
