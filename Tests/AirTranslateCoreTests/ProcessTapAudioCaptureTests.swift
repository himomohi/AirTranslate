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
        let samples = (0..<320).map { Float(sin(Double($0) * 0.1)) * 0.5 }
        let buffer = try #require(ProcessTapAudioCapture.sampleBuffer(
            samples, format: format, description: format.formatDescription, at: 12.5
        ))
        #expect(buffer.isValid && CMSampleBufferDataIsReady(buffer))
        #expect(CMSampleBufferGetNumSamples(buffer) == 320)
        #expect(abs(CMSampleBufferGetPresentationTimeStamp(buffer).seconds - 12.5) < 0.000_1)
        let level = try #require(AudioLevelCalculator.decibels(from: buffer))
        #expect(abs(level - -9) < 0.5)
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

        coreAudio.ownProcess = 161
        tap.restart()
        tap.stop()
        #expect(coreAudio.exclusions == [[161]])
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
}

/// Stands in for the process lookup and the tap creation. It records what each tap would leave out and then refuses it.
private final class FakeCoreAudio: @unchecked Sendable {
    private let lock = NSLock()
    private var ownProcessStorage: AudioObjectID?
    private var lookupCount = 0
    private var recordedExclusions: [[AudioObjectID]] = []

    var ownProcess: AudioObjectID? {
        get { lock.withLock { ownProcessStorage } }
        set { lock.withLock { ownProcessStorage = newValue } }
    }
    var lookups: Int { lock.withLock { lookupCount } }
    /// One entry for each global tap that was asked for.
    var exclusions: [[AudioObjectID]] { lock.withLock { recordedExclusions } }

    func makeTap() -> ProcessTapAudioCapture? {
        ProcessTapAudioCapture(
            sampleRate: 16_000,
            coreAudio: .init(
                ownProcess: { [self] in lock.withLock { lookupCount += 1; return ownProcessStorage } },
                createTap: { [self] description, _ in
                    lock.withLock { recordedExclusions.append(description.processes) }
                    return kAudioHardwareUnspecifiedError
                }
            ),
            onRebuild: {},
            handler: { _, _ in }
        )
    }
}
