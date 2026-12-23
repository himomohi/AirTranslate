import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct ProcessingModePickerTests {
    private func withSession(_ body: (TranslationSessionStore) throws -> Void) throws {
        let name = "ProcessingModePickerTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults, transcriptsDirectoryURL: directory)
        setKeys(session, enabled: false)
        defer {
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try body(session)
    }

    private func setKeys(_ session: TranslationSessionStore, enabled: Bool) {
        session.hasOpenAIAPIKey = enabled
        session.hasGeminiAPIKey = enabled
        session.hasMetaAPIKey = enabled
        session.hasAzureSpeechAPIKey = enabled
        session.hasNariAPIKey = enabled
        session.hasGrokAPIKey = enabled
        session.hasSonioxAPIKey = enabled
        session.hasMistralAPIKey = enabled
        session.hasQwenAPIKey = enabled
    }

    @Test func readyFilterChecksConfigurationWithoutChangingSelection() throws {
        try withSession { session in
            setKeys(session, enabled: true)
            session.modelAvailabilityByModelID = [
                IntelligenceModel.appleSystem.id: .init(state: .installed, detail: ""),
                IntelligenceModel.appleOnDevice.id: .init(state: .downloadRequired, detail: "")
            ]
            #expect(session.engineReadiness(for: .apple).canStart)
            #expect(session.engineReadiness(for: .meta).issue == .localAssetsDownloadRequired)
            #expect(session.engineReadiness(for: .hyMT).issue == .hyMTModelMissing)
            #expect(session.engineReadiness(for: .cohere).issue == .cohereModelMissing)
            #expect(session.engineReadiness(for: .azure).issue == .azureConfigurationMissing)
            #expect(session.engineReadiness(for: .qwen).issue == .qwenConfigurationMissing)
            session.qwenWorkspaceID = "sample"
            #expect(session.engineReadiness(for: .qwen).canStart)
            session.qwenWorkspaceID = ""
            session.qwenTranslationModel = .audio31RealtimeFlash
            #expect(session.hasQwenConfiguration)
            #expect(session.engineReadiness(for: .qwen).canStart)
            session.useAppleDefaultMode()
            session.qwenTranslationModel = .off
            session.modelAvailabilityByModelID = [
                IntelligenceModel.appleSystem.id: .init(state: .installed, detail: ""),
                IntelligenceModel.appleOnDevice.id: .init(state: .downloadRequired, detail: "")
            ]
            #expect(session.engineReadiness(for: .soniox).canStart)
            #expect(session.engineReadiness(for: .mistral).issue == .localAssetsDownloadRequired)
            #expect(session.engineReadiness(for: .openAI).canStart)
            #expect(session.engineReadiness(for: .gemini).canStart)
            #expect(ProcessingEngine.current(for: session) == .apple)
            session.useTranscribeOnlyMode()
            session.modelAvailabilityByModelID[IntelligenceModel.appleSpeechOnly.id] = .init(state: .installed, detail: "")
            #expect(session.engineReadiness(for: .apple) == session.startReadinessAssessment())
            #expect(session.engineReadiness(for: .apple).canStart)
        }
    }

    @Test func inactiveAppleUsesItsOwnLanguagePairWhileCohereIsSelected() async throws {
        let suite = "AlternateAvailability.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { source, _ in
            [IntelligenceModel.appleSystem.id: ModelAvailability(
                state: source == .english ? .installed : .unsupported, detail: "language"
            )]
        }, settingsDefaults: defaults)
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        session.sourceLanguage = try #require(CohereLanguage.languageOptions.first { $0.id == "it-IT" })
        session.modelAvailabilityByModelID[IntelligenceModel.appleSystem.id] = .init(state: .unsupported, detail: "language")
        #expect(session.engineReadiness(for: .apple).issue == .localAssetsChecking)
        await session.refreshAlternateReadiness()
        #expect(session.engineReadiness(for: .apple).canStart)
        #expect(session.sourceLanguage.id == "it-IT" && session.isUsingCohere)
        session.isRunning = true
        #expect(session.alternateReadinessPairs.isEmpty)
        session.isRunning = false
        session.prepareForTermination()
    }

    @Test func keyPresenceEnablesOnlyItsProvider() throws {
        try withSession { session in
            #expect(ProcessingEngine.allCases.filter { $0.canSelect(in: session) } == [.apple, .hyMT, .cohere])
            let providers: [(CredentialProvider, ReferenceWritableKeyPath<TranslationSessionStore, Bool>)] = [
                (.openAI, \.hasOpenAIAPIKey), (.gemini, \.hasGeminiAPIKey),
                (.meta, \.hasMetaAPIKey), (.azure, \.hasAzureSpeechAPIKey),
                (.nari, \.hasNariAPIKey), (.grok, \.hasGrokAPIKey), (.soniox, \.hasSonioxAPIKey),
                (.mistral, \.hasMistralAPIKey), (.qwen, \.hasQwenAPIKey),
            ]
            for (provider, keyPath) in providers {
                setKeys(session, enabled: false)
                session[keyPath: keyPath] = true
                for engine in ProcessingEngine.allCases {
                    #expect(engine.canSelect(in: session) == (engine.credentialProvider == nil || engine.credentialProvider == provider))
                }
            }
        }
    }

    @Test func missingKeysAndCaptureLockRejectSelection() throws {
        try withSession { session in
            for engine in ProcessingEngine.allCases where engine.credentialProvider != nil {
                #expect(!engine.select(in: session))
                #expect(ProcessingEngine.current(for: session) == .apple)
            }
            setKeys(session, enabled: true)
            session.useGrokSTTMode()
            for (running, starting, paused) in [(true, false, false), (false, true, false), (true, false, true)] {
                session.isRunning = running
                session.isStarting = starting
                session.isPaused = paused
                for engine in ProcessingEngine.allCases {
                    #expect(!engine.select(in: session))
                    #expect(ProcessingEngine.current(for: session) == .grok)
                }
            }
        }
    }

    @Test func enabledModesSwitchAndPreserveGeminiPreference() throws {
        try withSession { session in
            setKeys(session, enabled: true)
            session.useGeminiMode(.geminiTranscribeLive1)
            for engine in ProcessingEngine.allCases {
                #expect(engine.select(in: session))
                #expect(ProcessingEngine.current(for: session) == engine)
                if engine == .gemini {
                    #expect(session.geminiTranslationModel == .geminiTranscribeLive1)
                }
            }
            #expect(ProcessingEngine.apple.select(in: session))
            #expect(ProcessingEngine.current(for: session) == .apple)
        }
    }

    @Test func sameModeDoesNotResetOutputPreferences() throws {
        try withSession { session in
            setKeys(session, enabled: true)
            session.useAppleDefaultMode()
            session.useTranscribeOnlyMode()
            #expect(ProcessingEngine.apple.select(in: session))
            #expect(session.isTranscribeOnlyMode)
            for engine in [ProcessingEngine.nari, .grok] {
                #expect(engine.select(in: session))
                session.useTranslationMode()
                #expect(engine.select(in: session))
                #expect(!session.isTranscribeOnlyMode)
            }
        }
    }

    @Test func settingsRemainAccessibleWithoutKeysAndDuringCaptureWithoutSwitchingMode() throws {
        try withSession { session in
            session.useTranscribeOnlyMode()
            session.isStarting = true
            let source = session.sourceLanguage
            let target = session.targetLanguage
            let dubbing = session.isDubbingEnabled
            for engine in ProcessingEngine.allCases {
                engine.requestSettings(in: session)
                #expect(session.requestedSettingsCategoryID == (engine.credentialProvider == nil ? "general" : "apiKeys"))
                #expect(session.requestedAPIKeyProvider == engine.credentialProvider)
                #expect(ProcessingEngine.current(for: session) == .apple)
                #expect(session.isTranscribeOnlyMode)
                #expect(session.sourceLanguage == source && session.targetLanguage == target)
                #expect(session.isDubbingEnabled == dubbing)
            }
            session.requestAPIKeySettings()
            #expect(session.requestedAPIKeyProvider == nil)
        }
    }

    @Test func tooltipFollowsTheModelThatSelectingTheRowWillUse() throws {
        try withSession { session in
            let defaultNari = ProcessingEngine.nari.information(in: session)
            #expect(defaultNari.modelID == NariTranscriptionModel.qwen3ASRFast.rawValue)
            #expect(defaultNari.price.contains("0.12"))
            session.useNariSTTMode()
            session.nariTranscriptionModel = .qwen3ASR
            #expect(ProcessingEngine.nari.information(in: session).price.contains("0.06"))
            session.nariTranscriptionModel = .qwen3ASRFree
            let retired = ProcessingEngine.nari.information(in: session)
            #expect(!retired.price.contains("US$"))
            session.useAppleDefaultMode()
            #expect(ProcessingEngine.nari.information(in: session).modelID == defaultNari.modelID)

            session.useGeminiMode(.geminiTranscribeLive1)
            session.useAppleDefaultMode()
            let preferred = ProcessingEngine.gemini.information(in: session)
            #expect(preferred.modelID == GeminiTranslationModel.geminiTranscribeLive1.rawValue)
            #expect(preferred.summary.contains("Gemini Transcribe Live 1"))
            #expect(preferred.price.contains("0.0064"))
            #expect(ProcessingEngine.current(for: session) == .apple)
            #expect(session.requestedSettingsCategoryID == nil)
        }
    }

    @Test func tooltipPricesDistinguishStreamingEstimatesPromotionsAndRetiredModels() {
        #expect(ProcessingModeInfo.information(for: .grok).price.contains("0.20"))
        #expect(!ProcessingModeInfo.information(for: .grok).price.contains("0.10"))
        #expect(ProcessingModeInfo.information(for: .azure).price.contains("2026-12-31"))
        #expect(ProcessingModeInfo.information(for: .azure, azureModel: .transcribe2_5).modelID == "MAI-Transcribe-2.5")
        #expect(ProcessingModeInfo.information(for: .hyMT, hyMTModel: .hyMT3_1_8B).modelID == "Hy-MT3-1.8B-Q4_K_M")
        #expect(ProcessingModeInfo.information(for: .hyMT, hyMTModel: .hyMT3_7B).modelID == "Hy-MT3-7B-Q4_K_M")
        #expect(ProcessingModeInfo.information(for: .soniox).modelID == "stt-rt-v6")
        #expect(ProcessingModeInfo.information(for: .soniox).price.contains("0.12"))
        #expect(ProcessingModeInfo.information(for: .mistral).modelID == "voxtral-mini-transcribe-realtime-3-1")
        #expect(ProcessingModeInfo.information(for: .mistral).price.contains("0.008"))
        #expect(ProcessingModeInfo.information(for: .gemini).price.contains("0.0368"))
        for model in [NariTranscriptionModel.qwen3ASRFree, .qwen3ASRFastFree] {
            #expect(!ProcessingModeInfo.information(for: .nari, nariModel: model).price.contains("US$"))
        }
        for engine in ProcessingEngine.allCases {
            let info = ProcessingModeInfo.information(for: engine)
            #expect(info.tooltip.split(separator: "\n").count == 2)
        }
    }

}
