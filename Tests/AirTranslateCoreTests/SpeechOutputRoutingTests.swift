@preconcurrency import AVFAudio
import Testing
@testable import AirTranslate

private final class ClipProbe: AVAudioPlayer, @unchecked Sendable {
    // AVAudioPlayer needs a valid backing clip even when play() is overridden.
    static func silent() throws -> ClipProbe {
        let wave = try #require(Data(base64Encoded: "UklGRjQAAABXQVZFZm10IBAAAAABAAEAQB8AAIA+AAACABAAZGF0YRAAAAAAAAAAAAAAAAAAAAAAAAAA"))
        return try ClipProbe(data: wave)
    }

    var started = false
    var stopped = false
    var canStart = true
    override func play() -> Bool { started = true; return canStart }
    override func stop() { stopped = true }
}

@Suite
struct SpeechOutputRoutingTests {
    private static let unknownUID = "AirTranslate.Tests.NoSuchSpeaker"

    @Test @MainActor func failedGeminiClipReleasesPlaybackForReplay() async throws {
        let output = GeminiSpeechOutput()
        let clip = try ClipProbe.silent()
        clip.canStart = false
        do {
            try await output.playPrepared(clip)
            Issue.record("Expected the clip to fail to start")
        } catch {
            #expect(clip.started)
            #expect(!output.hasPendingAudio)
        }
    }

    @Test @MainActor func changingSpeakerStopsActiveCloudClipsAndFinishesTheirWaiters() async throws {
        let gemini = GeminiSpeechOutput()
        let mai = MAIVoiceSpeechOutput(keyProvider: { nil })
        let first = try ClipProbe.silent()
        let second = try ClipProbe.silent()
        let g = Task { try await gemini.playPrepared(first) }
        let m = Task { try await mai.playPrepared(second) }
        defer { gemini.stop(); mai.stop() }
        for _ in 0..<100 where !first.started || !second.started { await Task.yield() }
        try #require(first.started && second.started)
        gemini.setOutputDevice(uid: nil)
        mai.setOutputDevice(uid: nil)
        #expect(!first.stopped && !second.stopped)
        gemini.setOutputDevice(uid: "headphones")
        mai.setOutputDevice(uid: "headphones")
        try #require(first.stopped && second.stopped)
        try await g.value
        try await m.value
        #expect(!gemini.hasPendingAudio)
    }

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
        #expect(queue.finish(generation: old.generation, bufferID: ObjectIdentifier(first)) == nil)
        #expect(queue.takeBatch() == nil)
        #expect(queue.finish(generation: current.generation, bufferID: ObjectIdentifier(first))?.buffer === first)
        #expect(queue.takeBatch()?.buffers == [next])
        #expect(queue.finish(generation: current.generation, bufferID: ObjectIdentifier(next))?.buffer === next)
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
        let playedID = ObjectIdentifier(played)
        let completion = await Task.detached { queue.finish(generation: generation, bufferID: playedID)?.completion }.value
        queue.reroute()
        let rerouted = try #require(queue.takeBatch())
        #expect(rerouted.buffers.count == 1)
        #expect(rerouted.buffers.first === pending)
        let notify = try #require(completion)
        notify()
        #expect(queue.finish(generation: generation, bufferID: playedID) == nil)
        #expect(queue.finish(generation: rerouted.generation, bufferID: ObjectIdentifier(pending))?.buffer === pending)
    }

    @Test func realtimeRerouteKeepsOnlyUnfinishedBufferIDs() throws {
        let queue = SpeechPlaybackQueue()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1))
        let first = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64))
        let second = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64))
        queue.append(first) {}
        queue.append(second) {}
        let batch = try #require(queue.takeBatch())
        let id = ObjectIdentifier(second)
        #expect(queue.finish(generation: batch.generation, bufferID: id)?.buffer === second)
        queue.reroute()
        let moved = try #require(queue.takeBatch())
        #expect(moved.buffers == [first])
        #expect(queue.finish(generation: batch.generation, bufferID: ObjectIdentifier(first)) == nil)
        #expect(queue.finish(generation: moved.generation, bufferID: ObjectIdentifier(first)) != nil)
        #expect(queue.isEmpty)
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
