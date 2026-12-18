import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct CohereSessionTests {
    @Test func firstLaunchKeepsAppleAsDefaultAndDoesNotDownloadCohere() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        #expect(ProcessingEngine.current(for: session) == .apple)
        #expect(!session.isUsingCohere)
        #expect(!session.isCohereModelInstalled)
        #expect(!session.isCohereModelDownloading)
        #expect(session.cohereTranscribeModel == .transcribe2Nano)
        #expect(session.cohereTranscriptMode == .clean)
        #expect(session.cohereCaptionPacing == .modelDefault)
        #expect(!session.isCohereSourceAutoDetectionEnabled)
        #expect(!fixture.defaults.bool(forKey: "cohereEnabled"))
    }

    @Test func cohereNeedsNoKeyExcludesSpeechPermissionAndBlocksStartUntilInstalled() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        fixture.setKeys(false)
        session.cohereModelAvailabilityForTesting = { _ in false }
        #expect(ProcessingEngine.cohere.credentialProvider == nil)
        #expect(ProcessingEngine.cohere.hasRequiredKey(in: session))
        #expect(ProcessingEngine.cohere.canSelect(in: session))
        #expect(ProcessingEngine.cohere.select(in: session))
        #expect(session.isUsingCohere)
        #expect(ProcessingEngine.current(for: session) == .cohere)
        #expect(!session.isTranscribeOnlyMode)
        #expect(session.isUsingAppleTextTranslation)
        #expect(!session.capturePermissionSteps.contains(.speechRecognition))
        #expect(session.startReadinessAssessment().issue == .cohereModelMissing)
        #expect(session.statusMessage(for: session.startReadinessAssessment()) == CohereCopy.checking)

        #expect(await waitUntil { !session.isCohereModelChecking })
        #expect(session.statusMessage(for: session.startReadinessAssessment()) == CohereCopy.required)
        session.cohereModelAvailabilityForTesting = { _ in true }
        session.refreshCohereModel()
        #expect(await waitUntil { session.startReadinessAssessment().canStart })
        #expect(session.isCohereModelInstalled)
        let lane = try #require(session.makeMeetingMicLane(for: .meeting))
        #expect(lane.isUsingCohere)
        #expect(lane.cohereTranscribeModel == session.cohereTranscribeModel)
        #expect(lane.isCohereModelInstalled && !lane.isCohereModelChecking)
        #expect(lane.startReadinessAssessment().canStart)

        session.useTranscribeOnlyMode()
        #expect(session.isTranscribeOnlyMode)
        #expect(session.startReadinessAssessment().canStart)

        ProcessingEngine.cohere.requestSettings(in: session)
        #expect(session.requestedSettingsCategoryID == "general")
        #expect(session.requestedAPIKeyProvider == nil)
    }

    @Test func failedRecheckDoesNotKeepAStaleReadyModel() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.cohereModelAvailabilityForTesting = { _ in true }
        session.useCohereMode()
        #expect(await waitUntil { !session.isCohereModelChecking && session.isCohereModelInstalled })

        session.cohereModelAvailabilityForTesting = { _ in throw CocoaError(.fileReadCorruptFile) }
        session.refreshCohereModel()
        let state = WorkspaceReadinessSurfaceBuilder.build(session: session, permissionReader: { _ in .allowed })
        #expect(state.checklist.first { $0.id == "engine" }?.detail == CohereCopy.checking)
        #expect(await waitUntil { !session.isCohereModelChecking })
        #expect(!session.isCohereModelInstalled)
        #expect(session.engineReadiness(for: .cohere).issue == .cohereModelMissing)
        #expect(session.cohereModelMessage != nil)

        session.cohereModelAvailabilityForTesting = { _ in true }
        session.refreshCohereModel()
        #expect(await waitUntil { !session.isCohereModelChecking && session.isCohereModelInstalled })
        #expect(session.cohereModelMessage == nil)
    }

    @Test func selectedEngineModelModeAutoDetectAndTranscribeOnlySurviveRelaunch() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        #expect(await waitUntil { !session.isCohereModelChecking })
        session.cohereTranscribeModel = .transcribe2
        session.cohereTranscriptMode = .verbatim
        session.isCohereSourceAutoDetectionEnabled = true
        session.useTranscribeOnlyMode()
        #expect(session.isUsingCohere)
        #expect(session.isTranscribeOnlyMode)

        let restored = fixture.makeSession()
        defer { restored.prepareForTermination() }
        #expect(restored.isUsingCohere)
        #expect(ProcessingEngine.current(for: restored) == .cohere)
        #expect(restored.cohereTranscribeModel == .transcribe2)
        #expect(restored.cohereTranscriptMode == .verbatim)
        #expect(restored.isCohereSourceAutoDetectionEnabled)
        #expect(restored.isTranscribeOnlyMode)
        #expect(!restored.isUsingHyMT)
        #expect(!restored.isUsingAzureMAI)
    }

    @Test func switchingEveryProviderTurnsCohereOffAndReenablingClearsOthers() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        fixture.setKeys(true)
        for engine in ProcessingEngine.allCases where engine != .cohere {
            session.useCohereMode()
            #expect(session.isUsingCohere)
            #expect(engine.select(in: session))
            #expect(ProcessingEngine.current(for: session) == engine)
            #expect(!session.isUsingCohere)
            #expect(!fixture.defaults.bool(forKey: "cohereEnabled"))

            #expect(ProcessingEngine.cohere.select(in: session))
            #expect(ProcessingEngine.current(for: session) == .cohere)
            #expect(!session.isUsingHyMT)
            #expect(!session.isUsingAzureMAI)
            #expect(!session.openAITranscriptionModel.isEnabled)
            #expect(!session.openAITranslationModel.isEnabled)
            #expect(!session.geminiTranslationModel.isEnabled)
            #expect(!session.metaTranscriptionModel.isEnabled)
            #expect(!session.nariTranscriptionModel.isEnabled)
            #expect(!session.grokTranscriptionModel.isEnabled)
            #expect(!session.qwenTranslationModel.isEnabled)
        }
    }

    @Test func captureAndStartingLockCohereSettingsChanges() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.useCohereMode()
        for (running, starting) in [(true, false), (false, true)] {
            session.isRunning = running
            session.isStarting = starting
            session.cohereTranscribeModel = .transcribe2
            session.cohereTranscriptMode = .verbatim
            session.cohereCaptionPacing = .confirmed
            session.isCohereSourceAutoDetectionEnabled = true
            #expect(session.cohereTranscribeModel == .transcribe2Nano)
            #expect(session.cohereTranscriptMode == .clean)
            #expect(session.cohereCaptionPacing == .modelDefault)
            #expect(!session.isCohereSourceAutoDetectionEnabled)
            for engine in ProcessingEngine.allCases {
                #expect(!engine.select(in: session))
            }
        }
    }

    @Test func modelDefaultsAndManualLanguageStaySpecificToCohere() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        let italian = try #require(CohereLanguage.languageOptions.first { $0.id == "it-IT" })
        #expect(session.sourceLanguageChoices == LanguageOption.supported)
        session.useCohereMode()
        #expect(session.sourceLanguageChoices.count == CohereLanguage.allCases.count)
        #expect(Set(session.sourceLanguageChoices.compactMap(CohereLanguage.init(languageOption:))) == Set(CohereLanguage.allCases))
        #expect(CohereCaptionPacing.modelDefault.showsPreviews(for: .transcribe2Nano))
        #expect(!CohereCaptionPacing.modelDefault.showsPreviews(for: .transcribe2))
        #expect(CohereCaptionPacing.fast.showsPreviews(for: .transcribe2))
        #expect(!CohereCaptionPacing.confirmed.showsPreviews(for: .transcribe2Nano))

        session.cohereCaptionPacing = .confirmed
        session.useCohereInputLanguage(italian)
        #expect(!session.canSwapQuickLanguagePair)
        #expect(session.sourceLanguage == italian)
        session.useCohereInputLanguage(nil)
        session.useQuickTargetLanguage(.korean)
        #expect(session.isCohereSourceAutoDetectionEnabled)
        session.useCohereInputLanguage(italian)

        let restored = fixture.makeSession()
        defer { restored.prepareForTermination() }
        #expect(restored.isUsingCohere)
        #expect(!restored.isCohereSourceAutoDetectionEnabled)
        #expect(restored.sourceLanguage == italian)
        #expect(restored.cohereCaptionPacing == .confirmed)
        restored.useTranscribeOnlyMode()
        #expect(restored.targetLanguage == .korean)
        #expect(ProcessingEngine.apple.select(in: restored))
        #expect(restored.sourceLanguage == .english)
        #expect(restored.sourceLanguageChoices == LanguageOption.supported)
    }

    @Test func liveCallbackTranslatesSavesAndDrainsCleanly() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        session.isDubbingEnabled = false
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = .originalAndTranslation
        session.cohereTranslationForTesting = { text in
            "번역: \(text)"
        }

        let (generation, _, _) = session.activateLiveCallbackPipelineForTesting()
        session.deliverCohereTranscriptForTesting("Hello", isFinal: false, generation: generation)
        let preview = try #require(session.lines.last)
        #expect(!preview.isFinal)
        #expect(preview.translatedText.isEmpty)

        session.deliverCohereTranscriptForTesting("Hello world", isFinal: false, generation: generation)
        #expect(session.lines.count == 1)
        #expect(session.lines.last?.id == preview.id)
        #expect(session.lines.last?.sourceText == "Hello world")
        #expect(session.lines.last?.translatedText.isEmpty == true)

        session.deliverCohereTranscriptForTesting("Hello world.", generation: generation)
        #expect(await waitUntil { session.lines.last?.translatedText == "번역: Hello world." })
        #expect(session.lines.count == 1)
        #expect(session.lines.last?.id == preview.id)
        #expect(session.lines.last?.isFinal == true)
        session.finishCoherePipelineForTesting()
        #expect(!session.isRunning)
        session.prepareForTermination()

        let files = try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
        #expect(files.filter { $0.pathExtension == "txt" }.count == 2)
        let original = try #require(files.first { $0.lastPathComponent.contains("original") })
        let translation = try #require(files.first { $0.lastPathComponent.contains("translation") })
        #expect(try String(contentsOf: original, encoding: .utf8) == "Hello world.")
        #expect(try String(contentsOf: translation, encoding: .utf8) == "번역: Hello world.")
    }

    @Test func previewRequiresConsistentWordsAndManualLanguage() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.useCohereMode()
        #expect(!session.coherePreviewTranslationEnabled)
        session.coherePreviewTranslationEnabled = true
        #expect(fixture.makeSession().coherePreviewTranslationEnabled)
        #expect(session.supportsCoherePreviewTranslation)
        session.isCohereSourceAutoDetectionEnabled = true
        #expect(!session.supportsCoherePreviewTranslation)
        session.isCohereSourceAutoDetectionEnabled = false
        session.cohereCaptionPacing = .confirmed
        #expect(!session.supportsCoherePreviewTranslation)
        session.isStarting = true
        session.coherePreviewTranslationEnabled = false
        #expect(session.coherePreviewTranslationEnabled)
        session.isStarting = false

        func stable(_ old: String, _ new: String) -> String? {
            CohereTranslationPreview.stablePrefix(previous: old, current: new, language: .english)
        }
        #expect(stable("We are go", "We are going home") == nil)
        #expect(stable("Welcome to the book", "Welcome to the bookstore") == "Welcome to the")
        #expect(stable("Ready to go", "Ready to go now") == "Ready to go")
        #expect(stable("I came here", "Today I came here") == nil)
        let japanese = try #require(LanguageOption.supported.first { $0.id == "ja-JP" })
        #expect(CohereTranslationPreview.stablePrefix(
            previous: "本日は晴れ", current: "本日は晴れです", language: japanese
        ) == "本日は晴れ")
    }

    @Test func stableTranslationIsProvisionalAndOnlyFinalTextIsSaved() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        session.coherePreviewTranslationEnabled = true
        session.isDubbingEnabled = false
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = .originalAndTranslation
        var calls: [String] = []
        session.cohereTranslationForTesting = { text in
            calls.append(text)
            return text == "Ready to go" ? "출발 준비" : "지금 출발할 준비가 됐어요."
        }
        let generation = session.activateLiveCallbackPipelineForTesting().generation
        session.setFloatingCaptionPresentationActive(true)
        session.deliverCohereTranscriptForTesting("Ready to go", isFinal: false, generation: generation)
        #expect(session.lines.last?.translatedText == "")
        session.deliverCohereTranscriptForTesting("Ready to go now", isFinal: false, generation: generation)
        #expect(await waitUntil { session.lines.last?.isTranslationPreview == true })
        let preview = try #require(session.lines.last)
        #expect(!preview.isFinal && preview.translatedSourceText.isEmpty)
        #expect(preview.translatedText == "출발 준비")
        #expect(session.floatingTranslationText == "출발 준비")
        session.deliverCohereTranscriptForTesting("Ready to go now please", isFinal: false, generation: generation)
        #expect(session.lines.last?.translatedText == "출발 준비")
        #expect(calls == ["Ready to go"])
        session.deliverCohereTranscriptForTesting("Ready to go now.", generation: generation)
        #expect(await waitUntil { session.lines.last?.translatedText == "지금 출발할 준비가 됐어요." })
        #expect(session.lines.count == 1 && session.lines.last?.id == preview.id)
        #expect(session.lines.last?.isTranslationPreview == false)
        #expect(calls == ["Ready to go", "Ready to go now."])
        session.finishCoherePipelineForTesting()
        session.prepareForTermination()
        let files = try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
        let saved = try files.filter { $0.pathExtension == "txt" }.map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(Set(saved) == ["Ready to go now.", "지금 출발할 준비가 됐어요."])
    }

    @Test func delayedPreviewNeverBlocksOrReplacesTheFinalTranslation() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        session.coherePreviewTranslationEnabled = true
        session.isDubbingEnabled = false
        var pending: CheckedContinuation<String, Never>?
        session.cohereTranslationForTesting = { text in
            if text == "This is the first" { return await withCheckedContinuation { pending = $0 } }
            return "확정 번역"
        }
        let generation = session.activateLiveCallbackPipelineForTesting().generation
        session.deliverCohereTranscriptForTesting("This is the first", isFinal: false, generation: generation)
        session.deliverCohereTranscriptForTesting("This is the first part", isFinal: false, generation: generation)
        #expect(await waitUntil { pending != nil })
        session.deliverCohereTranscriptForTesting("This is the first section.", generation: generation)
        #expect(await waitUntil { session.lines.last?.translatedText == "확정 번역" })
        pending?.resume(returning: "늦은 임시 번역")
        await Task.yield()
        await Task.yield()
        #expect(session.lines.last?.translatedText == "확정 번역")
        #expect(session.lines.last?.isFinal == true)
        session.finishCoherePipelineForTesting()
    }

    @Test func inconsistentPreviewAndEmptyFinalClearTemporaryTranslation() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useCohereMode()
        session.coherePreviewTranslationEnabled = true
        session.cohereTranslationForTesting = { _ in "미리보기" }
        let generation = session.activateLiveCallbackPipelineForTesting().generation
        session.setFloatingCaptionPresentationActive(true)
        session.deliverCohereTranscriptForTesting("Change the date", isFinal: false, generation: generation)
        session.deliverCohereTranscriptForTesting("Change the date", isFinal: false, generation: generation)
        #expect(await waitUntil { session.floatingTranslationText == "미리보기" })
        session.deliverCohereTranscriptForTesting("Cancel the trip", isFinal: false, generation: generation)
        #expect(session.lines.last?.translatedText == "")
        #expect(session.floatingTranslationText.isEmpty)
        session.deliverCohereTranscriptForTesting("", generation: generation)
        #expect(session.lines.isEmpty && session.floatingTranslationText.isEmpty)
        session.finishCoherePipelineForTesting()
    }

    @Test func emptyFinalRemovesUnconfirmedPreview() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.useCohereMode()
        let (generation, _, _) = session.activateLiveCallbackPipelineForTesting()
        session.deliverCohereTranscriptForTesting("Confirmed.", generation: generation)
        session.deliverCohereTranscriptForTesting("Unconfirmed", isFinal: false, generation: generation)
        #expect(session.lines.count == 2)

        session.deliverCohereTranscriptForTesting("", generation: generation)
        #expect(session.lines.map(\.sourceText) == ["Confirmed."])
    }

    @Test func autoDetectIdentifiesLanguageForTranslation() {
        #expect(TranslationSessionStore.detectLanguageOption(for: "Hello, thank you for joining the meeting today.") == .english)
        #expect(TranslationSessionStore.detectLanguageOption(for: "안녕하세요. 오늘 회의에 참석해 주셔서 감사합니다.") == .korean)
        let italian = "Buongiorno, grazie a tutti per aver partecipato alla riunione di oggi."
        #expect(TranslationSessionStore.detectLanguageOption(for: italian) == nil)
        #expect(TranslationSessionStore.detectLanguageOption(for: italian, candidates: CohereLanguage.languageOptions)?.id == "it-IT")
    }

    @Test func repeatedRefreshAndModelSelectionCannotInterruptAnActiveCheck() async throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        var pendingCheck: CheckedContinuation<Bool, Never>?
        var checks = 0
        session.cohereModelAvailabilityForTesting = { _ in
            checks += 1
            guard checks == 1 else { return false }
            return await withCheckedContinuation { pendingCheck = $0 }
        }

        session.refreshCohereModel()
        let firstCheck = try #require(await waitUntil { pendingCheck != nil } ? pendingCheck : nil)
        session.refreshCohereModel()
        session.cancelCohereModelDownload()
        session.cohereTranscribeModel = .transcribe2
        #expect(session.cohereTranscribeModel == .transcribe2Nano)
        #expect(session.isCohereModelChecking)
        firstCheck.resume(returning: true)

        #expect(await waitUntil { !session.isCohereModelChecking })
        #expect(checks == 1)
        #expect(session.isCohereModelInstalled)
    }

    @Test func terminationStopsCohereAndRejectsLateCaptions() throws {
        let fixture = try CohereSessionFixture()
        defer { fixture.cleanup() }
        let session = fixture.session
        session.useCohereMode()
        session.useTranscribeOnlyMode()
        session.isTranscriptPersistenceEnabled = true
        let (generation, _, _) = session.activateLiveCallbackPipelineForTesting()
        session.deliverCohereTranscriptForTesting("Keep the confirmed words.", generation: generation)
        session.deliverCohereTranscriptForTesting("Discard the preview", isFinal: false, generation: generation)

        session.prepareForTermination()
        session.deliverCohereTranscriptForTesting("Ignore a late callback.", generation: generation)
        session.prepareForTermination()

        #expect(!session.isRunning)
        #expect(session.lines.count == 1)
        #expect(session.lines.last?.sourceText == "Keep the confirmed words.")
        let files = try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "txt" }
        #expect(files.count == 1)
        let original = try #require(files.first)
        #expect(try String(contentsOf: original, encoding: .utf8) == "Keep the confirmed words.")
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
        return condition()
    }
}

@MainActor
private final class CohereSessionFixture {
    let name = "CohereSessionTests.\(UUID().uuidString)"
    let defaults: UserDefaults
    let directory: URL
    lazy var session = makeSession()

    init() throws {
        defaults = try #require(UserDefaults(suiteName: name))
        directory = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func makeSession() -> TranslationSessionStore {
        TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in
                [
                    IntelligenceModel.appleOnDevice.id: ModelAvailability(state: .installed, detail: "Installed")
                ]
            },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
    }

    func setKeys(_ enabled: Bool) {
        session.hasOpenAIAPIKey = enabled
        session.hasGeminiAPIKey = enabled
        session.hasMetaAPIKey = enabled
        session.hasAzureSpeechAPIKey = enabled
        session.hasNariAPIKey = enabled
        session.hasGrokAPIKey = enabled
        session.hasQwenAPIKey = enabled
    }

    func cleanup() {
        session.stop()
        session.prepareForTermination()
        session.isRunning = false
        session.isStarting = false
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: directory)
    }
}
