import Foundation
import Testing
@testable import AirTranslate

@MainActor
struct GeminiCaptionPreviewTests {
    @Test func catchesUpWithoutWaitingForAudioOrAnInputPause() async throws {
        let preview = GeminiCaptionPreview { text, _, _ in "Preview: " + text }
        defer { preview.reset() }
        let prefix = "Then later, I listened to his speech. "
        let sentence = "I never met Dr. Teller again, but in 1988"
        for suffix in ["I never", "I never met", sentence] {
            preview.receive(prefix + suffix, languageCode: "en-US", source: .english, target: .korean)
            try await Task.sleep(for: .milliseconds(50))
        }
        for _ in 0..<100 where preview.text != "Preview: " + sentence {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(preview.text == "Preview: " + sentence)
        preview.receive("안녕하세요", languageCode: "ko", source: .english, target: .korean)
        #expect(preview.text.isEmpty)
    }

    @Test func stoppedSessionCannotPublishAnOldTranslation() async throws {
        let preview = GeminiCaptionPreview { _, _, _ in
            try? await Task.sleep(for: .milliseconds(250))
            return "stale"
        }
        preview.receive("Hello world", languageCode: nil, source: .english, target: .korean)
        try await Task.sleep(for: .milliseconds(300))
        preview.reset()
        try await Task.sleep(for: .milliseconds(300))
        #expect(preview.text.isEmpty)
    }

    @Test func previewPreferencePersistsWithoutChangingVoiceSettings() throws {
        let name = "GeminiPreview.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        #expect(session.geminiCaptionPreviewEnabled)
        let voice = session.isDubbingEnabled
        session.geminiCaptionPreviewEnabled = false
        #expect(session.isDubbingEnabled == voice)
        let restored = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        #expect(!restored.geminiCaptionPreviewEnabled)
    }

    @Test func shortJitterDoesNotSpeedUpSpeechAndLargeBacklogsStayIntelligible() {
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.2) == 1)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.75) == 1.1)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 3) == 1.25)
    }
}
