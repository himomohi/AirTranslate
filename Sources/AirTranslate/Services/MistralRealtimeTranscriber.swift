import AVFoundation
import Foundation

struct MistralTranscriptUpdate: Equatable, Sendable {
    let itemID: String
    let text: String
    let isFinal: Bool
    let languageCode: String?
    let revision: Int?
}

protocol MistralWebSocketConnection: Sendable {
    func resume()
    func send(_ text: String) async throws
    func receive() async throws -> Data
    func close()
}

final class MistralRejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // Reject redirects so the Authorization header is never forwarded to another host.
        completionHandler(nil)
    }
}

private final class MistralURLSessionConnection: MistralWebSocketConnection, @unchecked Sendable {
    private let session: URLSession
    private let socket: URLSessionWebSocketTask

    init(request: URLRequest) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration: configuration, delegate: MistralRejectRedirects(), delegateQueue: nil)
        socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = MistralRealtimeTranscriber.maximumMessageBytes
    }

    func resume() { socket.resume() }
    func send(_ text: String) async throws { try await socket.send(.string(text)) }
    func receive() async throws -> Data {
        switch try await socket.receive() {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: throw MistralTranscriptionError.invalidResponse
        }
    }
    func close() {
        socket.cancel(with: .normalClosure, reason: nil)
        session.invalidateAndCancel()
    }
}

final class MistralRealtimeTranscriber: @unchecked Sendable {
    static let sampleRate = 16_000
    static let chunkBytes = 3_200 // 100 ms, PCM16 little-endian mono, no WAV header.
    static let maximumMessageBytes = 1_024 * 1_024
    static let maximumPendingAudioChunks = 48

    typealias TranscriptHandler = @Sendable (MistralTranscriptUpdate) async -> Void
    typealias ErrorHandler = @Sendable (Error) async -> Void
    typealias ConnectionFactory = @Sendable (URLRequest) -> any MistralWebSocketConnection

    private enum Phase { case stopped, awaitingCreated, awaitingUpdated, streaming, draining, failed }

    private let lock = NSLock()
    private let keyProvider: @Sendable () throws -> String?
    private let connectionFactory: ConnectionFactory
    private let setupTimeout: Duration
    private let finishTimeout: Duration
    private var phase = Phase.stopped
    private var generation = UUID()
    private var connection: (any MistralWebSocketConnection)?
    private var sendTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var outbound: [String] = []
    private var outboundHead = 0
    private var pcmBuffer = Data()
    private var pcmBufferReadOffset = 0
    private var paused = false
    private var pendingSessionUpdate = ""
    private var finishAcknowledged = false
    private var deliveriesInFlight = 0
    private var terminalError: MistralTranscriptionError?
    private let stateWaiters = LockConditionWaiters()
    private var ledger = MistralTranscriptLedger()
    private var transcriptHandler: TranscriptHandler?
    private var errorHandler: ErrorHandler?

    var onTranscript: TranscriptHandler? {
        get { lock.withLock { transcriptHandler } }
        set { lock.withLock { transcriptHandler = newValue } }
    }

    var onError: ErrorHandler? {
        get { lock.withLock { errorHandler } }
        set { lock.withLock { errorHandler = newValue } }
    }

    init(
        keyProvider: @escaping @Sendable () throws -> String? = { try MistralAPIKeyStore.readAPIKey() },
        connectionFactory: @escaping ConnectionFactory = { MistralURLSessionConnection(request: $0) },
        setupTimeout: Duration = .seconds(8),
        finishTimeout: Duration = .seconds(15)
    ) {
        self.keyProvider = keyProvider
        self.connectionFactory = connectionFactory
        self.setupTimeout = setupTimeout
        self.finishTimeout = finishTimeout
    }

    func start(
        model: MistralTranscriptionModel = .voxtralMiniRealtime31,
        sourceLanguage: LanguageOption,
        autoDetectLanguage: Bool,
        targetStreamingDelayMs: Int = MistralTranscriptionModel.defaultTargetStreamingDelayMs
    ) async throws {
        stop()
        guard model.isEnabled else { throw MistralTranscriptionError.configuration }
        let key: String
        do {
            key = try keyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            throw MistralTranscriptionError.missingKey
        }
        let language = autoDetectLanguage ? nil : MistralTranscriptionModel.languageCode(for: sourceLanguage)
        if !autoDetectLanguage, language == nil {
            throw MistralTranscriptionError.configuration
        }
        let request = try Self.request(key: key, model: model)
        let sessionUpdate = try Self.sessionUpdateMessage(
            sampleRate: Self.sampleRate,
            targetStreamingDelayMs: targetStreamingDelayMs,
            language: language
        )
        let socket = connectionFactory(request)
        let token = lock.withLock {
            let token = generation
            connection = socket
            pendingSessionUpdate = sessionUpdate
            phase = .awaitingCreated
            paused = false
            terminalError = nil
            socket.resume()
            receiveTask = Task { [weak self] in await self?.receiveLoop(socket, generation: token) }
            return token
        }
        try await withTaskCancellationHandler {
            do {
                let deadline = ContinuousClock.now.advanced(by: setupTimeout)
                try await stateWaiters.wait(
                    lock: lock,
                    deadline: deadline,
                    timeoutError: MistralTranscriptionError.setupTimeout
                ) {
                    guard generation == token else { throw CancellationError() }
                    if let terminalError { throw terminalError }
                    return phase == .streaming
                }
            } catch {
                if error is CancellationError {
                    stop(generation: token)
                } else {
                    fail(error as? MistralTranscriptionError ?? .connection, generation: token)
                }
                throw error
            }
        } onCancel: {
            self.stop(generation: token)
        }
    }

    func append(_ sampleBuffer: CMSampleBuffer) {
        var failure: (MistralTranscriptionError, UUID)?
        lock.withLock {
            guard phase == .streaming, !paused else { return }
            guard let pcm = AzureMAITranscriber.pcm16(sampleBuffer), pcm.count.isMultiple(of: 2) else {
                failure = (.audioFormat, generation)
                paused = true
                return
            }
            failure = appendPCMLocked(pcm)
        }
        if let failure { fail(failure.0, generation: failure.1) }
    }

    func setPaused(_ value: Bool) { lock.withLock { paused = value } }

    /// Forces the server to emit any buffered speech without closing the stream.
    func flushNow() {
        lock.withLock {
            guard phase == .streaming else { return }
            if pcmBufferReadOffset < pcmBuffer.count {
                enqueueLocked(Self.audioMessage(Data(pcmBuffer[pcmBufferReadOffset...])), generation: generation)
                pcmBuffer.removeAll(keepingCapacity: true)
                pcmBufferReadOffset = 0
            }
            enqueueLocked(Self.flushNowMessage(), generation: generation)
        }
    }

    func finish() async throws {
        let token: UUID? = lock.withLock {
            guard phase == .streaming || phase == .draining || phase == .failed else { return nil }
            if phase == .streaming {
                phase = .draining
                paused = true
                if pcmBufferReadOffset < pcmBuffer.count {
                    enqueueLocked(Self.audioMessage(Data(pcmBuffer[pcmBufferReadOffset...])), generation: generation)
                }
                pcmBuffer.removeAll(keepingCapacity: false)
                pcmBufferReadOffset = 0
                enqueueLocked(Self.endAudioMessage(), generation: generation)
            }
            return generation
        }
        guard let token else { return }
        try await withTaskCancellationHandler {
            do {
                let deadline = ContinuousClock.now.advanced(by: finishTimeout)
                try await stateWaiters.wait(
                    lock: lock,
                    deadline: deadline,
                    timeoutError: MistralTranscriptionError.finishTimeout
                ) {
                    guard generation == token else { throw CancellationError() }
                    if let terminalError { throw terminalError }
                    return finishAcknowledged && deliveriesInFlight == 0
                }
                stop(generation: token)
            } catch {
                if error is CancellationError {
                    stop(generation: token)
                } else {
                    fail(error as? MistralTranscriptionError ?? .connection, generation: token)
                }
                throw error
            }
        } onCancel: {
            self.stop(generation: token)
        }
    }

    func stop() { stop(generation: nil) }

    private func stop(generation token: UUID?) {
        let (socket, waiters): ((any MistralWebSocketConnection)?, [CheckedContinuation<Void, Error>]) = lock.withLock {
            if let token, token != generation { return (nil, []) }
            generation = UUID()
            phase = .stopped
            paused = true
            pendingSessionUpdate = ""
            sendTask?.cancel()
            receiveTask?.cancel()
            sendTask = nil
            receiveTask = nil
            outbound.removeAll()
            outboundHead = 0
            pcmBuffer.removeAll()
            pcmBufferReadOffset = 0
            ledger = MistralTranscriptLedger()
            finishAcknowledged = false
            deliveriesInFlight = 0
            terminalError = nil
            let socket = connection
            connection = nil
            return (socket, stateWaiters.takeAllLocked())
        }
        LockConditionWaiters.resume(waiters)
        socket?.close()
    }

    private func appendPCMLocked(_ pcm: Data) -> (MistralTranscriptionError, UUID)? {
        let availablePCM = pcmBuffer.count - pcmBufferReadOffset
        let pendingOutbound = outbound.count - outboundHead
        guard pcm.count <= Self.chunkBytes * Self.maximumPendingAudioChunks,
              pendingOutbound + (availablePCM + pcm.count) / Self.chunkBytes <= Self.maximumPendingAudioChunks else {
            paused = true
            return (.backlog, generation)
        }
        pcmBuffer.append(pcm)
        while pcmBuffer.count - pcmBufferReadOffset >= Self.chunkBytes {
            let end = pcmBufferReadOffset + Self.chunkBytes
            let chunk = Data(pcmBuffer[pcmBufferReadOffset..<end])
            pcmBufferReadOffset = end
            enqueueLocked(Self.audioMessage(chunk), generation: generation)
        }
        if pcmBufferReadOffset == pcmBuffer.count {
            pcmBuffer.removeAll(keepingCapacity: true)
            pcmBufferReadOffset = 0
        } else if pcmBufferReadOffset >= 65_536 {
            pcmBuffer.removeFirst(pcmBufferReadOffset)
            pcmBufferReadOffset = 0
        }
        return nil
    }

    private func enqueueLocked(_ message: String, generation token: UUID) {
        outbound.append(message)
        guard sendTask == nil, let socket = connection else { return }
        sendTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                let next: String? = self.lock.withLock {
                    guard self.generation == token, self.phase != .stopped, self.phase != .failed else { return nil }
                    guard self.outboundHead < self.outbound.count else {
                        self.outbound.removeAll(keepingCapacity: true)
                        self.outboundHead = 0
                        self.sendTask = nil
                        return nil
                    }
                    let item = self.outbound[self.outboundHead]
                    self.outboundHead += 1
                    if self.outboundHead == self.outbound.count {
                        self.outbound.removeAll(keepingCapacity: true)
                        self.outboundHead = 0
                    } else if self.outboundHead >= 32 {
                        self.outbound.removeFirst(self.outboundHead)
                        self.outboundHead = 0
                    }
                    return item
                }
                guard let next else { return }
                do {
                    try await socket.send(next)
                } catch {
                    self.fail(.connection, generation: token)
                    return
                }
            }
        }
    }

    private func receiveLoop(_ socket: any MistralWebSocketConnection, generation token: UUID) async {
        do {
            while !Task.isCancelled {
                let data = try await socket.receive()
                let event = try MistralServerEvent.parse(data)
                let (delivery, waiters): ((TranscriptHandler?, [MistralTranscriptUpdate]), [CheckedContinuation<Void, Error>]) = try lock.withLock {
                    guard generation == token, phase != .stopped, phase != .failed else { return ((nil, []), []) }
                    switch event {
                    case .sessionCreated:
                        guard phase == .awaitingCreated else { throw MistralTranscriptionError.invalidResponse }
                        phase = .awaitingUpdated
                        enqueueLocked(pendingSessionUpdate, generation: token)
                        pendingSessionUpdate = ""
                        return ((nil, []), [])
                    case .sessionUpdated:
                        guard phase == .awaitingUpdated else { throw MistralTranscriptionError.invalidResponse }
                        phase = .streaming
                        return ((nil, []), stateWaiters.takeAllLocked())
                    case .failure(let error):
                        throw error
                    default:
                        break
                    }
                    guard phase == .streaming || phase == .draining else {
                        throw MistralTranscriptionError.invalidResponse
                    }
                    let updates = try ledger.apply(event)
                    var shouldWake = false
                    if case .done = event {
                        finishAcknowledged = true
                        shouldWake = updates.isEmpty
                    }
                    deliveriesInFlight += updates.count
                    return ((transcriptHandler, updates), shouldWake ? stateWaiters.takeAllLocked() : [])
                }
                LockConditionWaiters.resume(waiters)
                for update in delivery.1 {
                    guard lock.withLock({ generation == token && phase != .stopped && phase != .failed }) else { return }
                    let namespaced = MistralTranscriptUpdate(
                        itemID: "\(token.uuidString):\(update.itemID)",
                        text: update.text,
                        isFinal: update.isFinal,
                        languageCode: update.languageCode,
                        revision: update.revision
                    )
                    await delivery.0?(namespaced)
                    let waiters = lock.withLock { () -> [CheckedContinuation<Void, Error>] in
                        guard generation == token else { return [] }
                        deliveriesInFlight -= 1
                        return stateWaiters.takeAllLocked()
                    }
                    LockConditionWaiters.resume(waiters)
                }
                if case .done = event { return }
            }
        } catch {
            fail(error as? MistralTranscriptionError ?? .connection, generation: token)
        }
    }

    private func fail(_ error: MistralTranscriptionError, generation token: UUID) {
        let failure: ((any MistralWebSocketConnection)?, ErrorHandler?, [CheckedContinuation<Void, Error>])? = lock.withLock {
            guard generation == token, phase != .stopped, phase != .failed else { return nil }
            phase = .failed
            paused = true
            pendingSessionUpdate = ""
            terminalError = error
            outbound.removeAll()
            outboundHead = 0
            pcmBuffer.removeAll()
            pcmBufferReadOffset = 0
            sendTask?.cancel()
            receiveTask?.cancel()
            let socket = connection
            connection = nil
            return (socket, errorHandler, stateWaiters.takeAllLocked())
        }
        guard let failure else { return }
        LockConditionWaiters.resume(failure.2)
        failure.0?.close()
        Task { [weak self] in
            guard let self, self.lock.withLock({ self.generation == token && self.phase == .failed }) else { return }
            await failure.1?(error)
        }
    }

    static func request(
        key: String,
        model: MistralTranscriptionModel = .voxtralMiniRealtime31
    ) throws -> URLRequest {
        guard !key.isEmpty, key.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw MistralTranscriptionError.missingKey
        }
        guard model.isEnabled else {
            throw MistralTranscriptionError.configuration
        }
        var components = URLComponents(string: "wss://api.mistral.ai/v1/audio/transcriptions/realtime")!
        components.queryItems = [.init(name: "model", value: model.rawValue)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 15
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        return request
    }

    /// Builds Mistral's nested `session.update` message.
    /// Wire contract verified against `mistralai/client-python`
    /// (`RealtimeTranscriptionSessionUpdateMessage` -> `session: RealtimeTranscriptionSessionUpdatePayload`).
    static func sessionUpdateMessage(
        sampleRate: Int = sampleRate,
        targetStreamingDelayMs: Int? = MistralTranscriptionModel.defaultTargetStreamingDelayMs,
        language: String? = nil
    ) throws -> String {
        guard MistralTranscriptionModel.supportedSampleRates.contains(sampleRate) else {
            throw MistralTranscriptionError.audioFormat
        }
        var session: [String: Any] = [
            "audio_format": [
                "encoding": "pcm_s16le",
                "sample_rate": sampleRate,
            ]
        ]
        if let targetStreamingDelayMs {
            guard MistralTranscriptionModel.supportedStreamingDelaysMs.contains(targetStreamingDelayMs) else {
                throw MistralTranscriptionError.configuration
            }
            session["target_streaming_delay_ms"] = targetStreamingDelayMs
        }
        if let language {
            guard MistralTranscriptionModel.isValidLanguageCode(language) else {
                throw MistralTranscriptionError.configuration
            }
            session["language"] = language
        }
        let payload: [String: Any] = [
            "type": "session.update",
            "session": session,
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    static func audioMessage(_ data: Data) -> String {
        "{\"type\":\"input_audio.append\",\"audio\":\"\(data.base64EncodedString())\"}"
    }

    static func flushNowMessage() -> String {
        "{\"type\":\"input_audio.flush_now\"}"
    }

    static func endAudioMessage() -> String {
        "{\"type\":\"input_audio.end\"}"
    }
}

/// Accumulates `transcription.text.delta` frames for the active turn and replaces
/// the hypothesis with `transcription.done` using the same `itemID` (no duplication).
struct MistralTranscriptLedger {
    private var turn = 0
    private var revision = 0
    private var accumulatedDelta = ""
    private var detectedLanguage: String?
    private var completed = false

    mutating func apply(_ event: MistralServerEvent) throws -> [MistralTranscriptUpdate] {
        switch event {
        case .language(let code):
            detectedLanguage = code
            return []
        case .delta(let text):
            guard !completed else { return [] }
            let nextLength = accumulatedDelta.utf8.count + text.utf8.count
            guard nextLength <= MistralRealtimeTranscriber.maximumMessageBytes else {
                throw MistralTranscriptionError.backlog
            }
            accumulatedDelta += text
            revision += 1
            let display = accumulatedDelta.trimmingCharacters(in: .whitespacesAndNewlines)
            return [
                MistralTranscriptUpdate(
                    itemID: String(turn),
                    text: display,
                    isFinal: false,
                    languageCode: detectedLanguage,
                    revision: revision
                )
            ]
        case .done(let text, let language):
            guard !completed else { return [] }
            completed = true
            let finalLanguage = language ?? detectedLanguage
            let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let hadPending = !accumulatedDelta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let itemID = String(turn)
            accumulatedDelta = ""
            revision = 0
            turn += 1
            if normalized.isEmpty && !hadPending {
                return []
            }
            return [
                MistralTranscriptUpdate(
                    itemID: itemID,
                    text: normalized,
                    isFinal: true,
                    languageCode: finalLanguage,
                    revision: nil
                )
            ]
        default:
            return []
        }
    }
}

enum MistralServerEvent: Sendable, Equatable {
    case sessionCreated
    case sessionUpdated
    case language(String)
    case delta(String)
    case done(String, String?)
    case flushDone
    case failure(MistralTranscriptionError)
    case ignored

    static func parse(_ data: Data) throws -> Self {
        guard data.count <= MistralRealtimeTranscriber.maximumMessageBytes,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            throw MistralTranscriptionError.invalidResponse
        }
        switch type {
        case "session.created":
            guard json["session"] is [String: Any] else {
                throw MistralTranscriptionError.invalidResponse
            }
            return .sessionCreated
        case "session.updated":
            guard json["session"] is [String: Any] else {
                throw MistralTranscriptionError.invalidResponse
            }
            return .sessionUpdated
        case "transcription.language":
            // Wire field verified as `audio_language` in `TranscriptionStreamLanguage`.
            guard let raw = json["audio_language"] as? String,
                  let normalized = normalizeLanguageCode(raw) else {
                throw MistralTranscriptionError.invalidResponse
            }
            return .language(normalized)
        case "transcription.text.delta":
            guard let text = json["text"] as? String else {
                throw MistralTranscriptionError.invalidResponse
            }
            return .delta(text)
        case "transcription.done":
            guard let text = json["text"] as? String else {
                throw MistralTranscriptionError.invalidResponse
            }
            let rawLanguage = json["language"]
            let language: String?
            if rawLanguage == nil || rawLanguage is NSNull {
                language = nil
            } else if let str = rawLanguage as? String {
                language = normalizeLanguageCode(str)
            } else {
                throw MistralTranscriptionError.invalidResponse
            }
            return .done(text, language)
        case "transcription.flush_done":
            return .flushDone
        case "error":
            // Never expose `error.message` because it may contain raw text or credentials.
            let code = (json["error"] as? [String: Any])?["code"] as? Int
            return .failure(MistralTranscriptionError.serverCode(code))
        default:
            // Forward-compatibility for turn.* / transcription.segment / future events.
            return .ignored
        }
    }

    private static func normalizeLanguageCode(_ raw: String) -> String? {
        let primary = raw
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .split(separator: "-")
            .first
            .map(String.init) ?? ""
        return MistralTranscriptionModel.isValidLanguageCode(primary) ? primary : nil
    }
}

enum MistralTranscriptionError: LocalizedError, Equatable, Sendable {
    case configuration
    case missingKey
    case audioFormat
    case backlog
    case connection
    case invalidResponse
    case setupTimeout
    case finishTimeout
    case authentication
    case quota
    case serviceUnavailable

    static func serverCode(_ code: Int?) -> Self {
        switch code {
        case 401, 403: .authentication
        case 429: .quota
        case 400, 422: .configuration
        default: .serviceUnavailable
        }
    }

    var errorDescription: String? {
        switch self {
        case .configuration:
            MistralCopy.languageUnsupported
        case .missingKey:
            MistralCopy.configurationRequired
        case .audioFormat:
            AppText.localized(
                english: "Mistral Voxtral requires 16 kHz mono PCM audio.",
                korean: "Mistral Voxtral 입력은 16 kHz 모노 PCM 오디오여야 합니다.",
                japanese: "Mistral Voxtralには16 kHzモノラルPCM音声が必要です。",
                chineseSimplified: "Mistral Voxtral 需要 16 kHz 单声道 PCM 音频。"
            )
        case .backlog:
            AppText.localized(
                english: "Mistral Voxtral reached the transcription queue limit. Restart capture when ready.",
                korean: "Mistral Voxtral 전사 대기열 한도에 도달했습니다. 준비되면 캡처를 다시 시작하세요.",
                japanese: "Mistral Voxtralの文字起こしキューが上限に達しました。準備ができたら再開してください。",
                chineseSimplified: "Mistral Voxtral 转写队列已达上限。请在准备好后重新开始。"
            )
        case .connection:
            MistralCopy.interrupted
        case .invalidResponse:
            AppText.localized(
                english: "Mistral Voxtral returned an invalid transcription response. Restart the session.",
                korean: "Mistral Voxtral 전사 응답 형식이 올바르지 않습니다. 세션을 다시 시작하세요.",
                japanese: "Mistral Voxtralの文字起こし応答に不整合があります。セッションを再開してください。",
                chineseSimplified: "Mistral Voxtral 转写响应格式无效。请重新开始会话。"
            )
        case .setupTimeout:
            AppText.localized(
                english: "Mistral Voxtral setup timed out. Check your network and API key.",
                korean: "Mistral Voxtral 연결 준비 시간이 초과되었습니다. 네트워크와 API 키를 확인하세요.",
                japanese: "Mistral Voxtralの接続準備がタイムアウトしました。ネットワークとAPIキーを確認してください。",
                chineseSimplified: "Mistral Voxtral 连接准备超时。请检查网络和 API 密钥。"
            )
        case .finishTimeout:
            AppText.localized(
                english: "Mistral Voxtral did not finish in time. The last caption may be incomplete.",
                korean: "Mistral Voxtral이 제한 시간 안에 완료되지 않았습니다. 마지막 자막이 불완전할 수 있습니다.",
                japanese: "Mistral Voxtralが制限時間内に完了しませんでした。最後の字幕が不完全な可能性があります。",
                chineseSimplified: "Mistral Voxtral 未在时限内完成。最后的字幕可能不完整。"
            )
        case .authentication:
            AppText.localized(
                english: "Mistral AI rejected the API key. Check it in API Keys settings.",
                korean: "Mistral AI API 키 인증에 실패했습니다. API 키 설정에서 확인하세요.",
                japanese: "Mistral AI APIキーの認証に失敗しました。APIキー設定で確認してください。",
                chineseSimplified: "Mistral AI 拒绝了此 API 密钥。请在 API 密钥设置中检查。"
            )
        case .quota:
            AppText.localized(
                english: "Mistral AI rate or quota limit reached. Check your plan before restarting.",
                korean: "Mistral AI 호출 또는 할당량 한도에 도달했습니다. 요금제를 확인한 뒤 다시 시작하세요.",
                japanese: "Mistral AIのレートまたは利用枠の上限に達しました。プランを確認してから再開してください。",
                chineseSimplified: "已达到 Mistral AI 速率或配额上限。请检查套餐后再重新开始。"
            )
        case .serviceUnavailable:
            AppText.localized(
                english: "Mistral AI could not process the session. Check API access, quota and service status before restarting.",
                korean: "Mistral AI가 세션을 처리하지 못했습니다. API 접근 권한·할당량·서비스 상태를 확인한 뒤 다시 시작하세요.",
                japanese: "Mistral AIがセッションを処理できませんでした。API権限・利用枠・サービス状態を確認して再開してください。",
                chineseSimplified: "Mistral AI 无法处理此会话。请检查 API 权限、配额和服务状态后重试。"
            )
        }
    }
}
