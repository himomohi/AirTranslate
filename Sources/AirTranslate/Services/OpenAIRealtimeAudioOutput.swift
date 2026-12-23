import AVFAudio
import CoreAudio
import Foundation

final class OpenAIRealtimeAudioOutput: SpeechOutputRouting, @unchecked Sendable {
    private let queue = DispatchQueue(label: "AirTranslate.OpenAIRealtimeAudioOutput")
    private let resolveDeviceID: @Sendable (String) -> AudioDeviceID?
    private let failureLock = NSLock()
    private var failureHandler: (@Sendable () -> Void)?
    private var engine = AVAudioEngine()
    private var outputDeviceUID: String?
    /// The speaker the engine was built for; nil follows the system default output.
    private var outputDeviceID: AudioDeviceID?
    private var configurationObserver: NSObjectProtocol?
    private let player = AVAudioPlayerNode()
    private let translatedSampleGain: Float = 1.6
    static let softLimiterThreshold: Float = 0.85
    private let maximumBacklogSeconds: Double = 3
    private var outputVolume: Float = 1
    private var format: AVAudioFormat?
    private var isConfigured = false
    private var scheduledFrames: AVAudioFramePosition = 0
    private let playback = SpeechPlaybackQueue()

    var onFailure: (@Sendable () -> Void)? {
        get { failureLock.withLock { failureHandler } }
        set { failureLock.withLock { failureHandler = newValue } }
    }

    init(
        resolveDeviceID: @escaping @Sendable (String) -> AudioDeviceID? = SpeechOutputDeviceCatalog.deviceID(forUID:),
        onFailure: (@Sendable () -> Void)? = nil
    ) {
        self.resolveDeviceID = resolveDeviceID
        self.failureHandler = onFailure
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let changed = notification.object as? AVAudioEngine else { return }
            let changedEngine = ObjectIdentifier(changed)
            self?.queue.async { [weak self] in
                guard let self, isConfigured, ObjectIdentifier(engine) == changedEngine else { return }
                // The engine stopped itself (the device or its format changed); a fresh
                // engine for the current resolved route plays the unplayed audio again.
                rebuildEngine()
            }
        }
    }

    deinit {
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
    }

    var currentOutputDeviceUID: String? { queue.sync { outputDeviceUID } }
    var currentOutputDeviceID: AudioDeviceID? { queue.sync { outputDeviceID } }

    func setOutputDevice(uid: String?) {
        queue.async { [weak self] in
            guard let self else { return }
            outputDeviceUID = uid
            let deviceID = resolveCurrentDeviceID()
            guard deviceID != outputDeviceID else { return }
            outputDeviceID = deviceID
            rebuildEngine()
        }
    }

    func rerouteForConfigurationChange() {
        queue.sync { rebuildEngine() }
    }

    func setVolume(_ volume: Double) {
        queue.async { [weak self] in
            guard let self else { return }
            outputVolume = Float(min(max(volume, 0), 1))
            player.volume = outputVolume
        }
    }

    /// Seconds of audio scheduled but not yet played (at normal speed).
    func backlogSeconds() -> Double {
        queue.sync {
            guard let format, player.isPlaying,
                  let nodeTime = player.lastRenderTime,
                  let playerTime = player.playerTime(forNodeTime: nodeTime),
                  playerTime.isSampleTimeValid else { return 0 }
            return max(0, Double(scheduledFrames - max(0, playerTime.sampleTime)) / format.sampleRate)
        }
    }

    func playPCM16Base64(_ audio: String, sampleRate: Double) {
        queue.async { [weak self, audio] in
            guard let data = Data(base64Encoded: audio), !data.isEmpty else { return }
            self?.playPCM16Data(data, sampleRate: sampleRate)
        }
    }

    var hasPendingAudio: Bool { queue.sync { !playback.isEmpty } }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            dropScheduledAudio()
            engine.stop()
        }
    }

    static func softLimit(_ sample: Float, threshold: Float = softLimiterThreshold) -> Float {
        guard sample.isFinite else { return 0 }
        let safeThreshold = min(max(threshold, 0.01), 0.99)
        let magnitude = abs(sample)
        guard magnitude > safeThreshold else { return sample }
        let headroom = 1.0 - safeThreshold
        let compressed = safeThreshold + headroom * tanhf((magnitude - safeThreshold) / headroom)
        return sample.sign == .minus ? -compressed : compressed
    }

    private func playPCM16Data(_ data: Data, sampleRate: Double) {
        let sampleCount = data.count / MemoryLayout<Int16>.size
        guard sampleCount > 0,
              let format = configuredFormat(sampleRate: sampleRate),
              let buffer = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: AVAudioFrameCount(sampleCount)
              ),
              let channel = buffer.floatChannelData?.pointee
        else {
            return
        }

        data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            let samples = baseAddress.assumingMemoryBound(to: Int16.self)
            for index in 0..<sampleCount {
                let sample = Int16(littleEndian: samples[index])
                let normalizedSample = Float(sample) / Float(Int16.max)
                channel[index] = Self.softLimit(normalizedSample * translatedSampleGain)
            }
        }
        buffer.frameLength = AVAudioFrameCount(sampleCount)

        do {
            try SpeechOutputRoute.start(engine, on: outputDeviceID)
            discardBacklogIfNeeded(sampleRate: sampleRate)
            playback.append(buffer) {}
            schedulePendingBuffers()
            if !player.isPlaying {
                player.play()
            }
        } catch {
            dropScheduledAudio()
            engine.stop()
            notifyFailure()
        }
    }

    private func notifyFailure() {
        let handler = failureLock.withLock { failureHandler }
        guard let handler else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            handler()
        }
    }

    private func schedulePendingBuffers() {
        guard let batch = playback.takeBatch() else { return }
        let generation = batch.generation
        for buffer in batch.buffers {
            let id = ObjectIdentifier(buffer)
            scheduledFrames += AVAudioFramePosition(buffer.frameLength)
            player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                // Retire synchronously before a queued device change can reschedule this buffer.
                _ = self?.playback.finish(generation: generation, bufferID: id)
            }
        }
    }

    private func dropScheduledAudio() {
        playback.discard()
        player.stop()
        scheduledFrames = 0
    }

    private func discardBacklogIfNeeded(sampleRate: Double) {
        guard player.isPlaying,
              let nodeTime = player.lastRenderTime,
              let playerTime = player.playerTime(forNodeTime: nodeTime),
              playerTime.isSampleTimeValid
        else {
            return
        }

        let playedFrames = max(0, playerTime.sampleTime)
        if scheduledFrames <= playedFrames {
            // Playback caught up with the queue (underrun); realign the accounting.
            scheduledFrames = playedFrames
            return
        }

        let backlogSeconds = Double(scheduledFrames - playedFrames) / sampleRate
        guard backlogSeconds > maximumBacklogSeconds else { return }

        // Live interpretation favors the newest audio: drop the stale queue and
        // restart playback from the incoming chunk.
        dropScheduledAudio()
    }

    private func resolveCurrentDeviceID() -> AudioDeviceID? {
        outputDeviceUID.flatMap(resolveDeviceID)
    }

    /// Audio that had not finished playing is scheduled again on the new engine;
    /// a buffer that was partly played replays whole, since chunks are short and
    /// repeating a fraction beats losing speech.
    private func rebuildEngine() {
        outputDeviceID = resolveCurrentDeviceID()
        let sampleRate = format?.sampleRate
        playback.reroute()
        player.stop()
        scheduledFrames = 0
        engine.stop()
        if isConfigured {
            engine.detach(player)
            isConfigured = false
        }
        format = nil
        engine = AVAudioEngine()
        guard !playback.isEmpty else { return }
        guard let sampleRate, configuredFormat(sampleRate: sampleRate) != nil else {
            playback.discard()
            return
        }
        do {
            try SpeechOutputRoute.start(engine, on: outputDeviceID)
            schedulePendingBuffers()
            player.play()
        } catch {
            dropScheduledAudio()
            engine.stop()
            notifyFailure()
        }
    }

    private func configuredFormat(sampleRate: Double) -> AVAudioFormat? {
        if let format, format.sampleRate == sampleRate {
            return format
        }

        if isConfigured {
            // Queued audio in the old format cannot play on the new connection.
            dropScheduledAudio()
            engine.stop()
            engine.disconnectNodeOutput(player)
        } else {
            engine.attach(player)
            isConfigured = true
        }

        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        ) else {
            return nil
        }

        engine.connect(player, to: engine.mainMixerNode, format: format)
        player.volume = outputVolume
        engine.mainMixerNode.outputVolume = 1
        engine.prepare()
        self.format = format
        return format
    }
}
