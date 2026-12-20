import Foundation
import Testing
@testable import AirTranslate

@Suite
struct GeminiLiveTranslationServiceTests {
    @Test func inputPaceTravelsWithAudioAndResetsOnInterruptionPauseAndStop() throws {
        let service = GeminiLiveTranslationService()
        let probe = GeminiLiveTranslationProbe()
        service.delegate = probe
        let pulse = Data(repeating: 0x14, count: 2_560) + Data(count: 2_560)
        let speech = Array(repeating: pulse.base64EncodedString(), count: 9)
        let audio = #"{"serverContent":{"modelTurn":{"parts":[{"inlineData":{"data":"AQIDBA=="}}]}}}"#
        for reset in [
            { service.handleEventText(#"{"serverContent":{"interrupted":true}}"#) },
            { service.setPaused(true); service.setPaused(false) },
            { service.stop() }
        ] {
            service.sendOrBufferAudioChunks(speech)
            service.handleEventText(audio)
            let timing = try #require(probe.timing)
            #expect(timing.pace > 1)
            #expect(timing.lag > 1.3)
            reset()
            service.handleEventText(audio)
            #expect(probe.timing == .neutral)
        }
    }

    @Test func fullStartupBufferFitsInTheSendWindow() {
        let service = GeminiLiveTranslationService()
        let startup = Data(count: GeminiLiveTranslationService.maxPreSetupAudioByteCount)
        let chunks = service.coalescedAudioChunks([startup.base64EncodedString()])
        for chunk in chunks {
            #expect(service.reserveAudioSendSlot(audioByteCount: Data(base64Encoded: chunk)?.count ?? 0))
        }
        #expect(service.audioTransportDegradation == nil)
    }

    @Test
    func serverEventPublishesTranscriptsAndTranslatedAudio() {
        let service = GeminiLiveTranslationService()
        let delegate = GeminiLiveTranslationProbe()
        service.delegate = delegate

        service.handleEventText("""
        {
          "serverContent": {
            "inputTranscription": {
              "text": "hello",
              "languageCode": "en"
            },
            "outputTranscription": {
              "text": "안녕하세요",
              "languageCode": "ko"
            },
            "modelTurn": {
              "parts": [
                {
                  "inlineData": {
                    "data": "AQIDBA==",
                    "mimeType": "audio/pcm;rate=24000"
                  }
                }
              ]
            }
          }
        }
        """)

        #expect(delegate.inputTranscript == "hello")
        #expect(delegate.inputTranscriptIsFinal)
        #expect(delegate.outputTranscript == "안녕하세요")
        #expect(delegate.audio == "AQIDBA==")
        #expect(delegate.sampleRate == 24_000)
    }

    @Test
    func outputAudioSampleRateFallsBackToGeminiLiveDefault() {
        #expect(GeminiLiveTranslationService.outputAudioSampleRate(from: nil) == 24_000)
        #expect(GeminiLiveTranslationService.outputAudioSampleRate(from: "audio/pcm") == 24_000)
        #expect(GeminiLiveTranslationService.outputAudioSampleRate(from: "audio/pcm;rate=22050") == 22_050)
    }

    @Test
    func setupCompleteMarksRealtimeInputReady() {
        let service = GeminiLiveTranslationService()

        #expect(!service.isReadyForRealtimeInput)

        service.handleEventText(#"{"setupComplete":{}}"#)

        #expect(service.isReadyForRealtimeInput)
    }

    @Test
    func translationSetupUsesContinuousStreamingAndSpeakerReplication() throws {
        let data = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .gemini4LiveTranslate,
            targetLanguage: .korean
        )

        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try #require(root["setup"] as? [String: Any])
        #expect(setup["realtimeInputConfig"] == nil)
        #expect(setup["sessionResumption"] == nil)
        #expect(setup["contextWindowCompression"] == nil)
        #expect(setup["model"] as? String == "models/gemini-4-live-translate")
        let generationConfig = try #require(setup["generationConfig"] as? [String: Any])
        #expect(generationConfig["responseModalities"] as? [String] == ["AUDIO"])
        #expect(generationConfig["speechConfig"] == nil)
        let translation = try #require(generationConfig["translationConfig"] as? [String: Any])
        #expect(translation["targetLanguageCode"] as? String == "ko")
        #expect(translation["echoTargetLanguage"] as? Bool == false)
        #expect(setup["inputAudioTranscription"] != nil)
        #expect(setup["outputAudioTranscription"] != nil)
        let instruction = try #require(setup["systemInstruction"] as? [String: Any])
        let parts = try #require(instruction["parts"] as? [[String: Any]])
        let text = try #require(parts.first?["text"] as? String)
        #expect(text.contains("register"))
        #expect(text.contains("short speaker turns"))
        #expect(text.contains("prosody"))
        #expect(text.contains("commentary"))
    }

    @Test
    func translationSetupEncodesPresetVoiceAndIgnoresCustomVoiceIDs() throws {
        let presetData = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .gemini4LiveTranslate,
            targetLanguage: .korean,
            voiceName: " Kore "
        )
        let presetRoot = try #require(try JSONSerialization.jsonObject(with: presetData) as? [String: Any])
        let presetSetup = try #require(presetRoot["setup"] as? [String: Any])
        let presetGen = try #require(presetSetup["generationConfig"] as? [String: Any])
        let speechConfig = try #require(presetGen["speechConfig"] as? [String: Any])
        let voiceConfig = try #require(speechConfig["voiceConfig"] as? [String: Any])
        let prebuilt = try #require(voiceConfig["prebuiltVoiceConfig"] as? [String: Any])
        #expect(prebuilt["voiceName"] as? String == "Kore")
        let presetInstruction = try #require(presetSetup["systemInstruction"] as? [String: Any])
        let presetParts = try #require(presetInstruction["parts"] as? [[String: Any]])
        let presetText = try #require(presetParts.first?["text"] as? String)
        #expect(presetText.contains("register"))
        #expect(presetText.contains("short speaker turns"))
        #expect(!presetText.contains("prosody"))

        for unsupported in ["", "   ", "voice_abc123", "voicekey_xyz789"] {
            let data = try GeminiLiveTranslationService.encodedSetupMessage(
                model: .gemini4LiveTranslate,
                targetLanguage: .korean,
                voiceName: unsupported
            )
            let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let setup = try #require(root["setup"] as? [String: Any])
            let gen = try #require(setup["generationConfig"] as? [String: Any])
            #expect(gen["speechConfig"] == nil)
        }

        let transcribeData = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .geminiTranscribeLive1,
            targetLanguage: .korean,
            voiceName: "Kore"
        )
        let transcribeRoot = try #require(try JSONSerialization.jsonObject(with: transcribeData) as? [String: Any])
        let transcribeSetup = try #require(transcribeRoot["setup"] as? [String: Any])
        let transcribeGen = try #require(transcribeSetup["generationConfig"] as? [String: Any])
        #expect(transcribeGen["speechConfig"] == nil)
    }

    @Test
    func transcribeSetupUsesVerbatimAutomaticLanguageTextMode() throws {
        let data = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .geminiTranscribeLive1,
            targetLanguage: .korean
        )

        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try #require(root["setup"] as? [String: Any])
        let generationConfig = try #require(setup["generationConfig"] as? [String: Any])
        let inputTranscription = try #require(setup["inputAudioTranscription"] as? [String: Any])

        #expect(setup["model"] as? String == "models/gemini-transcribe-live-1")
        #expect(generationConfig["responseModalities"] as? [String] == ["TEXT"])
        #expect(generationConfig["translationConfig"] == nil)
        #expect(setup["realtimeInputConfig"] == nil)
        #expect(setup["systemInstruction"] == nil)
        #expect(inputTranscription["languageCodes"] as? [String] == [])
        #expect(inputTranscription["mode"] as? String == "VERBATIM")
        #expect(setup["outputAudioTranscription"] == nil)
        let sessionResumption = try #require(setup["sessionResumption"] as? [String: Any])
        #expect(sessionResumption["handle"] == nil)
        let compression = try #require(setup["contextWindowCompression"] as? [String: Any])
        #expect(compression["triggerTokens"] as? Int == 25_000)
        let slidingWindow = try #require(compression["slidingWindow"] as? [String: Any])
        #expect(slidingWindow["targetTokens"] as? Int == 8_000)
    }

    @Test
    func reconnectSetupCarriesTheNewestSessionHandle() throws {
        let data = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .geminiTranscribeLive1,
            targetLanguage: .korean,
            resumptionHandle: "resume-token"
        )

        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try #require(root["setup"] as? [String: Any])
        let sessionResumption = try #require(setup["sessionResumption"] as? [String: Any])

        #expect(sessionResumption["handle"] as? String == "resume-token")
    }

    @Test
    func translationReconnectSetupCarriesOnlyAnExplicitResumptionHandle() throws {
        let data = try GeminiLiveTranslationService.encodedSetupMessage(
            model: .gemini4LiveTranslate,
            targetLanguage: .korean,
            resumptionHandle: "resume-token"
        )

        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let setup = try #require(root["setup"] as? [String: Any])
        let sessionResumption = try #require(setup["sessionResumption"] as? [String: Any])
        #expect(sessionResumption["handle"] as? String == "resume-token")
        #expect(setup["contextWindowCompression"] == nil)
    }

    @Test
    func interimAndFinalInputTranscriptsKeepAuthorityBoundary() {
        let service = GeminiLiveTranslationService()
        let delegate = GeminiLiveTranslationProbe()
        service.delegate = delegate

        service.handleEventText(#"{"serverContent":{"interimInputTranscription":{"text":"hel","languageCode":"en"}}}"#)
        #expect(delegate.inputTranscript == "hel")
        #expect(!delegate.inputTranscriptIsFinal)

        service.handleEventText(#"{"serverContent":{"inputTranscription":{"text":"hello","languageCode":"en"}}}"#)
        #expect(delegate.inputTranscript == "hello")
        #expect(delegate.inputTranscriptIsFinal)

        service.handleEventText(#"{"serverContent":{"inputTranscription":{"text":"hello wor","languageCode":"en","finished":false}}}"#)
        #expect(delegate.inputTranscript == "hello wor")
        #expect(!delegate.inputTranscriptIsFinal)

        service.handleEventText(#"{"serverContent":{"inputTranscription":{"text":"hello world","languageCode":"en","finished":true}}}"#)
        #expect(delegate.inputTranscript == "hello world")
        #expect(delegate.inputTranscriptIsFinal)
    }

    @Test
    func goAwayRecommendsReconnectWithLatestResumableHandle() {
        let service = GeminiLiveTranslationService()
        let recorder = GeminiReconnectRecommendationRecorder()
        service.onSessionReconnectRecommended = { recorder.record($0) }

        service.handleEventText(
            #"{"sessionResumptionUpdate":{"newHandle":"latest-token","resumable":true}}"#
        )
        #expect(service.latestSessionResumptionHandle == "latest-token")

        service.handleEventText(#"{"goAway":{"timeLeft":"10s"}}"#)

        #expect(recorder.handles == ["latest-token"])
    }

    @Test
    func preSetupAudioIsBufferedUntilSetupCompletes() {
        let service = GeminiLiveTranslationService()

        service.sendOrBufferAudioChunks(["Zmlyc3Q=", "c2Vjb25k"])

        #expect(!service.isReadyForRealtimeInput)
        #expect(service.bufferedPreSetupAudioChunks == ["Zmlyc3Q=", "c2Vjb25k"])

        service.handleEventText(#"{"setupComplete":{}}"#)

        #expect(service.isReadyForRealtimeInput)
        #expect(service.bufferedPreSetupAudioChunks.isEmpty)

        service.sendOrBufferAudioChunks(["dGhpcmQ="])

        #expect(service.bufferedPreSetupAudioChunks.isEmpty)
    }

    @Test
    func preSetupAudioBufferDropsOldestChunksBeyondCap() {
        let service = GeminiLiveTranslationService()
        let degradationRecorder = RealtimeAudioDegradationRecorder()
        service.onAudioTransportDegraded = { degradationRecorder.record($0) }
        let chunkCharacterCount = 40_000
        let chunks = ["A", "B", "C", "D"].map { String(repeating: $0, count: chunkCharacterCount) }

        for chunk in chunks {
            service.sendOrBufferAudioChunks([chunk])
        }

        #expect(service.bufferedPreSetupAudioChunks == Array(chunks.dropFirst()))
        #expect(degradationRecorder.events.count == 1)
        #expect(service.audioTransportDegradation?.phase == .preSetupBuffer)
        #expect(service.audioTransportDegradation?.policy == .dropOldest)
        #expect(service.audioTransportDegradation?.droppedChunkCount == 1)
        #expect(abs((service.audioTransportDegradation?.droppedAudioDuration ?? 0) - 0.9375) < 0.000_1)
    }

    @Test
    func saturatedSendWindowReportsDroppedAudioDuration() {
        let service = GeminiLiveTranslationService()
        let degradationRecorder = RealtimeAudioDegradationRecorder()
        service.onAudioTransportDegraded = { degradationRecorder.record($0) }
        let fortyMillisecondsOfPCM16 = 16_000 * 2 * 40 / 1_000

        for _ in 0..<48 {
            #expect(service.reserveAudioSendSlot(audioByteCount: fortyMillisecondsOfPCM16))
        }
        #expect(!service.reserveAudioSendSlot(audioByteCount: fortyMillisecondsOfPCM16))

        let degradation = service.audioTransportDegradation
        #expect(degradationRecorder.events.count == 1)
        #expect(degradation?.provider == .gemini)
        #expect(degradation?.policy == .dropNewest)
        #expect(degradation?.phase == .sendWindow)
        #expect(degradation?.droppedChunkCount == 1)
        #expect(abs((degradation?.droppedAudioDuration ?? 0) - 0.04) < 0.000_1)
        #expect(degradation?.pendingSendCount == 48)
        #expect(degradation?.pendingSendLimit == 48)

        for _ in 0..<48 {
            service.releaseAudioSendSlot()
        }
    }

    @Test
    func coalescedAudioChunksRechunkBufferedAudioInOrder() {
        let service = GeminiLiveTranslationService()
        let first = Data((0..<5_000).map { UInt8($0 % 251) })
        let second = Data(repeating: 0x7F, count: 3_000)

        let chunks = service.coalescedAudioChunks([
            first.base64EncodedString(),
            second.base64EncodedString()
        ])

        #expect(chunks.count == 3)
        let firstChunk = chunks.isEmpty ? nil : Data(base64Encoded: chunks[0])
        #expect(firstChunk?.count == 3_200)
        let reassembled = chunks.compactMap { Data(base64Encoded: $0) }.reduce(Data(), +)
        #expect(reassembled == first + second)
    }

    @Test
    func socketNotConnectedErrorsAreDetectedByErrorCode() {
        let posixNotConnected = NSError(
            domain: NSPOSIXErrorDomain,
            code: Int(ENOTCONN),
            userInfo: [NSLocalizedDescriptionKey: "소켓이 연결되어 있지 않습니다"]
        )
        let connectionLost = NSError(domain: NSURLErrorDomain, code: NSURLErrorNetworkConnectionLost)
        let wrapped = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorUnknown,
            userInfo: [NSUnderlyingErrorKey: posixNotConnected]
        )
        let unrelated = NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)

        #expect(GeminiLiveTranslationService.isSocketNotConnectedError(posixNotConnected))
        #expect(GeminiLiveTranslationService.isSocketNotConnectedError(connectionLost))
        #expect(GeminiLiveTranslationService.isSocketNotConnectedError(wrapped))
        #expect(!GeminiLiveTranslationService.isSocketNotConnectedError(unrelated))
    }

    @Test
    func connectionErrorsDoNotExposeAuthenticatedWebSocketURL() {
        let secret = "test-secret-key"
        let authenticatedURL = URL(
            string: "wss://generativelanguage.googleapis.com/ws/example?key=\(secret)"
        )!
        let rawError = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorCannotConnectToHost,
            userInfo: [
                NSURLErrorFailingURLErrorKey: authenticatedURL,
                NSLocalizedDescriptionKey: "Failed to connect to \(authenticatedURL.absoluteString)"
            ]
        )

        let publicError = GeminiLiveTranslationService.publicConnectionError(from: rawError)

        #expect(publicError.localizedDescription == AppText.geminiConnectionFailed)
        #expect(!publicError.localizedDescription.contains(secret))
        #expect(!publicError.localizedDescription.contains("?key="))
    }

    @Test
    func serverErrorsDoNotExposeProviderMessages() {
        let service = GeminiLiveTranslationService()
        let delegate = GeminiLiveTranslationProbe()
        service.delegate = delegate

        service.handleEventText(
            #"{"error":{"message":"Authorization: Bearer test-secret-key?key=secret"}}"#
        )

        #expect(delegate.error?.localizedDescription == AppText.geminiInvalidResponse)
        #expect(delegate.error?.localizedDescription.contains("test-secret-key") == false)
        #expect(delegate.error?.localizedDescription.contains("Bearer") == false)
        #expect(delegate.error?.localizedDescription.contains("?key=") == false)
    }

    @Test
    func stopFencesLateReceiveEventsFromThePreviousConnection() {
        let service = GeminiLiveTranslationService()
        let delegate = GeminiLiveTranslationProbe()
        service.delegate = delegate
        let stoppedGeneration = service.currentConnectionGeneration

        service.stop()
        service.handleEventText(
            #"{"serverContent":{"inputTranscription":{"text":"stale","languageCode":"en"}}}"#,
            connectionGeneration: stoppedGeneration
        )
        service.handleEventText(
            #"{"setupComplete":{}}"#,
            connectionGeneration: stoppedGeneration
        )

        #expect(delegate.inputTranscript.isEmpty)
        #expect(!service.isReadyForRealtimeInput)
    }

    @Test
    func staleSendCompletionCannotReleaseANewerConnectionsSlot() {
        let service = GeminiLiveTranslationService()
        let stoppedGeneration = service.currentConnectionGeneration
        #expect(
            service.reserveAudioSendSlot(
                audioByteCount: 1_280,
                connectionGeneration: stoppedGeneration
            )
        )

        service.stop()
        let currentGeneration = service.currentConnectionGeneration
        #expect(
            service.reserveAudioSendSlot(
                audioByteCount: 1_280,
                connectionGeneration: currentGeneration
            )
        )

        service.releaseAudioSendSlot(connectionGeneration: stoppedGeneration)

        #expect(service.pendingAudioSendSlotCount == 1)
        service.releaseAudioSendSlot(connectionGeneration: currentGeneration)
        #expect(service.pendingAudioSendSlotCount == 0)
    }

    @Test
    func connectionObserverResumesAfterSocketOpens() async throws {
        let observer = GeminiLiveWebSocketConnectionObserver()
        let session = URLSession.shared
        let task = session.webSocketTask(with: URL(string: "wss://localhost")!)
        defer { task.cancel() }

        observer.urlSession(session, webSocketTask: task, didOpenWithProtocol: nil)

        try await observer.waitForOpen(timeoutMilliseconds: 1_000)
    }

    @Test
    func connectionObserverTimesOutWithoutOpenCallback() async {
        let observer = GeminiLiveWebSocketConnectionObserver()

        do {
            try await observer.waitForOpen(timeoutMilliseconds: 50)
            Issue.record("expected waitForOpen to time out")
        } catch GeminiLiveTranslationError.setupTimedOut {
        } catch {
            Issue.record("unexpected error: \(error)")
        }
    }

    @Test
    func connectionObserverPropagatesTaskCompletionFailure() async {
        let observer = GeminiLiveWebSocketConnectionObserver()
        let session = URLSession.shared
        let task = session.webSocketTask(with: URL(string: "wss://localhost")!)
        defer { task.cancel() }
        let failure = NSError(domain: NSPOSIXErrorDomain, code: Int(ECONNREFUSED))

        observer.urlSession(session, task: task, didCompleteWithError: failure)

        do {
            try await observer.waitForOpen(timeoutMilliseconds: 1_000)
            Issue.record("expected waitForOpen to rethrow the completion failure")
        } catch {
            let nsError = error as NSError
            #expect(nsError.domain == NSPOSIXErrorDomain)
            #expect(nsError.code == Int(ECONNREFUSED))
        }
    }
}

private final class GeminiReconnectRecommendationRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var handles: [String?] = []

    func record(_ handle: String?) {
        lock.lock()
        handles.append(handle)
        lock.unlock()
    }
}

private final class GeminiLiveTranslationProbe: GeminiLiveTranslationServiceDelegate {
    var inputTranscript = ""
    var inputTranscriptIsFinal = false
    var outputTranscript = ""
    var audio = ""
    var sampleRate = 0.0
    var timing: GeminiPlaybackTiming?
    var didInterrupt = false
    var error: Error?

    func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didReceiveInputTranscript text: String,
        languageCode _: String?,
        isFinal: Bool
    ) {
        inputTranscript = text
        inputTranscriptIsFinal = isFinal
    }

    func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didReceiveOutputTranscript text: String,
        languageCode _: String?
    ) {
        outputTranscript = text
    }

    func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didOutputAudioPCM16Base64 audio: String,
        sampleRate: Double,
        timing: GeminiPlaybackTiming
    ) {
        self.timing = timing
        self.audio = audio
        self.sampleRate = sampleRate
    }

    func geminiLiveTranslationServiceDidFinishTurn(_ service: GeminiLiveTranslationService) {}

    func geminiLiveTranslationServiceDidInterruptOutputAudio(_ service: GeminiLiveTranslationService) {
        didInterrupt = true
    }

    func geminiLiveTranslationService(_ service: GeminiLiveTranslationService, didFail error: Error) {
        self.error = error
    }
}
