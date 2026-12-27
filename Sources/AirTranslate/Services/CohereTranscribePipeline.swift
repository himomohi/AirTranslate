// Adapted from FluidInference/FluidAudio (Apache-2.0), commit 5ce73147,
// Sources/FluidAudio/ASR/Cohere/{CohereAsrConfig,CoherePipeline}.swift.
// https://github.com/FluidInference/FluidAudio
// AirTranslate changes: unified Core ML actor lifecycle, bounded local audio file decoding,
// vDSP matrix-multiplied Mel filterbank, cooperative cancellation, and settings/live integration.

import Accelerate
import AVFoundation
@preconcurrency import CoreML
import Foundation

struct CohereFileTranscriptionResult: Sendable, Equatable {
    let text: String
    let duration: Double
    let processingSeconds: Double
}

enum CohereTranscribeError: LocalizedError {
    case modelNotFound(String)
    case encodingFailed(String)
    case decodingFailed(String)
    case invalidInput(String)
    case localFileRequired
    case fileTooLarge
    case durationTooLong
    case unsupportedFormat
    case audio(String)

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let detail), .encodingFailed(let detail), .decodingFailed(let detail),
             .invalidInput(let detail), .audio(let detail):
            return detail
        case .localFileRequired:
            return AppText.localized(
                english: "Choose a local audio file.",
                korean: "로컬 오디오 파일을 선택해 주세요.",
                japanese: "ローカルの音声ファイルを選択してください。",
                chineseSimplified: "请选择本地音频文件。"
            )
        case .fileTooLarge:
            return AppText.localized(
                english: "Choose an audio file no larger than 2 GB.",
                korean: "2GB 이하의 오디오 파일을 선택해 주세요.",
                japanese: "2 GB以下の音声ファイルを選択してください。",
                chineseSimplified: "请选择不超过 2 GB 的音频文件。"
            )
        case .durationTooLong:
            return AppText.localized(
                english: "Cohere local file transcription supports audio up to 60 minutes.",
                korean: "Cohere 로컬 파일 전사는 최대 60분 이하의 파일을 지원합니다.",
                japanese: "Cohere ローカル文字起こしは60分以下の音声に対応しています。",
                chineseSimplified: "Cohere 本地文件转写支持最长 60 分钟的音频。"
            )
        case .unsupportedFormat:
            return AppText.localized(
                english: "This audio format could not be decoded. Use an 8–192 kHz file with 1–8 channels.",
                korean: "오디오 형식을 읽지 못했습니다. 8~192kHz, 1~8채널 파일을 사용해 주세요.",
                japanese: "音声形式を読み取れません。8～192 kHz、1～8チャンネルのファイルを使用してください。",
                chineseSimplified: "无法解码此音频格式。请使用 8–192 kHz、1–8 声道的文件。"
            )
        }
    }
}

final class CohereMelSpectrogram: @unchecked Sendable {
    struct Config: Sendable {
        let sampleRate: Int = 16_000
        let winLength: Int = 400
        let hopLength: Int = 160
        let nMels: Int = 128
        let fMin: Float = 0.0
        let fMax: Float = 8_000.0
        let preemph: Float = 0.97
        let magPower: Float = 2.0
        let logZeroGuard: Float = 5.960_464_5e-08 // 2^-24
        let cmvnEpsilon: Float = 1.0e-5
    }

    struct Output: Sendable {
        let mel: [[Float]] // [nMels][nFrames]
        let validFrames: Int
    }

    struct FlatOutput: Sendable {
        let melFlat: [Float] // row-major [nMels * nFrames]
        let nMels: Int
        let nFrames: Int
        let validFrames: Int
    }

    let config: Config
    let nFFT: Int
    private let nBins: Int
    private let paddedWindow: [Float]
    private let melFilterFlat: [Float] // [nMels * nBins]
    private let fftSetup: vDSP.FFT<DSPSplitComplex>

    init(config: Config = Config()) {
        self.config = config
        var fftSize = 1
        while fftSize < config.winLength { fftSize <<= 1 }
        self.nFFT = fftSize
        self.nBins = fftSize / 2 + 1

        var hann = [Float](repeating: 0, count: config.winLength)
        if config.winLength > 1 {
            let denom = Float(config.winLength - 1)
            for n in 0..<config.winLength {
                hann[n] = 0.5 * (1.0 - cos(2.0 * .pi * Float(n) / denom))
            }
        }
        var padded = [Float](repeating: 0, count: fftSize)
        if config.winLength < fftSize {
            let padLeft = (fftSize - config.winLength) / 2
            for n in 0..<config.winLength { padded[padLeft + n] = hann[n] }
        } else {
            padded = hann
        }
        self.paddedWindow = padded

        let fb = Self.slaneyMelFilter(
            sampleRate: config.sampleRate,
            nFFT: fftSize,
            nMels: config.nMels,
            fMin: config.fMin,
            fMax: config.fMax
        )
        var flat = [Float]()
        flat.reserveCapacity(config.nMels * self.nBins)
        for row in fb { flat.append(contentsOf: row) }
        self.melFilterFlat = flat

        let log2n = vDSP_Length(Int(log2(Double(fftSize))))
        guard let setup = vDSP.FFT(log2n: log2n, radix: .radix2, ofType: DSPSplitComplex.self) else {
            fatalError("vDSP.FFT setup failed for n=\(fftSize)")
        }
        self.fftSetup = setup
    }

    func validFrameCount(forSamples n: Int) -> Int {
        max(0, n) / config.hopLength
    }

    func compute(audio: [Float]) -> Output {
        let flat = computeFlat(audio: audio)
        var mel = [[Float]](repeating: [], count: flat.nMels)
        if flat.nFrames > 0 {
            for m in 0..<flat.nMels {
                let start = m * flat.nFrames
                mel[m] = Array(flat.melFlat[start..<(start + flat.nFrames)])
            }
        }
        return Output(mel: mel, validFrames: flat.validFrames)
    }

    func computeFlat(audio: [Float]) -> FlatOutput {
        let validFrames = validFrameCount(forSamples: audio.count)
        let padSize = nFFT / 2
        var padded = [Float](repeating: 0, count: audio.count + 2 * padSize)
        if !audio.isEmpty {
            if config.preemph != 0, audio.count > 1 {
                padded[padSize] = audio[0]
                var negPreemph = -config.preemph
                let tailCount = vDSP_Length(audio.count - 1)
                audio.withUnsafeBufferPointer { srcBuf in
                    padded.withUnsafeMutableBufferPointer { dstBuf in
                        guard let srcBase = srcBuf.baseAddress,
                              let dstBase = dstBuf.baseAddress else { return }
                        // y[i] = x[i] - preemph * x[i - 1]
                        vDSP_vsma(
                            srcBase, 1,
                            &negPreemph,
                            srcBase.advanced(by: 1), 1,
                            dstBase.advanced(by: padSize + 1), 1,
                            tailCount
                        )
                    }
                }
            } else {
                padded.replaceSubrange(padSize..<(padSize + audio.count), with: audio)
            }
        }

        let nFrames = max(0, 1 + (padded.count - nFFT) / config.hopLength)
        guard nFrames > 0 else {
            return FlatOutput(melFlat: [], nMels: config.nMels, nFrames: 0, validFrames: 0)
        }

        var power = [Float](repeating: 0, count: nBins * nFrames)
        let halfN = nFFT / 2
        var realp = [Float](repeating: 0, count: halfN)
        var imagp = [Float](repeating: 0, count: halfN)
        var windowed = [Float](repeating: 0, count: nFFT)
        var frameMagSq = [Float](repeating: 0, count: halfN)
        let scale: Float = 0.5
        var quarterScale: Float = scale * scale
        let interiorBins = halfN - 1

        padded.withUnsafeBufferPointer { paddedBuf in
            paddedWindow.withUnsafeBufferPointer { windowBuf in
                windowed.withUnsafeMutableBufferPointer { winOutBuf in
                    realp.withUnsafeMutableBufferPointer { rBuf in
                        imagp.withUnsafeMutableBufferPointer { iBuf in
                            frameMagSq.withUnsafeMutableBufferPointer { magSqBuf in
                                power.withUnsafeMutableBufferPointer { powerBuf in
                                    guard let paddedBase = paddedBuf.baseAddress,
                                          let windowBase = windowBuf.baseAddress,
                                          let winOutBase = winOutBuf.baseAddress,
                                          let rBase = rBuf.baseAddress,
                                          let iBase = iBuf.baseAddress,
                                          let magSqBase = magSqBuf.baseAddress,
                                          let powerBase = powerBuf.baseAddress else { return }

                                    let nFFTLen = vDSP_Length(nFFT)
                                    let halfNLen = vDSP_Length(halfN)
                                    let interiorLen = vDSP_Length(interiorBins)
                                    let frameStride = vDSP_Stride(nFrames)

                                    for frame in 0..<nFrames {
                                        let start = frame * config.hopLength
                                        vDSP_vmul(
                                            paddedBase.advanced(by: start), 1,
                                            windowBase, 1,
                                            winOutBase, 1,
                                            nFFTLen
                                        )
                                        winOutBase.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cbuf in
                                            var split = DSPSplitComplex(realp: rBase, imagp: iBase)
                                            vDSP_ctoz(cbuf, 2, &split, 1, halfNLen)
                                        }
                                        var split = DSPSplitComplex(realp: rBase, imagp: iBase)
                                        fftSetup.forward(input: split, output: &split)

                                        let dcMag = abs(rBase[0] * scale)
                                        powerBase[frame] = config.magPower == 2.0 ? (dcMag * dcMag) : pow(dcMag, config.magPower)
                                        let nyMag = abs(iBase[0] * scale)
                                        powerBase[(nBins - 1) * nFrames + frame] = config.magPower == 2.0 ? (nyMag * nyMag) : pow(nyMag, config.magPower)

                                        if interiorBins > 0 {
                                            var interiorSplit = DSPSplitComplex(
                                                realp: rBase.advanced(by: 1),
                                                imagp: iBase.advanced(by: 1)
                                            )
                                            vDSP_zvmags(&interiorSplit, 1, magSqBase, 1, interiorLen)
                                            if config.magPower == 2.0 {
                                                vDSP_vsmul(
                                                    magSqBase, 1,
                                                    &quarterScale,
                                                    powerBase.advanced(by: nFrames + frame), frameStride,
                                                    interiorLen
                                                )
                                            } else {
                                                for k in 0..<interiorBins {
                                                    let mag = sqrt(magSqBase[k]) * scale
                                                    powerBase[(k + 1) * nFrames + frame] = pow(mag, config.magPower)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        let totalElements = config.nMels * nFrames
        var melFlat = [Float](repeating: 0, count: totalElements)
        vDSP_mmul(
            melFilterFlat, 1,
            power, 1,
            &melFlat, 1,
            vDSP_Length(config.nMels),
            vDSP_Length(nFrames),
            vDSP_Length(nBins)
        )

        var logGuard = config.logZeroGuard
        var logMel = [Float](repeating: 0, count: totalElements)
        var elementCount32 = Int32(totalElements)
        melFlat.withUnsafeMutableBufferPointer { melBuf in
            logMel.withUnsafeMutableBufferPointer { logBuf in
                guard let melBase = melBuf.baseAddress,
                      let logBase = logBuf.baseAddress else { return }
                vDSP_vsadd(melBase, 1, &logGuard, melBase, 1, vDSP_Length(totalElements))
                vvlogf(logBase, melBase, &elementCount32)

                let count = min(validFrames, nFrames)
                if validFrames > 1, count > 1 {
                    let countLen = vDSP_Length(count)
                    let varianceDenom = Float(count - 1)
                    for m in 0..<config.nMels {
                        let rowBase = logBase.advanced(by: m * nFrames)
                        var mean: Float = 0
                        vDSP_meanv(rowBase, 1, &mean, countLen)
                        var negMean = -mean
                        vDSP_vsadd(rowBase, 1, &negMean, rowBase, 1, countLen)
                        var ssq: Float = 0
                        vDSP_svesq(rowBase, 1, &ssq, countLen)
                        var std = sqrt(ssq / varianceDenom)
                        if !std.isFinite { std = 0 }
                        var denom = std + config.cmvnEpsilon
                        vDSP_vsdiv(rowBase, 1, &denom, rowBase, 1, countLen)
                    }
                }

                if validFrames < nFrames {
                    let trailingCount = vDSP_Length(nFrames - validFrames)
                    for m in 0..<config.nMels {
                        vDSP_vclr(logBase.advanced(by: m * nFrames + validFrames), 1, trailingCount)
                    }
                }
            }
        }

        return FlatOutput(melFlat: logMel, nMels: config.nMels, nFrames: nFrames, validFrames: validFrames)
    }

    static func encoderInput(flat: FlatOutput, fixedFrames: Int = 3_500) throws -> MLMultiArray {
        guard flat.nMels > 0, fixedFrames > 0 else {
            throw CohereTranscribeError.invalidInput("Empty Cohere encoder input.")
        }
        let features = try MLMultiArray(
            shape: [1, NSNumber(value: flat.nMels), NSNumber(value: fixedFrames)], dataType: .float32
        )
        let output = features.dataPointer.bindMemory(to: Float.self, capacity: features.count)
        let copyFrames = min(flat.nFrames, fixedFrames)
        flat.melFlat.withUnsafeBufferPointer { buffer in
            guard let srcBase = buffer.baseAddress else { return }
            for index in 0..<flat.nMels {
                let destination = output.advanced(by: index * fixedFrames)
                if copyFrames > 0 {
                    destination.update(from: srcBase.advanced(by: index * flat.nFrames), count: copyFrames)
                }
                if copyFrames < fixedFrames {
                    destination.advanced(by: copyFrames).update(repeating: 0, count: fixedFrames - copyFrames)
                }
            }
        }
        return features
    }

    // 기존 128 × 3,500 행렬을 한 번 더 만들지 않고 Core ML 입력에 바로 패딩한다.
    static func encoderInput(mel: [[Float]], fixedFrames: Int = 3_500) throws -> MLMultiArray {
        guard !mel.isEmpty, fixedFrames > 0 else {
            throw CohereTranscribeError.invalidInput("Empty Cohere encoder input.")
        }
        let features = try MLMultiArray(
            shape: [1, NSNumber(value: mel.count), NSNumber(value: fixedFrames)], dataType: .float32
        )
        let output = features.dataPointer.bindMemory(to: Float.self, capacity: features.count)
        for (index, row) in mel.enumerated() {
            let destination = output.advanced(by: index * fixedFrames)
            let frames = min(row.count, fixedFrames)
            row.withUnsafeBufferPointer { buffer in
                if let base = buffer.baseAddress {
                    destination.update(from: base, count: frames)
                }
            }
            if frames < fixedFrames {
                destination.advanced(by: frames).update(repeating: 0, count: fixedFrames - frames)
            }
        }
        return features
    }

    private static func slaneyMelFilter(
        sampleRate: Int,
        nFFT: Int,
        nMels: Int,
        fMin: Float,
        fMax: Float
    ) -> [[Float]] {
        let nBins = nFFT / 2 + 1
        var fftFreqs = [Float](repeating: 0, count: nBins)
        for k in 0..<nBins { fftFreqs[k] = Float(sampleRate) * Float(k) / Float(nFFT) }

        let melMin = hzToMelSlaney(fMin)
        let melMax = hzToMelSlaney(fMax)
        var melPoints = [Float](repeating: 0, count: nMels + 2)
        let step = (melMax - melMin) / Float(nMels + 1)
        for i in 0..<(nMels + 2) { melPoints[i] = melMin + Float(i) * step }
        let hzPoints = melPoints.map { melToHzSlaney($0) }

        var fb = [[Float]](repeating: [Float](repeating: 0, count: nBins), count: nMels)
        for m in 0..<nMels {
            let lower = hzPoints[m]
            let center = hzPoints[m + 1]
            let upper = hzPoints[m + 2]
            let leftDen = max(center - lower, 1e-10)
            let rightDen = max(upper - center, 1e-10)
            for k in 0..<nBins {
                let f = fftFreqs[k]
                if f < lower || f > upper { continue }
                fb[m][k] = (f <= center) ? (f - lower) / leftDen : (upper - f) / rightDen
            }
            let enorm: Float = 2.0 / max(upper - lower, 1e-10)
            for k in 0..<nBins { fb[m][k] *= enorm }
        }
        return fb
    }

    private static let slaneyMinLogHz: Float = 1000.0
    private static let slaneyMinLogMel: Float = 15.0
    private static let slaneyLogStep: Float = 0.06875177742 // log(6.4) / 27

    private static func hzToMelSlaney(_ hz: Float) -> Float {
        let fSp: Float = 200.0 / 3.0
        if hz >= slaneyMinLogHz {
            return slaneyMinLogMel + log(hz / slaneyMinLogHz) / slaneyLogStep
        }
        return hz / fSp
    }

    private static func melToHzSlaney(_ mel: Float) -> Float {
        let fSp: Float = 200.0 / 3.0
        if mel >= slaneyMinLogMel {
            return slaneyMinLogHz * exp(slaneyLogStep * (mel - slaneyMinLogMel))
        }
        return fSp * mel
    }
}

actor CohereTranscribePipeline {
    static let shared = CohereTranscribePipeline()
    static let sampleRate = 16_000
    static let maxChunkSeconds: Float = 35.0
    static let maxChunkSamples = 560_000
    static let chunkHopSamples = 480_000 // 30s hop (5s overlap)
    static let pauseChunkSeconds: Float = 20.0
    static let pauseSearchSeconds: Float = 10.0
    static let pauseEnergyWindowSamples = 1_600
    static let maximumFileBytes = 2_000_000_000
    static let maximumFileDuration: Double = 3_600

    private struct LoadedModels {
        let model: CohereTranscribeModel
        let directory: URL
        let encoder: MLModel
        let crossKV: MLModel?
        let decoder: MLModel
        let vocabulary: [Int: String]
        let cacheLength: Int
        let cacheDataType: MLMultiArrayDataType
        let numDecoderLayers: Int
        let numKVHeads: Int
        let headDim: Int
    }

    private let melExtractor = CohereMelSpectrogram()
    private var loaded: LoadedModels?

    func prepare(model: CohereTranscribeModel, directory: URL) async throws {
        try Task.checkCancellation()
        _ = try await ensureLoaded(model: model, directory: directory)
    }

    func unload() {
        loaded = nil
    }

    func transcribeChunk(
        audio: [Float],
        model: CohereTranscribeModel,
        directory: URL,
        language: CohereLanguage?,
        transcriptMode: CohereTranscriptMode
    ) async throws -> String {
        let models = try await ensureLoaded(model: model, directory: directory)
        let result = try await transcribeSingleWindow(
            audio: audio,
            models: models,
            language: language,
            transcriptMode: transcriptMode
        )
        return Self.convertTokensToText(result.tokens, vocabulary: models.vocabulary)
    }

    func transcribeLong(
        audio: [Float],
        model: CohereTranscribeModel,
        directory: URL,
        language: CohereLanguage?,
        transcriptMode: CohereTranscriptMode,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> String {
        guard !audio.isEmpty else { return "" }
        let models = try await ensureLoaded(model: model, directory: directory)
        progress(0)

        if audio.count <= Self.maxChunkSamples {
            let result = try await transcribeSingleWindow(
                audio: audio,
                models: models,
                language: language,
                transcriptMode: transcriptMode
            )
            progress(1)
            return Self.convertTokensToText(result.tokens, vocabulary: models.vocabulary)
        }

        if let language, language.writesWithoutSpaces {
            let chunks = Self.pauseAlignedChunks(
                audio,
                maxChunkSamples: Int(Self.pauseChunkSeconds * Float(Self.sampleRate)),
                searchSamples: Int(Self.pauseSearchSeconds * Float(Self.sampleRate)),
                windowSamples: Self.pauseEnergyWindowSamples
            )
            var texts: [String] = []
            for (index, range) in chunks.enumerated() {
                try Task.checkCancellation()
                let result = try await transcribeSingleWindow(
                    audio: Array(audio[range]),
                    models: models,
                    language: language,
                    transcriptMode: transcriptMode
                )
                let piece = Self.convertTokensToText(result.tokens, vocabulary: models.vocabulary)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty { texts.append(piece) }
                progress(Double(index + 1) / Double(max(1, chunks.count)))
            }
            return texts.joined()
        }

        var mergedTokens: [Int] = []
        var start = 0
        var chunkIndex = 0
        while start < audio.count {
            try Task.checkCancellation()
            let end = min(start + Self.maxChunkSamples, audio.count)
            if chunkIndex > 0, (end - start) <= (Self.maxChunkSamples - Self.chunkHopSamples) {
                break
            }
            let result = try await transcribeSingleWindow(
                audio: Array(audio[start..<end]),
                models: models,
                language: language,
                transcriptMode: transcriptMode
            )
            mergedTokens = Self.mergeTokenStreams(prefix: mergedTokens, suffix: result.tokens)
            progress(min(0.99, Double(end) / Double(max(1, audio.count))))
            chunkIndex += 1
            if end >= audio.count { break }
            start += Self.chunkHopSamples
        }
        progress(1)
        return Self.convertTokensToText(mergedTokens, vocabulary: models.vocabulary)
    }

    func transcribeFile(
        fileURL: URL,
        model: CohereTranscribeModel,
        directory: URL,
        language: CohereLanguage?,
        transcriptMode: CohereTranscriptMode,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> CohereFileTranscriptionResult {
        try Task.checkCancellation()
        let start = ContinuousClock.now
        let (audio, duration) = try Self.loadAudioSamples(from: fileURL)
        try Task.checkCancellation()
        let text = try await transcribeLong(
            audio: audio,
            model: model,
            directory: directory,
            language: language,
            transcriptMode: transcriptMode,
            progress: progress
        )
        let elapsed = start.duration(to: .now).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        return CohereFileTranscriptionResult(
            text: text,
            duration: duration,
            processingSeconds: seconds
        )
    }

    private func ensureLoaded(model: CohereTranscribeModel, directory: URL) async throws -> LoadedModels {
        if let loaded, loaded.model == model, loaded.directory == directory {
            return loaded
        }
        // Release previous model before loading a different one to keep RSS bounded.
        loaded = nil

        let modelDir = model.subfolder.isEmpty
            ? directory
            : directory.appendingPathComponent(model.subfolder, isDirectory: true)
        let encoderURL = modelDir.appendingPathComponent(model.encoderBundleName, isDirectory: true)
        let crossKVURL = model.crossKVBundleName.map { modelDir.appendingPathComponent($0, isDirectory: true) }
        let decoderURL = modelDir.appendingPathComponent(model.decoderBundleName, isDirectory: true)
        let vocabURL = modelDir.appendingPathComponent("vocab.json", isDirectory: false)

        let fm = FileManager.default
        guard fm.fileExists(atPath: encoderURL.path),
              crossKVURL.map({ fm.fileExists(atPath: $0.path) }) ?? true,
              fm.fileExists(atPath: decoderURL.path),
              fm.fileExists(atPath: vocabURL.path) else {
            throw CohereTranscribeError.modelNotFound("Cohere Core ML model files were not found.")
        }

        let encoderConfig = MLModelConfiguration()
        encoderConfig.computeUnits = .cpuAndNeuralEngine
        let decoderConfig = MLModelConfiguration()
        decoderConfig.computeUnits = .cpuAndNeuralEngine

        let encoder = try await MLModel.load(contentsOf: encoderURL, configuration: encoderConfig)
        try Task.checkCancellation()
        let crossKV: MLModel?
        if let crossKVURL {
            let crossKVConfig = MLModelConfiguration()
            crossKVConfig.computeUnits = .cpuAndNeuralEngine
            crossKV = try await MLModel.load(contentsOf: crossKVURL, configuration: crossKVConfig)
            try Task.checkCancellation()
        } else {
            crossKV = nil
        }
        let decoder = try await MLModel.load(contentsOf: decoderURL, configuration: decoderConfig)
        try Task.checkCancellation()

        let inputs = decoder.modelDescription.inputDescriptionsByName
        guard let kDesc = inputs["k_cache_0"], kDesc.type == .multiArray,
              let kConstraint = kDesc.multiArrayConstraint, kConstraint.shape.count == 4 else {
            throw CohereTranscribeError.decodingFailed("Cohere decoder is missing rank-4 k_cache_0.")
        }

        let numKVHeads = kConstraint.shape[1].intValue
        let cacheLength = kConstraint.shape[2].intValue
        let headDim = kConstraint.shape[3].intValue
        let cacheDataType = kConstraint.dataType

        var numLayers = 0
        while inputs["k_cache_\(numLayers)"] != nil { numLayers += 1 }
        guard numLayers == model.expectedDecoderLayers, numKVHeads == model.expectedKVHeads, cacheLength > 0, headDim > 0 else {
            throw CohereTranscribeError.decodingFailed(
                "Installed Cohere decoder layout (\(numLayers) layers, \(numKVHeads) KV heads) does not match \(model.shortTitle)."
            )
        }

        if crossKV != nil {
            for layer in 0..<numLayers {
                guard inputs["cross_k_\(layer)"] != nil, inputs["cross_v_\(layer)"] != nil else {
                    throw CohereTranscribeError.decodingFailed(
                        "Cohere split cross-KV decoder is missing cross_k_\(layer)/cross_v_\(layer)."
                    )
                }
            }
        } else {
            guard inputs["encoder_hidden_states"] != nil else {
                throw CohereTranscribeError.decodingFailed("Cohere decoder is missing encoder_hidden_states.")
            }
        }

        guard let maskDesc = inputs["attention_mask"], maskDesc.type == .multiArray,
              let maskConstraint = maskDesc.multiArrayConstraint,
              maskConstraint.shape.last?.intValue == cacheLength else {
            throw CohereTranscribeError.decodingFailed("Cohere decoder attention_mask shape does not match \(cacheLength) cache slots.")
        }

        let vocabData = try Data(contentsOf: vocabURL)
        let json = try JSONSerialization.jsonObject(with: vocabData)
        guard let dict = json as? [String: String] else {
            throw CohereTranscribeError.modelNotFound("Invalid Cohere vocab.json format.")
        }
        var vocab: [Int: String] = [:]
        vocab.reserveCapacity(dict.count)
        for (key, value) in dict {
            if let id = Int(key) { vocab[id] = value }
        }

        let loadedModels = LoadedModels(
            model: model,
            directory: directory,
            encoder: encoder,
            crossKV: crossKV,
            decoder: decoder,
            vocabulary: vocab,
            cacheLength: cacheLength,
            cacheDataType: cacheDataType,
            numDecoderLayers: numLayers,
            numKVHeads: numKVHeads,
            headDim: headDim
        )
        self.loaded = loadedModels
        return loadedModels
    }

    private func transcribeSingleWindow(
        audio: [Float],
        models: LoadedModels,
        language: CohereLanguage?,
        transcriptMode: CohereTranscriptMode
    ) async throws -> (tokens: [Int], hitCap: Bool) {
        try Task.checkCancellation()
        let prompt = CoherePromptBuilder.promptSequence(language: language, mode: transcriptMode)
        let melOut = melExtractor.computeFlat(audio: audio)
        guard melOut.validFrames > 0 else { return ([], false) }
        try Task.checkCancellation()
        let features = try CohereMelSpectrogram.encoderInput(flat: melOut)
        let (encoderHidden, encoderValid) = try await runEncoder(
            features: features,
            featureLength: min(melOut.validFrames, features.shape[2].intValue),
            encoder: models.encoder
        )

        try Task.checkCancellation()
        let maxNewTokens = max(0, models.cacheLength - prompt.count + 1)
        return try await decodeCacheExternal(
            encoderHidden: encoderHidden,
            encoderValidFrames: encoderValid,
            prompt: prompt,
            maxNewTokens: maxNewTokens,
            models: models
        )
    }

    private func runEncoder(
        features: MLMultiArray,
        featureLength: Int,
        encoder: MLModel
    ) async throws -> (hidden: MLMultiArray, encoderValidFrames: Int) {
        let featLen = try MLMultiArray(shape: [1], dataType: .int32)
        featLen[0] = NSNumber(value: featureLength)

        let provider = try MLDictionaryFeatureProvider(dictionary: [
            "input_features": MLFeatureValue(multiArray: features),
            "feature_length": MLFeatureValue(multiArray: featLen),
        ])
        let out = try await encoder.prediction(from: provider)
        guard let hidden = out.featureValue(for: "hidden_states")?.multiArrayValue else {
            throw CohereTranscribeError.encodingFailed("Cohere encoder output missing 'hidden_states'.")
        }
        let encoderSeqLen = hidden.shape[1].intValue
        let valid = CoherePromptBuilder.encoderValidFrames(featureLength: featureLength, encoderSeqLen: encoderSeqLen)
        return (hidden, valid)
    }

    private func decodeCacheExternal(
        encoderHidden: MLMultiArray,
        encoderValidFrames: Int,
        prompt: [Int],
        maxNewTokens: Int,
        models: LoadedModels
    ) async throws -> (tokens: [Int], hitCap: Bool) {
        let cacheShape: [NSNumber] = [
            1,
            NSNumber(value: models.numKVHeads),
            NSNumber(value: models.cacheLength),
            NSNumber(value: models.headDim),
        ]

        var kCaches: [MLMultiArray] = []
        var vCaches: [MLMultiArray] = []
        kCaches.reserveCapacity(models.numDecoderLayers)
        vCaches.reserveCapacity(models.numDecoderLayers)
        for _ in 0..<models.numDecoderLayers {
            let k = try MLMultiArray(shape: cacheShape, dataType: models.cacheDataType)
            let v = try MLMultiArray(shape: cacheShape, dataType: models.cacheDataType)
            Self.zeroFill(k)
            Self.zeroFill(v)
            kCaches.append(k)
            vCaches.append(v)
        }

        let encoderSeqLen = encoderHidden.shape[1].intValue
        let crossMask = try Self.buildCrossAttentionMask(
            encoderSeqLen: encoderSeqLen,
            encoderValid: encoderValidFrames,
            dtype: models.cacheDataType
        )

        var outputTokens: [Int] = []
        var currentToken = prompt[0]
        var sawEos = false
        let effectiveMax = max(0, min(maxNewTokens + prompt.count - 1, models.cacheLength))

        // 각 창의 예측은 순차 실행한다. 이전 호출이 끝난 뒤 이번 위치의 마스크만 연다.
        let inputId = try MLMultiArray(shape: [1, 1], dataType: .int32)
        let positionId = try MLMultiArray(shape: [1, 1], dataType: .int32)
        let selfMask = try Self.buildSelfAttentionMask(
            step: 0, length: models.cacheLength, dtype: models.cacheDataType
        )
        let hiddenValue = MLFeatureValue(multiArray: encoderHidden)
        let crossMaskValue = MLFeatureValue(multiArray: crossMask)
        let precomputedCrossKV: (keys: [MLFeatureValue], values: [MLFeatureValue])?
        if let crossKVModel = models.crossKV {
            let crossProvider = try MLDictionaryFeatureProvider(dictionary: [
                "encoder_hidden_states": hiddenValue,
            ])
            let crossOut = try await crossKVModel.prediction(from: crossProvider)
            var keys: [MLFeatureValue] = []
            var values: [MLFeatureValue] = []
            keys.reserveCapacity(models.numDecoderLayers)
            values.reserveCapacity(models.numDecoderLayers)
            for i in 0..<models.numDecoderLayers {
                guard let kVal = crossOut.featureValue(for: "cross_k_\(i)"),
                      let vVal = crossOut.featureValue(for: "cross_v_\(i)") else {
                    throw CohereTranscribeError.decodingFailed("Cohere cross-KV output missing layer \(i).")
                }
                keys.append(kVal)
                values.append(vVal)
            }
            precomputedCrossKV = (keys, values)
        } else {
            precomputedCrossKV = nil
        }

        for step in 0..<effectiveMax {
            try Task.checkCancellation()
            if step < prompt.count { currentToken = prompt[step] }
            inputId[0] = NSNumber(value: currentToken)
            positionId[0] = NSNumber(value: step)
            if step > 0 { selfMask[step] = 0 }

            var inputs: [String: MLFeatureValue] = [
                "input_id": MLFeatureValue(multiArray: inputId),
                "position_id": MLFeatureValue(multiArray: positionId),
                "cross_attention_mask": crossMaskValue,
                "attention_mask": MLFeatureValue(multiArray: selfMask),
            ]
            if let precomputedCrossKV {
                for i in 0..<models.numDecoderLayers {
                    inputs["cross_k_\(i)"] = precomputedCrossKV.keys[i]
                    inputs["cross_v_\(i)"] = precomputedCrossKV.values[i]
                }
            } else {
                inputs["encoder_hidden_states"] = hiddenValue
            }
            for i in 0..<models.numDecoderLayers {
                inputs["k_cache_\(i)"] = MLFeatureValue(multiArray: kCaches[i])
                inputs["v_cache_\(i)"] = MLFeatureValue(multiArray: vCaches[i])
            }

            let provider = try MLDictionaryFeatureProvider(dictionary: inputs)
            let out = try await models.decoder.prediction(from: provider)
            guard let logits = out.featureValue(for: "logits")?.multiArrayValue else {
                throw CohereTranscribeError.decodingFailed("Cohere decoder output missing 'logits'.")
            }

            // 고정 프롬프트 중에는 다음 입력 토큰이 이미 정해져 있다. KV 캐시는 매번 갱신한다.
            if step >= prompt.count - 1 {
                let nextToken = Self.argmax(logits)
                if nextToken == CoherePromptBuilder.SpecialTokens.eosToken {
                    sawEos = true
                    break
                }
                outputTokens.append(nextToken)
                currentToken = nextToken
            }

            for i in 0..<models.numDecoderLayers {
                guard let kOut = out.featureValue(for: "k_cache_\(i)_out")?.multiArrayValue,
                      let vOut = out.featureValue(for: "v_cache_\(i)_out")?.multiArrayValue else {
                    throw CohereTranscribeError.decodingFailed("Missing updated Cohere KV cache for layer \(i).")
                }
                kCaches[i] = kOut
                vCaches[i] = vOut
            }
        }

        return (outputTokens, !sawEos)
    }

    // MARK: - Bounded Audio File Loading

    private static func loadAudioSamples(from fileURL: URL) throws -> (samples: [Float], duration: Double) {
        guard fileURL.isFileURL else { throw CohereTranscribeError.localFileRequired }
        let values: URLResourceValues
        do {
            values = try fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        } catch {
            throw CohereTranscribeError.audio("Could not inspect the audio file.")
        }
        guard values.isRegularFile == true, let bytes = values.fileSize else {
            throw CohereTranscribeError.audio("Selected audio is not a regular file.")
        }
        guard bytes <= maximumFileBytes else {
            throw CohereTranscribeError.fileTooLarge
        }

        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: fileURL)
        } catch {
            throw CohereTranscribeError.unsupportedFormat
        }

        let source = file.processingFormat
        guard source.sampleRate.isFinite,
              (8_000...192_000).contains(source.sampleRate),
              (1...8).contains(source.channelCount),
              file.length >= 0 else {
            throw CohereTranscribeError.unsupportedFormat
        }

        let duration = Double(file.length) / source.sampleRate
        guard duration <= maximumFileDuration else {
            throw CohereTranscribeError.durationTooLong
        }

        let chunkSize: AVAudioFrameCount = 16_384
        guard let inputBuffer = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: chunkSize) else {
            throw CohereTranscribeError.audio("Could not allocate audio read buffer.")
        }

        let maxSamples = Int(maximumFileDuration * Double(sampleRate))
        var samples: [Float] = []
        samples.reserveCapacity(min(maxSamples, Int(duration * Double(sampleRate)) + 1_024))

        if source.sampleRate == Double(sampleRate),
           source.channelCount == 1,
           source.commonFormat == .pcmFormatFloat32 {
            while file.framePosition < file.length {
                try Task.checkCancellation()
                try file.read(into: inputBuffer, frameCount: chunkSize)
                let count = Int(inputBuffer.frameLength)
                guard count > 0, let data = inputBuffer.floatChannelData?[0] else { break }
                guard samples.count + count <= maxSamples else { throw CohereTranscribeError.durationTooLong }
                samples.append(contentsOf: UnsafeBufferPointer(start: data, count: count))
            }
            return (samples, Double(samples.count) / Double(sampleRate))
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(sampleRate),
            channels: 1,
            interleaved: false
        ),
              let converter = AVAudioConverter(from: source, to: targetFormat),
              let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: chunkSize) else {
            throw CohereTranscribeError.audio("Could not initialize 16 kHz mono audio converter.")
        }
        converter.downmix = true
        converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue

        var converterEnded = false
        var readFailure: Error?
        while !converterEnded {
            try Task.checkCancellation()
            outputBuffer.frameLength = 0
            var conversionError: NSError?
            let status = converter.convert(to: outputBuffer, error: &conversionError) { requested, state in
                guard !converterEnded, file.framePosition < file.length else {
                    converterEnded = true
                    state.pointee = .endOfStream
                    return nil
                }
                do {
                    try file.read(into: inputBuffer, frameCount: min(chunkSize, max(1, requested)))
                } catch {
                    readFailure = error
                    converterEnded = true
                    state.pointee = .endOfStream
                    return nil
                }
                if inputBuffer.frameLength == 0 {
                    converterEnded = true
                    state.pointee = .endOfStream
                    return nil
                }
                state.pointee = .haveData
                return inputBuffer
            }
            if let readFailure { throw readFailure }
            if status == .error { throw CohereTranscribeError.audio("Audio conversion failed.") }
            let count = Int(outputBuffer.frameLength)
            if count > 0, let data = outputBuffer.floatChannelData?[0] {
                guard samples.count + count <= maxSamples else { throw CohereTranscribeError.durationTooLong }
                samples.append(contentsOf: UnsafeBufferPointer(start: data, count: count))
            }
            if status == .endOfStream || (status == .inputRanDry && converterEnded && count == 0) {
                break
            }
            if count == 0 && !converterEnded {
                throw CohereTranscribeError.audio("Audio decoder produced no frames.")
            }
        }
        return (samples, Double(samples.count) / Double(sampleRate))
    }

    // MARK: - Chunking, Stitching, Masks, Detokenization

    static func pauseAlignedChunks(
        _ audio: [Float],
        maxChunkSamples: Int,
        searchSamples: Int,
        windowSamples: Int
    ) -> [Range<Int>] {
        guard audio.count > maxChunkSamples, maxChunkSamples > 0 else {
            return audio.isEmpty ? [] : [0..<audio.count]
        }
        var chunks: [Range<Int>] = []
        var start = 0
        while start < audio.count {
            let limit = start + maxChunkSamples
            if limit >= audio.count {
                chunks.append(start..<audio.count)
                break
            }
            let cut = quietestWindowStart(
                audio,
                from: max(start, limit - searchSamples),
                to: limit,
                windowSamples: windowSamples
            )
            let end = max(start + 1, cut)
            chunks.append(start..<end)
            start = end
        }
        return chunks
    }

    static func quietestWindowStart(
        _ audio: [Float],
        from: Int,
        to: Int,
        windowSamples: Int
    ) -> Int {
        guard to - from > windowSamples, windowSamples > 0 else { return (from + to) / 2 }
        var quietest = from
        var lowest = Float.infinity
        audio.withUnsafeBufferPointer { samples in
            guard let base = samples.baseAddress else { return }
            var offset = from
            while offset + windowSamples < to {
                var energy: Float = 0
                vDSP_svesq(base + offset, 1, &energy, vDSP_Length(windowSamples))
                if energy < lowest {
                    lowest = energy
                    quietest = offset
                }
                offset += windowSamples
            }
        }
        return quietest
    }

    static func mergeTokenStreams(
        prefix: [Int],
        suffix: [Int],
        windowTokens: Int = 48,
        minMatch: Int = 4
    ) -> [Int] {
        if prefix.isEmpty { return suffix }
        if suffix.isEmpty { return prefix }

        let pTail = Array(prefix.suffix(windowTokens))
        let sHead = Array(suffix.prefix(windowTokens))
        let m = pTail.count
        let n = sHead.count
        if m == 0 || n == 0 { return prefix + suffix }

        var dp = [Int](repeating: 0, count: n + 1)
        var bestLen = 0
        var bestPEnd = 0
        var bestSEnd = 0

        for i in 1...m {
            var next = [Int](repeating: 0, count: n + 1)
            for j in 1...n where pTail[i - 1] == sHead[j - 1] {
                let len = dp[j - 1] + 1
                next[j] = len
                if len > bestLen || (len == bestLen && i >= bestPEnd) {
                    bestLen = len
                    bestPEnd = i
                    bestSEnd = j
                }
            }
            dp = next
        }

        let droppedFromPrefix = m - bestPEnd
        let droppedFromSuffix = bestSEnd - bestLen
        guard bestLen >= minMatch, (droppedFromPrefix + droppedFromSuffix) <= windowTokens else {
            return prefix + suffix
        }

        let prefixCut = prefix.count - droppedFromPrefix
        return Array(prefix[..<prefixCut]) + Array(suffix[bestSEnd...])
    }

    static func buildSelfAttentionMask(
        step: Int,
        length: Int,
        dtype: MLMultiArrayDataType
    ) throws -> MLMultiArray {
        let mask = try MLMultiArray(shape: [1, 1, 1, NSNumber(value: length)], dataType: dtype)
        zeroFill(mask)
        let firstBlocked = step + 1
        guard firstBlocked < length else { return mask }
        fillInvalidMaskTail(mask, from: firstBlocked, to: length, dtype: dtype)
        return mask
    }

    static func buildCrossAttentionMask(
        encoderSeqLen: Int,
        encoderValid: Int,
        dtype: MLMultiArrayDataType
    ) throws -> MLMultiArray {
        let mask = try MLMultiArray(shape: [1, 1, 1, NSNumber(value: encoderSeqLen)], dataType: dtype)
        zeroFill(mask)
        let valid = max(0, min(encoderValid, encoderSeqLen))
        guard valid < encoderSeqLen else { return mask }
        fillInvalidMaskTail(mask, from: valid, to: encoderSeqLen, dtype: dtype)
        return mask
    }

    private static func fillInvalidMaskTail(
        _ mask: MLMultiArray,
        from start: Int,
        to end: Int,
        dtype: MLMultiArrayDataType
    ) {
        let invalidValue: Float = -1.0e4
        switch dtype {
        case .float32:
            let ptr = mask.dataPointer.bindMemory(to: Float.self, capacity: end)
            for i in start..<end { ptr[i] = invalidValue }
        case .float16:
            let ptr = mask.dataPointer.bindMemory(to: UInt16.self, capacity: end)
            let bits = float16Bits(invalidValue)
            for i in start..<end { ptr[i] = bits }
        default:
            for i in start..<end {
                mask[[0, 0, 0, NSNumber(value: i)] as [NSNumber]] = NSNumber(value: invalidValue)
            }
        }
    }

    private static func float16Bits(_ value: Float) -> UInt16 {
        var v = value
        var dst: UInt16 = 0
        withUnsafeMutablePointer(to: &v) { srcPtr in
            withUnsafeMutablePointer(to: &dst) { dstPtr in
                var srcBuf = vImage_Buffer(data: UnsafeMutableRawPointer(srcPtr), height: 1, width: 1, rowBytes: MemoryLayout<Float>.size)
                var dstBuf = vImage_Buffer(data: UnsafeMutableRawPointer(dstPtr), height: 1, width: 1, rowBytes: MemoryLayout<UInt16>.size)
                _ = vImageConvert_PlanarFtoPlanar16F(&srcBuf, &dstBuf, 0)
            }
        }
        return dst
    }

    static func argmax(_ logits: MLMultiArray) -> Int {
        guard let count = logits.shape.last?.intValue, count > 0, count <= logits.count else { return 0 }

        func maximumIndex(_ base: UnsafePointer<Float>) -> Int {
            var index: vDSP_Length = 0
            var maximum: Float = 0
            vDSP_maxvi(base, 1, &maximum, &index, vDSP_Length(count))
            return Int(index)
        }

        // 기본 모델의 연속 Float32 출력을 토큰마다 복사하지 않는다.
        let contiguousRow = logits.strides.last?.intValue == 1
        if logits.dataType == .float32 && contiguousRow {
            return withExtendedLifetime(logits) {
                maximumIndex(logits.dataPointer.assumingMemoryBound(to: Float.self))
            }
        }

        var out = [Float](repeating: 0, count: count)
        if logits.dataType == .float16 && contiguousRow {
            let src = logits.dataPointer.bindMemory(to: UInt16.self, capacity: count)
            out.withUnsafeMutableBufferPointer { buf in
                var srcBuf = vImage_Buffer(
                    data: UnsafeMutableRawPointer(mutating: src),
                    height: 1,
                    width: vImagePixelCount(count),
                    rowBytes: count * MemoryLayout<UInt16>.size
                )
                var dstBuf = vImage_Buffer(
                    data: buf.baseAddress,
                    height: 1,
                    width: vImagePixelCount(count),
                    rowBytes: count * MemoryLayout<Float>.size
                )
                _ = vImageConvert_Planar16FtoPlanarF(&srcBuf, &dstBuf, 0)
            }
        } else {
            var indices = [NSNumber](repeating: 0, count: logits.shape.count)
            for i in 0..<count {
                indices[indices.count - 1] = NSNumber(value: i)
                out[i] = logits[indices].floatValue
            }
        }
        return out.withUnsafeBufferPointer { $0.baseAddress.map(maximumIndex) ?? 0 }
    }

    private static func zeroFill(_ array: MLMultiArray) {
        let count = array.count
        switch array.dataType {
        case .float32:
            memset(array.dataPointer, 0, count * MemoryLayout<Float>.size)
        case .float16:
            memset(array.dataPointer, 0, count * MemoryLayout<UInt16>.size)
        case .int32:
            memset(array.dataPointer, 0, count * MemoryLayout<Int32>.size)
        default:
            for i in 0..<count { array[i] = 0 }
        }
    }

    static func convertTokensToText(_ tokenIds: [Int], vocabulary: [Int: String]) -> String {
        guard !tokenIds.isEmpty else { return "" }
        var out = ""
        var byteBuf: [UInt8] = []

        @inline(__always) func flushBytes() {
            if !byteBuf.isEmpty {
                out.append(String(decoding: byteBuf, as: UTF8.self))
                byteBuf.removeAll(keepingCapacity: true)
            }
        }

        for tokenId in tokenIds {
            if tokenId <= 4 || tokenId == CoherePromptBuilder.SpecialTokens.eosToken { continue }
            guard let piece = vocabulary[tokenId], !piece.isEmpty else { continue }
            if piece.hasPrefix("<|") { continue }
            if let byte = parseByteFallback(piece) {
                byteBuf.append(byte)
                continue
            }
            flushBytes()
            out.append(piece)
        }
        flushBytes()
        return out.replacingOccurrences(of: "\u{2581}", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    static func parseByteFallback(_ piece: String) -> UInt8? {
        guard piece.count == 6, piece.hasPrefix("<0x"), piece.hasSuffix(">") else { return nil }
        let start = piece.index(piece.startIndex, offsetBy: 3)
        let end = piece.index(piece.endIndex, offsetBy: -1)
        return UInt8(piece[start..<end], radix: 16)
    }
}
