@preconcurrency import AVFAudio
import CoreAudio
import Foundation
import Testing
@testable import AirTranslate

private final class FakeDeviceResolver: @unchecked Sendable {
    private let lock = NSLock()
    private var devices: [String: AudioDeviceID]
    private var calls = 0
    var lookupCount: Int { lock.withLock { calls } }

    init(_ devices: [String: AudioDeviceID] = [:]) {
        self.devices = devices
    }

    func deviceID(for uid: String) -> AudioDeviceID? {
        lock.withLock {
            calls += 1
            return devices[uid]
        }
    }

    func set(_ id: AudioDeviceID?, for uid: String) {
        lock.withLock { devices[uid] = id }
    }
}

private final class LockedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    func increment() {
        lock.withLock { value += 1 }
    }

    var current: Int {
        lock.withLock { value }
    }
}

@MainActor
private final class ClipProbe: PreparedSpeechClip {
    var volume: Float = 1
    var started = false
    var stopped = false
    var canStart = true
    var isPlaying: Bool { started && canStart && !stopped }
    func play() -> Bool { started = true; return canStart }
    func stop() { stopped = true }
    func clearDelegate() {}
}

@Suite
struct SpeechOutputRoutingTests {
    private static let unknownUID = "AirTranslate.Tests.NoSuchSpeaker"

    @Test @MainActor func failedGeminiClipReleasesPlaybackForReplay() async {
        let output = GeminiSpeechOutput()
        let clip = ClipProbe()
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
        let first = ClipProbe()
        let second = ClipProbe()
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
    func directUIDTranslationMatchesTheOutputCatalog() {
        for speaker in SpeechOutputDeviceCatalog.connectedOutputDevices() {
            let resolved = SpeechOutputDeviceCatalog.deviceID(forUID: speaker.uid)
            #expect(resolved == speaker.id)
        }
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

    @Test
    func realtimeOutputFallsBackToSystemDefaultWhenSpeakerDisconnectsBeforeRebuild() {
        let resolver = FakeDeviceResolver(["usb-speaker": 42])
        let output = OpenAIRealtimeAudioOutput(resolveDeviceID: resolver.deviceID(for:))
        output.setOutputDevice(uid: "usb-speaker")
        #expect(output.currentOutputDeviceUID == "usb-speaker")
        #expect(output.currentOutputDeviceID == 42)

        resolver.set(nil, for: "usb-speaker")
        output.rerouteForConfigurationChange()

        #expect(output.currentOutputDeviceUID == "usb-speaker")
        #expect(output.currentOutputDeviceID == nil)
        #expect(!output.hasPendingAudio)
    }

    @Test
    func realtimeOutputPicksUpCurrentDeviceIDWhenSpeakerStaysOrReconnects() {
        let resolver = FakeDeviceResolver(["usb-speaker": 42])
        let output = OpenAIRealtimeAudioOutput(resolveDeviceID: resolver.deviceID(for:))
        output.setOutputDevice(uid: "usb-speaker")
        output.rerouteForConfigurationChange()
        #expect(output.currentOutputDeviceID == 42)

        resolver.set(77, for: "usb-speaker")
        output.rerouteForConfigurationChange()
        #expect(output.currentOutputDeviceID == 77)

        output.setOutputDevice(uid: "dock-speaker")
        #expect(output.currentOutputDeviceUID == "dock-speaker")
        #expect(output.currentOutputDeviceID == nil)

        resolver.set(99, for: "dock-speaker")
        output.rerouteForConfigurationChange()
        #expect(output.currentOutputDeviceID == 99)

        output.setOutputDevice(uid: nil)
        #expect(output.currentOutputDeviceUID == nil)
        #expect(output.currentOutputDeviceID == nil)
    }

    @Test
    func unchangedPCMRouteSkipsLookupsButExplicitChangesAlwaysRefresh() {
        let resolver = FakeDeviceResolver(["usb": 42, "dock": 19])
        let player = SpeechDevicePlayer(resolveDeviceID: resolver.deviceID(for:))
        player.setDevice(uid: "usb")
        for _ in 0..<1_000 { player.preparePlaybackRoute(uid: "usb") }
        #expect(resolver.lookupCount == 1)
        #expect(player.currentOutputDeviceID == 42)

        resolver.set(nil, for: "usb")
        player.setDevice(uid: "usb")
        player.preparePlaybackRoute(uid: "usb")
        #expect(resolver.lookupCount == 2)
        #expect(player.currentOutputDeviceUID == "usb")
        #expect(player.currentOutputDeviceID == nil)

        resolver.set(55, for: "usb")
        player.handleConfigurationChange()
        #expect(resolver.lookupCount == 3)
        #expect(player.currentOutputDeviceID == 55)
        player.preparePlaybackRoute(uid: "dock")
        #expect(player.currentOutputDeviceID == 19)
        player.preparePlaybackRoute(uid: nil)
        #expect(player.currentOutputDeviceID == nil)
        #expect(resolver.lookupCount == 4)
    }

    @Test func firstBufferAfterStopRefreshesEvenWithoutAHardwareNotification() {
        let resolver = FakeDeviceResolver(["usb": 42])
        let player = SpeechDevicePlayer(resolveDeviceID: resolver.deviceID(for:))
        player.setDevice(uid: "usb")
        player.stop()
        resolver.set(nil, for: "usb")
        player.preparePlaybackRoute(uid: "usb")
        player.preparePlaybackRoute(uid: "usb")
        #expect(player.currentOutputDeviceUID == "usb")
        #expect(player.currentOutputDeviceID == nil)
        #expect(resolver.lookupCount == 2)
    }

    @Test
    func speechDevicePlayerFallsBackToSystemDefaultWhenSpeakerDisconnectsBeforeRebuild() {
        let resolver = FakeDeviceResolver(["usb-speaker": 42])
        let player = SpeechDevicePlayer(resolveDeviceID: resolver.deviceID(for:))
        player.setDevice(uid: "usb-speaker")
        #expect(player.currentOutputDeviceUID == "usb-speaker")
        #expect(player.currentOutputDeviceID == 42)

        resolver.set(nil, for: "usb-speaker")
        player.handleConfigurationChange()

        #expect(player.currentOutputDeviceUID == "usb-speaker")
        #expect(player.currentOutputDeviceID == nil)
    }

    @Test
    func speechDevicePlayerPicksUpCurrentDeviceIDWhenSpeakerStaysOrReconnects() {
        let resolver = FakeDeviceResolver(["usb-speaker": 42])
        let player = SpeechDevicePlayer(resolveDeviceID: resolver.deviceID(for:))
        player.setDevice(uid: "usb-speaker")
        player.handleConfigurationChange()
        #expect(player.currentOutputDeviceID == 42)

        resolver.set(88, for: "usb-speaker")
        player.handleConfigurationChange()
        #expect(player.currentOutputDeviceID == 88)

        player.setDevice(uid: "dock-speaker")
        #expect(player.currentOutputDeviceUID == "dock-speaker")
        #expect(player.currentOutputDeviceID == nil)

        resolver.set(101, for: "dock-speaker")
        player.handleConfigurationChange()
        #expect(player.currentOutputDeviceID == 101)

        player.setDevice(uid: nil)
        #expect(player.currentOutputDeviceUID == nil)
        #expect(player.currentOutputDeviceID == nil)
    }

    @Test
    func translatedSpeechOutputUsesSingleUIDSourceAndClearsPendingAudioOnStop() {
        let resolver = FakeDeviceResolver(["desk-speaker": 55])
        let output = TranslatedSpeechOutput(resolveDeviceID: resolver.deviceID(for:))
        output.setOutputDevice(uid: "desk-speaker")
        #expect(output.currentOutputDeviceUID == "desk-speaker")
        #expect(output.currentOutputDeviceID == 55)

        resolver.set(nil, for: "desk-speaker")
        output.setOutputDevice(uid: "desk-speaker")
        #expect(output.currentOutputDeviceUID == "desk-speaker")
        #expect(output.currentOutputDeviceID == nil)

        output.stop()
        #expect(!output.hasPendingAudio)
    }

    @Test
    func pendingAudioStateClearsAfterStopAndDiscard() throws {
        let realtime = OpenAIRealtimeAudioOutput(resolveDeviceID: { _ in nil })
        realtime.stop()
        #expect(!realtime.hasPendingAudio)

        let appleVoice = TranslatedSpeechOutput(resolveDeviceID: { _ in nil })
        appleVoice.stop()
        #expect(!appleVoice.hasPendingAudio)

        let queue = SpeechPlaybackQueue()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 24000, channels: 1))
        let first = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64))
        let second = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64))
        let completed = LockedCounter()
        queue.append(first) { completed.increment() }
        queue.append(second) { completed.increment() }
        #expect(!queue.isEmpty)

        queue.discard()
        #expect(queue.isEmpty)
        #expect(completed.current == 2)
        #expect(queue.takeBatch() == nil)
    }
}
