import Foundation
import Testing
@testable import AirTranslate

@MainActor
struct CaptionReplayTests {
    private func line(_ text: String, final: Bool = true, preview: Bool = false) -> CaptionLine {
        CaptionLine(
            sourceText: "Hello",
            translatedText: text,
            createdAt: Date(),
            isFinal: final,
            isTranslationPreview: preview
        )
    }

    @Test func replayRequiresCompletedTranslationDuringCapture() {
        let partial = line(" Xin chào ", final: false)
        #expect(partial.replayText(isRunning: true) == nil)
        #expect(partial.replayText(isRunning: false) == "Xin chào")
        #expect(line("Xin chào").replayText(isRunning: true) == "Xin chào")
        #expect(line("Preview", preview: true).replayText(isRunning: false) == nil)
        for text in [
            " ",
            AppText.translating,
            AppText.translationCancelled,
            CohereCopy.translationLanguageUnavailable,
            NariCopy.translationLanguageUnavailable,
            GrokCopy.translationLanguageUnavailable,
        ] {
            #expect(line(text).replayText(isRunning: false) == nil)
        }
    }

    @Test func replayCanBeReplacedAndCancelledWithoutEnablingVoice() throws {
        let name = "CaptionReplayTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults
        )
        session.isDubbingEnabled = false
        session.translatedVoiceVolume = 0.35
        let first = line("One")
        let second = line("Two")
        session.toggleReplay(first)
        #expect(session.replayLineID == first.id)
        session.toggleReplay(second)
        #expect(session.replayLineID == second.id)
        session.toggleReplay(second)
        #expect(session.replayLineID == nil)
        #expect(!session.isDubbingEnabled)
        #expect(session.translatedVoiceVolume == 0.35)
    }

    @Test func clearVisibleTranscriptCancelsReplayAndClearsReplayLineID() async throws {
        let name = "CaptionReplayTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults
        )
        let first = line("One")
        session.lines = [first]
        session.toggleReplay(first)
        #expect(session.replayLineID == first.id)
        let generationBeforeClear = session.replayGeneration

        session.clearVisibleTranscript()
        await Task.yield()

        #expect(session.lines.isEmpty)
        #expect(session.replayLineID == nil)
        #expect(session.replayGeneration > generationBeforeClear)
    }

    @Test func replacingReplayIncrementsGenerationAndStaleCompletionCannotClearNewerReplay() throws {
        let name = "CaptionReplayTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults
        )
        let first = line("One")
        let second = line("Two")
        session.lines = [first, second]

        let initialGeneration = session.replayGeneration
        session.toggleReplay(first)
        let firstGeneration = session.replayGeneration
        #expect(firstGeneration > initialGeneration)
        #expect(session.replayLineID == first.id)

        session.toggleReplay(second)
        let secondGeneration = session.replayGeneration
        #expect(secondGeneration > firstGeneration)
        #expect(session.replayLineID == second.id)

        #expect(!session.isReplayCurrent(generation: firstGeneration, lineID: first.id))
        session.finishReplayIfCurrent(generation: firstGeneration, lineID: first.id)
        #expect(session.replayLineID == second.id)

        session.finishReplayIfCurrent(generation: secondGeneration, lineID: first.id)
        #expect(session.replayLineID == second.id)

        session.toggleReplay(second)
        let cancelledGeneration = session.replayGeneration
        #expect(cancelledGeneration > secondGeneration)
        #expect(session.replayLineID == nil)
    }
}
