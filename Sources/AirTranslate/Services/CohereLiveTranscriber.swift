import Accelerate
import AVFoundation
import CoreMedia
import Foundation

struct CohereLiveChunker: Sendable {
    static let speechRMSThreshold: Float = 0.008
    static let minUtteranceSamples = 16_000
    static let trailingSilenceSamples = 10_400
    static let maxChunkSamples = 192_000
    static let cutSearchSamples = 48_000
    static let energyWindowSamples = 1_600
    static let minFlushSamples = 4_000
    static let preRollSamples = 3_200
    static let firstPreviewSamples = 24_000
    static let autoDetectionPreviewSamples = 64_000
    static let previewIntervalSamples = 32_000

    private var buffer: [Float] = []
    private var hasSpeech = false
    private var trailingSilenceCount = 0
    private var lastPreviewSampleCount = 0

    mutating func append(_ samples: [Float]) -> [[Float]] {
        guard !samples.isEmpty else { return [] }
        var emitted: [[Float]] = []
        var offset = 0
        let step = Self.energyWindowSamples

        while offset < samples.count {
            let end = min(offset + step, samples.count)
            let slice = samples[offset..<end]
            offset = end

            let rms = Self.rms(slice)
            let isSpeechSlice = rms >= Self.speechRMSThreshold

            if !hasSpeech {
                if isSpeechSlice {
                    hasSpeech = true
                    trailingSilenceCount = 0
                    buffer.append(contentsOf: slice)
                } else {
                    buffer.append(contentsOf: slice)
                    if buffer.count > Self.preRollSamples {
                        buffer.removeFirst(buffer.count - Self.preRollSamples)
                    }
                }
            } else {
                buffer.append(contentsOf: slice)
                if isSpeechSlice {
                    trailingSilenceCount = 0
                } else {
                    trailingSilenceCount += slice.count
                }
            }

            guard hasSpeech else { continue }

            if trailingSilenceCount >= Self.trailingSilenceSamples,
               buffer.count >= Self.minUtteranceSamples {
                emitted.append(buffer)
                reset()
                continue
            }

            if buffer.count >= Self.maxChunkSamples {
                let searchFrom = max(Self.minUtteranceSamples, buffer.count - Self.cutSearchSamples)
                let cut = CohereTranscribePipeline.quietestWindowStart(
                    buffer,
                    from: searchFrom,
                    to: buffer.count,
                    windowSamples: Self.energyWindowSamples
                )
                let splitPoint = max(1, min(cut, buffer.count))
                let chunk = Array(buffer[..<splitPoint])
                let remainder = Array(buffer[splitPoint...])
                emitted.append(chunk)
                buffer = remainder
                trailingSilenceCount = 0
                lastPreviewSampleCount = 0
                hasSpeech = Self.rms(remainder[...]) >= Self.speechRMSThreshold
                if !hasSpeech, buffer.count > Self.preRollSamples {
                    buffer.removeFirst(buffer.count - Self.preRollSamples)
                }
            }
        }
        return emitted
    }

    mutating func previewIfReady(language: CohereLanguage?) -> [Float]? {
        // 자동 감지는 짧은 발화에서 흔들릴 수 있어 더 긴 음성 문맥을 확보한다.
        let minimumSamples = language == nil ? Self.autoDetectionPreviewSamples : Self.firstPreviewSamples
        guard hasSpeech, trailingSilenceCount < Self.energyWindowSamples,
              buffer.count >= minimumSamples,
              lastPreviewSampleCount == 0 || buffer.count - lastPreviewSampleCount >= Self.previewIntervalSamples
        else { return nil }
        lastPreviewSampleCount = buffer.count
        return buffer
    }

    mutating func flush() -> [Float]? {
        defer { reset() }
        guard hasSpeech, buffer.count >= Self.minFlushSamples else { return nil }
        return buffer
    }

    mutating func reset() {
        buffer.removeAll(keepingCapacity: true)
        hasSpeech = false
        trailingSilenceCount = 0
        lastPreviewSampleCount = 0
    }

    private static func rms(_ samples: ArraySlice<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        var meanSquare: Float = 0
        samples.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return }
            vDSP_measqv(base, 1, &meanSquare, vDSP_Length(samples.count))
        }
        return meanSquare.isFinite ? sqrt(max(0, meanSquare)) : 0
    }
}

enum CohereLiveError: LocalizedError, Sendable {
    case modelUnavailable
    case audioFormat
    case backlog
    case inference(String)

    var errorDescription: String? {
        switch self {
        case .modelUnavailable:
            CohereCopy.required
        case .audioFormat:
            AppText.localized(
                english: "Cohere requires 16 kHz mono PCM audio.",
                korean: "Cohere 입력은 16 kHz 모노 PCM 오디오여야 합니다.",
                japanese: "Cohere 入力は 16 kHz モノラル PCM 音声である必要があります。",
                chineseSimplified: "Cohere 需要 16 kHz 单声道 PCM 音频。"
            )
        case .backlog:
            AppText.localized(
                english: "Local Cohere transcription is falling behind. Capture stopped to bound the audio queue.",
                korean: "로컬 Cohere 전사가 입력 속도보다 느립니다. 오디오 대기열 제한에 도달해 캡처를 중지했습니다.",
                japanese: "ローカル Cohere 文字起こしが入力に追いつかないため、キュー上限に達してキャプチャを停止しました。",
                chineseSimplified: "本地 Cohere 转写处理速度跟不上输入，已达到音频队列上限并停止捕获。"
            )
        case .inference(let detail):
            detail
        }
    }
}

final class CohereLiveTranscriber: @unchecked Sendable {
    typealias ChunkTranscriber = @Sendable ([Float], CohereTranscribeModel, URL, CohereLanguage?, CohereTranscriptMode) async throws -> String

    static let sampleRate = 16_000
    static let maxPendingChunks = 6

    private let lock = NSLock()
    private var chunker = CohereLiveChunker()
    private var tail: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var generation: UInt64 = 0
    private var pending = 0
    private var active = false
    private var paused = false
    private var failed = false
    private var model: CohereTranscribeModel = .transcribe2Nano
    private var directory = CohereTranscribeModelStore.defaultDirectory(for: .transcribe2Nano)
    private var language: CohereLanguage?
    private var transcriptMode: CohereTranscriptMode = .clean
    private var transcribeChunk: ChunkTranscriber = { audio, model, directory, language, mode in
        try await CohereTranscribePipeline.shared.transcribeChunk(
            audio: audio,
            model: model,
            directory: directory,
            language: language,
            transcriptMode: mode
        )
    }
    private var previewHandler: (@Sendable (String) async -> Void)?
    private var handler: (@Sendable (Result<String, CohereLiveError>) async -> Void)?

    func start(
        model: CohereTranscribeModel,
        directory: URL,
        language: CohereLanguage?,
        transcriptMode: CohereTranscriptMode,
        transcribeChunk: ChunkTranscriber? = nil,
        previewHandler: (@Sendable (String) async -> Void)? = nil,
        handler: @escaping @Sendable (Result<String, CohereLiveError>) async -> Void
    ) async throws {
        let startGeneration = stop()
        if transcribeChunk == nil {
            try await CohereTranscribePipeline.shared.prepare(model: model, directory: directory)
        }
        try Task.checkCancellation()
        try lock.withLock {
            guard generation == startGeneration else { throw CancellationError() }
            self.model = model
            self.directory = directory
            self.language = language
            self.transcriptMode = transcriptMode
            self.transcribeChunk = transcribeChunk ?? { audio, model, directory, language, mode in
                try await CohereTranscribePipeline.shared.transcribeChunk(
                    audio: audio,
                    model: model,
                    directory: directory,
                    language: language,
                    transcriptMode: mode
                )
            }
            self.previewHandler = previewHandler
            self.handler = handler
            self.chunker.reset()
            self.pending = 0
            self.paused = false
            self.failed = false
            self.active = true
        }
    }

    func append(_ sampleBuffer: CMSampleBuffer) {
        let shouldProcess = lock.withLock { active && !paused && !failed }
        guard shouldProcess else { return }
        guard let samples = Self.float32Samples(from: sampleBuffer) else {
            lock.withLock {
                guard active, !paused, !failed else { return }
                failLocked(.audioFormat)
            }
            return
        }
        appendSamples(samples)
    }

    func appendSamples(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        lock.withLock {
            guard active, !paused, !failed else { return }
            let chunks = chunker.append(samples)
            if !chunks.isEmpty { previewTask?.cancel() }
            for chunk in chunks where !failed {
                enqueueLocked(chunk)
            }
            // 확정 전사가 밀려 있으면 임시 전사는 건너뛴다.
            if previewHandler != nil, pending == 0, previewTask == nil,
               let snapshot = chunker.previewIfReady(language: language) {
                enqueueLocked(snapshot, isPreview: true)
            }
        }
    }

    func setPaused(_ value: Bool) {
        lock.withLock {
            paused = value
            guard value, active, !failed else { return }
            previewTask?.cancel()
            if let remaining = chunker.flush() {
                enqueueLocked(remaining)
            }
        }
    }

    func finish() async {
        let task = lock.withLock { () -> Task<Void, Never>? in
            active = false
            previewTask?.cancel()
            if !failed, let remaining = chunker.flush() {
                enqueueLocked(remaining)
            } else {
                chunker.reset()
            }
            return tail
        }
        await task?.value
    }

    @discardableResult
    func stop() -> UInt64 {
        lock.withLock {
            active = false
            paused = false
            generation &+= 1
            previewHandler = nil
            handler = nil
            chunker.reset()
            previewTask?.cancel()
            previewTask = nil
            tail?.cancel()
            tail = nil
            pending = 0
            return generation
        }
    }

    private func failLocked(_ error: CohereLiveError) {
        guard !failed else { return }
        failed = true
        previewTask?.cancel()
        chunker.reset()
        let generation = self.generation
        Task { [weak self] in
            guard let self else { return }
            let callback = self.lock.withLock { self.generation == generation ? self.handler : nil }
            await callback?(.failure(error))
        }
    }

    private func enqueueLocked(_ samples: [Float], isPreview: Bool = false) {
        guard !failed else { return }
        if !isPreview {
            guard pending < Self.maxPendingChunks else {
                failLocked(.backlog)
                return
            }
            pending += 1
        }
        let previous = tail
        let generation = self.generation
        let model = model
        let directory = directory
        let language = language
        let mode = transcriptMode
        let transcribeChunk = transcribeChunk

        let task = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            defer {
                self.lock.withLock {
                    guard self.generation == generation else { return }
                    if isPreview {
                        self.previewTask = nil
                    } else {
                        self.pending -= 1
                    }
                }
            }
            guard !Task.isCancelled,
                  self.lock.withLock({ self.generation == generation && !self.failed }) else { return }
            do {
                let text = try await transcribeChunk(samples, model, directory, language, mode)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !Task.isCancelled else { return }
                if isPreview {
                    guard !text.isEmpty else { return }
                    let callback = self.lock.withLock {
                        self.generation == generation && !self.failed ? self.previewHandler : nil
                    }
                    await callback?(text)
                } else {
                    let callback = self.lock.withLock {
                        self.generation == generation && !self.failed && (!text.isEmpty || self.previewHandler != nil)
                            ? self.handler : nil
                    }
                    await callback?(.success(text))
                }
            } catch is CancellationError {
            } catch {
                if !isPreview, !Task.isCancelled {
                    let publicError = error as? CohereLiveError ?? .inference(error.localizedDescription)
                    let callback = self.lock.withLock { () -> (@Sendable (Result<String, CohereLiveError>) async -> Void)? in
                        guard self.generation == generation, !self.failed else { return nil }
                        self.failed = true
                        self.chunker.reset()
                        return self.handler
                    }
                    await callback?(.failure(publicError))
                }
            }
        }
        tail = task
        if isPreview { previewTask = task }
    }

    static func float32Samples(from sampleBuffer: CMSampleBuffer) -> [Float]? {
        guard let format = CMSampleBufferGetFormatDescription(sampleBuffer),
              let pointer = CMAudioFormatDescriptionGetStreamBasicDescription(format) else { return nil }
        let info = pointer.pointee
        guard info.mFormatID == kAudioFormatLinearPCM,
              info.mSampleRate == Double(sampleRate),
              info.mChannelsPerFrame == 1,
              info.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 else { return nil }

        guard let block = CMSampleBufferGetDataBuffer(sampleBuffer) else { return nil }
        let byteCount = CMBlockBufferGetDataLength(block)
        guard byteCount > 0 else { return [] }

        var bytes = Data(count: byteCount)
        let status = bytes.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: byteCount, destination: $0.baseAddress!)
        }
        guard status == kCMBlockBufferNoErr else { return nil }

        if info.mFormatFlags & kAudioFormatFlagIsFloat != 0, info.mBitsPerChannel == 32 {
            let count = byteCount / MemoryLayout<Float>.size
            var out = [Float](repeating: 0, count: count)
            bytes.withUnsafeBytes { raw in
                guard let src = raw.baseAddress?.assumingMemoryBound(to: Float.self) else { return }
                for i in 0..<count {
                    let v = src[i]
                    out[i] = v.isFinite ? max(-1, min(1, v)) : 0
                }
            }
            return out
        }

        if info.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0, info.mBitsPerChannel == 16 {
            let count = byteCount / MemoryLayout<Int16>.size
            var out = [Float](repeating: 0, count: count)
            let scale: Float = 1.0 / Float(Int16.max)
            bytes.withUnsafeBytes { raw in
                guard let src = raw.baseAddress?.assumingMemoryBound(to: Int16.self) else { return }
                for i in 0..<count {
                    out[i] = max(-1, min(1, Float(Int16(littleEndian: src[i])) * scale))
                }
            }
            return out
        }

        return nil
    }
}
