import Foundation
import Security
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct SonioxSessionTests {
    private func withSession(
        _ body: @MainActor (TranslationSessionStore, UserDefaults, URL) async throws -> Void
    ) async throws {
        let name = "SonioxSessionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.hasOpenAIAPIKey = false
        session.hasGeminiAPIKey = false
        session.hasMetaAPIKey = false
        session.hasAzureSpeechAPIKey = false
        session.hasNariAPIKey = false
        session.hasGrokAPIKey = false
        session.hasSonioxAPIKey = false
        session.hasMistralAPIKey = false
        session.hasQwenAPIKey = false
        defer {
            session.finishSonioxPipelineForTesting()
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try await body(session, defaults, directory)
    }

    @Test func mutualExclusionClearsSonioxAndSonioxClearsEveryOtherEngine() async throws {
        try await withSession { session, _, _ in
            session.hasOpenAIAPIKey = true
            session.hasGeminiAPIKey = true
            session.hasMetaAPIKey = true
            session.hasAzureSpeechAPIKey = true
            session.hasNariAPIKey = true
            session.hasGrokAPIKey = true
            session.hasSonioxAPIKey = true
            session.hasMistralAPIKey = true
            session.hasQwenAPIKey = true

            for engine in ProcessingEngine.allCases where engine != .soniox {
                session.useSonioxMode()
                #expect(session.isUsingSoniox)
                #expect(ProcessingEngine.current(for: session) == .soniox)
                #expect(engine.select(in: session))
                #expect(!session.isUsingSoniox)
                #expect(ProcessingEngine.current(for: session) == engine)

                #expect(ProcessingEngine.soniox.select(in: session))
                #expect(session.isUsingSoniox)
                #expect(!session.isUsingHyMT)
                #expect(!session.isUsingCohere)
                #expect(!session.qwenTranslationModel.isEnabled)
                #expect(!session.mistralTranscriptionModel.isEnabled)
                #expect(!session.grokTranscriptionModel.isEnabled)
                #expect(!session.nariTranscriptionModel.isEnabled)
                #expect(!session.isUsingAzureMAI)
                #expect(!session.openAITranscriptionModel.isEnabled)
                #expect(!session.openAITranslationModel.isEnabled)
                #expect(!session.geminiTranslationModel.isEnabled)
                #expect(!session.metaTranscriptionModel.isEnabled)
            }
        }
    }

    @Test func selectionAndAutoDetectPersistAndReadinessChecksKeyAndLanguages() async throws {
        try await withSession { session, defaults, directory in
            session.sourceLanguage = .english
            session.targetLanguage = .korean
            session.useSonioxMode()
            session.isSonioxSourceAutoDetectionEnabled = false
            #expect(session.startReadinessAssessment().issue == .sonioxAPIKeyMissing)
            session.hasSonioxAPIKey = true
            #expect(session.startReadinessAssessment().canStart)

            let restored = TranslationSessionStore(
                modelAvailabilityProvider: { _, _ in [:] },
                settingsDefaults: defaults,
                transcriptsDirectoryURL: directory
            )
            defer { restored.prepareForTermination() }
            #expect(restored.isUsingSoniox)
            #expect(restored.sonioxTranslationModel == .sttRTV6)
            #expect(!restored.isSonioxSourceAutoDetectionEnabled)
            #expect(restored.sourceLanguage == .english)
            #expect(restored.targetLanguage == .korean)
        }
    }

    @Test func switchingFromTranscribeOnlyEngineToSonioxRestoresDirectTranslationMode() async throws {
        try await withSession { session, _, _ in
            session.hasMistralAPIKey = true
            session.hasSonioxAPIKey = true
            session.sourceLanguage = .english
            session.targetLanguage = .korean
            session.useMistralMode()
            #expect(session.isTranscribeOnlyMode)
            #expect(session.selectedModel == .appleSpeechOnly)

            session.useSonioxMode()
            #expect(session.isUsingSoniox)
            #expect(session.selectedModel == .appleSystem)
            #expect(!session.isTranscribeOnlyMode)
            #expect(session.isUsingProviderRealtimeTranslation)
        }
    }

    @Test func saveAndRemoveAPIKeyUpdatesStateViaKeychainStore() async throws {
        let backend = SonioxStubKeychain()
        SonioxAPIKeyStore.resetCacheForTesting(operations: backend.operations())
        defer { SonioxAPIKeyStore.resetCacheForTesting() }

        try await withSession { session, _, _ in
            try session.saveSonioxAPIKey("  soniox-test-key  ")
            #expect(session.hasSonioxAPIKey)
            #expect(backend.storedValue == "soniox-test-key")
            try session.removeSonioxAPIKey()
            #expect(!session.hasSonioxAPIKey)
            #expect(backend.storedValue == nil)
        }
    }

    @Test func directTranslationRoutesSourceAndTranslationCaptionsAndSkipsAppleTranslation() async throws {
        let probe = SonioxAppleTranslationProbe()
        let name = "SonioxSessionTests.Routing.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let appleService = AppleTranslationService { text, _ in
            await probe.record(text)
            return "Apple should not run"
        }
        let session = TranslationSessionStore(
            appleTranslationService: appleService,
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            session.finishSonioxPipelineForTesting()
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.useSonioxMode()
        session.isDubbingEnabled = false
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = .originalAndTranslation
        #expect(!session.isUsingAppleTextTranslation)
        #expect(session.isUsingProviderRealtimeTranslation)

        let generation = session.activateLiveCallbackPipelineForTesting().generation
        session.deliverSonioxTranscriptForTesting(
            .init(itemID: "1", stream: .source, text: "Hello", isFinal: false, languageCode: "en", revision: 1),
            generation: generation
        )
        #expect(session.lines.count == 1)
        #expect(session.lines[0].sourceText == "Hello")
        #expect(!session.lines[0].isFinal)

        session.deliverSonioxTranscriptForTesting(
            .init(itemID: "1", stream: .source, text: "Hello world.", isFinal: true, languageCode: "en", revision: 2),
            generation: generation
        )
        session.deliverSonioxTranscriptForTesting(
            .init(itemID: "1", stream: .translation, text: "안녕하세요.", isFinal: true, languageCode: "ko", revision: 1),
            generation: generation
        )
        #expect(session.lines.count == 1)
        #expect(session.lines[0].sourceText == "Hello world.")
        #expect(session.lines[0].translatedText == "안녕하세요.")
        #expect(session.lines[0].isFinal)
        #expect(await probe.count == 0)

        session.finishSonioxPipelineForTesting()
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let original = try #require(files.first { $0.lastPathComponent.contains("original") })
        let translated = try #require(files.first { $0.lastPathComponent.contains("translation") })
        #expect(try String(contentsOf: original, encoding: .utf8) == "Hello world.")
        #expect(try String(contentsOf: translated, encoding: .utf8) == "안녕하세요.")
    }
}

private final class SonioxStubKeychain: @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?

    var storedValue: String? {
        lock.withLock { data.flatMap { String(data: $0, encoding: .utf8) } }
    }

    func operations() -> APIKeyStoreCache.KeychainOperations {
        APIKeyStoreCache.KeychainOperations(
            copyMatching: { query, result in
                self.lock.withLock {
                    guard let data = self.data else { return errSecItemNotFound }
                    let dict = query as NSDictionary
                    if (dict[kSecReturnData as String] as? Bool) == true {
                        result?.pointee = data as CFData
                    } else if (dict[kSecReturnAttributes as String] as? Bool) == true {
                        result?.pointee = [:] as CFDictionary
                    }
                    return errSecSuccess
                }
            },
            add: { query, _ in
                self.lock.withLock {
                    guard self.data == nil else { return errSecDuplicateItem }
                    self.data = (query as NSDictionary)[kSecValueData as String] as? Data
                    return errSecSuccess
                }
            },
            update: { _, attributes in
                self.lock.withLock {
                    guard self.data != nil else { return errSecItemNotFound }
                    self.data = (attributes as NSDictionary)[kSecValueData as String] as? Data
                    return errSecSuccess
                }
            },
            delete: { _ in
                self.lock.withLock {
                    guard self.data != nil else { return errSecItemNotFound }
                    self.data = nil
                    return errSecSuccess
                }
            }
        )
    }
}

private actor SonioxAppleTranslationProbe {
    private(set) var count = 0
    func record(_ text: String) { count += 1 }
}
