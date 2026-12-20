import Foundation
import Testing
@testable import AirTranslate

struct GeminiSpeechTimingTests {
    // One voiced burst per beat, separated by a fall in the speech envelope.
    private func speech(beats: Int, seconds: Double = 2) -> Data {
        let samples = (0..<Int(16_000 * seconds)).map { index -> Int16 in
            let t = Double(index) / 16_000
            let envelope = 0.51 - 0.49 * cos(2 * .pi * Double(beats) * t / seconds)
            return Int16(envelope * 6_000 * sin(2 * .pi * 150 * t))
        }
        return samples.withUnsafeBytes { Data($0) }
    }

    @Test func sourceRhythmSetsPaceEvenWhenNothingIsQueued() {
        var slow = GeminiSpeechTiming()
        var fast = GeminiSpeechTiming()
        slow.capture(speech(beats: 6), endingAt: 22)
        fast.capture(speech(beats: 13), endingAt: 22)
        let a = slow.output(duration: 0.1, at: 22)
        let b = fast.output(duration: 0.1, at: 22)
        #expect(a.pace < 1)
        #expect(b.pace > 1.08)
        #expect(abs(b.lag - 2) < 0.1)
        #expect(!b.handoff)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: b)
            > OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: a))
    }

    @Test func outputFollowsSourcePhrasesInOrderAndForgetsOldVoices() {
        var timing = GeminiSpeechTiming()
        timing.capture(Data(count: 32_000), endingAt: 4)
        #expect(timing.output(duration: 0.1, at: 4) == .neutral)
        timing.capture(speech(beats: 13), endingAt: 6)
        timing.capture(speech(beats: 6), endingAt: 8.6)
        let tail = timing.output(duration: 2.4, at: 8.7)
        #expect(tail.pace > 1)
        #expect(tail.handoff)
        let reply = timing.output(duration: 0.2, at: 8.8)
        #expect(reply.pace < 1)
        #expect(!reply.handoff)
        #expect(abs(reply.lag - 2.2) < 0.1)
        #expect(timing.output(duration: 0.1, at: 19) == .neutral)
    }

    @Test func captureChunkSizeDoesNotChangeTheMeasuredRhythm() {
        let samples = speech(beats: 12)
        var all = GeminiSpeechTiming()
        all.capture(samples, endingAt: 2)
        var chunks = GeminiSpeechTiming()
        for start in stride(from: 0, to: samples.count, by: 512) {
            let end = min(start + 512, samples.count)
            let jitter = start.isMultiple(of: 1_024) ? 0.0 : 0.012
            chunks.capture(samples.subdata(in: start..<end), endingAt: Double(end) / 32_000 + jitter)
        }
        let expected = all.output(duration: 0.25, at: 2)
        let actual = chunks.output(duration: 0.25, at: 2)
        #expect(abs(expected.pace - actual.pace) < 0.001)
        #expect(abs(expected.lag - actual.lag) < 0.001)
    }

    @Test func explicitTurnEndsBeforeTheNextSpeakerEvenIfTheirTranslationWasShorter() {
        var timing = GeminiSpeechTiming()
        timing.capture(speech(beats: 13), endingAt: 2)
        timing.capture(speech(beats: 6), endingAt: 4.6)
        #expect(timing.output(duration: 0.6, at: 4.7).handoff)
        timing.finishTurn()
        let newSpeaker = timing.output(duration: 0.2, at: 4.8)
        #expect(!newSpeaker.handoff)
        #expect(newSpeaker.pace < 1)
        #expect(abs(newSpeaker.lag - 2.2) < 0.1)
    }

    @Test func continuousFastSpeechDoesNotAccumulateArtificialDelay() {
        var timing = GeminiSpeechTiming()
        for interval in 1...30 {
            let end = Double(interval * 2)
            timing.capture(speech(beats: 13), endingAt: end)
            let playback = timing.output(duration: 2, at: end)
            #expect(abs(playback.lag - 2) < 0.1)
            #expect(playback.pace > 1)
        }
    }
}
