import Foundation
import Testing
@testable import AirTranslate

@MainActor
struct LiveCaptionTimingTests {
    @Test func firstAudibleInputOnlyAndNoFabricatedIntervals() {
        let timing = LiveCaptionTiming()
        timing.receive(level: nil, at: 0)
        timing.receive(level: -.infinity, at: 0)
        timing.receive(level: -56, at: 1)
        #expect(timing.receivedSamples && timing.firstAudio == nil)
        timing.receive(level: -55, at: 2)
        timing.receive(level: -20, at: 3)
        timing.markSource(at: 3.5)
        timing.markSource(at: 4)
        timing.markTranslation(at: 4.5)
        timing.markQueue(start: 4, enqueued: 3.75)
        timing.markQueue(start: 6, enqueued: 5.5)
        #expect(timing.sourceMS == 1500 && timing.translationMS == 2500)
        #expect(timing.firstQueueMS == 250)
        timing.reset()
        #expect(!timing.receivedSamples && timing.firstQueueMS == nil)
        timing.markSource(at: 1)
        timing.receive(level: -40, at: 2)
        timing.pause()
        timing.markTranslation(at: 40)
        #expect(timing.sourceMS == nil && timing.translationMS == nil)
    }

    @Test func directTranslationDoesNotCountPlaceholderAsSource() throws {
        let name = "LiveCaptionTimingTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        session.useQwenTranslationMode()
        let pipeline = session.activateLiveCallbackPipelineForTesting()
        defer { session.finishQwenPipelineForTesting() }
        session.captionTiming.receive(level: -30)
        session.deliverQwenTextForTesting("안녕하세요", isFinal: false, isTranslation: true, generation: pipeline.generation)
        #expect(session.captionTiming.sourceMS == nil)
        #expect(session.captionTiming.translationMS != nil)
        #expect(session.captionTiming.firstQueueMS == nil)
    }
}
