import AirTranslateCore
import AVFoundation
import CoreAudio
import CoreMedia

/// Chooses between the two system-audio sources.
///
/// ScreenCaptureKit leaves out `avconferenced` and `callservicesd`, so FaceTime calls and iPhone calls answered on the Mac
/// are silent there. A Core Audio process tap hears them, but when "System Audio Recording" has not been granted it delivers
/// zeros without any error. So the tap is used only after it has delivered real sound, and only while it keeps running.
struct SystemAudioSourceArbiter {
    enum Source { case screenCaptureKit, processTap }

    static let tapStallSeconds: TimeInterval = 1
    private static let firstRetrySeconds: TimeInterval = 5
    private static let longestRetrySeconds: TimeInterval = 300

    private(set) var tapHasDeliveredSound = false
    private var lastTapBuffer: TimeInterval?
    private var nextTapRetry: TimeInterval?
    private var retryInterval = firstRetrySeconds

    /// Whether this buffer should go to the captioning pipeline.
    mutating func accepts(_ source: Source, hasSound: Bool, now: TimeInterval) -> Bool {
        switch source {
        case .processTap:
            lastTapBuffer = now
            if hasSound { tapHasDeliveredSound = true }
            return tapHasDeliveredSound
        case .screenCaptureKit:
            guard tapHasDeliveredSound, let lastTapBuffer else { return true }
            return now - lastTapBuffer > Self.tapStallSeconds
        }
    }

    /// A new tap has to deliver sound itself before it replaces ScreenCaptureKit again.
    mutating func tapWasRebuilt() {
        tapHasDeliveredSound = false
        lastTapBuffer = nil
    }

    /// True when ScreenCaptureKit hears sound and the tap never has: the permission may just have been granted, and a tap
    /// created before that stays silent. Retries back off, because a refused permission looks the same.
    mutating func shouldRestartTap(screenCaptureHasSound: Bool, now: TimeInterval) -> Bool {
        guard screenCaptureHasSound, !tapHasDeliveredSound else { return false }
        guard let due = nextTapRetry else {
            nextTapRetry = now + retryInterval
            return false
        }
        guard now >= due else { return false }
        retryInterval = min(retryInterval * 2, Self.longestRetrySeconds)
        nextTapRetry = now + retryInterval
        return true
    }
}

/// Finds the rate a device really runs at. With Bluetooth headsets in call mode the reported format can still say 48 kHz
/// while 16 or 24 kHz arrives, which would play the speech back at two or three times its speed.
struct CaptureRateEstimator {
    private static let standardRates: [Double] = [8_000, 16_000, 24_000, 32_000, 44_100, 48_000, 88_200, 96_000]
    private static let windowSeconds = 1.0

    /// Callbacks in one window arrive evenly. A longer pause between two of them is a delivery gap.
    private static let gapFactor = 1.3

    private var firstHostSeconds: Double?
    private var frames = 0.0
    private var previous: (hostSeconds: Double, frames: Double)?
    private var shortestFrame = Double.infinity
    private var longestFrame = 0.0

    /// Returns a corrected rate when the measured one is clearly different from `assumed`.
    mutating func correctedRate(frameCount: Int, hostSeconds: Double, assumed: Double) -> Double? {
        if let previous, previous.frames > 0 {
            let secondsPerFrame = (hostSeconds - previous.hostSeconds) / previous.frames
            shortestFrame = min(shortestFrame, secondsPerFrame)
            longestFrame = max(longestFrame, secondsPerFrame)
        }
        previous = (hostSeconds, Double(frameCount))
        guard let first = firstHostSeconds else {
            startWindow(hostSeconds: hostSeconds, frameCount: frameCount)
            return nil
        }
        let elapsed = hostSeconds - first
        guard elapsed >= Self.windowSeconds else {
            frames += Double(frameCount)
            return nil
        }
        let measured = frames / elapsed
        let hadGap = longestFrame > shortestFrame * Self.gapFactor
        startWindow(hostSeconds: hostSeconds, frameCount: frameCount)
        // A gap lowers the measurement and can land it near a standard rate, so such a window says nothing.
        guard !hadGap,
              abs(measured - assumed) / assumed > 0.06,
              let nearest = Self.standardRates.min(by: { abs($0 - measured) < abs($1 - measured) }),
              nearest != assumed,
              abs(nearest - measured) / nearest < 0.04
        else { return nil }
        return nearest
    }

    private mutating func startWindow(hostSeconds: Double, frameCount: Int) {
        firstHostSeconds = hostSeconds
        frames = Double(frameCount)
        shortestFrame = .infinity
        longestFrame = 0
    }
}

/// What `SystemAudioCapture` needs from a tap, so its lifecycle can be tested without Core Audio.
protocol SystemAudioTap: AnyObject, Sendable {
    func start() throws
    func stop()
    func restart()
}

/// Captures everything the Mac plays, calls included, except this app's own sound.
/// Delivers mono Float32 sample buffers at `sampleRate`, the same shape ScreenCaptureKit delivers.
final class ProcessTapAudioCapture: SystemAudioTap, @unchecked Sendable {
    typealias Handler = @Sendable (_ sampleBuffer: CMSampleBuffer, _ hasSound: Bool) -> Void

    struct TapError: Error { let step: String; let status: OSStatus }

    /// Core Audio does not list this app yet, so a global tap could not leave out AirTranslate's own sound.
    private struct OwnProcessUnavailable: Error {}

    /// The Core Audio calls that decide what the tap excludes and how it watches for this app's process.
    struct CoreAudioCalls: Sendable {
        var ownProcess: @Sendable () -> AudioObjectID? = { ProcessTapAudioCapture.ownProcessObject() }
        var createTap: @Sendable (_ description: CATapDescription, _ tapID: inout AudioObjectID) -> OSStatus = {
            AudioHardwareCreateProcessTap($0, &$1)
        }
        var addRouteListener: @Sendable (
            _ selector: AudioObjectPropertySelector,
            _ queue: DispatchQueue,
            _ onChange: @escaping @Sendable () -> Void
        ) -> (status: OSStatus, cancel: (@Sendable () -> Void)?) = { selector, queue, onChange in
            let listener: AudioObjectPropertyListenerBlock = { _, _ in onChange() }
            var address = ProcessTapAudioCapture.address(selector)
            let status = AudioObjectAddPropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject), &address, queue, listener
            )
            guard status == noErr else { return (status, nil) }
            nonisolated(unsafe) let registered = listener
            return (noErr, {
                var removeAddress = ProcessTapAudioCapture.address(selector)
                AudioObjectRemovePropertyListenerBlock(
                    AudioObjectID(kAudioObjectSystemObject), &removeAddress, queue, registered
                )
            })
        }
        var addProcessListListener: @Sendable (
            _ queue: DispatchQueue,
            _ onChange: @escaping @Sendable () -> Void
        ) -> (status: OSStatus, cancel: (@Sendable () -> Void)?) = { queue, onChange in
            let listener: AudioObjectPropertyListenerBlock = { _, _ in onChange() }
            var address = ProcessTapAudioCapture.address(kAudioHardwarePropertyProcessObjectList)
            let status = AudioObjectAddPropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject), &address, queue, listener
            )
            guard status == noErr else { return (status, nil) }
            nonisolated(unsafe) let registered = listener
            return (noErr, {
                var removeAddress = ProcessTapAudioCapture.address(kAudioHardwarePropertyProcessObjectList)
                AudioObjectRemovePropertyListenerBlock(
                    AudioObjectID(kAudioObjectSystemObject), &removeAddress, queue, registered
                )
            })
        }
    }

    private static let routeChangeSettleSeconds = 0.3
    static let defaultProcessListRetryDelay: TimeInterval = 0.25
    static let defaultMaxProcessListRetries = 5

    private let queue = DispatchQueue(label: "AirTranslate.ProcessTapAudioCapture", qos: .userInitiated)
    private let outputFormat: AVAudioFormat
    private let formatDescription: CMAudioFormatDescription
    private let handler: Handler
    private let onRebuild: @Sendable () -> Void
    private let coreAudio: CoreAudioCalls
    private let processListRetryDelay: TimeInterval
    private let maxProcessListRetries: Int

    // Everything below is only touched on `queue`.
    private var isRunning = false
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var isInterleaved = false
    private var sourceRate = 48_000.0
    private var converter: ProcessTapPCMConverter?
    private var rateEstimator = CaptureRateEstimator()
    private var chunker: AudioTapChunker
    private var routeListeners: [@Sendable () -> Void] = []
    private var processListListener: (@Sendable () -> Void)?
    private var pendingProcessListRetry: DispatchWorkItem?
    private var processListRetryCount = 0
    private var pendingRebuild: DispatchWorkItem?

    init?(
        sampleRate: Int,
        coreAudio: CoreAudioCalls = CoreAudioCalls(),
        processListRetryDelay: TimeInterval = defaultProcessListRetryDelay,
        maxProcessListRetries: Int = defaultMaxProcessListRetries,
        onRebuild: @escaping @Sendable () -> Void,
        handler: @escaping Handler
    ) {
        guard sampleRate > 0, let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: Double(sampleRate), channels: 1, interleaved: false
        ) else { return nil }
        var description: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, asbd: format.streamDescription, layoutSize: 0, layout: nil,
            magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &description
        )
        guard let description else { return nil }
        outputFormat = format
        formatDescription = description
        chunker = AudioTapChunker(sampleRate: sampleRate)
        self.handler = handler
        self.onRebuild = onRebuild
        self.coreAudio = coreAudio
        self.processListRetryDelay = max(0, processListRetryDelay)
        self.maxProcessListRetries = max(0, maxProcessListRetries)
    }

    deinit {
        isRunning = false
        pendingRebuild?.cancel()
        pendingRebuild = nil
        stopObservingRoute()
        stopObservingProcessList()
        tearDown()
    }

    /// Without this app's own process the tap stays off and ScreenCaptureKit carries on; it is built once the process shows up.
    func start() throws {
        try queue.sync {
            guard !isRunning else { return }
            cancelProcessListRetry()
            do { try build() } catch is OwnProcessUnavailable {
                tearDown()
                isRunning = true
                observeRoute()
                observeProcessList()
                return
            } catch { tearDown(); throw error }
            isRunning = true
            observeRoute()
        }
    }

    func stop() {
        queue.sync {
            guard isRunning else { return }
            isRunning = false
            pendingRebuild?.cancel()
            pendingRebuild = nil
            stopObservingRoute()
            stopObservingProcessList()
            tearDown()
        }
    }

    func restart() {
        queue.async { [weak self] in self?.rebuild() }
    }

    // MARK: - Core Audio objects

    private func build() throws {
        // Never a global tap with an empty exclusion list: translated speech would come back as captions.
        guard let ownProcess = coreAudio.ownProcess() else { throw OwnProcessUnavailable() }
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [ownProcess])
        description.name = "AirTranslate"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try Self.check("create tap", coreAudio.createTap(description, &tapID))

        // Only the tap, no output device: the aggregate then follows whatever the Mac plays through.
        // Tap auto-start is left out on purpose; with it, starting blocks until something plays.
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "AirTranslate System Audio",
            kAudioAggregateDeviceUIDKey: "dev.appcaster.AirTranslate.tap.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true
            ]]
        ]
        try Self.check("create device", AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &deviceID))

        var format = AudioStreamBasicDescription()
        try Self.check("read format", Self.read(tapID, kAudioTapPropertyFormat, into: &format))
        isInterleaved = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
        var nominal = 0.0
        let nominalStatus = Self.read(deviceID, kAudioDevicePropertyNominalSampleRate, into: &nominal)
        setSourceRate(nominalStatus == noErr && nominal > 0 ? nominal : format.mSampleRate)

        try Self.check("create callback", AudioDeviceCreateIOProcIDWithBlock(&ioProcID, deviceID, queue) {
            [weak self] _, input, inputTime, _, _ in
            self?.receive(input, at: inputTime.pointee)
        })
        try Self.check("start", AudioDeviceStart(deviceID, ioProcID))
    }

    private func tearDown() {
        if deviceID != kAudioObjectUnknown {
            if let ioProcID {
                AudioDeviceStop(deviceID, ioProcID)
                AudioDeviceDestroyIOProcID(deviceID, ioProcID)
            }
            AudioHardwareDestroyAggregateDevice(deviceID)
        }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        ioProcID = nil
        deviceID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
        converter = nil
        chunker.reset()
    }

    /// A failed rebuild leaves the tap off; ScreenCaptureKit carries on, and the next route change tries again.
    private func rebuild() {
        guard isRunning else { return }
        tearDown()
        onRebuild()
        do { try build() } catch {
            tearDown()
            if error is OwnProcessUnavailable { return observeProcessList() }
        }
        stopObservingProcessList()
    }

    private func setSourceRate(_ rate: Double) {
        sourceRate = rate
        rateEstimator = CaptureRateEstimator()
        chunker.reset()
        converter = ProcessTapPCMConverter(sampleRate: rate, outputFormat: outputFormat)
    }

    // MARK: - Route changes

    private static let routeSelectors = [
        kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDefaultSystemOutputDevice
    ]

    /// Answering a call on AirPods switches them to call mode, and the tap has to follow.
    private func observeRoute() {
        guard routeListeners.isEmpty else { return }
        for selector in Self.routeSelectors {
            let (status, cancel) = coreAudio.addRouteListener(selector, queue) { [weak self] in
                self?.scheduleRebuild()
            }
            guard status == noErr, let cancel else { continue }
            routeListeners.append(cancel)
        }
    }

    private func stopObservingRoute() {
        let listeners = routeListeners
        routeListeners.removeAll(keepingCapacity: false)
        for cancel in listeners {
            cancel()
        }
    }

    // MARK: - Own process

    /// Core Audio reports every change to its list of processes; one of them adds this app.
    private func observeProcessList() {
        guard processListListener == nil else { return }
        let (status, cancel) = coreAudio.addProcessListListener(queue) { [weak self] in
            guard let self, self.isRunning, self.coreAudio.ownProcess() != nil else { return }
            self.rebuild()
        }
        guard status == noErr, let cancel else {
            if coreAudio.ownProcess() != nil {
                restart()
            } else {
                scheduleProcessListRetry()
            }
            return
        }
        processListListener = cancel
        cancelProcessListRetry()
        // It may have appeared between the failed lookup and the listener.
        if coreAudio.ownProcess() != nil { restart() }
    }

    private func scheduleProcessListRetry() {
        guard isRunning, pendingProcessListRetry == nil, processListRetryCount < maxProcessListRetries else { return }
        let delay = processListRetryDelay * Double(1 << min(processListRetryCount, 4))
        processListRetryCount += 1
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingProcessListRetry = nil
            guard self.isRunning else { return }
            if self.coreAudio.ownProcess() != nil {
                self.rebuild()
            } else {
                self.observeProcessList()
            }
        }
        pendingProcessListRetry = work
        queue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelProcessListRetry() {
        pendingProcessListRetry?.cancel()
        pendingProcessListRetry = nil
        processListRetryCount = 0
    }

    private func stopObservingProcessList() {
        cancelProcessListRetry()
        guard let processListListener else { return }
        self.processListListener = nil
        processListListener()
    }

    private func scheduleRebuild() {
        pendingRebuild?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.rebuild() }
        pendingRebuild = work
        queue.asyncAfter(deadline: .now() + Self.routeChangeSettleSeconds, execute: work)
    }

    // MARK: - Audio

    private func receive(_ input: UnsafePointer<AudioBufferList>, at time: AudioTimeStamp) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = buffers.first, let data = first.mData else { return }
        let stride = isInterleaved ? max(1, Int(first.mNumberChannels)) : 1
        let count = Int(first.mDataByteSize) / MemoryLayout<Float>.size / stride
        guard count > 0 else { return }
        let hostSeconds = time.mFlags.contains(.hostTimeValid)
            ? AVAudioTime.seconds(forHostTime: time.mHostTime)
            : AVAudioTime.seconds(forHostTime: mach_absolute_time())
        if let rate = rateEstimator.correctedRate(frameCount: count, hostSeconds: hostSeconds, assumed: sourceRate) {
            setSourceRate(rate)
        }
        let samples = data.assumingMemoryBound(to: Float.self)
        converter?.convertBlocks(samples, frameCount: count, stride: stride) { mono, offset in
            let start = hostSeconds + Double(offset) / sourceRate
            chunker.append(mono, at: start) { [outputFormat, formatDescription, handler] packet, time, hasSound in
                if let buffer = Self.sampleBuffer(packet, format: outputFormat, description: formatDescription, at: time) {
                    handler(buffer, hasSound)
                }
            }
        }
    }

    static func sampleBuffer(
        _ samples: UnsafeBufferPointer<Float>, format: AVAudioFormat, description: CMAudioFormatDescription, at seconds: Double
    ) -> CMSampleBuffer? {
        guard !samples.isEmpty, let base = samples.baseAddress else { return nil }
        // Core Media copies these samples into its own block. The handler can retain the result
        // even though the chunker immediately reuses the memory behind this single-channel list.
        var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
            mNumberChannels: 1,
            mDataByteSize: UInt32(samples.count * MemoryLayout<Float>.size),
            mData: UnsafeMutableRawPointer(mutating: base)
        ))
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: CMTimeScale(format.sampleRate)),
            presentationTimeStamp: CMTime(seconds: seconds, preferredTimescale: 1_000_000_000),
            decodeTimeStamp: .invalid
        )
        var buffer: CMSampleBuffer?
        guard CMSampleBufferCreate(
            allocator: kCFAllocatorDefault, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil,
            formatDescription: description, sampleCount: samples.count, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &buffer
        ) == noErr, let buffer else { return nil }
        guard CMSampleBufferSetDataBufferFromAudioBufferList(
            buffer, blockBufferAllocator: kCFAllocatorDefault, blockBufferMemoryAllocator: kCFAllocatorDefault,
            flags: 0, bufferList: &list
        ) == noErr else { return nil }
        guard CMSampleBufferSetDataReady(buffer) == noErr else { return nil }
        return buffer
    }

    // MARK: - Helpers

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func read<Value>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, into value: inout Value) -> OSStatus {
        var address = address(selector)
        var size = UInt32(MemoryLayout<Value>.size)
        return withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0) }
    }

    private static func ownProcessObject() -> AudioObjectID? {
        var address = address(kAudioHardwarePropertyTranslatePIDToProcessObject)
        var pid = getpid()
        var object = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, UInt32(MemoryLayout<pid_t>.size), &pid, &size, &object
        )
        return status == noErr && object != kAudioObjectUnknown ? object : nil
    }

    private static func check(_ step: String, _ status: OSStatus) throws {
        guard status == noErr else { throw TapError(step: step, status: status) }
    }
}

/// A single tap rate owns one converter and its scratch buffers. Only the serial tap queue uses them.
final class ProcessTapPCMConverter {
    private let converter: AVAudioConverter
    private var source: AVAudioPCMBuffer
    private var target: AVAudioPCMBuffer

    init?(sampleRate: Double, outputFormat: AVAudioFormat) {
        guard sampleRate.isFinite, sampleRate > 0,
              let input = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false
              ),
              let converter = AVAudioConverter(from: input, to: outputFormat),
              let buffers = Self.makeBuffers(for: converter, capacity: 4096)
        else { return nil }
        self.converter = converter
        source = buffers.0
        target = buffers.1
    }

    private static func makeBuffers(
        for converter: AVAudioConverter, capacity: AVAudioFrameCount
    ) -> (AVAudioPCMBuffer, AVAudioPCMBuffer)? {
        let input = converter.inputFormat
        let output = converter.outputFormat
        let frames = (Double(capacity) * output.sampleRate / input.sampleRate).rounded(.up) + 64
        guard let targetCapacity = AVAudioFrameCount(exactly: frames),
              let source = AVAudioPCMBuffer(pcmFormat: input, frameCapacity: capacity),
              let target = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: targetCapacity)
        else { return nil }
        return (source, target)
    }

    // Bound each resampling pull so a large final device callback doesn't leave
    // completed audio queued until the next device callback. Consume synchronously.
    func convertBlocks(
        _ samples: UnsafePointer<Float>, frameCount: Int, stride: Int,
        emit: (UnsafeBufferPointer<Float>, Int) -> Void
    ) {
        guard frameCount > 0, stride > 0 else { return }
        var offset = 0
        while offset < frameCount {
            let count = min(4096, frameCount - offset)
            guard let pcm = convert(samples.advanced(by: offset * stride), frameCount: count, stride: stride),
                  let channel = pcm.floatChannelData?[0] else { return }
            emit(UnsafeBufferPointer(start: channel, count: Int(pcm.frameLength)), offset)
            offset += count
        }
    }

    /// The returned PCM storage is valid until the next conversion. Grow only for larger device blocks.
    func convert(_ samples: UnsafePointer<Float>, frameCount: Int, stride: Int) -> AVAudioPCMBuffer? {
        guard frameCount > 0, stride > 0, let length = AVAudioFrameCount(exactly: frameCount) else { return nil }
        if length > source.frameCapacity {
            guard let buffers = Self.makeBuffers(for: converter, capacity: length) else { return nil }
            (source, target) = buffers
        }
        guard let channel = source.floatChannelData?[0] else { return nil }
        source.frameLength = length
        target.frameLength = 0
        // The tap mixes down to mono itself, so the first channel carries everything.
        if stride == 1 {
            channel.update(from: samples, count: frameCount)
        } else {
            for i in 0..<frameCount { channel[i] = samples[i * stride] }
        }

        // .noDataNow keeps the converter primed across callbacks. .endOfStream would stop it.
        nonisolated(unsafe) var supplied = false
        nonisolated(unsafe) let inputBuffer = source
        var error: NSError?
        let status = converter.convert(to: target, error: &error) { _, status in
            guard !supplied else { status.pointee = .noDataNow; return nil }
            supplied = true
            status.pointee = .haveData
            return inputBuffer
        }
        guard error == nil, status != .error else { return nil }
        return target
    }
}
