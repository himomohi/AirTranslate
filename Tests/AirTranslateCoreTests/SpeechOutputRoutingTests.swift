import AVFAudio
import Testing
@testable import AirTranslate

@Suite
struct SpeechOutputRoutingTests {
    private static let unknownUID = "AirTranslate.Tests.NoSuchSpeaker"

    @Test func connectedSpeakerMustMatchTheAppliedRoute() throws {
        try SpeechOutputRoute.verify(UInt32(12), actual: UInt32(12))
        try SpeechOutputRoute.verify(nil, actual: "system-default")
        #expect(throws: SpeechOutputRoute.Failure.wrongDevice) {
            try SpeechOutputRoute.verify(UInt32(12), actual: UInt32(99))
        }
        #expect(throws: SpeechOutputRoute.Failure.wrongDevice) {
            try SpeechOutputRoute.verify("chosen", actual: nil)
        }
        #expect(throws: SpeechOutputRoute.Failure.wrongDevice) {
            try SpeechOutputRoute.verify("chosen", actual: "other")
        }
    }

    @Test func packagedShaderAndSwiftPMShaderLocations() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let resources = root.appendingPathComponent("App.app/Contents/Resources")
        let bin = root.appendingPathComponent("App.app/Contents/MacOS")
        let shader = resources.appendingPathComponent("mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib")
        try FileManager.default.createDirectory(at: shader.deletingLastPathComponent(), withIntermediateDirectories: true)
        #expect(!OmniVoiceSynthesizer.hasShaders(resources: resources, executableDirectory: bin))
        try Data([1]).write(to: shader)
        #expect(OmniVoiceSynthesizer.hasShaders(resources: resources, executableDirectory: bin))
        #expect(OmniVoiceSynthesizer.hasShaders(resources: nil, executableDirectory: resources))
    }

    @Test func reroutingPreservesPendingSpeechAndWaitsForEarlierVoiceFormat() throws {
        let queue = SpeechPlaybackQueue()
        let a = try #require(AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1))
        let b = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
        let first = try #require(AVAudioPCMBuffer(pcmFormat: a, frameCapacity: 256))
        let next = try #require(AVAudioPCMBuffer(pcmFormat: b, frameCapacity: 256))
        queue.append(first) {}
        queue.append(next) {}
        let old = try #require(queue.takeBatch())
        #expect(old.buffers == [first])
        queue.reroute()
        let current = try #require(queue.takeBatch())
        #expect(current.buffers == [first])
        #expect(queue.finish(generation: old.generation) == nil)
        #expect(queue.takeBatch() == nil)
        #expect(queue.finish(generation: current.generation)?.buffer === first)
        #expect(queue.takeBatch()?.buffers == [next])
        #expect(queue.finish(generation: current.generation)?.buffer === next)
        #expect(queue.takeBatch() == nil)
    }

    @Test @MainActor func rerouteAfterPlaybackBeforeMainQueueCompletionDoesNotRepeatAudio() async throws {
        let queue = SpeechPlaybackQueue()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1))
        let played = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 256))
        let pending = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 256))
        queue.append(played) {}
        queue.append(pending) {}
        let generation = try #require(queue.takeBatch()).generation
        let completion = await Task.detached { queue.finish(generation: generation)?.completion }.value
        queue.reroute()
        let rerouted = try #require(queue.takeBatch())
        #expect(rerouted.buffers.count == 1)
        #expect(rerouted.buffers.first === pending)
        let notify = try #require(completion)
        notify()
        #expect(queue.finish(generation: generation) == nil)
        #expect(queue.finish(generation: rerouted.generation)?.buffer === pending)
    }

    @Test
    func unknownSpeakerResolvesToSystemDefault() {
        #expect(SpeechOutputDeviceCatalog.deviceID(forUID: Self.unknownUID) == nil)
    }

    @Test
    func realtimeOutputSwitchesBetweenUnknownSpeakerAndSystemDefault() {
        let output = OpenAIRealtimeAudioOutput()
        output.setOutputDevice(uid: Self.unknownUID)
        output.setOutputDevice(uid: nil)
        output.stop()

        #expect(output.backlogSeconds() == 0)
    }

    @Test
    func appleVoiceOutputSwitchesBetweenUnknownSpeakerAndSystemDefault() {
        let output = TranslatedSpeechOutput()
        output.setOutputDevice(uid: Self.unknownUID)
        output.setOutputDevice(uid: nil)
        output.stop()
    }

    @Test @MainActor
    func audioPlayerOutputsAcceptUnknownSpeakerAndSystemDefault() {
        let outputs: [any SpeechOutputRouting] = [GeminiSpeechOutput(), MAIVoiceSpeechOutput(keyProvider: { nil })]
        for output in outputs {
            output.setOutputDevice(uid: Self.unknownUID)
            output.setOutputDevice(uid: nil)
        }
    }

    @Test
    func routedUtteranceFinishesOnlyAfterRenderingAndPlayback() {
        var utterance = RoutedUtterance(key: "hello", utterance: AVSpeechUtterance(string: "hello"))
        utterance.schedule()
        utterance.schedule()
        #expect(!utterance.isDone)

        utterance.finishRendering()
        utterance.finishPlaying()
        #expect(!utterance.isDone)

        utterance.finishPlaying()
        #expect(utterance.isDone)
    }

    @Test
    func routedUtteranceWithoutAudioFinishesWhenRenderingEnds() {
        var utterance = RoutedUtterance(key: "hello", utterance: AVSpeechUtterance(string: "hello"))
        #expect(!utterance.isDone)

        utterance.finishRendering()
        #expect(utterance.isDone)
    }

    @Test
    func droppedBuffersNeverLeaveRoutedUtterancePending() {
        var utterance = RoutedUtterance(key: "hello", utterance: AVSpeechUtterance(string: "hello"))
        utterance.schedule()
        utterance.finishPlaying()
        utterance.finishPlaying()
        utterance.finishRendering()

        #expect(utterance.isDone)
    }

    @Test
    func routedUtteranceKeepsItsUtteranceAlive() {
        weak var released: AVSpeechUtterance?
        var routed: RoutedUtterance?
        do {
            let utterance = AVSpeechUtterance(string: "hello")
            released = utterance
            routed = RoutedUtterance(key: "hello", utterance: utterance)
        }
        #expect(released != nil)
        routed = nil
        #expect(routed == nil)
        #expect(released == nil)
    }
}
