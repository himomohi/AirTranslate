import Foundation
import Testing
@testable import AirTranslateCore

@Suite
struct DubbingSpeechProgressTests {
    @Test
    func shorterStreamingRewriteDoesNotMakeRestoredSentenceSpeakTail() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "We will focus on real-time translation.",
            languageID: "en-US",
            isFinal: true
        ) == "We will focus on real-time translation.")
        #expect(progress.unspokenText(from: "We will focus", languageID: "en-US") == nil)
        #expect(progress.unspokenText(
            from: "We will focus on real-time translation.",
            languageID: "en-US"
        ) == nil)
        #expect(progress.unspokenText(
            from: "We will focus on real-time translation. Next sentence.",
            languageID: "en-US",
            isFinal: true
        ) == "Next sentence.")
    }

    @Test
    func streamingTextRequiresTerminatorAndStabilityBeforeSpeech() {
        var currentDate = Date(timeIntervalSinceReferenceDate: 100)
        var progress = DubbingSpeechProgress(now: { currentDate })

        #expect(progress.unspokenText(
            from: "We will focus on real-time translation",
            languageID: "en-US"
        ) == nil)

        currentDate = currentDate.addingTimeInterval(0.3)
        #expect(progress.unspokenText(
            from: "We will focus on real-time translation.",
            languageID: "en-US"
        ) == nil)

        currentDate = currentDate.addingTimeInterval(0.91)
        #expect(progress.unspokenText(
            from: "We will focus on real-time translation.",
            languageID: "en-US"
        ) == "We will focus on real-time translation.")
    }

    @Test
    func finalUnterminatedTranslationSpeaksImmediately() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "Final translation without punctuation",
            languageID: "en-US",
            isFinal: true
        ) == "Final translation without punctuation")
    }

    @Test
    func sameSentenceRefinalizationRevisionIsAdoptedWithoutRepeating() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "We're going to focus on real-time translation.",
            languageID: "en-US",
            isFinal: true
        ) == "We're going to focus on real-time translation.")
        #expect(progress.unspokenText(
            from: "We are going to focus on real-time translation.",
            languageID: "en-US",
            isFinal: true
        ) == nil)
        #expect(progress.unspokenText(
            from: "We are going to focus on real-time translation. Please watch the captions.",
            languageID: "en-US",
            isFinal: true
        ) == "Please watch the captions.")
    }

    @Test
    func nearDuplicateFinalizationVariantIsSuppressed() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "今天我们关注实时翻译的发展。",
            languageID: "zh-CN",
            isFinal: true
        ) != nil)
        #expect(progress.unspokenText(
            from: "今天我们关注实时翻译技术的发展。",
            languageID: "zh-CN",
            isFinal: true
        ) == nil)
    }

    @Test
    func appendedShortSentenceIsNotMistakenForRevision() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "The presentation is ready.",
            languageID: "en-US",
            isFinal: true
        ) == "The presentation is ready.")
        #expect(progress.unspokenText(
            from: "The presentation is ready. Go.",
            languageID: "en-US",
            isFinal: true
        ) == "Go.")
    }

    @Test
    func shortSuffixTailReplayIsSuppressedAfterSpokenSentence() {
        var progress = DubbingSpeechProgress()

        #expect(progress.unspokenText(
            from: "The meeting will start now.",
            languageID: "en-US",
            isFinal: true
        ) == "The meeting will start now.")
        #expect(progress.unspokenText(
            from: "The meeting will start now. start now.",
            languageID: "en-US",
            isFinal: true
        ) == nil)
        #expect(progress.unspokenText(
            from: "The meeting will start now. Please take your seats.",
            languageID: "en-US",
            isFinal: true
        ) == "Please take your seats.")
    }

    @Test
    func spokenMemoryExpiresSoLegitimateLaterRepeatsCanSpeak() {
        var currentDate = Date(timeIntervalSinceReferenceDate: 200)
        var progress = DubbingSpeechProgress(now: { currentDate })

        #expect(progress.unspokenText(
            from: "Please join the meeting.",
            languageID: "en-US",
            isFinal: true
        ) == "Please join the meeting.")
        #expect(progress.unspokenText(
            from: "Please join the meeting. Please join the meeting.",
            languageID: "en-US",
            isFinal: true
        ) == nil)

        currentDate = currentDate.addingTimeInterval(46)
        #expect(progress.unspokenText(
            from: "Please join the meeting. Please join the meeting. Please join the meeting.",
            languageID: "en-US",
            isFinal: true
        ) == "Please join the meeting.")
    }

    @Test
    func primedExistingTranslationDoesNotSpeakWhenDubbingTurnsOn() {
        var progress = DubbingSpeechProgress()

        progress.prime(with: "Already visible translation.", languageID: "en-US")

        #expect(progress.unspokenText(
            from: "Already visible translation.",
            languageID: "en-US"
        ) == nil)
        #expect(progress.unspokenText(
            from: "Already visible translation. Newly translated sentence.",
            languageID: "en-US",
            isFinal: true
        ) == "Newly translated sentence.")
    }

    @Test
    func interruptedSentenceMustSettleAgain() {
        var time = Date(timeIntervalSince1970: 100)
        var progress = DubbingSpeechProgress(now: { time })
        let text = "The rain has stopped."
        #expect(progress.unspokenText(from: text, languageID: "en") == nil)
        time.addTimeInterval(0.8)
        #expect(progress.unspokenText(from: "Another thought", languageID: "en") == nil)
        #expect(progress.remainingDwell == nil)
        time.addTimeInterval(0.2)
        #expect(progress.unspokenText(from: text, languageID: "en") == nil)
        time.addTimeInterval(1)
        #expect(progress.unspokenText(from: text, languageID: "en") == text)
    }

    @Test
    func twoStableSentencesDrainInOrder() {
        var time = Date(timeIntervalSince1970: 500)
        var progress = DubbingSpeechProgress(now: { time })
        let text = "We arrived early. The doors opened."
        #expect(progress.unspokenText(from: text, languageID: "en") == nil)
        time.addTimeInterval(1)
        #expect(progress.unspokenText(from: text, languageID: "en") == "We arrived early.")
        #expect(progress.remainingDwell != nil)
        time.addTimeInterval(1)
        #expect(progress.unspokenText(from: text, languageID: "en") == "The doors opened.")
        #expect(progress.unspokenText(from: text, languageID: "en", isFinal: true) == nil)
        #expect(progress.remainingDwell == nil)
    }

    @Test
    func correctedSourceOnlyReadsUnheardSentences() {
        var progress = DubbingSpeechProgress()
        progress.prime(with: "A short walk. The doors opened.", languageID: "en")
        let replacement = "We boarded the train. The doors opened."
        #expect(progress.unspokenText(from: replacement, languageID: "en", isFinal: true) == nil)
        #expect(progress.unspokenText(from: replacement, languageID: "en", isFinal: true,
                                     settledRevision: true) == "We boarded the train.")
    }

    @Test
    func cancellationAndFinalizationClearTheDeadline() {
        var progress = DubbingSpeechProgress()
        let text = "오늘 비가 와요."
        #expect(progress.unspokenText(from: text, languageID: "ko") == nil)
        #expect(progress.remainingDwell != nil)
        progress.cancelPending()
        #expect(progress.remainingDwell == nil)
        #expect(progress.unspokenText(from: text, languageID: "ko", isFinal: true) == text)
        #expect(progress.unspokenText(from: text, languageID: "ko", isFinal: true) == nil)
    }
}
