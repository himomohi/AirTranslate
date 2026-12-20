import AVFAudio
import CoreAudio
import Foundation

final class OpenAIRealtimeAudioOutput: SpeechOutputRouting, @unchecked Sendable {
    private let queue = DispatchQueue(label: "AirTranslate.OpenAIRealtimeAudioOutput")
    private var engine = AVAudioEngine()
    /// The speaker the engine was built for; nil follows the system default output.
    private var outputDeviceID: AudioDeviceID?
    private var configurationObserver: NSObjectProtocol?
    private let player = AVAudioPlayerNode()
    /// Speeds playback up without raising pitch (screen text catches up with the video).
    private let timePitch = AVAudioUnitTimePitch()
    private static let translatedSampleGain: Float = 1.6
    /// Backlog limit for the legacy live output policy; nil never drops.
    private let maximumBacklogSeconds: Double?
    private let adaptivePlayback: Bool
    private var outputVolume: Float = 1
    private var format: AVAudioFormat?
    private var isConfigured = false
    private var scheduledFrames: AVAudioFramePosition = 0
    private let playback = SpeechPlaybackQueue()
    private var isGeminiPlayback = false
    private var geminiPlayedFrames: AVAudioFramePosition = 0

    init(maximumBacklogSeconds: Double? = 3, adaptivePlayback: Bool = false) {
        self.adaptivePlayback = adaptivePlayback
        self.maximumBacklogSeconds = maximumBacklogSeconds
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
                // engine for the same route plays the unplayed audio again.
                rebuildEngine()
            }
        }
    }

    deinit {
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
    }

    func setOutputDevice(uid: String?) {
        let deviceID = uid.flatMap(SpeechOutputDeviceCatalog.deviceID(forUID:))
        queue.async { [weak self] in
            guard let self, deviceID != outputDeviceID else { return }
            outputDeviceID = deviceID
            rebuildEngine()
        }
    }

    func setVolume(_ volume: Double) {
        queue.async { [weak self] in
            guard let self else { return }
            outputVolume = Float(min(max(volume, 0), 1))
            player.volume = outputVolume
        }
    }

    /// Playback speed, 1 = normal. Clamped to 0.5...4.
    func setRate(_ rate: Float) {
        queue.async { [weak self] in
            self?.timePitch.rate = min(max(rate, 0.5), 4)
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
        playPCM16Base64(audio, sampleRate: sampleRate, geminiTiming: nil)
    }

    func playPCM16Base64(_ audio: String, sampleRate: Double, geminiTiming: GeminiPlaybackTiming? = nil) {
        queue.async { [weak self, audio, geminiTiming] in
            guard let data = Data(base64Encoded: audio), !data.isEmpty else { return }
            self?.playPCM16Data(data, sampleRate: sampleRate, geminiTiming: geminiTiming)
        }
    }

    func playSamples(_ samples: [Float], sampleRate: Double) {
        queue.async { [weak self] in
            self?.play(sampleCount: samples.count, sampleRate: sampleRate) { channel in
                for (index, sample) in samples.enumerated() {
                    channel[index] = sample.isFinite ? min(1, max(-1, sample)) : 0
                }
            }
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

    private func playPCM16Data(_ data: Data, sampleRate: Double, geminiTiming: GeminiPlaybackTiming?) {
        let sampleCount = data.count / MemoryLayout<Int16>.size
        play(sampleCount: sampleCount, sampleRate: sampleRate, geminiTiming: geminiTiming) { channel in
            data.withUnsafeBytes { rawBuffer in
                guard let baseAddress = rawBuffer.baseAddress else { return }
                let samples = baseAddress.assumingMemoryBound(to: Int16.self)
                for index in 0..<sampleCount {
                    let sample = Int16(littleEndian: samples[index])
                    channel[index] = Self.normalizedPCM16Sample(sample, isGemini: geminiTiming != nil)
                }
            }
        }
    }

    static func normalizedPCM16Sample(_ sample: Int16, isGemini: Bool) -> Float {
        // Gemini already generates full-scale PCM. Preserve its dynamics without
        // amplifying loud syllables into clipping.
        let gain: Float = isGemini ? 1 : translatedSampleGain
        return min(1, max(-1, Float(sample) / Float(Int16.max) * gain))
    }

    private func play(
        sampleCount: Int,
        sampleRate: Double,
        geminiTiming: GeminiPlaybackTiming? = nil,
        fill: (UnsafeMutablePointer<Float>) -> Void
    ) {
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

        fill(channel)
        buffer.frameLength = AVAudioFrameCount(sampleCount)

        do {
            try SpeechOutputRoute.start(engine, on: outputDeviceID)
            if let geminiTiming {
                applyGeminiPlayback(timing: geminiTiming, sampleRate: sampleRate, sampleCount: sampleCount)
            } else {
                if isGeminiPlayback {
                    isGeminiPlayback = false
                    timePitch.rate = 1
                }
                discardBacklogIfNeeded(sampleRate: sampleRate)
            }
            playback.append(buffer) {}
            schedulePendingBuffers()
            if !player.isPlaying {
                player.play()
            }
        } catch {
            dropScheduledAudio()
            engine.stop()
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
                guard let self, playback.finish(generation: generation, bufferID: id) != nil,
                      playback.isEmpty else { return }
                queue.async { [weak self] in
                    guard let self, playback.isEmpty, adaptivePlayback || isGeminiPlayback else { return }
                    timePitch.rate = 1
                    isGeminiPlayback = false
                }
            }
        }
    }

    private func dropScheduledAudio() {
        playback.discard()
        stopPlayer()
        isGeminiPlayback = false
    }

    private func stopPlayer() {
        if adaptivePlayback || isGeminiPlayback { timePitch.rate = 1 }
        player.stop()
        scheduledFrames = 0
        geminiPlayedFrames = 0
    }

    // The legacy policy only speeds up for output backlog. Gemini additionally
    // tracks source timing and can slow down slightly when it is keeping up.
    static func livePlaybackRate(backlog: Double, geminiTiming: GeminiPlaybackTiming? = nil) -> Float {
        guard let timing = geminiTiming else {
            return Float(1 + min(0.25, max(0, backlog - 0.25) * 0.20))
        }

        // Keep the input-driven pace through normal jitter. Larger translation
        // delays, queued audio and a waiting speaker increase catch-up pressure.
        let pace = timing.pace.isFinite ? min(1.18, max(0.94, timing.pace)) : 1
        let lag = timing.lag.isFinite ? max(0, timing.lag) : 0
        let queued = backlog.isFinite ? max(0, backlog) : 0
        let lagPressure = min(0.15, max(0, lag - 1.5) * 0.07)
        let backlogPressure = min(0.20, max(0, queued - 0.4) * 0.10)
        let handoffPressure = timing.handoff ? min(0.12, max(0, lag + queued - 1.5) * 0.06) : 0
        let pressure = lagPressure + backlogPressure + handoffPressure
        let slowdownRecovery = max(0, 1 - pace) * min(1, pressure / 0.04)
        return Float(min(1.4, pace + slowdownRecovery + pressure))
    }

    static func shouldDropGeminiBacklog(backlog: Double, maximumBacklogSeconds: Double?) -> Bool {
        guard let maximumBacklogSeconds else { return false }
        // An ordinary 3-second backlog can be caught up without losing words.
        // Keep a separate emergency limit for sustained audio overload.
        return backlog > max(10, maximumBacklogSeconds)
    }

    private func applyGeminiPlayback(timing: GeminiPlaybackTiming, sampleRate: Double, sampleCount: Int) {
        let incomingSeconds = Double(sampleCount) / sampleRate
        if player.isPlaying,
           let nodeTime = player.lastRenderTime,
           let playerTime = player.playerTime(forNodeTime: nodeTime),
           playerTime.isSampleTimeValid {
            let playedFrames = max(0, playerTime.sampleTime)
            scheduledFrames = max(scheduledFrames, playedFrames)
            geminiPlayedFrames = max(geminiPlayedFrames, playedFrames)
        }
        let isStarting = playback.isEmpty
        // A drained queue establishes the new baseline even if the player has
        // not rendered recently enough to provide a valid timestamp.
        if isStarting { geminiPlayedFrames = scheduledFrames }
        var queuedSeconds = Double(max(0, scheduledFrames - geminiPlayedFrames)) / sampleRate
        if !isStarting, Self.shouldDropGeminiBacklog(
            backlog: queuedSeconds + incomingSeconds,
            maximumBacklogSeconds: maximumBacklogSeconds
        ) {
            dropScheduledAudio()
            queuedSeconds = 0
        }

        // Include the arriving chunk and apply a fresh estimate even on the
        // first buffer or after an underrun, when playerTime may be unavailable.
        let rate = Self.livePlaybackRate(backlog: queuedSeconds + incomingSeconds, geminiTiming: timing)
        if !isGeminiPlayback || isStarting || abs(timePitch.rate - rate) >= 0.02 || rate == 1 {
            timePitch.rate = rate
        }
        isGeminiPlayback = true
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
            if adaptivePlayback { timePitch.rate = 1 }
            scheduledFrames = playedFrames
            return
        }

        guard let maximumBacklogSeconds else { return }
        let backlogSeconds = Double(scheduledFrames - playedFrames) / sampleRate
        if adaptivePlayback {
            let rate = Self.livePlaybackRate(backlog: backlogSeconds)
            if abs(timePitch.rate - rate) >= 0.02 || (rate == 1 && timePitch.rate != 1) {
                timePitch.rate = rate
            }
        }
        guard backlogSeconds > maximumBacklogSeconds else { return }

        // Live interpretation favors the newest audio: drop the stale queue and
        // restart playback from the incoming chunk.
        dropScheduledAudio()
    }

    /// Audio that had not finished playing
    /// is scheduled again on the new engine; a buffer that was partly played replays
    /// whole, since chunks are short and repeating a fraction beats losing speech.
    private func rebuildEngine() {
        let sampleRate = format?.sampleRate
        let geminiRate = isGeminiPlayback ? timePitch.rate : nil
        playback.reroute()
        stopPlayer()
        engine.stop()
        if isConfigured {
            engine.detach(player)
            engine.detach(timePitch)
            isConfigured = false
        }
        format = nil
        scheduledFrames = 0
        engine = AVAudioEngine()
        guard !playback.isEmpty else {
            isGeminiPlayback = false
            return
        }
        guard let sampleRate, configuredFormat(sampleRate: sampleRate) != nil else {
            playback.discard()
            isGeminiPlayback = false
            return
        }
        do {
            try SpeechOutputRoute.start(engine, on: outputDeviceID)
            if let geminiRate { timePitch.rate = geminiRate }
            schedulePendingBuffers()
            player.play()
        } catch {
            dropScheduledAudio()
            engine.stop()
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
            engine.disconnectNodeOutput(timePitch)
        } else {
            engine.attach(player)
            engine.attach(timePitch)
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

        engine.connect(player, to: timePitch, format: format)
        engine.connect(timePitch, to: engine.mainMixerNode, format: format)
        player.volume = outputVolume
        engine.mainMixerNode.outputVolume = 1
        engine.prepare()
        self.format = format
        return format
    }
}
