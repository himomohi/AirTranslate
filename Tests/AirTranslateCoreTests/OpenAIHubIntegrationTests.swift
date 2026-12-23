import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct OpenAIHubIntegrationTests {
    private func withSession(
        seed: [String: Any] = [:],
        _ body: (TranslationSessionStore, UserDefaults, URL) throws -> Void
    ) throws {
        let name = "OpenAIHubIntegrationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (key, value) in seed {
            defaults.set(value, forKey: key)
        }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.hasOpenAIAPIKey = true
        defer {
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try body(session, defaults, directory)
    }

    @Test
    func gptTranscribeSelectionPersistenceAndPricing() throws {
        try withSession { session, defaults, directory in
            #expect(OpenAIRealtimeTranscriptionModel.selectableCases == [.gptLiveTranscribe, .gptTranscribe])
            #expect(!OpenAIRealtimeTranscriptionModel.selectableCases.contains(.gptRealtimeWhisper))

            session.useGPTTranscriptionMode(model: .gptTranscribe)
            #expect(session.openAITranscriptionModel == .gptTranscribe)
            #expect(session.preferredOpenAITranscriptionModel == .gptTranscribe)
            #expect(session.isUsingGPTTranscriptionMode)
            #expect(session.isUsingOpenAIRealtime)
            #expect(session.isTranscribeOnlyMode)
            #expect(!session.isDubbingEnabled)
            #expect(ProcessingEngine.current(for: session) == .openAI)

            let info = ProcessingEngine.openAI.information(in: session)
            #expect(info.modelID == "gpt-transcribe")
            #expect(info.price.contains("0.0045"))

            session.useAppleDefaultMode()
            #expect(session.preferredOpenAITranscriptionModel == .gptTranscribe)
            #expect(ProcessingEngine.openAI.information(in: session).modelID == "gpt-transcribe")

            let restored = TranslationSessionStore(
                modelAvailabilityProvider: { _, _ in [:] },
                settingsDefaults: defaults,
                transcriptsDirectoryURL: directory
            )
            #expect(restored.preferredOpenAITranscriptionModel == .gptTranscribe)
            restored.useOpenAIMode(.transcription)
            #expect(restored.openAITranscriptionModel == .gptTranscribe)
            #expect(restored.isUsingGPTTranscriptionMode)
        }
    }

    @Test
    func legacyWhisperPersistedModelMigratesToLiveTranscribe() throws {
        try withSession(seed: [
            "selectedModelID": IntelligenceModel.appleSpeechOnly.rawValue,
            "openAITranscriptionModelID": OpenAIRealtimeTranscriptionModel.gptRealtimeWhisper.rawValue,
            "openAITranslationModelID": OpenAIRealtimeTranslationModel.off.rawValue,
        ]) { session, _, _ in
            #expect(session.openAITranscriptionModel == .gptLiveTranscribe)
            #expect(session.preferredOpenAITranscriptionModel == .gptLiveTranscribe)
            #expect(session.isUsingGPTTranscriptionMode)
            #expect(session.openAITranslationModel == .off)
            #expect(session.isTranscribeOnlyMode)
            #expect(session.floatingCaptionDisplayMode == .original)
            #expect(!session.isDubbingEnabled)
        }
    }

    @Test
    func realtimeOptionsPersistAndSanitizeKeywords() throws {
        try withSession { session, defaults, directory in
            session.openAIRealtimeOptions.noiseReductionMode = .farField
            session.openAIRealtimeOptions.noiseReductionStrength = 0.65
            session.openAIRealtimeOptions.transcriptionDelay = .high
            session.openAIRealtimeOptions.turnDetectionMode = .serverVAD
            session.openAIRealtimeOptions.semanticVADEagerness = .low
            session.openAIRealtimeOptions.prompt = "Quarterly engineering review"
            session.openAIRealtimeOptions.autoDetectLanguages = true
            session.openAIRealtimeOptions.includeTranslationInputTranscript = false
            session.addOpenAIKeyword("AirTranslate, SwiftUI, <bad>, foo>bar, AirTranslate")
            #expect(session.openAIRealtimeOptions.keywords == ["AirTranslate", "SwiftUI"])

            session.removeOpenAIKeyword("SwiftUI")
            #expect(session.openAIRealtimeOptions.keywords == ["AirTranslate"])

            let restored = TranslationSessionStore(
                modelAvailabilityProvider: { _, _ in [:] },
                settingsDefaults: defaults,
                transcriptsDirectoryURL: directory
            )
            #expect(restored.openAIRealtimeOptions.noiseReductionMode == .farField)
            #expect(abs(restored.openAIRealtimeOptions.noiseReductionStrength - 0.65) < 0.0001)
            #expect(restored.openAIRealtimeOptions.transcriptionDelay == .high)
            #expect(restored.openAIRealtimeOptions.turnDetectionMode == .serverVAD)
            #expect(restored.openAIRealtimeOptions.semanticVADEagerness == .low)
            #expect(restored.openAIRealtimeOptions.prompt == "Quarterly engineering review")
            #expect(restored.openAIRealtimeOptions.keywords == ["AirTranslate"])
            #expect(restored.openAIRealtimeOptions.autoDetectLanguages)
            #expect(!restored.openAIRealtimeOptions.includeTranslationInputTranscript)

            restored.resetOpenAIRealtimeOptions()
            #expect(restored.openAIRealtimeOptions == .init())
        }
    }

    @Test
    func autoNoiseReductionReflectsAudioInputSourceThroughStore() throws {
        try withSession { session, _, _ in
            session.useOpenAIMode(.translation)
            session.openAIRealtimeOptions.noiseReductionMode = .auto
            session.openAIRealtimeOptions.noiseReductionStrength = 0.8

            session.audioInputSource = .systemAudio
            #expect(session.openAIRealtimeOptions.resolvedNoiseReduction(for: session.audioInputSource) == nil)

            session.audioInputSource = .microphone
            #expect(
                session.openAIRealtimeOptions.resolvedNoiseReduction(for: session.audioInputSource)
                    == OpenAIRealtimeNoiseReduction(type: "near_field", strength: 0.8)
            )
        }
    }

    @Test
    func singleBackpressureDropDoesNotKillActiveOpenAISession() async throws {
        let name = "OpenAIHubIntegrationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.hasOpenAIAPIKey = true
        defer {
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }

        session.useGPTTranscriptionMode(model: .gptLiveTranscribe)
        let pipeline = session.activateLiveCallbackPipelineForTesting()

        let chunkBytes = 24_000 * 2 * 40 / 1_000
        for _ in 0..<48 {
            #expect(pipeline.openAITranscriber.reserveAudioSendSlot(audioByteCount: chunkBytes))
        }
        #expect(!pipeline.openAITranscriber.reserveAudioSendSlot(audioByteCount: chunkBytes))
        await Task.yield()

        #expect(pipeline.openAITranscriber.audioTransportDegradation?.droppedChunkCount == 1)
        #expect(session.isRunning)
    }

    @Test
    func transientErrorClassificationRejectsServerAndCapacityErrors() {
        #expect(OpenAIRealtimeTranscriber.isTransientConnectionError(URLError(.networkConnectionLost)))
        #expect(OpenAIRealtimeTranscriber.isTransientConnectionError(URLError(.timedOut)))
        #expect(!OpenAIRealtimeTranscriber.isTransientConnectionError(URLError(.userAuthenticationRequired)))
    }

    @Test
    func gptTranscribeProtocolBadgeFollowsTurnDetectionMode() {
        #expect(OpenAIRealtimeTranscriptionModel.gptTranscribe.protocolBadge(turnDetectionMode: .semanticVAD) == "Semantic VAD")
        #expect(OpenAIRealtimeTranscriptionModel.gptTranscribe.protocolBadge(turnDetectionMode: .serverVAD) == "Server VAD")
    }

    @Test
    func transientErrorDuringGracefulStopDoesNotStartReconnect() async throws {
        let name = "OpenAIHubIntegrationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.hasOpenAIAPIKey = true
        defer {
            session.isRunning = false
            session.isStarting = false
            session.isFinishingOpenAI = false
            session.isReconnectingOpenAI = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }

        session.useGPTTranscriptionMode(model: .gptLiveTranscribe)
        let pipeline = session.activateLiveCallbackPipelineForTesting()
        session.isFinishingOpenAI = true
        session.liveSpeechTranscriber(pipeline.transcriber, didFail: URLError(.networkConnectionLost))
        await Task.yield()

        #expect(!session.isReconnectingOpenAI)
        #expect(!session.statusMessage.contains("Reconnecting"))
    }
}
