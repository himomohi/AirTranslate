import Foundation
import Testing
@testable import AirTranslate

private actor PreviewTranslationGate {
    private var continuation: CheckedContinuation<String, Never>?
    private var released = false
    private(set) var started = false

    func waitForRelease() async -> String {
        started = true
        if released { return "stale" }
        return await withCheckedContinuation { continuation = $0 }
    }

    func release() {
        released = true
        continuation?.resume(returning: "stale")
        continuation = nil
    }
}

@MainActor
struct GeminiCaptionPreviewTests {
    @Test func waitsForContextBeforeDisplayingAnIncompleteShortPhrase() async throws {
        let vietnamese = try #require(LanguageOption.supported.first(where: { $0.id == "vi-VN" }))
        let preview = GeminiCaptionPreview { text, _, _ in
            text == "Buying sewage" ? "Mua nước thải" : "Mua nhà máy xử lý nước thải"
        }
        defer { preview.reset() }
        preview.receive("Buying sewage", languageCode: "en", source: .english, target: vietnamese)
        try await Task.sleep(for: .milliseconds(400))
        #expect(preview.text.isEmpty)

        preview.receive("Buying sewage treatment plants", languageCode: "en", source: .english, target: vietnamese)
        try await waitUntil { preview.text == "Mua nhà máy xử lý nước thải" }
        #expect(preview.text == "Mua nhà máy xử lý nước thải")
    }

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

    @Test func updatesDuringContinuousSpeechAndKeepsThePreviousReadingUntilReady() async throws {
        let preview = GeminiCaptionPreview { text, _, _ in "Preview: " + text }
        defer { preview.reset() }
        var sentence = "There are many reasons"
        var sawIntermediate = false
        for word in ["why", "people", "come", "to", "this", "city", "and", "visit", "the", "market", "every", "summer", "with", "their", "families"] {
            sentence += " " + word
            preview.receive(sentence, languageCode: "en", source: .english, target: .korean)
            try await Task.sleep(for: .milliseconds(100))
            if !preview.text.isEmpty { sawIntermediate = true }
        }
        #expect(sawIntermediate)
        try await waitUntil { preview.text == "Preview: " + sentence }
        let previousReading = preview.text
        preview.receive(sentence + " and", languageCode: "en", source: .english, target: .korean)
        try await Task.sleep(for: .milliseconds(300))
        #expect(preview.text == previousReading)
    }

    @Test func completedShortPhrasesAndUnpunctuatedPausesStillAppear() async throws {
        let preview = GeminiCaptionPreview { text, _, _ in "Preview: " + text }
        defer { preview.reset() }
        preview.receive("Go!", languageCode: "en", source: .english, target: .korean)
        try await waitUntil { preview.text == "Preview: Go!" }
        #expect(preview.text == "Preview: Go!")

        preview.reset()
        preview.receive("Hi", languageCode: "en", source: .english, target: .korean)
        try await waitUntil { preview.text == "Preview: Hi" }
        #expect(preview.text == "Preview: Hi")
    }

    @Test func unspacedJapaneseDoesNotRequireWhitespace() async throws {
        let japanese = try #require(LanguageOption.supported.first(where: { $0.id == "ja-JP" }))
        let preview = GeminiCaptionPreview { text, _, _ in "Preview: " + text }
        defer { preview.reset() }
        var sentence = "今日は良い天気です"
        var sawIntermediate = false
        for character in "ので友達と一緒に公園に散歩しに行きます" {
            sentence.append(character)
            preview.receive(sentence, languageCode: "ja", source: japanese, target: .english)
            try await Task.sleep(for: .milliseconds(100))
            if !preview.text.isEmpty { sawIntermediate = true }
        }
        #expect(sawIntermediate)
        try await waitUntil { preview.text == "Preview: " + sentence }
        #expect(preview.text == "Preview: " + sentence)
        preview.reset()
        preview.receive("はい。", languageCode: "ja", source: japanese, target: .english)
        try await waitUntil { preview.text == "Preview: はい。" }
        #expect(preview.text == "Preview: はい。")
    }

    @Test func revisedInputCannotPublishAnInFlightTranslation() async throws {
        let gate = PreviewTranslationGate()
        let preview = GeminiCaptionPreview { text, _, _ in
            if text == "Buying sewage treatment plants" { return await gate.waitForRelease() }
            return "Preview: " + text
        }
        defer {
            preview.reset()
            Task { await gate.release() }
        }
        preview.receive("Buying sewage treatment plants", languageCode: "en", source: .english, target: .korean)
        try await waitUntil { await gate.started }
        #expect(await gate.started)
        preview.receive("Building sewage treatment plants", languageCode: "en", source: .english, target: .korean)
        #expect(preview.text.isEmpty)
        await gate.release()
        try await waitUntil { !preview.text.isEmpty }
        #expect(preview.text == "Preview: Building sewage treatment plants")
    }

    @Test func stoppedSessionCannotPublishAnOldTranslation() async throws {
        let gate = PreviewTranslationGate()
        let preview = GeminiCaptionPreview { _, _, _ in await gate.waitForRelease() }
        defer {
            preview.reset()
            Task { await gate.release() }
        }
        preview.receive("Hello world.", languageCode: nil, source: .english, target: .korean)
        try await waitUntil { await gate.started }
        #expect(await gate.started)
        preview.reset()
        await gate.release()
        try await Task.sleep(for: .milliseconds(100))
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

    private func waitUntil(_ condition: () async -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while !(await condition()), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
