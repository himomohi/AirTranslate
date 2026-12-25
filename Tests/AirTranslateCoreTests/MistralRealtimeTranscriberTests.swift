import AVFoundation
import Foundation
import Security
import Testing
@testable import AirTranslate

final class MistralSocketStub: MistralWebSocketConnection, @unchecked Sendable {
    private let lock = NSLock()
    private var incoming: ArraySlice<Data> = []
    private var received = 0
    var receivedCount: Int { lock.withLock { received } }
    private var waiter: CheckedContinuation<Data, Error>?
    private var blockedSend: CheckedContinuation<Void, Error>?
    private var closed = false
    private var resumed = false
    private var sentTexts: [String] = []
    let autoCreated: Bool
    let autoUpdated: Bool
    let autoDone: Bool
    let blockAudio: Bool
    let allowLateReceiveAfterClose: Bool

    init(
        autoCreated: Bool = true,
        autoUpdated: Bool = true,
        autoDone: Bool = true,
        blockAudio: Bool = false,
        allowLateReceiveAfterClose: Bool = false
    ) {
        self.autoCreated = autoCreated
        self.autoUpdated = autoUpdated
        self.autoDone = autoDone
        self.blockAudio = blockAudio
        self.allowLateReceiveAfterClose = allowLateReceiveAfterClose
    }

    func resume() {
        lock.withLock { resumed = true }
        if autoCreated { emitSessionCreated() }
    }

    var texts: [String] { lock.withLock { sentTexts } }
    var isClosed: Bool { lock.withLock { closed } }
    var isResumed: Bool { lock.withLock { resumed } }

    func parsedMessages() -> [[String: Any]] {
        texts.compactMap { text in
            try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        }
    }

    func send(_ text: String) async throws {
        try lock.withLock {
            guard !closed else { throw CancellationError() }
            sentTexts.append(text)
        }
        guard let json = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let type = json["type"] as? String else { return }
        switch type {
        case "session.update" where autoUpdated:
            emitSessionUpdated()
        case "input_audio.append" where blockAudio:
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                lock.withLock {
                    if closed { continuation.resume(throwing: CancellationError()) }
                    else { blockedSend = continuation }
                }
            }
        case "input_audio.end" where autoDone:
            emit(["type": "transcription.done", "text": "", "language": NSNull()])
        default:
            break
        }
    }

    func receive() async throws -> Data {
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            lock.withLock {
                if closed { continuation.resume(throwing: CancellationError()) }
                else if !incoming.isEmpty { continuation.resume(returning: incoming.removeFirst()) }
                else { waiter = continuation }
            }
        }
        lock.withLock { received += 1 }
        return data
    }

    func emitSessionCreated() {
        emit([
            "type": "session.created",
            "session": [
                "request_id": "req-test",
                "model": MistralTranscriptionModel.voxtralMiniRealtime31.rawValue,
                "audio_format": ["encoding": "pcm_s16le", "sample_rate": 16_000],
            ],
        ])
    }

    func emitSessionUpdated() {
        emit([
            "type": "session.updated",
            "session": [
                "request_id": "req-test",
                "model": MistralTranscriptionModel.voxtralMiniRealtime31.rawValue,
                "audio_format": ["encoding": "pcm_s16le", "sample_rate": 16_000],
            ],
        ])
    }

    func emit(_ json: [String: Any]) {
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        emitBatch([data])
    }

    func emitBatch(_ frames: [Data]) {
        guard let first = frames.first else { return }
        lock.withLock {
            guard !closed || allowLateReceiveAfterClose else { return }
            if let waiter {
                self.waiter = nil
                incoming.append(contentsOf: frames.dropFirst())
                waiter.resume(returning: first)
            } else {
                incoming.append(contentsOf: frames)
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

private actor MistralTestResults {
    var updates: [MistralTranscriptUpdate] = []
    var failures: [MistralTranscriptionError] = []
    func add(_ update: MistralTranscriptUpdate) { updates.append(update) }
    func fail(_ error: Error) {
        if let error = error as? MistralTranscriptionError {
            failures.append(error)
        }
    }
}

private final class MistralSocketPool: @unchecked Sendable {
    let lock = NSLock()
    var sockets: [MistralSocketStub]
    init(_ sockets: [MistralSocketStub]) { self.sockets = sockets }
    func next() -> MistralSocketStub { lock.withLock { sockets.removeFirst() } }
}

@Suite(.serialized)
struct MistralRealtimeTranscriberTests {
    @Test func requestUsesExactEndpointAndAuthorizationHeaderOnly() throws {
        let request = try MistralRealtimeTranscriber.request(key: "test-only")
        let url = try #require(request.url)
        #expect(url.scheme == "wss")
        #expect(url.host == "api.mistral.ai")
        #expect(url.path == "/v1/audio/transcriptions/realtime")
        let query = Dictionary(
            uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) }
        )
        #expect(query == ["model": "voxtral-mini-transcribe-realtime-3-1"])
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-only")
        #expect(!url.absoluteString.contains("test-only"))
        #expect(request.httpBody == nil)

        #expect(throws: MistralTranscriptionError.configuration) {
            try MistralRealtimeTranscriber.request(key: "test-only", model: .off)
        }
        #expect(throws: MistralTranscriptionError.missingKey) {
            try MistralRealtimeTranscriber.request(key: "bad\r\nheader")
        }
        #expect(throws: MistralTranscriptionError.missingKey) {
            try MistralRealtimeTranscriber.request(key: "")
        }
    }

    @Test func redirectDelegateAlwaysRejectsRedirects() {
        let delegate = MistralRejectRedirects()
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: URL(string: "https://api.mistral.ai/")!)
        let response = HTTPURLResponse(
            url: URL(string: "https://api.mistral.ai/v1/audio/transcriptions/realtime")!,
            statusCode: 302,
            httpVersion: nil,
            headerFields: ["Location": "https://other.example/steal"]
        )!
        let redirected = URLRequest(url: URL(string: "https://other.example/steal")!)
        var captured: URLRequest? = redirected
        delegate.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: redirected) { result in
            captured = result
        }
        #expect(captured == nil)
    }

    @Test func sessionUpdateUsesVerifiedNestedSchemaAndValidatesParameters() throws {
        let raw = try MistralRealtimeTranscriber.sessionUpdateMessage(
            sampleRate: 16_000,
            targetStreamingDelayMs: 480,
            language: "ko"
        )
        let json = try #require(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
        #expect(json["type"] as? String == "session.update")
        #expect(json["audio_format"] == nil)
        #expect(json["target_streaming_delay_ms"] == nil)
        #expect(json["language"] == nil)
        let session = try #require(json["session"] as? [String: Any])
        let audioFormat = try #require(session["audio_format"] as? [String: Any])
        #expect(audioFormat["encoding"] as? String == "pcm_s16le")
        #expect(audioFormat["sample_rate"] as? Int == 16_000)
        #expect(session["target_streaming_delay_ms"] as? Int == 480)
        #expect(session["language"] as? String == "ko")

        let autoRaw = try MistralRealtimeTranscriber.sessionUpdateMessage(
            sampleRate: 24_000,
            targetStreamingDelayMs: 2_400,
            language: nil
        )
        let autoJSON = try #require(JSONSerialization.jsonObject(with: Data(autoRaw.utf8)) as? [String: Any])
        let autoSession = try #require(autoJSON["session"] as? [String: Any])
        #expect((autoSession["audio_format"] as? [String: Any])?["sample_rate"] as? Int == 24_000)
        #expect(autoSession["target_streaming_delay_ms"] as? Int == 2_400)
        #expect(autoSession["language"] == nil)

        #expect(throws: MistralTranscriptionError.audioFormat) {
            try MistralRealtimeTranscriber.sessionUpdateMessage(sampleRate: 44_100)
        }
        #expect(throws: MistralTranscriptionError.configuration) {
            try MistralRealtimeTranscriber.sessionUpdateMessage(targetStreamingDelayMs: 500)
        }
        #expect(throws: MistralTranscriptionError.configuration) {
            try MistralRealtimeTranscriber.sessionUpdateMessage(language: "english")
        }
    }

    @Test func keyStoreTrimsAndUsesDistinctNonInteractiveKeychainQuery() throws {
        let query = MistralAPIKeyStore.presenceQuery()
        #expect(query[kSecReturnData as String] == nil)
        #expect(query[kSecReturnAttributes as String] as? Bool == true)
        #expect(query[kSecUseAuthenticationUI as String] as? String == kSecUseAuthenticationUISkip as String)
        #expect(query[kSecAttrService as String] as? String == "AirTranslate.Mistral")
        #expect(query[kSecAttrAccount as String] as? String == "MISTRAL_API_KEY")
        #expect(try MistralAPIKeyStore.normalizedAPIKey("  test-only \n") == "test-only")
        #expect(throws: MistralAPIKeyStoreError.self) { try MistralAPIKeyStore.normalizedAPIKey("   \n") }
        #expect(throws: MistralAPIKeyStoreError.self) { try MistralAPIKeyStore.normalizedAPIKey("bad\nkey") }
        #expect(MistralTranscriptionModel.languageCode(for: .korean) == "ko")
        #expect(MistralTranscriptionModel.languageCode(for: .english) == "en")
        #expect(MistralTranscriptionModel.voxtralMiniRealtime31.isPublicPreview)
        #expect(MistralTranscriptionModel.supportedLanguageCount == 46)
        #expect(MistralTranscriptionModel.pricePerMinuteUSD == 0.008)
    }

    @Test func deltaAccumulatesAndDoneReplacesWithoutDuplication() throws {
        var ledger = MistralTranscriptLedger()
        #expect(try ledger.apply(.language("en")).isEmpty)
        let d1 = try ledger.apply(.delta("Hello"))
        #expect(d1.first?.text == "Hello")
        #expect(d1.first?.isFinal == false)
        #expect(d1.first?.languageCode == "en")
        #expect(d1.first?.itemID == "0")
        let d2 = try ledger.apply(.delta(" world"))
        #expect(d2.first?.text == "Hello world")
        #expect(d2.first?.revision == 2)
        let done = try ledger.apply(.done("Hello world.", "en"))
        #expect(done.count == 1)
        #expect(done.first?.itemID == "0")
        #expect(done.first?.text == "Hello world.")
        #expect(done.first?.isFinal == true)
        #expect(done.first?.revision == nil)
        #expect(try ledger.apply(.delta("late")).isEmpty)
        #expect(try ledger.apply(.done("Hello world.", "en")).isEmpty)

        var emptyLedger = MistralTranscriptLedger()
        _ = try emptyLedger.apply(.delta("noise"))
        let cleared = try emptyLedger.apply(.done("", nil))
        #expect(cleared.count == 1 && cleared.first?.text == "" && cleared.first?.isFinal == true)

        var silentLedger = MistralTranscriptLedger()
        #expect(try silentLedger.apply(.done("", nil)).isEmpty)

        var finalOnly = MistralTranscriptLedger()
        let only = try finalOnly.apply(.done("Direct final.", "fr"))
        #expect(only.first?.text == "Direct final." && only.first?.languageCode == "fr")
    }

    @Test func partialSnapshotsPreserveWhitespaceAndUnicodeAcross4500Deltas() throws {
        let tokens = [" \t", "\u{3000}", "한글  ", "\r", "\n", "  e", "\u{301}", "👩", "\u{200D}", "💻", "!\u{00A0}", " 中 "]
        var ledger = MistralTranscriptLedger()
        _ = try ledger.apply(.language("ko"))
        var raw = ""
        for index in 0..<4_500 {
            let token = tokens[index % tokens.count]
            raw += token
            try ledger.appendDelta(token)
            if index < tokens.count || (index + 1).isMultiple(of: 100) {
                let expected = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                let update = ledger.takePartial()
                let actual = update?.text ?? ""
                #expect(actual.utf8.elementsEqual(expected.utf8))
                if !expected.isEmpty {
                    #expect(update?.revision == index + 1)
                    #expect(update?.languageCode == "ko")
                }
                #expect(ledger.takePartial() == nil)
            }
        }
        let correction = try #require(try ledger.apply(.done(" 첫 단어부터 고친 문장. ", nil)).first)
        #expect(correction.text == "첫 단어부터 고친 문장.")
        #expect(correction.languageCode == "ko")
        #expect(correction.isFinal && correction.itemID == "0")
        #expect(try ledger.apply(.done("두 번째 최종문", "en")).isEmpty)
    }

    @Test func rawDeltaLimitIncludesTrimmedAndUnpublishedWhitespace() throws {
        var ledger = MistralTranscriptLedger()
        let limit = MistralRealtimeTranscriber.maximumMessageBytes
        try ledger.appendDelta(String(repeating: " ", count: limit - 4))
        try ledger.appendDelta("한 ")
        #expect(throws: MistralTranscriptionError.backlog) { try ledger.appendDelta("!") }
        #expect(ledger.takePartial()?.text == "한")
    }

    @Test func serverEventParserHandlesAudioLanguageForwardCompatAndRedactsErrors() throws {
        let langEvent = try MistralServerEvent.parse(Data(#"{"type":"transcription.language","audio_language":"ja-JP"}"#.utf8))
        #expect(langEvent == .language("ja"))
        #expect(throws: MistralTranscriptionError.invalidResponse) {
            try MistralServerEvent.parse(Data(#"{"type":"transcription.language","language":"ja"}"#.utf8))
        }
        #expect(try MistralServerEvent.parse(Data(#"{"type":"transcription.flush_done"}"#.utf8)) == .flushDone)
        #expect(try MistralServerEvent.parse(Data(#"{"type":"turn.end"}"#.utf8)) == .ignored)

        let authErr = try MistralServerEvent.parse(Data(#"{"type":"error","error":{"code":401,"message":"secret-token-marker"}}"#.utf8))
        guard case .failure(let error) = authErr else {
            Issue.record("Expected error event")
            return
        }
        #expect(error == .authentication)
        #expect(!(error.localizedDescription).contains("secret-token-marker"))
        #expect(MistralTranscriptionError.serverCode(403) == .authentication)
        #expect(MistralTranscriptionError.serverCode(429) == .quota)
        #expect(MistralTranscriptionError.serverCode(422) == .configuration)
        #expect(MistralTranscriptionError.serverCode(500) == .serviceUnavailable)
        #expect(MistralTranscriptionError.serverCode(nil) == .serviceUnavailable)

        #expect(throws: MistralTranscriptionError.invalidResponse) {
            try MistralServerEvent.parse(Data(repeating: 32, count: MistralRealtimeTranscriber.maximumMessageBytes + 1))
        }
    }

    @Test func handshakeWaitsForCreatedAndUpdatedBeforeSendingBase64PCMAndDrainsOnEnd() async throws {
        let socket = MistralSocketStub(autoCreated: false, autoUpdated: false, autoDone: false)
        // 이 검사는 프레임별 순서와 종료 드레인을 검증한다. 병합은 별도 검사한다.
        let service = makeService(socket, publishInterval: .zero)
        defer { service.stop() }
        let results = MistralTestResults()
        service.onTranscript = { update in
            try? await Task.sleep(for: .milliseconds(25))
            await results.add(update)
        }
        service.onError = { await results.fail($0) }

        let starting = Task {
            try await service.start(
                model: .voxtralMiniRealtime31,
                sourceLanguage: .english,
                autoDetectLanguage: false
            )
        }
        try await waitUntil { socket.isResumed }
        let sample = try makeSample(frames: 1_600, floatValues: nil)
        service.append(sample)
        #expect(socket.texts.isEmpty)

        socket.emitSessionCreated()
        try await waitUntil { socket.parsedMessages().first?["type"] as? String == "session.update" }
        service.append(sample)
        #expect(socket.texts.count == 1)

        socket.emitSessionUpdated()
        try await starting.value

        service.append(sample)
        service.append(try makeSample(frames: 4, floatValues: [-2, -0.5, .nan, 2]))
        service.setPaused(true)
        service.append(sample)

        socket.emit(["type": "transcription.language", "audio_language": "en"])
        socket.emit(["type": "transcription.text.delta", "text": "Hello"])
        socket.emit(["type": "transcription.text.delta", "text": " Mistral"])

        service.setPaused(false)
        service.flushNow()
        socket.emit(["type": "transcription.flush_done"])

        let finishing = Task { try await service.finish() }
        try await waitUntil { socket.parsedMessages().last?["type"] as? String == "input_audio.end" }
        #expect(!socket.isClosed)
        socket.emit(["type": "transcription.done", "text": "Hello Mistral!", "language": "en"])
        try await finishing.value

        let messages = socket.parsedMessages()
        #expect(messages[0]["type"] as? String == "session.update")
        #expect(messages[1]["type"] as? String == "input_audio.append")
        let firstAudio = try #require(Data(base64Encoded: messages[1]["audio"] as! String))
        #expect(firstAudio == Data(repeating: 0, count: 3_200))

        #expect(messages[2]["type"] as? String == "input_audio.append")
        let tailAudio = try #require(Data(base64Encoded: messages[2]["audio"] as! String))
        let tailSamples = tailAudio.withUnsafeBytes { raw in
            stride(from: 0, to: tailAudio.count, by: 2).map { raw.loadUnaligned(fromByteOffset: $0, as: Int16.self).littleEndian }
        }
        #expect(tailSamples == [-32_767, -16_383, 0, 32_767])
        #expect(messages[3]["type"] as? String == "input_audio.flush_now")
        #expect(messages[4]["type"] as? String == "input_audio.end")

        let updates = await results.updates
        #expect(updates.map(\.text) == ["Hello", "Hello Mistral", "Hello Mistral!"])
        #expect(updates.map(\.isFinal) == [false, false, true])
        #expect(Set(updates.map(\.itemID)).count == 1)
        #expect(await results.failures.isEmpty)
        #expect(socket.isClosed)
    }

    @Test func defaultThrottleDeliversFirstAndTrailingPartialDuringSilence() async throws {
        let socket = MistralSocketStub(autoDone: false)
        let service = MistralRealtimeTranscriber(keyProvider: { "test-only" }, connectionFactory: { _ in socket })
        defer { service.stop() }
        let results = MistralTestResults()
        service.onTranscript = { await results.add($0) }
        try await service.start(sourceLanguage: .english, autoDetectLanguage: true)
        socket.emitBatch(try ["  Hello ", "\n", " 세계", "! "].map {
            try JSONSerialization.data(withJSONObject: ["type": "transcription.text.delta", "text": $0])
        })
        try await waitUntil { await results.updates.last?.revision == 4 }
        let partials = await results.updates
        #expect(partials.map(\.text) == ["Hello", "Hello \n 세계!"])
        #expect(partials.map(\.revision) == [1, 4])
        #expect(partials.allSatisfy { !$0.isFinal })
        socket.emit(["type": "transcription.done", "text": "  Hello \n 세계!  ", "language": "en"])
        try await service.finish()
        let updates = await results.updates
        #expect(updates.count == 3 && updates.last?.isFinal == true)
        #expect(Set(updates.map(\.itemID)).count == 1)
    }

    @Test func emptyDoneCancelsTrailingHypothesisAndWaitsForFinalCallback() async throws {
        let socket = MistralSocketStub(autoDone: false)
        let service = makeService(socket, publishInterval: .seconds(30))
        let results = MistralTestResults()
        let gate = AsyncStream<Void>.makeStream()
        defer {
            gate.continuation.finish()
            service.stop()
        }
        service.onTranscript = { update in
            await results.add(update)
            if update.isFinal { for await _ in gate.stream {} }
        }
        try await service.start(sourceLanguage: .english, autoDetectLanguage: true)
        socket.emit(["type": "transcription.text.delta", "text": "noise"])
        try await waitUntil { await results.updates.count == 1 }
        socket.emit(["type": "transcription.text.delta", "text": " more"])
        let finishing = Task { try await service.finish() }
        defer { finishing.cancel() }
        try await waitUntil { socket.parsedMessages().last?["type"] as? String == "input_audio.end" }
        socket.emit(["type": "transcription.done", "text": "  "])
        try await waitUntil { await results.updates.last?.isFinal == true }
        #expect(!socket.isClosed)
        gate.continuation.finish()
        try await finishing.value
        let updates = await results.updates
        #expect(updates.map(\.text) == ["noise", ""])
        #expect(Set(updates.map(\.itemID)).count == 1)
        #expect(socket.isClosed)
    }

    @Test func stopFailureAndRestartDropOnlyTheOldTrailingPartial() async throws {
        let old = MistralSocketStub(autoDone: false)
        let failed = MistralSocketStub(autoDone: false)
        let fresh = MistralSocketStub(autoDone: false)
        let pool = MistralSocketPool([old, failed, fresh])
        let service = MistralRealtimeTranscriber(
            keyProvider: { "test-only" }, connectionFactory: { _ in pool.next() }, publishInterval: .milliseconds(200)
        )
        defer { service.stop() }
        let results = MistralTestResults()
        service.onTranscript = { await results.add($0) }
        service.onError = { await results.fail($0) }
        for (socket, text) in [(old, "old"), (failed, "failed"), (fresh, "fresh")] {
            try await service.start(sourceLanguage: .english, autoDetectLanguage: true)
            socket.emit(["type": "transcription.text.delta", "text": text])
            try await waitUntil { await results.updates.last?.text == text }
            socket.emit(["type": "transcription.text.delta", "text": " trailing"])
            try await waitUntil { socket.receivedCount == 4 }
            if socket === old {
                service.stop()
            } else if socket === failed {
                socket.emit(["type": "error", "error": ["code": 429]])
                try await waitUntil { await results.failures == [.quota] }
            }
        }
        try await waitUntil { await results.updates.last?.text == "fresh trailing" }
        let updates = await results.updates
        #expect(updates.map(\.text) == ["old", "failed", "fresh", "fresh trailing"])
        #expect(Set(updates.map(\.itemID)).count == 3)
    }

    @Test func slowPartialDoesNotBlockReadsAndFinalReplacesPendingRevisions() async throws {
        let socket = MistralSocketStub(autoDone: false)
        let service = makeService(socket)
        let results = MistralTestResults()
        let gate = AsyncStream<Void>.makeStream()
        defer {
            gate.continuation.finish()
            service.stop()
        }
        service.onTranscript = { update in
            await results.add(update)
            if !update.isFinal { for await _ in gate.stream {} }
        }
        try await service.start(sourceLanguage: .english, autoDetectLanguage: true)
        socket.emit(["type": "transcription.text.delta", "text": "   first"])
        try await waitUntil { await results.updates.count == 1 }
        let initialCount = socket.receivedCount
        for _ in 0..<32 { socket.emit(["type": "transcription.text.delta", "text": " token"]) }
        let finishing = Task { try await service.finish() }
        defer { finishing.cancel() }
        try await waitUntil { socket.parsedMessages().last?["type"] as? String == "input_audio.end" }
        socket.emit(["type": "transcription.done", "text": "  처음부터 교정됨!  ", "language": "ko"])
        try await waitUntil { socket.receivedCount == initialCount + 33 }
        #expect(await results.updates.count == 1)
        #expect(!socket.isClosed)
        gate.continuation.finish()
        try await finishing.value
        let updates = await results.updates
        #expect(updates.map(\.text) == ["first", "처음부터 교정됨!"])
        #expect(updates.map(\.isFinal) == [false, true])
        #expect(updates.last?.languageCode == "ko")
        #expect(Set(updates.map(\.itemID)).count == 1)
        #expect(socket.isClosed)
    }

    @Test func missingKeyTimeoutsBacklogBadAudioAndRestartGuard() async throws {
        let missing = MistralRealtimeTranscriber(keyProvider: { nil })
        await #expect(throws: MistralTranscriptionError.missingKey) {
            try await missing.start(sourceLanguage: .english, autoDetectLanguage: true)
        }

        let stuckSetup = MistralSocketStub(autoCreated: false)
        let setupService = makeService(stuckSetup, timeout: .milliseconds(40))
        await #expect(throws: MistralTranscriptionError.setupTimeout) {
            try await setupService.start(sourceLanguage: .english, autoDetectLanguage: true)
        }
        #expect(stuckSetup.isClosed)

        let stuckFinish = MistralSocketStub(autoDone: false)
        let finishService = makeService(stuckFinish, timeout: .milliseconds(40))
        try await finishService.start(sourceLanguage: .english, autoDetectLanguage: true)
        await #expect(throws: MistralTranscriptionError.finishTimeout) {
            try await finishService.finish()
        }
        #expect(stuckFinish.isClosed)

        let results = MistralTestResults()
        let blockedSocket = MistralSocketStub(blockAudio: true)
        let backlogService = makeService(blockedSocket)
        defer { backlogService.stop() }
        backlogService.onError = { await results.fail($0) }
        try await backlogService.start(sourceLanguage: .english, autoDetectLanguage: true)
        let sample = try makeSample(frames: 1_600)
        for _ in 0..<55 { backlogService.append(sample) }
        try await waitUntil { await !results.failures.isEmpty }
        #expect(await results.failures.first == .backlog)
        #expect(blockedSocket.isClosed)

        let badSocket = MistralSocketStub()
        let badService = makeService(badSocket)
        badService.onError = { await results.fail($0) }
        try await badService.start(sourceLanguage: .english, autoDetectLanguage: true)
        badService.append(try makeSample(frames: 100, sampleRate: 44_100))
        try await waitUntil { await results.failures.count == 2 }
        #expect(await results.failures.last == .audioFormat)
        #expect(badSocket.isClosed)

        let old = MistralSocketStub(autoDone: false, allowLateReceiveAfterClose: true)
        let fresh = MistralSocketStub(autoDone: false)
        let pool = MistralSocketPool([old, fresh])
        let restart = MistralRealtimeTranscriber(keyProvider: { "test-only" }, connectionFactory: { _ in pool.next() })
        defer { restart.stop() }
        let restartResults = MistralTestResults()
        restart.onTranscript = { await restartResults.add($0) }
        try await restart.start(sourceLanguage: .english, autoDetectLanguage: true)
        old.emit(["type": "transcription.text.delta", "text": "first"])
        try await waitUntil { await restartResults.updates.count == 1 }
        restart.stop()
        try await restart.start(sourceLanguage: .english, autoDetectLanguage: true)
        old.emit(["type": "transcription.text.delta", "text": "late"])
        fresh.emit(["type": "transcription.text.delta", "text": "new"])
        try await waitUntil { await restartResults.updates.count == 2 }
        let restartUpdates = await restartResults.updates
        #expect(restartUpdates.map(\.text) == ["first", "new"])
        #expect(restartUpdates[0].itemID != restartUpdates[1].itemID)
    }

    private func makeService(
        _ socket: MistralSocketStub,
        timeout: Duration = .seconds(2),
        publishInterval: Duration = .milliseconds(50)
    ) -> MistralRealtimeTranscriber {
        MistralRealtimeTranscriber(
            keyProvider: { "test-only" },
            connectionFactory: { _ in socket },
            setupTimeout: timeout,
            finishTimeout: timeout,
            publishInterval: publishInterval
        )
    }

    private func waitUntil(_ predicate: () async throws -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while try await !predicate() {
            if ContinuousClock.now > deadline { throw MistralTranscriptionError.finishTimeout }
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
            allocator: kCFAllocatorDefault, asbd: &description, layoutSize: 0, layout: nil,
            magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format
        ) == noErr)
        let byteCount = frames * Int(bytesPerFrame)
        var block: CMBlockBuffer?
        #expect(CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: byteCount,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
            dataLength: byteCount, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block
        ) == noErr)
        let audioBlock = try #require(block)
        #expect(CMBlockBufferFillDataBytes(with: 0, blockBuffer: audioBlock, offsetIntoDestination: 0, dataLength: byteCount) == noErr)
        if let floatValues {
            floatValues.withUnsafeBytes { raw in
                #expect(CMBlockBufferReplaceDataBytes(
                    with: raw.baseAddress!, blockBuffer: audioBlock,
                    offsetIntoDestination: 0, dataLength: byteCount
                ) == noErr)
            }
        }
        var sample: CMSampleBuffer?
        #expect(CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault, dataBuffer: audioBlock,
            formatDescription: try #require(format), sampleCount: frames,
            presentationTimeStamp: .zero, packetDescriptions: nil, sampleBufferOut: &sample
        ) == noErr)
        return try #require(sample)
    }
}
