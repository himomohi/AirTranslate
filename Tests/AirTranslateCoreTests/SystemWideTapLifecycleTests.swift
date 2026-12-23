import Foundation
import ScreenCaptureKit
import Testing
@testable import AirTranslate

@MainActor
struct SystemWideTapLifecycleTests {
    @Test
    func normalCaptureNeverStartsTheTapUntilTheUserOptsIn() async throws {
        let suiteName = "SystemWideTapLifecycleTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let fakes = CaptureFakes()
        func makeSession() -> TranslationSessionStore {
            TranslationSessionStore(
                modelAvailabilityProvider: { _, _ in [:] },
                settingsDefaults: defaults,
                systemAudioCapture: fakes.makeCapture()
            )
        }

        let session = makeSession()
        #expect(!session.isSystemWideAudioTapEnabled)
        try await session.startAudioCaptureForTesting(generation: 1)
        try await session.startAudioCaptureForTesting(generation: 2)
        #expect(fakes.streams.map(\.startCount) == [1, 1])
        #expect(fakes.taps.isEmpty)

        // Turning it on does not touch the running capture; the next start uses it.
        session.isSystemWideAudioTapEnabled = true
        #expect(fakes.taps.isEmpty)
        try await session.startAudioCaptureForTesting(generation: 3)
        #expect(fakes.taps.map(\.startCount) == [1])
        #expect(makeSession().isSystemWideAudioTapEnabled)

        session.isSystemWideAudioTapEnabled = false
        try await session.startAudioCaptureForTesting(generation: 4)
        #expect(fakes.streams.count == 4)
        #expect(fakes.taps.map(\.startCount) == [1])
        #expect(fakes.taps.map(\.stopCount) == [1])
        #expect(!makeSession().isSystemWideAudioTapEnabled)
    }

    @Test
    func lateStopOfAReplacedStreamLeavesTheNewTapRunning() async throws {
        let fakes = CaptureFakes()
        let capture = fakes.makeCapture()
        try await capture.start(generation: 1, usesSystemWideTap: true)
        try await capture.start(generation: 2, usesSystemWideTap: true)
        try #require(fakes.streams.count == 2 && fakes.taps.count == 2)
        #expect(fakes.taps.map(\.stopCount) == [1, 0])

        capture.streamDidStop(fakes.streams[0], error: FakeStreamError())
        #expect(fakes.taps.map(\.stopCount) == [1, 0])

        capture.streamDidStop(fakes.streams[1], error: FakeStreamError())
        #expect(fakes.taps.map(\.stopCount) == [1, 1])
    }

    /// The old stream is still the active one when its callback begins; the replacement starts before the callback ends.
    @Test
    func replacementStartedDuringTheOldStopCallbackKeepsItsTap() async throws {
        let fakes = CaptureFakes()
        let capture = fakes.makeCapture()
        try await capture.start(generation: 1, usesSystemWideTap: true)
        let oldStream = try #require(fakes.streams.first)

        let finishCallback = DispatchSemaphore(value: 0)
        let callback = AsyncStream<Void>.makeStream()
        oldStream.onFirstOutputRemoval = {
            callback.continuation.yield()
            finishCallback.wait()
        }
        DispatchQueue.global().async {
            capture.streamDidStop(oldStream, error: FakeStreamError())
            callback.continuation.finish()
        }
        var progress = callback.stream.makeAsyncIterator()
        _ = await progress.next()
        do {
            defer { finishCallback.signal() }
            try await capture.start(generation: 2, usesSystemWideTap: true)
        }
        _ = await progress.next()

        #expect(fakes.taps.map(\.startCount) == [1, 1])
        #expect(fakes.taps.map(\.stopCount) == [1, 0])
        await capture.stop()
        #expect(fakes.taps.map(\.stopCount) == [1, 1])
    }
}

private struct FakeStreamError: Error {}

/// Hands out fake streams and taps and remembers them in creation order.
private final class CaptureFakes: @unchecked Sendable {
    private let lock = NSLock()
    private var storedStreams: [FakeStream] = []
    private var storedTaps: [FakeTap] = []

    var streams: [FakeStream] { lock.withLock { storedStreams } }
    var taps: [FakeTap] { lock.withLock { storedTaps } }

    func makeCapture() -> SystemAudioCapture {
        SystemAudioCapture(
            makeStream: { _, _ in
                let stream = FakeStream()
                self.lock.withLock { self.storedStreams.append(stream) }
                return stream
            },
            makeTap: { _, _, _ in
                let tap = FakeTap()
                self.lock.withLock { self.storedTaps.append(tap) }
                return tap
            }
        )
    }
}

private final class FakeStream: SystemAudioStream, @unchecked Sendable {
    private let lock = NSLock()
    private var starts = 0
    private var outputRemovalHook: (() -> Void)?

    var startCount: Int { lock.withLock { starts } }
    var onFirstOutputRemoval: (() -> Void)? {
        get { lock.withLock { outputRemovalHook } }
        set { lock.withLock { outputRemovalHook = newValue } }
    }

    func startCapture() async throws { lock.withLock { starts += 1 } }
    func stopCapture() async throws {}

    func removeStreamOutput(_ output: any SCStreamOutput, type: SCStreamOutputType) throws {
        let hook = lock.withLock {
            defer { outputRemovalHook = nil }
            return outputRemovalHook
        }
        hook?()
    }
}

private final class FakeTap: SystemAudioTap, @unchecked Sendable {
    private let lock = NSLock()
    private var starts = 0
    private var stops = 0

    var startCount: Int { lock.withLock { starts } }
    var stopCount: Int { lock.withLock { stops } }

    func start() throws { lock.withLock { starts += 1 } }
    func stop() { lock.withLock { stops += 1 } }
    func restart() {}
}
