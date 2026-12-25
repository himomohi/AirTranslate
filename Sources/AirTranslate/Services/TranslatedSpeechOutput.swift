@preconcurrency import AVFAudio
import CoreAudio
import Foundation

final class TranslatedSpeechOutput: NSObject, AVSpeechSynthesizerDelegate, SpeechOutputRouting, @unchecked Sendable {
    private static let maximumQueuedUtterances = 3
    private static let catchUpRatePerQueuedUtterance: Float = 0.05
    private static let maximumCatchUpRateBoost: Float = 0.12
    private static let allowedSpeechKeyCharacters = CharacterSet.letters
        .union(.decimalDigits)
        .union(.whitespacesAndNewlines)

    private let synthesizer = AVSpeechSynthesizer()
    private let devicePlayer: SpeechDevicePlayer
    private var outputDeviceUID: String?
    /// Utterances rendered with `write` and played on the chosen speaker; their keys
    /// clear once the audio has played, not when the synthesizer finishes rendering.
    private var routedUtterances: [ObjectIdentifier: RoutedUtterance] = [:]
    private var routingGeneration: UInt64 = 0

    init(resolveDeviceID: @escaping @Sendable (String) -> AudioDeviceID? = SpeechOutputDeviceCatalog.deviceID(forUID:)) {
        self.devicePlayer = SpeechDevicePlayer(resolveDeviceID: resolveDeviceID)
        super.init()
        synthesizer.delegate = self
    }

    var currentOutputDeviceUID: String? { outputDeviceUID }
    var currentOutputDeviceID: AudioDeviceID? { devicePlayer.currentOutputDeviceID }

    func setVolume(_ volume: Double) {
        devicePlayer.setVolume(Float(min(max(volume, 0), 1)))
    }

    func setOutputDevice(uid: String?) {
        outputDeviceUID = uid
        devicePlayer.setDevice(uid: uid)
    }

    func speak(_ text: String, language: LanguageOption) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        let speechKey = normalizedSpeechKey(trimmedText, language: language)
        let utterance = AVSpeechUtterance(string: trimmedText)
        utterance.voice = AVSpeechSynthesisVoice(language: language.id)
        guard !routedUtterances.values.contains(where: { $0.key == speechKey }) else { return }
        if routedUtterances.count > Self.maximumQueuedUtterances {
            synthesizer.stopSpeaking(at: .word)
            dropRoutedSpeech()
        }
        utterance.rate = Self.catchUpSpeechRate(backlogDepth: routedUtterances.count)
        // Keep even system-default playback inside AirTranslate so ScreenCaptureKit
        // can exclude it. Direct synthesis may play through a separate speech process.
        speakOnOutputDevice(utterance, key: speechKey)
    }

    static func catchUpSpeechRate(backlogDepth: Int) -> Float {
        let boost = min(
            catchUpRatePerQueuedUtterance * Float(max(backlogDepth, 0)),
            maximumCatchUpRateBoost
        )
        return AVSpeechUtteranceDefaultSpeechRate + boost
    }

    var hasPendingAudio: Bool { !routedUtterances.isEmpty }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        dropRoutedSpeech()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finishSpeaking(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finishSpeaking(utterance)
    }

    /// AVSpeechSynthesizer cannot pick a speaker, so render the utterance and play
    /// its buffers on the chosen device, which applies the volume (never twice).
    /// Buffers follow the current route, so a speaker change mid-utterance moves the rest.
    private func speakOnOutputDevice(_ utterance: AVSpeechUtterance, key: String) {
        utterance.volume = 1
        let id = ObjectIdentifier(utterance)
        let generation = routingGeneration
        routedUtterances[id] = RoutedUtterance(key: key, utterance: utterance)
        synthesizer.write(utterance) { [weak self] buffer in
            nonisolated(unsafe) let buffer = buffer as? AVAudioPCMBuffer
            DispatchQueue.main.async {
                self?.playRendered(buffer, utteranceID: id, generation: generation)
            }
        }
    }

    private func playRendered(
        _ buffer: AVAudioPCMBuffer?,
        utteranceID: ObjectIdentifier,
        generation: UInt64
    ) {
        guard generation == routingGeneration, routedUtterances[utteranceID] != nil else { return }
        // A zero-length buffer marks the end of the rendered utterance.
        guard let buffer, buffer.frameLength > 0 else {
            updateRoutedUtterance(utteranceID) { $0.finishRendering() }
            return
        }
        routedUtterances[utteranceID]?.schedule()
        devicePlayer.play(buffer, on: outputDeviceUID) { [weak self] in
            DispatchQueue.main.async {
                self?.finishPlayingBuffer(of: utteranceID, generation: generation)
            }
        }
    }

    private func finishPlayingBuffer(of utteranceID: ObjectIdentifier, generation: UInt64) {
        guard generation == routingGeneration else { return }
        updateRoutedUtterance(utteranceID) { $0.finishPlaying() }
    }

    /// Runs on the synthesizer's thread. Routed utterances finish on the main thread,
    /// where their playback state lives.
    private func finishSpeaking(_ utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        DispatchQueue.main.async { [weak self] in
            self?.updateRoutedUtterance(id) { $0.finishRendering() }
        }
    }

    private func updateRoutedUtterance(_ id: ObjectIdentifier, _ update: (inout RoutedUtterance) -> Void) {
        guard var routed = routedUtterances[id] else { return }
        update(&routed)
        if routed.isDone {
            routedUtterances[id] = nil
        } else {
            routedUtterances[id] = routed
        }
    }

    private func dropRoutedSpeech() {
        routingGeneration &+= 1
        routedUtterances.removeAll()
        devicePlayer.stop()
    }

    private func normalizedSpeechKey(_ text: String, language: LanguageOption) -> String {
        let foldedText = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: language.locale)
        var result = String()
        result.reserveCapacity(foldedText.utf8.count)
        var pendingSpace = false
        for scalar in foldedText.unicodeScalars {
            let isSeparator = CharacterSet.whitespacesAndNewlines.contains(scalar)
                || !Self.allowedSpeechKeyCharacters.contains(scalar)
            if isSeparator {
                if !result.isEmpty { pendingSpace = true }
            } else {
                if pendingSpace {
                    result.append(" ")
                    pendingSpace = false
                }
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }
}

/// Playback progress of one utterance rendered for a chosen speaker: done once
/// rendering has finished and every scheduled buffer has played (or been dropped).
struct RoutedUtterance: Equatable {
    let key: String
    /// Keeps the utterance alive while it is tracked, so its `ObjectIdentifier` key
    /// cannot be reused by a new utterance before playback finishes.
    let utterance: AVSpeechUtterance
    private var pendingBuffers = 0
    private var isRendered = false

    init(key: String, utterance: AVSpeechUtterance) {
        self.key = key
        self.utterance = utterance
    }

    var isDone: Bool { isRendered && pendingBuffers == 0 }

    mutating func schedule() { pendingBuffers += 1 }
    mutating func finishPlaying() { pendingBuffers = max(0, pendingBuffers - 1) }
    mutating func finishRendering() { isRendered = true }
}

/// Schedule only a contiguous run of matching formats. On a route change,
/// reschedule every unplayed buffer and ignore callbacks from the old engine.
final class SpeechPlaybackQueue: @unchecked Sendable {
    struct Item {
        let buffer: AVAudioPCMBuffer
        let completion: @Sendable () -> Void
    }
    // The audio callback retires a buffer before dispatching any main-thread
    // work. Never call AVAudioEngine or a client completion under this lock.
    private let lock = NSLock()
    private var items: [Item] = []
    private var scheduled = 0
    private var generation = 0

    var isEmpty: Bool { lock.withLock { items.isEmpty } }

    func append(_ buffer: AVAudioPCMBuffer, completion: @escaping @Sendable () -> Void) {
        lock.withLock { items.append(Item(buffer: buffer, completion: completion)) }
    }

    func takeBatch() -> (generation: Int, buffers: [AVAudioPCMBuffer])? {
        lock.withLock {
            guard let format = items.first?.buffer.format else { return nil }
            let start = scheduled
            while scheduled < items.count, items[scheduled].buffer.format == format {
                scheduled += 1
            }
            guard scheduled > start else { return nil }
            return (generation, items[start..<scheduled].map(\.buffer))
        }
    }

    func finish(generation: Int, bufferID: ObjectIdentifier) -> Item? {
        lock.withLock {
            guard self.generation == generation,
                  let index = items.prefix(scheduled).firstIndex(where: { ObjectIdentifier($0.buffer) == bufferID })
            else { return nil }
            scheduled -= 1
            return items.remove(at: index)
        }
    }

    func reroute() {
        lock.withLock {
            generation &+= 1
            scheduled = 0
        }
    }

    func discard() {
        let discarded = lock.withLock {
            generation &+= 1
            scheduled = 0
            defer { items.removeAll() }
            return items
        }
        for item in discarded { item.completion() }
    }
}

/// Plays rendered speech on a Core Audio device (nil follows the system default).
final class SpeechDevicePlayer: @unchecked Sendable {
    private let resolveDeviceID: @Sendable (String) -> AudioDeviceID?
    private var engine: AVAudioEngine?
    private let player = AVAudioPlayerNode()
    private var format: AVAudioFormat?
    private var configurationObserver: NSObjectProtocol?
    private var outputDeviceUID: String?
    private var deviceID: AudioDeviceID?
    private var needsRouteRefresh = false
    private var volume: Float = 1
    private let queue = SpeechPlaybackQueue()

    init(resolveDeviceID: @escaping @Sendable (String) -> AudioDeviceID? = SpeechOutputDeviceCatalog.deviceID(forUID:)) {
        self.resolveDeviceID = resolveDeviceID
    }

    deinit { resetEngine() }

    var currentOutputDeviceUID: String? { outputDeviceUID }
    var currentOutputDeviceID: AudioDeviceID? { deviceID }

    func setVolume(_ volume: Float) {
        self.volume = volume
        player.volume = volume
    }

    func setDevice(uid: String?) {
        outputDeviceUID = uid
        let resolvedID = resolveCurrentDeviceID()
        needsRouteRefresh = false
        guard resolvedID != deviceID else { return }
        deviceID = resolvedID
        resetEngine()
        schedule()
    }

    func play(_ buffer: AVAudioPCMBuffer, on uid: String?, completion: @escaping @Sendable () -> Void) {
        guard let buffer = Self.floatBuffer(buffer) else { return completion() }
        preparePlaybackRoute(uid: uid)
        queue.append(buffer, completion: completion)
        schedule()
    }

    func preparePlaybackRoute(uid: String?) {
        // 장치 목록 변경과 엔진 재구성은 같은 UID도 다시 해석해야 한다.
        // PCM을 준비하는 경로에서만 직전 조회 결과(연결 해제 시 nil 포함)를 쓴다.
        guard needsRouteRefresh || uid != outputDeviceUID else { return }
        setDevice(uid: uid)
    }

    func handleConfigurationChange() {
        deviceID = resolveCurrentDeviceID()
        needsRouteRefresh = false
        resetEngine()
        schedule()
    }

    private func resolveCurrentDeviceID() -> AudioDeviceID? {
        outputDeviceUID.flatMap(resolveDeviceID)
    }

    private func schedule() {
        guard let batch = queue.takeBatch(), let nextFormat = batch.buffers.first?.format else { return }
        do {
            let engine = currentEngine()
            if format != nextFormat {
                player.stop()
                engine.disconnectNodeOutput(player)
                engine.connect(player, to: engine.mainMixerNode, format: nextFormat)
                player.volume = volume
                format = nextFormat
            }
            try SpeechOutputRoute.start(engine, on: deviceID)
            let generation = batch.generation
            for buffer in batch.buffers {
                let id = ObjectIdentifier(buffer)
                player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    guard let completion = self?.queue.finish(generation: generation, bufferID: id)?.completion else { return }
                    DispatchQueue.main.async { [weak self] in
                        completion()
                        self?.schedule()
                    }
                }
            }
            if !player.isPlaying { player.play() }
        } catch {
            // 장치 알림보다 재생 실패가 먼저 오면 다음 버퍼에서 다시 확인한다.
            // 지정된 장치에 대한 검증 실패를 다른 스피커로 재시도하지 않는다.
            needsRouteRefresh = true
            resetEngine()
            queue.discard()
        }
    }

    func stop() {
        needsRouteRefresh = true
        queue.discard()
        player.stop()
        engine?.stop()
    }

    private func resetEngine() {
        queue.reroute()
        if let configurationObserver { NotificationCenter.default.removeObserver(configurationObserver) }
        configurationObserver = nil
        player.stop()
        engine?.stop()
        engine?.detach(player)
        engine = nil
        format = nil
    }

    private func currentEngine() -> AVAudioEngine {
        if let engine { return engine }
        let engine = AVAudioEngine()
        engine.attach(player)
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self, weak engine] _ in
            guard let self, let engine, self.engine === engine else { return }
            self.handleConfigurationChange()
        }
        self.engine = engine
        return engine
    }

    /// The engine mixes Float32 only; some voices render Int16.
    private static func floatBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard buffer.format.commonFormat != .pcmFormatFloat32 else { return buffer }
        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: buffer.format.sampleRate,
            channels: buffer.format.channelCount
        ),
            let converter = AVAudioConverter(from: buffer.format, to: format),
            let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength),
            (try? converter.convert(to: converted, from: buffer)) != nil
        else { return nil }
        return converted
    }
}
