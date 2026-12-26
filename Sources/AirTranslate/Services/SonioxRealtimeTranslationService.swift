import AVFoundation
import Foundation

struct SonioxTranscriptUpdate: Equatable, Sendable {
    enum Stream: String, Equatable, Sendable {
        case source
        case translation
    }

    let itemID: String
    let stream: Stream
    let text: String
    let isFinal: Bool
    let languageCode: String?
    let revision: Int?
}

enum SonioxClientMessage: Equatable, Sendable {
    case config(String)
    case audio(Data)
    case finalize
    case finish
}

protocol SonioxWebSocketConnection: Sendable {
    func resume()
    func send(_ message: SonioxClientMessage) async throws
    func receive() async throws -> Data
    func close()
}

final class SonioxRejectRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // 다른 호스트로 Authorization 헤더가 전달되지 않도록 리다이렉트를 거부한다.
        completionHandler(nil)
    }
}

private final class SonioxURLSessionConnection: SonioxWebSocketConnection, @unchecked Sendable {
    private let session: URLSession
    private let socket: URLSessionWebSocketTask

    init(request: URLRequest) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.httpShouldSetCookies = false
        session = URLSession(configuration: configuration, delegate: SonioxRejectRedirects(), delegateQueue: nil)
        socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = SonioxRealtimeTranslationService.maximumMessageBytes
    }

    func resume() { socket.resume() }

    func send(_ message: SonioxClientMessage) async throws {
        switch message {
        case let .config(json):
            try await socket.send(.string(json))
        case let .audio(data):
            try await socket.send(.data(data))
        case .finalize:
            try await socket.send(.string("{\"type\":\"finalize\"}"))
        case .finish:
            // 공식 문서 기준: 빈 텍스트 프레임("")이 오디오 스트림 종료 신호다.
            // 빈 바이너리 프레임은 빈 오디오 청크로 취급되어 스트림이 종료되지 않는다.
            try await socket.send(.string(""))
        }
    }

    func receive() async throws -> Data {
        switch try await socket.receive() {
        case let .string(text):
            Data(text.utf8)
        case let .data(data):
            data
        @unknown default:
            throw SonioxTranslationError.invalidResponse
        }
    }

    func close() {
        socket.cancel(with: .normalClosure, reason: nil)
        session.invalidateAndCancel()
    }
}

struct SonioxTranslationConfig: Encodable, Equatable, Sendable {
    let type: String = "one_way"
    let targetLanguage: String

    enum CodingKeys: String, CodingKey {
        case type
        case targetLanguage = "target_language"
    }
}

// api_key 필드를 intentionally 포함하지 않는다(2027-01-15 폐기 예정; Authorization 헤더 전용).
struct SonioxSessionConfig: Encodable, Equatable, Sendable {
    let model: String
    let audioFormat: String = "pcm_s16le"
    let sampleRate: Int = SonioxRealtimeTranslationService.sampleRate
    let numChannels: Int = 1
    let enableEndpointDetection: Bool = true
    let languageHints: [String]?
    let translation: SonioxTranslationConfig?

    enum CodingKeys: String, CodingKey {
        case model
        case audioFormat = "audio_format"
        case sampleRate = "sample_rate"
        case numChannels = "num_channels"
        case enableEndpointDetection = "enable_endpoint_detection"
        case languageHints = "language_hints"
        case translation
    }
}

final class SonioxRealtimeTranslationService: @unchecked Sendable {
    static let endpointURL = URL(string: "wss://stt-rt.soniox.com/transcribe-websocket")!
    static let sampleRate = 16_000
    static let chunkBytes = 3_200 // 100 ms, PCM16 little-endian mono, WAV 헤더 없음.
    static let maximumMessageBytes = 1_024 * 1_024
    static let maximumPendingAudioChunks = 48

    typealias TranscriptHandler = @Sendable (SonioxTranscriptUpdate) async -> Void
    typealias ErrorHandler = @Sendable (Error) async -> Void
    typealias ConnectionFactory = @Sendable (URLRequest) -> any SonioxWebSocketConnection

    private enum Phase { case stopped, streaming, draining, failed }

    private let lock = NSLock()
    private let keyProvider: @Sendable () throws -> String?
    private let connectionFactory: ConnectionFactory
    private let finishTimeout: Duration
    private var phase = Phase.stopped
    private var generation = UUID()
    private var connection: (any SonioxWebSocketConnection)?
    private var sendTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var outbound: [SonioxClientMessage] = []
    private var outboundHead = 0
    private var pcmBuffer = Data()
    private var pcmBufferReadOffset = 0
    private var paused = false
    private var finishAcknowledged = false
    private var deliveriesInFlight = 0
    private var terminalError: SonioxTranslationError?
    private let stateWaiters = LockConditionWaiters()
    private var ledger = SonioxTranscriptLedger(translationEnabled: false)
    private var sourceHandler: TranscriptHandler?
    private var translationHandler: TranscriptHandler?
    private var errorHandler: ErrorHandler?

    var onSourceTranscript: TranscriptHandler? {
        get { lock.withLock { sourceHandler } }
        set { lock.withLock { sourceHandler = newValue } }
    }

    var onTranslation: TranscriptHandler? {
        get { lock.withLock { translationHandler } }
        set { lock.withLock { translationHandler = newValue } }
    }

    var onError: ErrorHandler? {
        get { lock.withLock { errorHandler } }
        set { lock.withLock { errorHandler = newValue } }
    }

    init(
        keyProvider: @escaping @Sendable () throws -> String? = { try SonioxAPIKeyStore.readAPIKey() },
        connectionFactory: @escaping ConnectionFactory = { SonioxURLSessionConnection(request: $0) },
        finishTimeout: Duration = .seconds(15)
    ) {
        self.keyProvider = keyProvider
        self.connectionFactory = connectionFactory
        self.finishTimeout = finishTimeout
    }

    func start(
        model: SonioxTranslationModel = .sttRTV6,
        sourceLanguage: LanguageOption? = nil,
        targetLanguage: LanguageOption? = nil,
        autoDetectLanguage: Bool = true,
        languageHints: [String]? = nil
    ) async throws {
        stop()
        let key: String
        do {
            key = try keyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            throw SonioxTranslationError.missingKey
        }
        let request = try Self.request(key: key)
        let config = try Self.sessionConfig(
            model: model,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            autoDetectLanguage: autoDetectLanguage,
            languageHints: languageHints
        )
        let configJSON = try Self.encodeConfig(config)
        let socket = connectionFactory(request)
        lock.withLock {
            let token = generation
            connection = socket
            ledger = SonioxTranscriptLedger(translationEnabled: config.translation != nil)
            phase = .streaming
            paused = false
            terminalError = nil
            finishAcknowledged = false
            deliveriesInFlight = 0
            socket.resume()
            enqueueLocked(.config(configJSON), generation: token)
            receiveTask = Task { [weak self] in
                await self?.receiveLoop(socket, generation: token)
            }
        }
    }

    func append(_ sampleBuffer: CMSampleBuffer) {
        let shouldProcess = lock.withLock { phase == .streaming && !paused }
        guard shouldProcess else { return }
        let pcm = AzureMAITranscriber.pcm16(sampleBuffer)
        var failure: (SonioxTranslationError, UUID)?
        lock.withLock {
            guard phase == .streaming, !paused else { return }
            guard let pcm, pcm.count.isMultiple(of: 2) else {
                failure = (.audioFormat, generation)
                paused = true
                return
            }
            failure = appendPCMLocked(pcm)
        }
        if let failure { fail(failure.0, generation: failure.1) }
    }

    func appendPCMData(_ pcm: Data) {
        var failure: (SonioxTranslationError, UUID)?
        lock.withLock {
            guard phase == .streaming, !paused else { return }
            guard pcm.count.isMultiple(of: 2) else {
                failure = (.audioFormat, generation)
                paused = true
                return
            }
            failure = appendPCMLocked(pcm)
        }
        if let failure { fail(failure.0, generation: failure.1) }
    }

    func requestFinalize() {
        lock.withLock {
            guard phase == .streaming else { return }
            enqueueLocked(.finalize, generation: generation)
        }
    }

    func setPaused(_ value: Bool) {
        lock.withLock { paused = value }
    }

    func finish() async throws {
        let token: UUID? = lock.withLock {
            guard phase == .streaming || phase == .draining || phase == .failed else { return nil }
            if phase == .streaming {
                phase = .draining
                paused = true
                if pcmBufferReadOffset < pcmBuffer.count {
                    enqueueLocked(.audio(Data(pcmBuffer[pcmBufferReadOffset...])), generation: generation)
                }
                pcmBuffer.removeAll(keepingCapacity: false)
                pcmBufferReadOffset = 0
                enqueueLocked(.finish, generation: generation)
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
                    timeoutError: SonioxTranslationError.finishTimeout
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
                    fail(error as? SonioxTranslationError ?? .connection, generation: token)
                }
                throw error
            }
        } onCancel: {
            self.stop(generation: token)
        }
    }

    func stop() { stop(generation: nil) }

    private func stop(generation token: UUID?) {
        let (socket, waiters): ((any SonioxWebSocketConnection)?, [CheckedContinuation<Void, Error>]) = lock.withLock {
            if let token, token != generation { return (nil, []) }
            generation = UUID()
            phase = .stopped
            paused = true
            sendTask?.cancel()
            receiveTask?.cancel()
            sendTask = nil
            receiveTask = nil
            outbound.removeAll()
            outboundHead = 0
            pcmBuffer.removeAll()
            pcmBufferReadOffset = 0
            ledger = SonioxTranscriptLedger(translationEnabled: false)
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

    private func appendPCMLocked(_ pcm: Data) -> (SonioxTranslationError, UUID)? {
        let availablePCM = pcmBuffer.count - pcmBufferReadOffset
        let pendingAudio = outbound[outboundHead...].reduce(0) { count, message in
            if case .audio = message { return count + 1 }
            return count
        }
        guard pcm.count <= Self.chunkBytes * Self.maximumPendingAudioChunks,
              pendingAudio + (availablePCM + pcm.count) / Self.chunkBytes <= Self.maximumPendingAudioChunks else {
            paused = true
            return (.backlog, generation)
        }
        pcmBuffer.append(pcm)
        while pcmBuffer.count - pcmBufferReadOffset >= Self.chunkBytes {
            let end = pcmBufferReadOffset + Self.chunkBytes
            let chunk = Data(pcmBuffer[pcmBufferReadOffset..<end])
            pcmBufferReadOffset = end
            enqueueLocked(.audio(chunk), generation: generation)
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

    private func enqueueLocked(_ message: SonioxClientMessage, generation token: UUID) {
        outbound.append(message)
        guard sendTask == nil, let socket = connection else { return }
        sendTask = Task { [weak self] in
            guard let self else { return }
            var nextAudioSend = ContinuousClock.now
            while !Task.isCancelled {
                let next: SonioxClientMessage? = self.lock.withLock {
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
                    if case let .audio(data) = next {
                        let now = ContinuousClock.now
                        if nextAudioSend > now {
                            try await Task.sleep(until: nextAudioSend, clock: .continuous)
                        }
                        try Task.checkCancellation()
                        guard self.lock.withLock({ self.generation == token && self.phase != .failed && self.phase != .stopped }) else { return }
                        try await socket.send(next)
                        let duration = Duration.nanoseconds(Int64(data.count) * 1_000_000_000 / Int64(Self.sampleRate * 2))
                        nextAudioSend = max(nextAudioSend + duration, ContinuousClock.now)
                    } else {
                        try await socket.send(next)
                    }
                } catch {
                    self.fail(.connection, generation: token)
                    return
                }
            }
        }
    }

    private func receiveLoop(_ socket: any SonioxWebSocketConnection, generation token: UUID) async {
        do {
            while !Task.isCancelled {
                let data = try await socket.receive()
                let response = try SonioxServerResponse.parse(data)
                if let error = response.mappedError {
                    throw error
                }
                let (handlers, updates, waiters): ((TranscriptHandler?, TranscriptHandler?), [SonioxTranscriptUpdate], [CheckedContinuation<Void, Error>]) = try lock.withLock {
                    guard generation == token, phase != .stopped, phase != .failed else {
                        return ((nil, nil), [], [])
                    }
                    let updates = try ledger.apply(response)
                    var shouldWake = false
                    if response.finished {
                        finishAcknowledged = true
                        shouldWake = updates.isEmpty
                    }
                    deliveriesInFlight += updates.count
                    return ((sourceHandler, translationHandler), updates, shouldWake ? stateWaiters.takeAllLocked() : [])
                }
                LockConditionWaiters.resume(waiters)
                for update in updates {
                    guard lock.withLock({ generation == token && phase != .stopped && phase != .failed }) else { return }
                    let namespaced = SonioxTranscriptUpdate(
                        itemID: "\(token.uuidString):\(update.itemID)",
                        stream: update.stream,
                        text: update.text,
                        isFinal: update.isFinal,
                        languageCode: update.languageCode,
                        revision: update.revision
                    )
                    switch update.stream {
                    case .source:
                        await handlers.0?(namespaced)
                    case .translation:
                        await handlers.1?(namespaced)
                    }
                    let waiters = lock.withLock { () -> [CheckedContinuation<Void, Error>] in
                        guard generation == token else { return [] }
                        deliveriesInFlight -= 1
                        return stateWaiters.takeAllLocked()
                    }
                    LockConditionWaiters.resume(waiters)
                }
                if response.finished { return }
            }
        } catch {
            fail(error as? SonioxTranslationError ?? .connection, generation: token)
        }
    }

    private func fail(_ error: SonioxTranslationError, generation token: UUID) {
        let failure: ((any SonioxWebSocketConnection)?, ErrorHandler?, [CheckedContinuation<Void, Error>])? = lock.withLock {
            guard generation == token, phase != .stopped, phase != .failed else { return nil }
            phase = .failed
            paused = true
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

    static func request(key: String) throws -> URLRequest {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw SonioxTranslationError.missingKey
        }
        var request = URLRequest(url: endpointURL)
        request.timeoutInterval = 15
        request.setValue("Bearer \(trimmed)", forHTTPHeaderField: "Authorization")
        return request
    }

    static func sessionConfig(
        model: SonioxTranslationModel = .sttRTV6,
        sourceLanguage: LanguageOption? = nil,
        targetLanguage: LanguageOption? = nil,
        autoDetectLanguage: Bool = true,
        languageHints: [String]? = nil
    ) throws -> SonioxSessionConfig {
        guard model.isEnabled else { throw SonioxTranslationError.configuration }

        var sourceCode: String?
        if let sourceLanguage {
            guard let resolved = SonioxTranslationModel.languageCode(for: sourceLanguage) else {
                throw SonioxTranslationError.configuration
            }
            sourceCode = resolved
        }

        var targetCode: String?
        if let targetLanguage {
            guard let resolved = SonioxTranslationModel.languageCode(for: targetLanguage) else {
                throw SonioxTranslationError.configuration
            }
            targetCode = resolved
        }

        let resolvedHints: [String]?
        if let languageHints {
            var seen = Set<String>()
            var normalized: [String] = []
            for hint in languageHints {
                guard let code = SonioxTranslationModel.normalizedLanguageCode(hint) else {
                    throw SonioxTranslationError.configuration
                }
                if seen.insert(code).inserted {
                    normalized.append(code)
                }
            }
            resolvedHints = normalized.isEmpty ? nil : normalized
        } else if !autoDetectLanguage, let sourceCode {
            resolvedHints = [sourceCode]
        } else {
            resolvedHints = nil
        }

        let translationConfig: SonioxTranslationConfig?
        if let targetCode, sourceCode == nil || targetCode != sourceCode {
            translationConfig = SonioxTranslationConfig(targetLanguage: targetCode)
        } else {
            translationConfig = nil
        }

        return SonioxSessionConfig(
            model: model.rawValue,
            languageHints: resolvedHints,
            translation: translationConfig
        )
    }

    static func encodeConfig(_ config: SonioxSessionConfig) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(config)
        guard let text = String(data: data, encoding: .utf8) else {
            throw SonioxTranslationError.configuration
        }
        return text
    }
}

struct SonioxToken: Equatable, Sendable {
    enum TranslationStatus: String, Equatable, Sendable {
        case original
        case translation
        case none
    }

    let text: String
    let isFinal: Bool
    let translationStatus: TranslationStatus
    let language: String?
}

struct SonioxServerResponse: Equatable, Sendable {
    let tokens: [SonioxToken]
    let finished: Bool
    let errorCode: Int?
    let errorType: String?

    var mappedError: SonioxTranslationError? {
        guard errorCode != nil || errorType != nil else { return nil }
        let type = errorType?.lowercased() ?? ""
        if errorCode == 401 || type == "unauthenticated" || type == "invalid_api_key" {
            return .authentication
        }
        if errorCode == 402 || errorCode == 429
            || type == "rate_limit_exceeded" || type == "quota_exceeded" || type == "insufficient_credits" {
            return .rateLimited
        }
        if errorCode == 400
            || type == "invalid_request" || type == "model_not_available" || type == "unsupported_language" {
            return .configuration
        }
        return .serviceUnavailable
    }

    static func parse(_ data: Data) throws -> Self {
        guard data.count <= SonioxRealtimeTranslationService.maximumMessageBytes,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SonioxTranslationError.invalidResponse
        }

        let finished: Bool
        if let rawFinished = json["finished"] {
            guard let number = rawFinished as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
                throw SonioxTranslationError.invalidResponse
            }
            finished = number.boolValue
        } else {
            finished = false
        }

        let errorCode: Int?
        if let rawCode = json["error_code"], !(rawCode is NSNull) {
            guard let number = rawCode as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
                throw SonioxTranslationError.invalidResponse
            }
            errorCode = number.intValue
        } else {
            errorCode = nil
        }

        let errorType = json["error_type"] as? String

        var tokens: [SonioxToken] = []
        if let rawTokens = json["tokens"] {
            guard let array = rawTokens as? [[String: Any]] else {
                throw SonioxTranslationError.invalidResponse
            }
            tokens.reserveCapacity(array.count)
            for item in array {
                guard let text = item["text"] as? String else {
                    throw SonioxTranslationError.invalidResponse
                }
                let isFinal: Bool
                if let rawFinal = item["is_final"] {
                    guard let number = rawFinal as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
                        throw SonioxTranslationError.invalidResponse
                    }
                    isFinal = number.boolValue
                } else {
                    isFinal = false
                }
                let rawStatus = (item["translation_status"] as? String)?.lowercased()
                let status = SonioxToken.TranslationStatus(rawValue: rawStatus ?? "none") ?? .none
                let language = SonioxTranslationModel.normalizedLanguageCode(item["language"] as? String)
                tokens.append(
                    SonioxToken(
                        text: text,
                        isFinal: isFinal,
                        translationStatus: status,
                        language: language
                    )
                )
            }
        }

        return SonioxServerResponse(
            tokens: tokens,
            finished: finished,
            errorCode: errorCode,
            errorType: errorType
        )
    }
}

struct SonioxTranscriptLedger {
    private static let controlTokens: Set<String> = ["<end>", "<fin>"]

    private struct StreamState {
        let stream: SonioxTranscriptUpdate.Stream
        var turn = 0
        var revision = 0
        var finalizedBuffer = ""
        var finalizedBytes = 0
        var nonFinalBuffer = ""
        var lastEmittedInterim = ""
        var languageCode: String?
        var sawFinalUpdate = false
        var sawNonFinalToken = false

        mutating func appendFinal(_ text: String, language: String?) throws {
            let cleaned = SonioxTranscriptLedger.stripControlMarkers(text)
            guard !cleaned.isEmpty else { return }
            guard finalizedBytes + cleaned.utf8.count <= SonioxRealtimeTranslationService.maximumMessageBytes else {
                throw SonioxTranslationError.backlog
            }
            finalizedBuffer.append(cleaned)
            finalizedBytes += cleaned.utf8.count
            if let language { languageCode = language }
            sawFinalUpdate = true
        }

        mutating func appendNonFinal(_ text: String, language: String?) {
            let cleaned = SonioxTranscriptLedger.stripControlMarkers(text)
            guard !cleaned.isEmpty else { return }
            nonFinalBuffer.append(cleaned)
            if let language { languageCode = language }
            sawNonFinalToken = true
        }

        mutating func resetForResponse() {
            nonFinalBuffer = ""
            sawFinalUpdate = false
            sawNonFinalToken = false
        }

        mutating func flushFinalIfNonEmpty() -> SonioxTranscriptUpdate? {
            let trimmed = finalizedBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            let lang = languageCode
            let currentTurn = turn
            finalizedBuffer = ""
            finalizedBytes = 0
            nonFinalBuffer = ""
            lastEmittedInterim = ""
            languageCode = nil
            sawFinalUpdate = false
            sawNonFinalToken = false
            revision = 0
            guard !trimmed.isEmpty else { return nil }
            turn = currentTurn + 1
            return SonioxTranscriptUpdate(
                itemID: String(currentTurn),
                stream: stream,
                text: trimmed,
                isFinal: true,
                languageCode: lang,
                revision: nil
            )
        }

        mutating func buildInterimIfChanged() throws -> SonioxTranscriptUpdate? {
            guard sawFinalUpdate || sawNonFinalToken else { return nil }
            let combined = (finalizedBuffer + nonFinalBuffer).trimmingCharacters(in: .whitespacesAndNewlines)
            guard combined.utf8.count <= SonioxRealtimeTranslationService.maximumMessageBytes else {
                throw SonioxTranslationError.backlog
            }
            guard !combined.isEmpty, combined != lastEmittedInterim else { return nil }
            revision += 1
            lastEmittedInterim = combined
            return SonioxTranscriptUpdate(
                itemID: String(turn),
                stream: stream,
                text: combined,
                isFinal: false,
                languageCode: languageCode,
                revision: revision
            )
        }
    }

    let translationEnabled: Bool
    private var source = StreamState(stream: .source)
    private var translation = StreamState(stream: .translation)

    init(translationEnabled: Bool) {
        self.translationEnabled = translationEnabled
    }

    mutating func apply(_ response: SonioxServerResponse) throws -> [SonioxTranscriptUpdate] {
        var updates: [SonioxTranscriptUpdate] = []
        source.resetForResponse()
        translation.resetForResponse()

        for token in response.tokens {
            let isEndpoint = Self.isControlToken(token.text)
            if token.isFinal {
                switch token.translationStatus {
                case .original:
                    if isEndpoint {
                        if let finalUpdate = source.flushFinalIfNonEmpty() {
                            updates.append(finalUpdate)
                        }
                    } else {
                        try source.appendFinal(token.text, language: token.language)
                    }
                case .translation:
                    guard translationEnabled else { continue }
                    if isEndpoint {
                        if let finalUpdate = translation.flushFinalIfNonEmpty() {
                            updates.append(finalUpdate)
                        }
                    } else {
                        try translation.appendFinal(token.text, language: token.language)
                    }
                case .none:
                    if isEndpoint {
                        if let finalSource = source.flushFinalIfNonEmpty() {
                            updates.append(finalSource)
                        }
                        if translationEnabled, let finalTranslation = translation.flushFinalIfNonEmpty() {
                            updates.append(finalTranslation)
                        }
                    } else {
                        try source.appendFinal(token.text, language: token.language)
                    }
                }
            } else {
                guard !isEndpoint else { continue }
                switch token.translationStatus {
                case .original, .none:
                    source.appendNonFinal(token.text, language: token.language)
                case .translation:
                    guard translationEnabled else { continue }
                    translation.appendNonFinal(token.text, language: token.language)
                }
            }
        }

        if response.finished {
            if let finalSource = source.flushFinalIfNonEmpty() {
                updates.append(finalSource)
            }
            if translationEnabled, let finalTranslation = translation.flushFinalIfNonEmpty() {
                updates.append(finalTranslation)
            }
            return updates
        }

        if let sourceInterim = try source.buildInterimIfChanged() {
            updates.append(sourceInterim)
        }
        if translationEnabled, let translationInterim = try translation.buildInterimIfChanged() {
            updates.append(translationInterim)
        }
        return updates
    }

    static func isControlToken(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return controlTokens.contains(trimmed)
    }

    static func stripControlMarkers(_ text: String) -> String {
        var result = text
        for marker in controlTokens {
            result = result.replacingOccurrences(of: marker, with: "")
        }
        return result
    }
}

enum SonioxTranslationError: LocalizedError, Equatable, Sendable {
    case configuration
    case missingKey
    case authentication
    case rateLimited
    case audioFormat
    case backlog
    case connection
    case invalidResponse
    case finishTimeout
    case serviceUnavailable

    var errorDescription: String? {
        switch self {
        case .configuration:
            SonioxCopy.languageUnsupported
        case .missingKey:
            SonioxCopy.configurationRequired
        case .authentication:
            SonioxCopy.authenticationFailed
        case .rateLimited:
            SonioxCopy.rateLimited
        case .audioFormat:
            SonioxCopy.audioFormatError
        case .backlog:
            SonioxCopy.backlogError
        case .connection:
            SonioxCopy.interrupted
        case .invalidResponse:
            SonioxCopy.invalidResponse
        case .finishTimeout:
            SonioxCopy.finishTimeout
        case .serviceUnavailable:
            SonioxCopy.serviceUnavailable
        }
    }
}
