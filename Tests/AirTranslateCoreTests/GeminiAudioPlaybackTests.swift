import Testing
@testable import AirTranslate

struct GeminiAudioPlaybackTests {
    @Test func differentSourcePacesChangePlaybackWithTheSameShortBacklog() {
        let slow = GeminiPlaybackTiming(pace: 0.94, lag: 0.5, handoff: false)
        let fast = GeminiPlaybackTiming(pace: 1.18, lag: 0.5, handoff: false)

        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.1, geminiTiming: slow) == 0.94)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.1, geminiTiming: fast) == 1.18)
    }

    @Test func translationLagRaisesRateEvenWithNoQueuedAudio() {
        let timely = GeminiPlaybackTiming(pace: 1, lag: 1.5, handoff: false)
        let delayed = GeminiPlaybackTiming(pace: 1, lag: 2.5, handoff: false)
        let delayedSlowSpeaker = GeminiPlaybackTiming(pace: 0.94, lag: 2.5, handoff: false)

        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: timely) == 1)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: delayed) > 1)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: delayed) < 1.15)
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0, geminiTiming: delayedSlowSpeaker) > 1)
    }

    @Test func waitingSpeakerAddsCatchUpPressureOnlyWhenBehind() {
        let late = GeminiPlaybackTiming(pace: 1, lag: 2, handoff: false)
        let lateHandoff = GeminiPlaybackTiming(pace: 1, lag: 2, handoff: true)
        let timelyHandoff = GeminiPlaybackTiming(pace: 1, lag: 0.5, handoff: true)

        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.8, geminiTiming: lateHandoff)
            > OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.8, geminiTiming: late))
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.1, geminiTiming: timelyHandoff) == 1)
    }

    @Test func sustainedBacklogSpeedsUpWithinTheBoundAndOnlyDropsInAnEmergency() {
        let timing = GeminiPlaybackTiming(pace: 1.18, lag: 2, handoff: false)

        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 3, geminiTiming: timing)
            > OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 0.2, geminiTiming: timing))
        #expect(OpenAIRealtimeAudioOutput.livePlaybackRate(backlog: 20, geminiTiming: timing) == 1.4)
        #expect(!OpenAIRealtimeAudioOutput.shouldDropGeminiBacklog(backlog: 3.5, maximumBacklogSeconds: 3))
        #expect(!OpenAIRealtimeAudioOutput.shouldDropGeminiBacklog(backlog: 10, maximumBacklogSeconds: 3))
        #expect(OpenAIRealtimeAudioOutput.shouldDropGeminiBacklog(backlog: 10.1, maximumBacklogSeconds: 3))
        #expect(!OpenAIRealtimeAudioOutput.shouldDropGeminiBacklog(backlog: 20, maximumBacklogSeconds: nil))
    }

    @Test func geminiPCMRetainsQuietAndLoudSamplesWithoutAddedClipping() {
        let quiet: Int16 = 1_000
        let loud: Int16 = 25_000
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(quiet, isGemini: true)
            == Float(quiet) / Float(Int16.max))
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(loud, isGemini: true)
            == Float(loud) / Float(Int16.max))
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(-loud, isGemini: true)
            == Float(-loud) / Float(Int16.max))
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(.max, isGemini: true) == 1)
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(.min, isGemini: true) == -1)
        #expect(OpenAIRealtimeAudioOutput.normalizedPCM16Sample(loud, isGemini: false) == 1)
    }
}
