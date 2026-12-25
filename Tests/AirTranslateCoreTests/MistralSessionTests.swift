import Foundation
import Security
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct MistralSessionTests {
    private func withSession(
        _ body: @MainActor (TranslationSessionStore, UserDefaults, URL) async throws -> Void
    ) async throws {
        let name = "MistralSessionTests.\(UUID().uuidString)"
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
            session.finishMistralPipelineForTesting()
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try await body(session, defaults, directory)
    }

    @Test func mutualExclusionClearsMistralAndMistralClearsEveryOtherEngine() async throws {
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

            for engine in ProcessingEngine.allCases where engine != .mistral {
                session.useMistralMode()
                #expect(session.isUsingMistralSTT)
                #expect(ProcessingEngine.current(for: session) == .mistral)
                #expect(engine.select(in: session))
                #expect(!session.isUsingMistralSTT)
                #expect(ProcessingEngine.current(for: session) == engine)

                #expect(ProcessingEngine.mistral.select(in: session))
                #expect(session.isUsingMistralSTT)
                #expect(!session.isUsingHyMT)
                #expect(!session.isUsingCohere)
                #expect(!session.qwenTranslationModel.isEnabled)
                #expect(!session.sonioxTranslationModel.isEnabled)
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

    @Test func selectionAndAutoDetectPersistAndReadinessChecksKey() async throws {
        try await withSession { session, defaults, directory in
            session.sourceLanguage = .english
            session.targetLanguage = .korean
            session.useMistralMode()
            session.isMistralSourceAutoDetectionEnabled = false
            #expect(session.startReadinessAssessment().issue == .mistralAPIKeyMissing)
            session.hasMistralAPIKey = true
            #expect(session.startReadinessAssessment().canStart)

            let restored = TranslationSessionStore(
                modelAvailabilityProvider: { _, _ in [:] },
                settingsDefaults: defaults,
                transcriptsDirectoryURL: directory
            )
            defer { restored.prepareForTermination() }
            #expect(restored.isUsingMistralSTT)
            #expect(restored.mistralTranscriptionModel == .voxtralMiniRealtime31)
            #expect(!restored.isMistralSourceAutoDetectionEnabled)
            #expect(restored.isTranscribeOnlyMode)
        }
    }

    @Test func saveAndRemoveAPIKeyUpdatesStateViaKeychainStore() async throws {
        let backend = MistralStubKeychain()
        MistralAPIKeyStore.cache.resetForTesting(operations: backend.operations())
        defer { MistralAPIKeyStore.resetCacheForTesting() }

        try await withSession { session, _, _ in
            try session.saveMistralAPIKey("  mistral-test-key  ")
            #expect(session.hasMistralAPIKey)
            #expect(backend.storedValue == "mistral-test-key")
            try session.removeMistralAPIKey()
            #expect(!session.hasMistralAPIKey)
            #expect(backend.storedValue == nil)
        }
    }

    @Test func finalTranscriptRoutesIntoTranslationPipelineAndPersistsBothTexts() async throws {
        try await withSession { session, _, directory in
            session.sourceLanguage = .english
            session.targetLanguage = .korean
            session.useMistralMode()
            session.useTranslationMode()
            session.isDubbingEnabled = false
            session.isTranscriptPersistenceEnabled = true
            session.savedTranscriptContentMode = .originalAndTranslation
            session.mistralTranslationForTesting = { text in
                text == "Hello." ? "안녕하세요." : text
            }

            let generation = session.activateLiveCallbackPipelineForTesting().generation
            session.deliverMistralTranscriptForTesting(
                .init(itemID: "m1", text: "Hel", isFinal: false, languageCode: "en", revision: 1),
                generation: generation
            )
            #expect(session.lines.count == 1)
            #expect(!session.lines[0].isFinal)

            session.deliverMistralTranscriptForTesting(
                .init(itemID: "m1", text: "Hello.", isFinal: true, languageCode: "en", revision: 2),
                generation: generation
            )
            #expect(await waitUntil { session.lines.last?.translatedText == "안녕하세요." })
            #expect(session.lines.count == 1)
            #expect(session.lines[0].sourceText == "Hello.")
            #expect(session.lines[0].isFinal)

            session.finishMistralPipelineForTesting()
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            let original = try #require(files.first { $0.lastPathComponent.contains("original") })
            let translated = try #require(files.first { $0.lastPathComponent.contains("translation") })
            #expect(try String(contentsOf: original, encoding: .utf8) == "Hello.")
            #expect(try String(contentsOf: translated, encoding: .utf8) == "안녕하세요.")
        }
    }

    @Test func duplicatePartialSkipsRedrawButIdenticalFinalStillCommits() async throws {
        try await withSession { session, _, _ in
            session.useMistralMode()
            let generation = session.activateLiveCallbackPipelineForTesting().generation
            for revision in 1...2 {
                session.deliverMistralTranscriptForTesting(
                    .init(itemID: "same", text: "  가  나\n", isFinal: false, languageCode: "ko", revision: revision),
                    generation: generation
                )
            }
            let partial = try #require(session.lines.first)
            #expect(partial.revision == 1)
            #expect(partial.sourceText == "가  나")
            session.deliverMistralTranscriptForTesting(
                .init(itemID: "same", text: "가  나", isFinal: true, languageCode: "ko", revision: nil),
                generation: generation
            )
            #expect(session.lines.count == 1)
            #expect(session.lines.first?.id == partial.id)
            #expect(session.lines.first?.isFinal == true)
        }
    }

    @Test func languageCorrectionIsNotDeduplicatedAndEmptyFinalRemovesTheHypothesis() async throws {
        try await withSession { session, _, _ in
            session.useMistralMode()
            session.isMistralSourceAutoDetectionEnabled = true
            let generation = session.activateLiveCallbackPipelineForTesting().generation
            for (index, code) in ["en", "ko"].enumerated() {
                session.deliverMistralTranscriptForTesting(
                    .init(itemID: "change", text: "42", isFinal: false, languageCode: code, revision: index + 1),
                    generation: generation
                )
            }
            #expect(session.lines.count == 1)
            #expect(session.lines.first?.revision == 2)
            session.deliverMistralTranscriptForTesting(
                .init(itemID: "change", text: " \n", isFinal: true, languageCode: "ko", revision: nil),
                generation: generation
            )
            session.deliverMistralTranscriptForTesting(
                .init(itemID: "change", text: "late", isFinal: false, languageCode: "en", revision: 3),
                generation: generation
            )
            #expect(session.lines.isEmpty)
        }
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }
}

private final class MistralStubKeychain: @unchecked Sendable {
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
