import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct ScreenTextGeminiOptInTests {
    @Test(arguments: [
        "Dr. Merle: I'm so excited. So nervous. I brought some amphetamines, but I don't even need them.",
        "Dr. Merle: Okay. this is now a stealth operation. Ooh. that's hard on the knees..."
    ])
    func appleTranslatesAndSpeaksTheWholeCaptionAfterItsLastWordSettles(_ caption: String) async throws {
        let fixture = try ScreenTextFixture { text, _ in "Translated " + text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.beginScreenTextReadingForTesting()
        var tracker = ScreenTextTracker()
        let start = ContinuousClock.now
        for ms in [0, 100, 200] {
            for (words, end) in tracker.ingest([caption], now: start + .milliseconds(ms)) {
                await session.handleScreenTextForTesting(words, endsUnit: end)
            }
            if ms == 100 { #expect(session.lines.isEmpty) }
        }
        #expect(session.lines.map(\.sourceText) == [caption])
        #expect(fixture.spoken.map(\.text) == ["Translated " + caption])
    }

    @Test func firstRunWithGeminiKeyUsesAppleTranslationAndSendsNothingToGemini() async throws {
        let recorder = TranslationRecorder()
        let fixture = try ScreenTextFixture { text, _ in
            await recorder.record(text)
            return "번역: " + text
        }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.hasGeminiAPIKey = true

        #expect(fixture.defaults.object(forKey: "screenTextUsesGeminiLive") == nil)
        #expect(!session.screenTextUsesGeminiLive)
        #expect(!session.screenTextReadsThroughGeminiLive)
        session.screenTextAppleVoiceID = "local-korean"
        session.speechSynthesisModel = .gemini38Flash

        session.beginScreenTextReadingForTesting()
        await session.handleScreenTextForTesting("Hello there.", endsUnit: true)

        #expect(!session.isScreenTextUsingGeminiLiveForTesting)
        #expect(await recorder.texts == ["Hello there."])
        #expect(fixture.spoken.map { $0.text } == ["번역: Hello there."])
        #expect(fixture.spoken.first?.language == .korean)
        #expect(fixture.spoken.first?.voiceID == "local-korean")
        #expect(session.lines.last?.translatedText == "번역: Hello there.")
        session.stopScreenTextReading()
    }

    @Test func screenTranslationsRemainReplayableAfterReturningToTranscription() async throws {
        let fixture = try ScreenTextFixture { _, _ in "안녕하세요" }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.useTranscribeOnlyMode()
        #expect(!session.shouldShowTranslationPane)
        session.beginScreenTextReadingForTesting()
        await session.handleScreenTextForTesting("Hello.", endsUnit: true)
        session.stopScreenTextReading()
        #expect(session.shouldShowTranslationPane)
        #expect(session.lines.last?.replayText(isRunning: false) == "안녕하세요")
        session.clearVisibleTranscript()
        #expect(!session.shouldShowTranslationPane)
    }

    @Test func optingOutStopsTheActiveInterpreterImmediately() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.hasGeminiAPIKey = true
        session.screenTextUsesGeminiLive = true
        session.beginScreenTextReadingForTesting()
        #expect(session.isScreenTextUsingGeminiLiveForTesting)
        session.screenTextUsesGeminiLive = false
        #expect(!session.isReadingScreenText)
        #expect(!session.isScreenTextUsingGeminiLiveForTesting)
    }

    @Test func losingGeminiKeyClosesInterpreterAndRejectsFurtherScreenText() async throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.hasGeminiAPIKey = true
        session.screenTextUsesGeminiLive = true
        session.beginScreenTextReadingForTesting()
        try #require(session.isScreenTextUsingGeminiLiveForTesting)
        session.hasGeminiAPIKey = false
        try #require(!session.isScreenTextUsingGeminiLiveForTesting)
        #expect(!session.isReadingScreenText)
        await session.handleScreenTextForTesting("New text", endsUnit: true)
        #expect(session.lines.isEmpty)
    }

    @Test(arguments: SavedTranscriptContentMode.allCases)
    func automaticSaveUsesSelectedContentOnceEvenAtTermination(mode: SavedTranscriptContentMode) async throws {
        let fixture = try ScreenTextFixture { _, _ in "Translation" }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = mode
        session.beginScreenTextReadingForTesting()
        await session.handleScreenTextForTesting("Private original", endsUnit: true)
        session.stopScreenTextReading()
        session.prepareForTermination()
        let files = try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
        let texts = try files.map { try String(contentsOf: $0, encoding: .utf8) }
        switch mode {
        case .original: #expect(texts == ["Private original"])
        case .translation:
            #expect(texts == ["Translation"])
            #expect(!files.contains { $0.lastPathComponent.contains("Private") })
        case .originalAndTranslation: #expect(texts.sorted() == ["Private original", "Translation"])
        }
    }

    @Test(arguments: [true, false])
    func failedScreenSaveRetainsContentAcrossClearAndRetriesOnStopOrQuit(quit: Bool) async throws {
        let fixture = try ScreenTextFixture { _, _ in "Translation" }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.savedTranscriptContentMode = .translation
        session.isTranscriptPersistenceEnabled = true
        session.beginScreenTextReadingForTesting()
        await session.handleScreenTextForTesting("Private original", endsUnit: true)
        let manager = FileManager.default
        try manager.removeItem(at: fixture.directory)
        try Data().write(to: fixture.directory)
        session.stopScreenTextReading()
        session.clearVisibleTranscript()
        session.savedTranscriptContentMode = .originalAndTranslation
        try manager.removeItem(at: fixture.directory)
        if quit { session.prepareForTermination() } else { session.stopScreenTextReading() }
        session.stopScreenTextReading()
        let files = try manager.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil)
        #expect(files.count == 1)
        let saved = try #require(files.first)
        #expect(!saved.lastPathComponent.contains("Private"))
        #expect(try String(contentsOf: saved, encoding: .utf8) == "Translation")
    }

    @Test func secondFileConflictRollsBackOnlyThisExportsFirstFile() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let collision = fixture.directory.appendingPathComponent("translation.txt")
        try "Existing".write(to: collision, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) {
            try TranslationSessionStore.writeNewTranscriptFiles(
                [("original.txt", "Original"), ("translation.txt", "Translation")], in: fixture.directory
            )
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path) == ["translation.txt"])
        #expect(try String(contentsOf: collision, encoding: .utf8) == "Existing")
    }

    @Test func translationOnlyDoesNotSaveSourceWhenTranslationIsMissing() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = .translation
        session.beginScreenTextReadingForTesting()
        session.lines = [CaptionLine(sourceText: "Private original", translatedText: "", createdAt: Date(), isFinal: true)]
        session.stopScreenTextReading()
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path).isEmpty)
    }

    @Test func readScreenDropsPreviousMeetingTurns() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        let lane = try #require(session.makeMeetingMicLane(for: .meeting))
        lane.lines = [CaptionLine(sourceText: "old meeting", translatedText: "", createdAt: Date(), isFinal: true)]
        session.attachMeetingLaneForTesting(lane)
        #expect(session.displayLines.count == 1)
        session.beginScreenTextReadingForTesting()
        #expect(session.displayLines.isEmpty)
        #expect(session.meetingTranscriptTexts() == nil)
    }

    @Test func geminiLiveOptInPersistsAcrossRestarts() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        fixture.session.screenTextUsesGeminiLive = true

        let restored = fixture.makeSession()
        defer { restored.prepareForTermination() }
        #expect(restored.screenTextUsesGeminiLive)
        restored.hasGeminiAPIKey = false
        #expect(!restored.screenTextReadsThroughGeminiLive)
        restored.hasGeminiAPIKey = true
        #expect(restored.screenTextReadsThroughGeminiLive)

        restored.screenTextUsesGeminiLive = false
        let restoredAgain = fixture.makeSession()
        defer { restoredAgain.prepareForTermination() }
        #expect(!restoredAgain.screenTextUsesGeminiLive)
    }

    @Test func screenTextVoiceSettingsPersistIndependently() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        let session = fixture.session
        #expect(session.screenTextGeminiVoice == "Kore")
        #expect(session.screenTextGeminiVoiceStyle.isEmpty)
        session.screenTextGeminiVoice = "Puck"
        session.screenTextGeminiVoiceStyle = "Warm and conversational"
        session.screenTextAppleVoiceID = "korean-voice"
        let japanese = try #require(LanguageOption.supported.first { $0.id == "ja-JP" })
        session.targetLanguage = japanese
        #expect(session.screenTextAppleVoiceID.isEmpty)
        session.screenTextAppleVoiceID = "japanese-voice"

        let restored = fixture.makeSession()
        defer { restored.prepareForTermination() }
        #expect(restored.screenTextGeminiVoice == "Puck")
        #expect(restored.screenTextGeminiVoiceStyle == "Warm and conversational")
        #expect(restored.screenTextAppleVoiceID == "korean-voice")
        #expect(!restored.screenTextUsesGeminiLive)
        restored.targetLanguage = japanese
        #expect(restored.screenTextAppleVoiceID == "japanese-voice")
    }

    @Test func screenTextPlaybackLimitDefaultsAndPersists() throws {
        let fixture = try ScreenTextFixture { text, _ in text }
        defer { fixture.cleanUp() }
        #expect(fixture.session.screenTextMaximumPlaybackRate == 2.2)

        fixture.session.screenTextMaximumPlaybackRate = 1.5
        let restored = fixture.makeSession()
        defer { restored.prepareForTermination() }
        #expect(restored.screenTextMaximumPlaybackRate == 1.5)

        restored.screenTextMaximumPlaybackRate = 0
        #expect(restored.screenTextMaximumPlaybackRate == 1)
        restored.screenTextMaximumPlaybackRate = 5
        #expect(restored.screenTextMaximumPlaybackRate == 4)
    }

    @Test func stoppingCancelsQueuedTranslations() async throws {
        let recorder = TranslationRecorder()
        let fixture = try ScreenTextFixture { text, _ in
            await recorder.record(text)
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                await recorder.recordCancellation(text)
                throw error
            }
            return text
        }
        defer { fixture.cleanUp() }
        let session = fixture.session
        session.beginScreenTextReadingForTesting()
        Task { await session.handleScreenTextForTesting("First line.", endsUnit: true) }
        Task { await session.handleScreenTextForTesting("Second line.", endsUnit: true) }
        try await waitUntil { await recorder.texts == ["First line."] }

        session.stopScreenTextReading()
        try await waitUntil { await recorder.cancelled == ["First line."] }
        // The waiting line never reaches the translator.
        #expect(await recorder.texts == ["First line."])
    }

    private func waitUntil(_ condition: @escaping () async -> Bool) async throws {
        for _ in 0..<200 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("Timed out waiting for condition")
    }
}

private actor TranslationRecorder {
    private(set) var texts: [String] = []
    private(set) var cancelled: [String] = []
    func record(_ text: String) { texts.append(text) }
    func recordCancellation(_ text: String) { cancelled.append(text) }
}

@MainActor
private final class ScreenTextFixture {
    let suite = "ScreenTextGeminiOptInTests.\(UUID().uuidString)"
    let defaults: UserDefaults
    let directory: URL
    let translate: @Sendable (String, AppleTranslationOptions) async throws -> String
    private(set) var spoken: [(text: String, language: LanguageOption, voiceID: String)] = []
    lazy var session = makeSession()

    init(translate: @escaping @Sendable (String, AppleTranslationOptions) async throws -> String) throws {
        self.translate = translate
        defaults = try #require(UserDefaults(suiteName: suite))
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func makeSession() -> TranslationSessionStore {
        let session = TranslationSessionStore(
            appleTranslationService: AppleTranslationService(translationForTesting: translate),
            modelAvailabilityProvider: { _, _ in
                Dictionary(uniqueKeysWithValues: IntelligenceModel.allCases.map {
                    ($0.id, ModelAvailability(state: .installed, detail: "test"))
                })
            },
            settingsDefaults: defaults, transcriptsDirectoryURL: directory
        )
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        // Muting still initializes the system speech synthesizer and audio graph.
        session.screenTextSpeechForTesting = { [weak self] text, language, voiceID in
            self?.spoken.append((text, language, voiceID))
        }
        return session
    }

    func cleanUp() {
        session.prepareForTermination()
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: directory)
    }
}
