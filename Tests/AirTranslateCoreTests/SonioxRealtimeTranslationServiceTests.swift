import AVFoundation
import Foundation
import Security
import Testing
@testable import AirTranslate

private final class SonioxSocketStub: SonioxWebSocketConnection, @unchecked Sendable {
    private let lock = NSLock()
    private var incoming: [Data] = []
    private var waiter: CheckedContinuation<Data, Error>?
    private var blockedSend: CheckedContinuation<Void, Error>?
    private var closed = false
    private var resumed = false
    private var sentMessages: [SonioxClientMessage] = []
    let finishAutomatically: Bool
    let blockAudio: Bool
    let allowLateReceiveAfterClose: Bool

    init(
        finishAutomatically: Bool = true,
        blockAudio: Bool = false,
        allowLateReceiveAfterClose: Bool = false
    ) {
        self.finishAutomatically = finishAutomatically
        self.blockAudio = blockAudio
        self.allowLateReceiveAfterClose = allowLateReceiveAfterClose
    }

    var messages: [SonioxClientMessage] { lock.withLock { sentMessages } }
    var isClosed: Bool { lock.withLock { closed } }
    var isResumed: Bool { lock.withLock { resumed } }

    func resume() {
        lock.withLock { resumed = true }
    }

    func send(_ message: SonioxClientMessage) async throws {
        try lock.withLock {
            guard !closed else { throw CancellationError() }
            sentMessages.append(message)
        }
        switch message {
        case .finish where finishAutomatically:
            emit(["tokens": [], "finished": true])
        case .audio where blockAudio:
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                lock.withLock {
                    if closed {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        blockedSend = continuation
                    }
                }
            }
        default:
            break
        }
    }

    func receive() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            lock.withLock {
                if closed {
                    continuation.resume(throwing: CancellationError())
                } else if !incoming.isEmpty {
                    continuation.resume(returning: incoming.removeFirst())
                } else {
                    waiter = continuation
                }
            }
        }
    }

    func emit(_ json: [String: Any]) {
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        lock.withLock {
            guard !closed || allowLateReceiveAfterClose else { return }
            if let waiter {
                self.waiter = nil
                waiter.resume(returning: data)
            } else {
                incoming.append(data)
            }
        }
    }

    func close() {
        lock.withLock {
            closed = true
            if !allowLateReceiveAfterClose {
                waiter?.resume(throwing: CancellationError())
                waiter = nil
            }
            blockedSend?.resume(throwing: CancellationError())
            blockedSend = nil
            incoming.removeAll()
        }
    }
}

private final class SonioxSocketPool: @unchecked Sendable {
    private let lock = NSLock()
    private var sockets: [SonioxSocketStub]
    init(_ sockets: [SonioxSocketStub]) { self.sockets = sockets }
    func next() -> SonioxSocketStub { lock.withLock { sockets.removeFirst() } }
}

private actor SonioxTestResults {
    var sources: [SonioxTranscriptUpdate] = []
    var translations: [SonioxTranscriptUpdate] = []
    var failures: [SonioxTranslationError] = []

    func addSource(_ update: SonioxTranscriptUpdate) { sources.append(update) }
    func addTranslation(_ update: SonioxTranscriptUpdate) { translations.append(update) }
    func fail(_ error: Error) {
        if let error = error as? SonioxTranslationError {
            failures.append(error)
        }
    }
}

@Suite(.serialized)
struct SonioxRealtimeTranslationServiceTests {
    @Test func requestUsesBearerHeaderAndRejectsRedirects() throws {
        let request = try SonioxRealtimeTranslationService.request(key: "  test-soniox-key\n")
        let url = try #require(request.url)
        #expect(url.absoluteString == "wss://stt-rt.soniox.com/transcribe-websocket")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-soniox-key")
        #expect(!url.absoluteString.contains("test-soniox-key"))
        #expect(request.httpBody == nil)

        #expect(throws: SonioxTranslationError.missingKey) {
            try SonioxRealtimeTranslationService.request(key: "   ")
        }
        #expect(throws: SonioxTranslationError.missingKey) {
            try SonioxRealtimeTranslationService.request(key: "bad\r\nheader")
        }

        // Redirect rejection ensures Authorization header never leaves stt-rt.soniox.com.
        let delegate = SonioxRejectRedirects()
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: URL(string: "https://stt-rt.soniox.com/")!)
        let response = try #require(HTTPURLResponse(
            url: URL(string: "https://stt-rt.soniox.com/")!,
            statusCode: 302,
            httpVersion: "HTTP/1.1",
            headerFields: ["Location": "https://evil.example/steal"]
        ))
        let redirected = URLRequest(url: URL(string: "https://evil.example/steal")!)
        var captured: URLRequest? = redirected
        delegate.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: redirected) { result in
            captured = result
        }
        #expect(captured == nil)
    }

    @Test func configSerializationNeverIncludesAPIKeyAndHandlesModes() throws {
        // Direct one-way translation with explicit language hints
        let translateConfig = try SonioxRealtimeTranslationService.sessionConfig(
            model: .sttRTV6,
            sourceLanguage: .english,
            targetLanguage: .korean,
            autoDetectLanguage: false,
            languageHints: ["en-US", "EN", "ja-JP"]
        )
        let translateJSON = try SonioxRealtimeTranslationService.encodeConfig(translateConfig)
        let translateObject = try #require(
            JSONSerialization.jsonObject(with: Data(translateJSON.utf8)) as? [String: Any]
        )
        #expect(translateObject["api_key"] == nil)
        #expect(translateObject["model"] as? String == "stt-rt-v6")
        #expect(translateObject["audio_format"] as? String == "pcm_s16le")
        #expect(translateObject["sample_rate"] as? Int == 16_000)
        #expect(translateObject["num_channels"] as? Int == 1)
        #expect(translateObject["enable_endpoint_detection"] as? Bool == true)
        #expect(translateObject["language_hints"] as? [String] == ["en", "ja"])
        let translation = try #require(translateObject["translation"] as? [String: Any])
        #expect(translation["type"] as? String == "one_way")
        #expect(translation["target_language"] as? String == "ko")

        // Transcribe-only when targetLanguage is nil
        let transcribeNil = try SonioxRealtimeTranslationService.sessionConfig(
            sourceLanguage: .korean,
            targetLanguage: nil,
            autoDetectLanguage: false
        )
        let nilObject = try #require(
            JSONSerialization.jsonObject(with: Data(try SonioxRealtimeTranslationService.encodeConfig(transcribeNil).utf8)) as? [String: Any]
        )
        #expect(nilObject["api_key"] == nil)
        #expect(nilObject["translation"] == nil)
        #expect(nilObject["language_hints"] as? [String] == ["ko"])

        // Transcribe-only when targetLanguage == sourceLanguage
        let sameLang = try SonioxRealtimeTranslationService.sessionConfig(
            sourceLanguage: .english,
            targetLanguage: .english,
            autoDetectLanguage: true
        )
        let sameObject = try #require(
            JSONSerialization.jsonObject(with: Data(try SonioxRealtimeTranslationService.encodeConfig(sameLang).utf8)) as? [String: Any]
        )
        #expect(sameObject["translation"] == nil)
        #expect(sameObject["language_hints"] == nil)

        // Auto-detect source with targetLanguage enables one-way translation
        let autoTranslate = try SonioxRealtimeTranslationService.sessionConfig(
            sourceLanguage: nil,
            targetLanguage: LanguageOption(id: "ja-JP", title: "Japanese", locale: Locale(identifier: "ja-JP")),
            autoDetectLanguage: true
        )
        #expect(autoTranslate.translation == SonioxTranslationConfig(targetLanguage: "ja"))

        // Tagalog normalization & invalid model/language checks
        #expect(SonioxTranslationModel.normalizedLanguageCode("fil-PH") == "tl")
        #expect(SonioxTranslationModel.normalizedLanguageCode("zz-ZZ") == nil)
        #expect(throws: SonioxTranslationError.configuration) {
            try SonioxRealtimeTranslationService.sessionConfig(model: .off)
        }
        #expect(throws: SonioxTranslationError.configuration) {
            try SonioxRealtimeTranslationService.sessionConfig(languageHints: ["zz"])
        }
    }

    @Test func keyStoreTrimmingPresenceAndDistinctService() throws {
        let query = SonioxAPIKeyStore.presenceQuery()
        #expect(query[kSecReturnData as String] == nil)
        #expect(query[kSecReturnAttributes as String] as? Bool == true)
        #expect(query[kSecUseAuthenticationUI as String] as? String == kSecUseAuthenticationUISkip as String)
        #expect(query[kSecAttrService as String] as? String == "AirTranslate.Soniox")
        #expect(query[kSecAttrAccount as String] as? String == "SONIOX_API_KEY")

        let readQuery = SonioxAPIKeyStore.readQuery()
        #expect(readQuery[kSecReturnData as String] as? Bool == true)
        #expect(readQuery[kSecUseAuthenticationContext as String] != nil)

        #expect(try SonioxAPIKeyStore.normalizedAPIKey("  soniox-secret-123 \n\t") == "soniox-secret-123")
        #expect(throws: SonioxAPIKeyStoreError.emptyKey) {
            try SonioxAPIKeyStore.normalizedAPIKey("   \n ")
        }
        #expect(throws: SonioxAPIKeyStoreError.invalidStoredKey) {
            try SonioxAPIKeyStore.normalizedAPIKey("has space")
        }
        #expect(throws: SonioxAPIKeyStoreError.invalidStoredKey) {
            try SonioxAPIKeyStore.normalizedAPIKey("bad\nkey")
        }
    }

    @Test func ledgerDeduplicatesDualStreamsAndStripsControlTokens() throws {
        var ledger = SonioxTranscriptLedger(translationEnabled: true)

        // Response 1: interim source + interim translation
        let r1 = SonioxServerResponse(
            tokens: [
                .init(text: "Hello", isFinal: true, translationStatus: .original, language: "en"),
                .init(text: " wor", isFinal: false, translationStatus: .original, language: "en"),
                .init(text: "안녕", isFinal: false, translationStatus: .translation, language: "ko"),
            ],
            finished: false,
            errorCode: nil,
            errorType: nil
        )
        let u1 = try ledger.apply(r1)
        #expect(u1.count == 2)
        #expect(u1[0].stream == .source && u1[0].text == "Hello wor" && !u1[0].isFinal)
        #expect(u1[1].stream == .translation && u1[1].text == "안녕" && !u1[1].isFinal)

        // Response 2: unchanged non-final hypothesis (per Soniox contract, final tokens are never resent)
        let r2 = SonioxServerResponse(
            tokens: [
                .init(text: " wor", isFinal: false, translationStatus: .original, language: "en"),
                .init(text: "안녕", isFinal: false, translationStatus: .translation, language: "ko"),
            ],
            finished: false,
            errorCode: nil,
            errorType: nil
        )
        let u2 = try ledger.apply(r2)
        #expect(u2.isEmpty)

        // Response 3: finalize sentence 1 with <end> and immediately start sentence 2
        let r3 = SonioxServerResponse(
            tokens: [
                .init(text: " world", isFinal: true, translationStatus: .original, language: "en"),
                .init(text: "<end>", isFinal: true, translationStatus: .original, language: "en"),
                .init(text: "안녕하세요", isFinal: true, translationStatus: .translation, language: "ko"),
                .init(text: "<end>", isFinal: true, translationStatus: .translation, language: "ko"),
                .init(text: "Next", isFinal: true, translationStatus: .original, language: "en"),
                .init(text: " line", isFinal: false, translationStatus: .original, language: "en"),
            ],
            finished: false,
            errorCode: nil,
            errorType: nil
        )
        let u3 = try ledger.apply(r3)
        #expect(u3.count == 3)
        #expect(u3[0].stream == .source && u3[0].text == "Hello world" && u3[0].isFinal && u3[0].itemID == "0")
        #expect(u3[1].stream == .translation && u3[1].text == "안녕하세요" && u3[1].isFinal && u3[1].itemID == "0")
        #expect(u3[2].stream == .source && u3[2].text == "Next line" && !u3[2].isFinal && u3[2].itemID == "1")

        // Response 4: <fin> with status .none finalizes source, inline <fin> stripped, finished flushes cleanly
        let r4 = SonioxServerResponse(
            tokens: [
                .init(text: " done<fin>", isFinal: true, translationStatus: .original, language: "en"),
                .init(text: "<fin>", isFinal: true, translationStatus: .none, language: nil),
                .init(text: "다음 줄", isFinal: true, translationStatus: .translation, language: "ko"),
            ],
            finished: true,
            errorCode: nil,
            errorType: nil
        )
        let u4 = try ledger.apply(r4)
        #expect(u4.count == 2)
        #expect(u4[0].stream == .source && u4[0].text == "Next done" && u4[0].isFinal && u4[0].itemID == "1")
        #expect(u4[1].stream == .translation && u4[1].text == "다음 줄" && u4[1].isFinal && u4[1].itemID == "1")
        #expect(!u4[0].text.contains("<fin>") && !u4[0].text.contains("<end>"))
        #expect(!u4[1].text.contains("<fin>") && !u4[1].text.contains("<end>"))

        // Second finished response with no new tokens emits nothing (no duplication)
        let r5 = SonioxServerResponse(tokens: [], finished: true, errorCode: nil, errorType: nil)
        #expect(try ledger.apply(r5).isEmpty)
    }

    @Test func transcribeOnlyLedgerSuppressesTranslationTokens() throws {
        var ledger = SonioxTranscriptLedger(translationEnabled: false)
        let response = SonioxServerResponse(
            tokens: [
                .init(text: "Testing", isFinal: true, translationStatus: .none, language: "en"),
                .init(text: "테스트", isFinal: true, translationStatus: .translation, language: "ko"),
                .init(text: "<end>", isFinal: true, translationStatus: .none, language: nil),
            ],
            finished: false,
            errorCode: nil,
            errorType: nil
        )
        let updates = try ledger.apply(response)
        #expect(updates.count == 1)
        #expect(updates[0].stream == .source)
        #expect(updates[0].text == "Testing")
        #expect(updates[0].isFinal)
    }

    @Test func serverParsingMapsErrorsAndRedactsMessages() throws {
        let authJSON = Data(#"{"error_code":401,"error_type":"unauthenticated","error_message":"sk-private-leak-token"}"#.utf8)
        let auth = try SonioxServerResponse.parse(authJSON)
        #expect(auth.mappedError == .authentication)
        #expect(auth.mappedError?.localizedDescription.contains("sk-private-leak-token") == false)

        let quotaJSON = Data(#"{"error_code":429,"error_type":"rate_limit_exceeded","error_message":"secret"}"#.utf8)
        #expect(try SonioxServerResponse.parse(quotaJSON).mappedError == .rateLimited)

        let badReqJSON = Data(#"{"error_code":400,"error_type":"model_not_available","error_message":"secret"}"#.utf8)
        #expect(try SonioxServerResponse.parse(badReqJSON).mappedError == .configuration)

        let serverJSON = Data(#"{"error_code":503,"error_message":"internal detail"}"#.utf8)
        #expect(try SonioxServerResponse.parse(serverJSON).mappedError == .serviceUnavailable)

        // Reject oversized payloads and non-boolean flags
        #expect(throws: SonioxTranslationError.invalidResponse) {
            try SonioxServerResponse.parse(Data(repeating: 32, count: SonioxRealtimeTranslationService.maximumMessageBytes + 1))
        }
        #expect(throws: SonioxTranslationError.invalidResponse) {
            try SonioxServerResponse.parse(Data(#"{"finished":1}"#.utf8))
        }
        #expect(throws: SonioxTranslationError.invalidResponse) {
            try SonioxServerResponse.parse(Data(#"{"tokens":[{"text":"hi","is_final":1}]}"#.utf8))
        }
    }

    @Test func streamingChunksAudioSendsConfigFirstAndDrainsOnFinish() async throws {
        let socket = SonioxSocketStub(finishAutomatically: false)
        let service = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in socket },
            finishTimeout: .seconds(2)
        )
        defer { service.stop() }
        let results = SonioxTestResults()
        service.onSourceTranscript = { update in
            try? await Task.sleep(for: .milliseconds(25))
            await results.addSource(update)
        }
        service.onTranslation = { update in
            await results.addTranslation(update)
        }
        service.onError = { await results.fail($0) }

        try await service.start(
            model: .sttRTV6,
            sourceLanguage: .english,
            targetLanguage: .korean,
            autoDetectLanguage: false
        )

        // Feed 1.5 chunks (4800 bytes = 2400 frames) -> one 3200B chunk now, 1600B tail flushed on finish
        service.appendPCMData(Data(repeating: 0x01, count: 4_800))
        service.setPaused(true)
        service.appendPCMData(Data(repeating: 0x02, count: 3_200))

        let finishing = Task { try await service.finish() }
        try await waitUntil { socket.messages.contains(.finish) }
        #expect(!socket.isClosed)

        socket.emit([
            "tokens": [
                ["text": "Good morning", "is_final": true, "translation_status": "original", "language": "en"],
                ["text": "<end>", "is_final": true, "translation_status": "original"],
                ["text": "좋은 아침입니다", "is_final": true, "translation_status": "translation", "language": "ko"],
            ],
            "finished": true,
        ])
        try await finishing.value

        #expect(socket.isClosed)
        #expect(await results.failures.isEmpty)
        #expect(await results.sources.map(\.text) == ["Good morning"])
        #expect(await results.translations.map(\.text) == ["좋은 아침입니다"])

        let sent = socket.messages
        #expect(sent.count == 4)
        if case let .config(json) = sent[0] {
            #expect(!json.contains("api_key"))
            #expect(json.contains("\"stt-rt-v6\""))
        } else {
            Issue.record("First message must be config JSON")
        }
        #expect(sent[1] == .audio(Data(repeating: 0x01, count: 3_200)))
        #expect(sent[2] == .audio(Data(repeating: 0x01, count: 1_600)))
        #expect(sent[3] == .finish)
    }

    @Test func missingKeyFinishTimeoutAndBacklogFailCleanly() async throws {
        let missing = SonioxRealtimeTranslationService(keyProvider: { nil })
        await #expect(throws: SonioxTranslationError.missingKey) {
            try await missing.start()
        }

        let neverFinishes = SonioxSocketStub(finishAutomatically: false)
        let draining = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in neverFinishes },
            finishTimeout: .milliseconds(40)
        )
        try await draining.start()
        await #expect(throws: SonioxTranslationError.finishTimeout) {
            try await draining.finish()
        }
        #expect(neverFinishes.isClosed)

        let blocked = SonioxSocketStub(blockAudio: true)
        let backlogService = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in blocked }
        )
        defer { backlogService.stop() }
        let results = SonioxTestResults()
        backlogService.onError = { await results.fail($0) }
        try await backlogService.start()
        for _ in 0..<55 {
            backlogService.appendPCMData(Data(repeating: 0, count: 3_200))
        }
        try await waitUntil { await !results.failures.isEmpty }
        #expect(await results.failures == [.backlog])
        #expect(blocked.isClosed)
    }

    @Test func restartRejectsStaleEventsAndNamespacesItemIDs() async throws {
        let old = SonioxSocketStub(finishAutomatically: false, allowLateReceiveAfterClose: true)
        let fresh = SonioxSocketStub(finishAutomatically: false)
        let pool = SonioxSocketPool([old, fresh])
        let service = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in pool.next() }
        )
        defer { service.stop() }
        let results = SonioxTestResults()
        service.onSourceTranscript = { await results.addSource($0) }

        try await service.start()
        old.emit([
            "tokens": [
                ["text": "first", "is_final": true, "translation_status": "original"],
                ["text": "<end>", "is_final": true, "translation_status": "original"],
            ],
            "finished": false,
        ])
        try await waitUntil { await results.sources.count == 1 }

        service.stop()
        try await service.start()
        old.emit([
            "tokens": [
                ["text": "late-stale", "is_final": true, "translation_status": "original"],
                ["text": "<end>", "is_final": true, "translation_status": "original"],
            ],
            "finished": false,
        ])
        fresh.emit([
            "tokens": [
                ["text": "fresh", "is_final": true, "translation_status": "original"],
                ["text": "<end>", "is_final": true, "translation_status": "original"],
            ],
            "finished": false,
        ])
        try await waitUntil { await results.sources.count == 2 }
        let sources = await results.sources
        #expect(sources.map(\.text) == ["first", "fresh"])
        #expect(sources[0].itemID != sources[1].itemID)
    }

    @Test func receiveLoopUsesSharedTurnItemIDAcrossSourceAndTranslationStreams() async throws {
        let socket = SonioxSocketStub(finishAutomatically: false)
        let service = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in socket }
        )
        defer { service.stop() }
        let results = SonioxTestResults()
        service.onSourceTranscript = { await results.addSource($0) }
        service.onTranslation = { await results.addTranslation($0) }

        try await service.start(sourceLanguage: .english, targetLanguage: .korean, autoDetectLanguage: false)
        socket.emit([
            "tokens": [
                ["text": "Hello", "is_final": true, "translation_status": "original", "language": "en"],
                ["text": "<end>", "is_final": true, "translation_status": "original"],
                ["text": "안녕하세요", "is_final": true, "translation_status": "translation", "language": "ko"],
                ["text": "<end>", "is_final": true, "translation_status": "translation"],
            ],
            "finished": false,
        ])
        try await waitUntil {
            let sourceCount = await results.sources.count
            let translationCount = await results.translations.count
            return sourceCount == 1 && translationCount == 1
        }
        let source = try #require(await results.sources.first)
        let translation = try #require(await results.translations.first)
        #expect(source.itemID == translation.itemID)
        #expect(!source.itemID.contains(":source:"))
        #expect(!translation.itemID.contains(":translation:"))
        #expect(source.text == "Hello" && source.isFinal)
        #expect(translation.text == "안녕하세요" && translation.isFinal)
    }

    @Test func sampleBufferPCMConversionAccepts16kMonoOnly() async throws {
        let socket = SonioxSocketStub()
        let service = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in socket }
        )
        defer { service.stop() }
        let results = SonioxTestResults()
        service.onError = { await results.fail($0) }

        try await service.start()
        service.append(try makeSample(frames: 4, floatValues: [-2, -0.5, .nan, 2]))
        try await service.finish()

        guard case let .audio(pcm) = socket.messages[1] else {
            Issue.record("Expected PCM binary chunk")
            return
        }
        let values = pcm.withUnsafeBytes { raw in
            stride(from: 0, to: pcm.count, by: 2).map {
                raw.loadUnaligned(fromByteOffset: $0, as: Int16.self).littleEndian
            }
        }
        #expect(values == [-32_767, -16_383, 0, 32_767])

        let badSocket = SonioxSocketStub()
        let badService = SonioxRealtimeTranslationService(
            keyProvider: { "test-soniox-key" },
            connectionFactory: { _ in badSocket }
        )
        badService.onError = { await results.fail($0) }
        try await badService.start()
        badService.append(try makeSample(frames: 100, sampleRate: 24_000))
        try await waitUntil { await !results.failures.isEmpty }
        #expect(await results.failures == [.audioFormat])
        #expect(badSocket.isClosed)
    }

    private func waitUntil(_ predicate: () async throws -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while try await !predicate() {
            if ContinuousClock.now > deadline {
                throw SonioxTranslationError.finishTimeout
            }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private func makeSample(frames: Int, sampleRate: Double = 16_000, floatValues: [Float]? = nil) throws -> CMSampleBuffer {
        let bytesPerFrame: UInt32 = floatValues == nil ? 2 : 4
        var description = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: (floatValues == nil ? kAudioFormatFlagIsSignedInteger : kAudioFormatFlagIsFloat) | kAudioFormatFlagIsPacked,
            mBytesPerPacket: bytesPerFrame,
            mFramesPerPacket: 1,
            mBytesPerFrame: bytesPerFrame,
            mChannelsPerFrame: 1,
            mBitsPerChannel: bytesPerFrame * 8,
            mReserved: 0
        )
        var format: CMAudioFormatDescription?
        #expect(CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &description,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &format
        ) == noErr)
        let byteCount = frames * Int(bytesPerFrame)
        var block: CMBlockBuffer?
        #expect(CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: byteCount,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: byteCount,
            flags: kCMBlockBufferAssureMemoryNowFlag,
            blockBufferOut: &block
        ) == noErr)
        let audioBlock = try #require(block)
        #expect(CMBlockBufferFillDataBytes(with: 0, blockBuffer: audioBlock, offsetIntoDestination: 0, dataLength: byteCount) == noErr)
        if let floatValues {
            floatValues.withUnsafeBytes { raw in
                #expect(CMBlockBufferReplaceDataBytes(
                    with: raw.baseAddress!,
                    blockBuffer: audioBlock,
                    offsetIntoDestination: 0,
                    dataLength: byteCount
                ) == noErr)
            }
        }
        var sample: CMSampleBuffer?
        #expect(CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault,
            dataBuffer: audioBlock,
            formatDescription: try #require(format),
            sampleCount: frames,
            presentationTimeStamp: .zero,
            packetDescriptions: nil,
            sampleBufferOut: &sample
        ) == noErr)
        return try #require(sample)
    }
}
