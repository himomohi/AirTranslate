import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct ProviderSwitchCascadeTests {
    private func withSession(_ body: (TranslationSessionStore) throws -> Void) throws {
        let name = "ProviderSwitchCascadeTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try body(session)
    }

    private func assertSingleCascade(
        _ session: TranslationSessionStore,
        label: String,
        action: () -> Void
    ) {
        let persistsBefore = session.settingsPersistCountForTesting
        let refreshesBefore = session.modelAvailabilityRefreshCountForTesting
        action()
        let persistsDelta = session.settingsPersistCountForTesting - persistsBefore
        let refreshesDelta = session.modelAvailabilityRefreshCountForTesting - refreshesBefore
        #expect(persistsDelta <= 1, "\(label): expected <= 1 settings persist, got \(persistsDelta)")
        #expect(refreshesDelta <= 1, "\(label): expected <= 1 availability refresh, got \(refreshesDelta)")
    }

    private func assertNoOpCascade(
        _ session: TranslationSessionStore,
        label: String,
        action: () -> Void
    ) {
        let persistsBefore = session.settingsPersistCountForTesting
        let refreshesBefore = session.modelAvailabilityRefreshCountForTesting
        action()
        let persistsDelta = session.settingsPersistCountForTesting - persistsBefore
        let refreshesDelta = session.modelAvailabilityRefreshCountForTesting - refreshesBefore
        #expect(persistsDelta == 0, "\(label): expected 0 settings persists, got \(persistsDelta)")
        #expect(refreshesDelta == 0, "\(label): expected 0 availability refreshes, got \(refreshesDelta)")
    }

    @Test func switchingAcrossAllProvidersTriggersAtMostOnePersistAndRefresh() throws {
        try withSession { session in
            let transitions: [(String, () -> Void)] = [
                ("Apple -> OpenAI Translate", { session.useGPTRealtimeMode(model: .gptRealtimeTranslate) }),
                ("OpenAI Translate -> OpenAI Live Transcribe", { session.useGPTTranscriptionMode(model: .gptLiveTranscribe) }),
                ("OpenAI Live Transcribe -> OpenAI gpt-transcribe", { session.useGPTTranscriptionMode(model: .gptTranscribe) }),
                ("OpenAI -> Gemini Translate", { session.useGeminiMode(.gemini4LiveTranslate) }),
                ("Gemini -> Cohere", { session.useCohereMode() }),
                ("Cohere -> HyMT", { session.useHyMTMode() }),
                ("HyMT -> Soniox", { session.useSonioxMode() }),
                ("Soniox -> Mistral", { session.useMistralMode() }),
                ("Mistral -> Grok", { session.useGrokSTTMode() }),
                ("Grok -> Nari", { session.useNariSTTMode() }),
                ("Nari -> Qwen", { session.useQwenTranslationMode() }),
                ("Qwen -> Azure MAI", { session.useAzureMAIMode() }),
                ("Azure MAI -> Meta", { session.useMetaScribeMode() }),
                ("Meta -> Apple Default", { session.useAppleDefaultMode() }),
            ]

            for (label, action) in transitions {
                assertSingleCascade(session, label: label, action: action)
            }

            // Re-selecting the already-active provider performs zero writes/refreshes.
            assertNoOpCascade(session, label: "Apple -> Apple (reselect)") {
                session.useAppleDefaultMode()
            }
            assertSingleCascade(session, label: "Apple -> Mistral (first)") {
                session.mistralTranscriptionModel = .voxtralMiniRealtime31
            }
            assertNoOpCascade(session, label: "Mistral -> Mistral (reselect)") {
                session.mistralTranscriptionModel = .voxtralMiniRealtime31
            }
            assertSingleCascade(session, label: "Mistral -> Soniox (direct property)") {
                session.sonioxTranslationModel = .sttRTV6
            }
            assertNoOpCascade(session, label: "Soniox -> Soniox (reselect)") {
                session.sonioxTranslationModel = .sttRTV6
            }
        }
    }
}
