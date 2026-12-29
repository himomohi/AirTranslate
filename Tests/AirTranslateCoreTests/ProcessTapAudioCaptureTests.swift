import AVFoundation
import CoreAudio
import CoreMedia
import Testing
@testable import AirTranslate

struct ProcessTapAudioCaptureTests {
    @Test
    func refusedTapNeverReplacesScreenCaptureKit() {
        var arbiter = SystemAudioSourceArbiter()
        for step in 0..<500 {
            let now = Double(step) * 0.02
            let result1 = arbiter.accepts(.processTap, hasSound: false, now: now)
            #expect(!result1)
            let result2 = arbiter.accepts(.screenCaptureKit, hasSound: true, now: now)
            #expect(result2)
        }
    }

    @Test
    func callAudioOnlyTheTapHearsIsUsedAndNeverDoubled() {
        var arbiter = SystemAudioSourceArbiter()
        let result3 = arbiter.accepts(.screenCaptureKit, hasSound: false, now: 0)
        #expect(result3)
        let result4 = arbiter.accepts(.processTap, hasSound: true, now: 0.01)
        #expect(result4)
        let result5 = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 0.02)
        #expect(!result5)
        // Silence between sentences does not switch back.
        let result6 = arbiter.accepts(.processTap, hasSound: false, now: 0.9)
        #expect(result6)
        let result7 = arbiter.accepts(.screenCaptureKit, hasSound: false, now: 0.91)
        #expect(!result7)
    }

    @Test
    func stalledTapFallsBackAndRecovers() {
        var arbiter = SystemAudioSourceArbiter()
        let result8 = arbiter.accepts(.processTap, hasSound: true, now: 0)
        #expect(result8)
        let result9 = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 0.9)
        #expect(!result9)
        let result10 = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 1.1)
        #expect(result10)
        let result11 = arbiter.accepts(.processTap, hasSound: false, now: 1.2)
        #expect(result11)
        let result12 = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 1.3)
        #expect(!result12)
    }

    @Test
    func silentTapIsRetriedWithGrowingPausesOnlyWhileSoundPlays() {
        var arbiter = SystemAudioSourceArbiter()
        var retries: [Double] = []
        for second in 0..<40 where arbiter.shouldRestartTap(screenCaptureHasSound: true, now: Double(second)) {
            retries.append(Double(second))
        }
        #expect(retries == [5, 15, 35])
        var quiet = SystemAudioSourceArbiter()
        let quietRetry = (0..<40).contains { quiet.shouldRestartTap(screenCaptureHasSound: false, now: Double($0)) }
        #expect(!quietRetry)
        _ = arbiter.accepts(.processTap, hasSound: true, now: 41)
        let result13 = arbiter.shouldRestartTap(screenCaptureHasSound: true, now: 1_000)
        #expect(!result13)
    }

    @Test(arguments: [(48_000.0, 16_000.0), (48_000.0, 24_000.0), (44_100.0, 48_000.0)])
    func realDeviceRateReplacesAWrongReportedOne(reported: Double, real: Double) {
        #expect(firstCorrection(real: real, assumed: reported) == real)
    }

    @Test
    func matchingRateAndDeliveryGapsAreLeftAlone() {
        #expect(firstCorrection(real: 48_000, assumed: 48_000) == nil)
        var estimator = CaptureRateEstimator()
        let result14 = estimator.correctedRate(frameCount: 480, hostSeconds: 0, assumed: 48_000)
        #expect(result14 == nil)
        let result15 = estimator.correctedRate(frameCount: 480, hostSeconds: 0.01, assumed: 48_000)
        #expect(result15 == nil)
        let result16 = estimator.correctedRate(frameCount: 480, hostSeconds: 9, assumed: 48_000)
        #expect(result16 == nil)
    }

    @Test
    func sampleBufferMatchesWhatThePipelineExpects() throws {
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false
        ))
        var samples = (0..<320).map { Float(sin(Double($0) * 0.1)) * 0.5 }
        let result = samples.withUnsafeBufferPointer {
            ProcessTapAudioCapture.sampleBuffer($0, format: format, description: format.formatDescription, at: 12.5)
        }
        // Overwrite the same backing memory, as the next callback would.
        for index in samples.indices { samples[index] = 0 }
        let buffer = try #require(result)
        #expect(buffer.isValid && CMSampleBufferDataIsReady(buffer))
        #expect(CMSampleBufferGetNumSamples(buffer) == 320)
        #expect(abs(CMSampleBufferGetPresentationTimeStamp(buffer).seconds - 12.5) < 0.000_1)
        let level = try #require(AudioLevelCalculator.decibels(from: buffer))
        #expect(abs(level - -9) < 0.5)
    }

    @Test
    func conversionReusesBuffersAcrossDifferentCallbackLengthsAndStrides() throws {
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false
        ))
        let converter = try #require(ProcessTapPCMConverter(sampleRate: 16_000, outputFormat: format))
        let stereo = (0..<8192).flatMap { [Float($0) / 8192, Float(-1)] }
        try stereo.withUnsafeBufferPointer { data in
            let start = try #require(data.baseAddress)
            let first = try #require(converter.convert(start, frameCount: 512, stride: 2))
            #expect(first.frameLength == 512)
            #expect(first.floatChannelData?[0][511] == stereo[1022])
            let second = try #require(converter.convert(start, frameCount: 80, stride: 1))
            #expect(first === second)
            #expect(second.frameLength == 80)
            #expect(second.floatChannelData?[0][1] == -1)
            let large = try #require(converter.convert(start, frameCount: 8192, stride: 2))
            #expect(large !== first)
            #expect(large.frameLength == 8192)
            #expect(large.floatChannelData?[0][8191] == stereo[16382])
            let next = try #require(converter.convert(start, frameCount: 320, stride: 2))
            #expect(large === next)
            #expect(next.frameLength == 320)
        }
    }

    @Test(arguments: [24_000, 44_100, 48_000, 96_000])
    func largeLastBlockDoesNotNeedAnExtraCallback(rate: Int) throws {
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false
        ))
        var frames = [Float]()
        let input = (0..<(2 * rate)).flatMap { [Float(sin(Double($0) * 0.05)), Float(-1)] }
        for size in [512, 8192] {
            let converter = try #require(ProcessTapPCMConverter(sampleRate: Double(rate), outputFormat: format))
            var output = [Float]()
            input.withUnsafeBufferPointer { p in
                for i in stride(from: 0, to: 2 * rate, by: size) {
                    converter.convertBlocks(p.baseAddress!.advanced(by: i * 2),
                                            frameCount: min(size, 2 * rate - i), stride: 2) { mono, _ in
                        output.append(contentsOf: mono)
                    }
                }
            }
            if size == 512 { frames = output }
            else {
                #expect(abs(32_000 - output.count) < 32)
                #expect(output.count == frames.count)
                #expect(zip(output, frames).allSatisfy { abs($0 - $1) < 0.00001 })
            }
        }
    }

    @Test(arguments: [44_100, 48_000])
    func continuousResamplingDoesNotReplayThePreviousCallback(rate: Int) throws {
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false
        ))
        let converter = try #require(ProcessTapPCMConverter(sampleRate: Double(rate), outputFormat: format))
        let tone = (0..<(rate / 2)).map { Float(sin(Double($0) * 880 * .pi / Double(rate))) * 0.5 }
        let input = tone + Array(repeating: Float.zero, count: rate / 2)
        var result: [Float] = []
        try input.withUnsafeBufferPointer { samples in
            let first = try #require(samples.baseAddress)
            for offset in stride(from: 0, to: samples.count, by: 512) {
                let n = min(512, samples.count - offset)
                let pcm = try #require(converter.convert(first.advanced(by: offset), frameCount: n, stride: 1))
                let output = try #require(pcm.floatChannelData?[0])
                result.append(contentsOf: UnsafeBufferPointer(start: output, count: Int(pcm.frameLength)))
            }
        }
        // The tail of the resampling filter is held until more input arrives.
        #expect(abs(result.count - 16_000) < 320)
        #expect(result.prefix(7_000).contains { abs($0) > 0.25 })
        #expect(result.suffix(7_000).allSatisfy { abs($0) < 0.000_01 })
    }

    @Test
    func rebuiltTapHasToDeliverSoundAgain() {
        var arbiter = SystemAudioSourceArbiter()
        let proven = arbiter.accepts(.processTap, hasSound: true, now: 0)
        #expect(proven)
        arbiter.tapWasRebuilt()
        let silentTap = arbiter.accepts(.processTap, hasSound: false, now: 0.5)
        let screenCapture = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 0.51)
        #expect(!silentTap && screenCapture)
        let recovered = arbiter.accepts(.processTap, hasSound: true, now: 0.6)
        let screenCaptureAfter = arbiter.accepts(.screenCaptureKit, hasSound: true, now: 0.61)
        #expect(recovered && !screenCaptureAfter)
    }

    @Test(arguments: [0.51, 0.06, 0.1, 0.118])
    func aDeliveryGapNeverLooksLikeAnotherRate(gap: Double) {
        var estimator = CaptureRateEstimator()
        var time = 0.0
        var corrections: [Double] = []
        for index in 0..<400 {
            if index == 49 { time += gap }
            if let rate = estimator.correctedRate(frameCount: 480, hostSeconds: time, assumed: 48_000) { corrections.append(rate) }
            time += 0.01
        }
        #expect(corrections.isEmpty)
    }

    private func firstCorrection(real: Double, assumed: Double) -> Double? {
        var estimator = CaptureRateEstimator()
        let frames = 512
        for index in 0..<400 {
            let time = Double(index * frames) / real
            if let rate = estimator.correctedRate(frameCount: frames, hostSeconds: time, assumed: assumed) { return rate }
        }
        return nil
    }

    /// A global tap with an empty exclusion list would caption AirTranslate's own translated speech.
    @Test
    func noGlobalTapIsCreatedWhileTheOwnProcessIsUnavailable() throws {
        let coreAudio = FakeCoreAudio()
        let tap = try #require(coreAudio.makeTap())

        try tap.start()
        tap.restart()
        tap.stop()
        #expect(coreAudio.lookups > 0)
        #expect(coreAudio.exclusions.isEmpty)
    }

    @Test
    func theTapIsRetriedOnceTheOwnProcessIsAvailable() throws {
        let coreAudio = FakeCoreAudio()
        let tap = try #require(coreAudio.makeTap())
        try tap.start()
        #expect(coreAudio.exclusions.isEmpty)
        #expect(coreAudio.activeProcessListListeners == 1)

        coreAudio.ownProcess = 161
        coreAudio.fireProcessListChanged()
        tap.stop()
        #expect(coreAudio.exclusions == [[161]])
        #expect(coreAudio.removedProcessListListeners == 1)
    }

    @Test
    func failedProcessListListenerRegistrationRetriesBoundedWithoutCreatingUnfilteredTap() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.processListListenerStatus = kAudioHardwareUnspecifiedError
        let tap = try #require(coreAudio.makeTap(processListRetryDelay: 0.01, maxProcessListRetries: 3))

        try tap.start()
        #expect(coreAudio.waitForProcessListRegistrations(atLeast: 4, timeout: 1.0))
        // Allow extra time to confirm retries stop at the configured bound.
        Thread.sleep(forTimeInterval: 0.08)
        tap.stop()

        #expect(coreAudio.processListListenerRegistrations == 4)
        #expect(coreAudio.activeProcessListListeners == 0)
        #expect(coreAudio.exclusions.isEmpty)
    }

    @Test
    func failedProcessListListenerDoesNotStickAndRecoversWhenRegistrationSucceeds() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.processListListenerStatus = kAudioHardwareUnspecifiedError
        let tap = try #require(coreAudio.makeTap(processListRetryDelay: 0.02, maxProcessListRetries: 5))

        try tap.start()
        let failedAttempts = coreAudio.processListListenerRegistrations
        #expect(failedAttempts >= 1)
        #expect(coreAudio.activeProcessListListeners == 0)
        #expect(coreAudio.exclusions.isEmpty)

        coreAudio.processListListenerStatus = noErr
        #expect(coreAudio.waitForActiveProcessListListener(timeout: 1.0))
        #expect(coreAudio.processListListenerRegistrations > failedAttempts)
        #expect(coreAudio.exclusions.isEmpty)

        coreAudio.ownProcess = 161
        coreAudio.fireProcessListChanged()
        tap.stop()

        #expect(coreAudio.exclusions == [[161]])
        #expect(coreAudio.removedProcessListListeners == 1)
    }

    @Test
    func stopCancelsPendingProcessListListenerRetry() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.processListListenerStatus = kAudioHardwareUnspecifiedError
        let tap = try #require(coreAudio.makeTap(processListRetryDelay: 0.2, maxProcessListRetries: 3))

        try tap.start()
        #expect(coreAudio.processListListenerRegistrations == 1)
        tap.stop()

        Thread.sleep(forTimeInterval: 0.3)
        #expect(coreAudio.processListListenerRegistrations == 1)
        #expect(coreAudio.exclusions.isEmpty)
    }

    @Test
    func theOwnProcessIsExcludedFromTheStart() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.ownProcess = 161
        let tap = try #require(coreAudio.makeTap())

        // The fake refuses to create the tap, so no audio hardware is touched.
        #expect(throws: ProcessTapAudioCapture.TapError.self) { try tap.start() }
        #expect(coreAudio.exclusions == [[161]])
    }

    @Test
    func partialRouteListenerFailureOnlyUnregistersSucceededSelectors() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.routeListenerStatuses = [
            kAudioHardwarePropertyDefaultOutputDevice: noErr,
            kAudioHardwarePropertyDefaultSystemOutputDevice: kAudioHardwareUnspecifiedError
        ]
        let tap = try #require(coreAudio.makeTap())

        try tap.start()
        #expect(coreAudio.routeListenerRegistrationAttempts == [
            kAudioHardwarePropertyDefaultOutputDevice,
            kAudioHardwarePropertyDefaultSystemOutputDevice
        ])
        #expect(coreAudio.activeRouteSelectors == [kAudioHardwarePropertyDefaultOutputDevice])

        tap.stop()
        tap.stop()
        #expect(coreAudio.activeRouteSelectors.isEmpty)
        #expect(coreAudio.removedRouteSelectors == [kAudioHardwarePropertyDefaultOutputDevice])
    }

    @Test
    func fullRouteListenerFailureUnregistersNothing() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.routeListenerStatuses = [
            kAudioHardwarePropertyDefaultOutputDevice: kAudioHardwareUnspecifiedError,
            kAudioHardwarePropertyDefaultSystemOutputDevice: kAudioHardwareUnspecifiedError
        ]
        let tap = try #require(coreAudio.makeTap())

        try tap.start()
        #expect(coreAudio.routeListenerRegistrationAttempts == [
            kAudioHardwarePropertyDefaultOutputDevice,
            kAudioHardwarePropertyDefaultSystemOutputDevice
        ])
        #expect(coreAudio.activeRouteSelectors.isEmpty)

        tap.stop()
        #expect(coreAudio.removedRouteSelectors.isEmpty)
    }

    @Test
    func deinitWithoutStopCleansUpRouteAndProcessListListeners() throws {
        let coreAudio = FakeCoreAudio()
        weak var weakTap: ProcessTapAudioCapture?

        try {
            let tap = try #require(coreAudio.makeTap())
            weakTap = tap
            try tap.start()
            #expect(coreAudio.activeRouteSelectors == [
                kAudioHardwarePropertyDefaultOutputDevice,
                kAudioHardwarePropertyDefaultSystemOutputDevice
            ])
            #expect(coreAudio.activeProcessListListeners == 1)
        }()

        #expect(weakTap == nil)
        #expect(coreAudio.activeRouteSelectors.isEmpty)
        #expect(coreAudio.removedRouteSelectors == [
            kAudioHardwarePropertyDefaultOutputDevice,
            kAudioHardwarePropertyDefaultSystemOutputDevice
        ])
        #expect(coreAudio.activeProcessListListeners == 0)
        #expect(coreAudio.removedProcessListListeners == 1)
    }

    @Test
    func deinitWithoutStopCancelsPendingProcessListRetry() throws {
        let coreAudio = FakeCoreAudio()
        coreAudio.processListListenerStatus = kAudioHardwareUnspecifiedError
        weak var weakTap: ProcessTapAudioCapture?

        try {
            let tap = try #require(coreAudio.makeTap(processListRetryDelay: 0.2, maxProcessListRetries: 3))
            weakTap = tap
            try tap.start()
            #expect(coreAudio.processListListenerRegistrations == 1)
            #expect(coreAudio.activeRouteSelectors.count == 2)
        }()

        #expect(weakTap == nil)
        #expect(coreAudio.activeRouteSelectors.isEmpty)
        #expect(coreAudio.removedRouteSelectors.count == 2)

        Thread.sleep(forTimeInterval: 0.3)
        #expect(coreAudio.processListListenerRegistrations == 1)
    }
}

/// Stands in for the process lookup, process-list listener registration, and tap creation.
/// It records what each tap would leave out and then refuses it.
private final class FakeCoreAudio: @unchecked Sendable {
    private struct ListenerEntry {
        let id: Int
        let queue: DispatchQueue
        let onChange: @Sendable () -> Void
    }

    private struct RouteListenerEntry {
        let id: Int
        let selector: AudioObjectPropertySelector
    }

    private let lock = NSLock()
    private var ownProcessStorage: AudioObjectID?
    private var listenerStatusStorage: OSStatus = noErr
    private var routeListenerStatusesStorage: [AudioObjectPropertySelector: OSStatus] = [:]
    private var lookupCount = 0
    private var registrationCount = 0
    private var removedCount = 0
    private var nextListenerID = 0
    private var listeners: [ListenerEntry] = []
    private var nextRouteListenerID = 0
    private var routeAttemptedSelectors: [AudioObjectPropertySelector] = []
    private var activeRoutes: [RouteListenerEntry] = []
    private var removedRoutes: [AudioObjectPropertySelector] = []
    private var recordedExclusions: [[AudioObjectID]] = []

    var ownProcess: AudioObjectID? {
        get { lock.withLock { ownProcessStorage } }
        set { lock.withLock { ownProcessStorage = newValue } }
    }
    var processListListenerStatus: OSStatus {
        get { lock.withLock { listenerStatusStorage } }
        set { lock.withLock { listenerStatusStorage = newValue } }
    }
    var routeListenerStatuses: [AudioObjectPropertySelector: OSStatus] {
        get { lock.withLock { routeListenerStatusesStorage } }
        set { lock.withLock { routeListenerStatusesStorage = newValue } }
    }
    var lookups: Int { lock.withLock { lookupCount } }
    var processListListenerRegistrations: Int { lock.withLock { registrationCount } }
    var activeProcessListListeners: Int { lock.withLock { listeners.count } }
    var removedProcessListListeners: Int { lock.withLock { removedCount } }
    var routeListenerRegistrationAttempts: [AudioObjectPropertySelector] { lock.withLock { routeAttemptedSelectors } }
    var activeRouteSelectors: [AudioObjectPropertySelector] { lock.withLock { activeRoutes.map(\.selector) } }
    var removedRouteSelectors: [AudioObjectPropertySelector] { lock.withLock { removedRoutes } }
    /// One entry for each global tap that was asked for.
    var exclusions: [[AudioObjectID]] { lock.withLock { recordedExclusions } }

    func fireProcessListChanged() {
        let snapshot = lock.withLock { listeners }
        for entry in snapshot {
            entry.queue.sync { entry.onChange() }
        }
    }

    func waitForProcessListRegistrations(atLeast count: Int, timeout: TimeInterval) -> Bool {
        waitUntil(timeout: timeout) { self.processListListenerRegistrations >= count }
    }

    func waitForActiveProcessListListener(timeout: TimeInterval) -> Bool {
        waitUntil(timeout: timeout) { self.activeProcessListListeners > 0 }
    }

    private func waitUntil(timeout: TimeInterval, condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.005)
        }
        return condition()
    }

    func makeTap(
        processListRetryDelay: TimeInterval = 0.05,
        maxProcessListRetries: Int = 3
    ) -> ProcessTapAudioCapture? {
        ProcessTapAudioCapture(
            sampleRate: 16_000,
            coreAudio: .init(
                ownProcess: { [self] in lock.withLock { lookupCount += 1; return ownProcessStorage } },
                createTap: { [self] description, _ in
                    lock.withLock { recordedExclusions.append(description.processes) }
                    return kAudioHardwareUnspecifiedError
                },
                addRouteListener: { [self] selector, _, _ in
                    lock.withLock {
                        routeAttemptedSelectors.append(selector)
                        let status = routeListenerStatusesStorage[selector] ?? noErr
                        guard status == noErr else {
                            return (status, nil)
                        }
                        nextRouteListenerID += 1
                        let id = nextRouteListenerID
                        activeRoutes.append(RouteListenerEntry(id: id, selector: selector))
                        return (noErr, { [self] in
                            self.lock.withLock {
                                if let index = self.activeRoutes.firstIndex(where: { $0.id == id }) {
                                    let entry = self.activeRoutes.remove(at: index)
                                    self.removedRoutes.append(entry.selector)
                                }
                            }
                        })
                    }
                },
                addProcessListListener: { [self] queue, onChange in
                    lock.withLock {
                        registrationCount += 1
                        guard listenerStatusStorage == noErr else {
                            return (listenerStatusStorage, nil)
                        }
                        nextListenerID += 1
                        let id = nextListenerID
                        listeners.append(ListenerEntry(id: id, queue: queue, onChange: onChange))
                        return (noErr, { [self] in
                            self.lock.withLock {
                                if let index = self.listeners.firstIndex(where: { $0.id == id }) {
                                    self.listeners.remove(at: index)
                                    self.removedCount += 1
                                }
                            }
                        })
                    }
                }
            ),
            processListRetryDelay: processListRetryDelay,
            maxProcessListRetries: maxProcessListRetries,
            onRebuild: {},
            handler: { _, _ in }
        )
    }
}
