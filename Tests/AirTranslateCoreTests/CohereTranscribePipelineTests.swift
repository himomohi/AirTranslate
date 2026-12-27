import Accelerate
import AVFoundation
import CoreMedia
import CoreML
import Foundation
import Testing
@testable import AirTranslate

@Suite("Cohere Transcribe 2.0 pipeline and live chunker")
struct CohereTranscribePipelineTests {
    @Test func promptSequenceMatchesUpstream20Contract() {
        #expect(
            CoherePromptBuilder.promptSequence(language: .english, mode: .clean)
                == [13_764, 7, 4, 5, 222, 62]
        )
        #expect(
            CoherePromptBuilder.promptSequence(language: .korean, mode: .verbatim)
                == [13_764, 7, 4, 5, 221, 110]
        )
        #expect(
            CoherePromptBuilder.promptSequence(language: nil, mode: .clean)
                == [13_764, 7, 4, 5, 222, 21]
        )

        #expect(CohereLanguage.allCases.count == 14)
        let expectedTokens: [(CohereLanguage, Int)] = [
            (.arabic, 28), (.chinese, 50), (.dutch, 60), (.english, 62),
            (.french, 69), (.german, 76), (.greek, 77), (.italian, 97),
            (.japanese, 98), (.korean, 110), (.polish, 148), (.portuguese, 149),
            (.spanish, 169), (.vietnamese, 194),
        ]
        for (language, tokenId) in expectedTokens {
            #expect(language.tokenId == tokenId)
        }
        #expect(CohereLanguage.japanese.writesWithoutSpaces)
        #expect(CohereLanguage.chinese.writesWithoutSpaces)
        #expect(!CohereLanguage.korean.writesWithoutSpaces)
        #expect(!CohereLanguage.english.writesWithoutSpaces)
    }

    @Test func encoderValidFramesComputesThreeStride2SubsamplingStages() {
        #expect(CoherePromptBuilder.encoderValidFrames(featureLength: 3_500, encoderSeqLen: 438) == 438)
        #expect(CoherePromptBuilder.encoderValidFrames(featureLength: 100, encoderSeqLen: 438) == 13)
        #expect(CoherePromptBuilder.encoderValidFrames(featureLength: 1, encoderSeqLen: 438) == 1)
        #expect(CoherePromptBuilder.encoderValidFrames(featureLength: 10_000, encoderSeqLen: 438) == 438)
    }

    @Test func decoderChoosesTheMaximumAcrossSupportedLogitTypes() throws {
        for type in [MLMultiArrayDataType.float32, .float16, .double] {
            let logits = try MLMultiArray(shape: [1, 4], dataType: type)
            for (index, value) in [-11.0, -5.0, -0.5, -2.0].enumerated() {
                logits[index] = NSNumber(value: value)
            }
            #expect(CohereTranscribePipeline.argmax(logits) == 2)
            logits[0] = 12
            #expect(CohereTranscribePipeline.argmax(logits) == 0)
            logits[3] = 15
            #expect(CohereTranscribePipeline.argmax(logits) == 3)
        }
    }

    @Test func decoderSkipsPaddingInAStridedLogitRow() throws {
        var values: [Float] = [-10, 100, -3, 100, -1, 100]
        try values.withUnsafeMutableBytes { bytes in
            let logits = try MLMultiArray(
                dataPointer: try #require(bytes.baseAddress),
                shape: [1, 3],
                dataType: .float32,
                strides: [6, 2],
                deallocator: nil
            )
            #expect(CohereTranscribePipeline.argmax(logits) == 2)
        }
    }

    @Test func melSpectrogramProducesFinite128x3500MatrixWithZeroTrailingPadding() throws {
        let extractor = CohereMelSpectrogram()
        let sampleRate = 16_000
        let audio = (0..<sampleRate).map { i in
            0.25 * sin(2.0 * Float.pi * 440.0 * Float(i) / Float(sampleRate))
        }
        let out = extractor.compute(audio: audio)
        #expect(out.mel.count == 128)
        #expect(out.validFrames == 100)
        for row in out.mel {
            let allFinite = row.allSatisfy(\.isFinite)
            #expect(allFinite)
            for frame in out.validFrames..<row.count {
                #expect(row[frame] == 0)
            }
        }
        let features = try CohereMelSpectrogram.encoderInput(mel: out.mel)
        #expect(features.shape.map(\.intValue) == [1, 128, 3_500])
        #expect(features.dataType == .float32)
        let values = features.dataPointer.bindMemory(to: Float.self, capacity: features.count)
        for (index, row) in out.mel.enumerated() {
            let data = UnsafeBufferPointer(start: values.advanced(by: index * 3_500), count: 3_500)
            #expect(data.prefix(row.count).elementsEqual(row))
            #expect(data.dropFirst(row.count).allSatisfy { $0 == 0 })
        }
    }

    @Test func encoderInputTruncatesEachRowWithoutLeakingAdjacentFrames() throws {
        let features = try CohereMelSpectrogram.encoderInput(
            mel: [[1, 2, 3, 4], [], [5], [6, 7, 8]], fixedFrames: 3
        )
        #expect((0..<features.count).map { features[$0].floatValue } == [1, 2, 3, 0, 0, 0, 5, 0, 0, 6, 7, 8])
    }

    @Test func vectorizedMelMatchesScalarReferenceAndFlatEncoderInput() throws {
        let extractor = CohereMelSpectrogram()
        let sampleRate = 16_000
        let audio = (0..<(sampleRate * 2)).map { i -> Float in
            let t = Float(i) / Float(sampleRate)
            return 0.25 * sin(2.0 * .pi * 220.0 * t)
                + 0.15 * sin(2.0 * .pi * 1_100.0 * t)
                + 0.05 * cos(2.0 * .pi * 3_400.0 * t)
        }

        let flat = extractor.computeFlat(audio: audio)
        let nested = extractor.compute(audio: audio)
        let scalarReference = scalarMelReference(audio: audio, extractor: extractor, useFMA: false)
        let fmaReference = scalarMelReference(audio: audio, extractor: extractor, useFMA: true)

        #expect(flat.nMels == 128)
        #expect(flat.nFrames == scalarReference.nFrames)
        #expect(flat.validFrames == scalarReference.validFrames)

        // Two-rounding scalar subtract vs single-rounding vDSP_vsma FMA differs by ~1 Float32 ULP
        // (~1.5e-8) in pre-emphasis, amplified by 1/std on near-silent stopband bins after CMVN.
        var maxScalarDiff: Float = 0
        var maxFMADiff: Float = 0
        for m in 0..<flat.nMels {
            for f in 0..<flat.nFrames {
                let value = flat.melFlat[m * flat.nFrames + f]
                maxScalarDiff = max(maxScalarDiff, abs(value - scalarReference.mel[m][f]))
                maxFMADiff = max(maxFMADiff, abs(value - fmaReference.mel[m][f]))
            }
        }
        #expect(maxScalarDiff < 1.0e-3, "maxScalarDiff=\(maxScalarDiff)")
        #expect(maxFMADiff < 1.0e-4, "maxFMADiff=\(maxFMADiff)")

        let flatFeatures = try CohereMelSpectrogram.encoderInput(flat: flat)
        let nestedFeatures = try CohereMelSpectrogram.encoderInput(mel: nested.mel)
        #expect(flatFeatures.shape == nestedFeatures.shape)
        #expect(flatFeatures.count == nestedFeatures.count)
        let flatPtr = flatFeatures.dataPointer.bindMemory(to: Float.self, capacity: flatFeatures.count)
        let nestedPtr = nestedFeatures.dataPointer.bindMemory(to: Float.self, capacity: nestedFeatures.count)
        let byteCount = flatFeatures.count * MemoryLayout<Float>.size
        #expect(memcmp(flatPtr, nestedPtr, byteCount) == 0)

        let emptyOut = extractor.computeFlat(audio: [])
        #expect(emptyOut.validFrames == 0)
        let oneSampleOut = extractor.computeFlat(audio: [0.25])
        let oneSampleFinite = oneSampleOut.melFlat.allSatisfy(\.isFinite)
        #expect(oneSampleFinite)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_COHERE_BENCH"] == "1"))
    func melExtractionBenchmark() throws {
        let extractor = CohereMelSpectrogram()
        let sampleRate = 16_000
        let clock = ContinuousClock()

        for seconds in [12, 35] {
            let count = sampleRate * seconds
            let audio = (0..<count).map { i -> Float in
                let t = Float(i) / Float(sampleRate)
                return 0.25 * sin(2.0 * .pi * 320.0 * t) + 0.1 * sin(2.0 * .pi * 1_600.0 * t)
            }

            // Warmup
            _ = scalarMelReference(audio: audio, extractor: extractor)
            _ = try CohereMelSpectrogram.encoderInput(flat: extractor.computeFlat(audio: audio))

            var scalarSamples: [Double] = []
            var vecSamples: [Double] = []
            for _ in 0..<3 {
                let s0 = clock.now
                let ref = scalarMelReference(audio: audio, extractor: extractor)
                _ = try CohereMelSpectrogram.encoderInput(mel: ref.mel)
                let s1 = clock.now
                scalarSamples.append(durationMilliseconds(s0.duration(to: s1)))

                let v0 = clock.now
                let flat = extractor.computeFlat(audio: audio)
                _ = try CohereMelSpectrogram.encoderInput(flat: flat)
                let v1 = clock.now
                vecSamples.append(durationMilliseconds(v0.duration(to: v1)))
            }
            scalarSamples.sort()
            vecSamples.sort()
            let scalarMed = scalarSamples[1]
            let vecMed = vecSamples[1]
            let speedup = scalarMed / max(vecMed, 0.0001)
            print(String(format: "COHERE_BENCH %ds: scalar_median=%.3fms vec_median=%.3fms speedup=%.2fx", seconds, scalarMed, vecMed, speedup))
            #expect(vecMed >= 0)
        }
    }

    private func durationMilliseconds(_ duration: Duration) -> Double {
        let c = duration.components
        return Double(c.seconds) * 1_000.0 + Double(c.attoseconds) / 1.0e15
    }

    private func scalarMelReference(
        audio: [Float],
        extractor: CohereMelSpectrogram,
        useFMA: Bool = false
    ) -> (mel: [[Float]], nFrames: Int, validFrames: Int) {
        let config = extractor.config
        let nFFT = extractor.nFFT
        let nBins = nFFT / 2 + 1
        let validFrames = extractor.validFrameCount(forSamples: audio.count)
        var samples = audio
        if config.preemph != 0, samples.count > 1 {
            var filtered = [Float](repeating: 0, count: samples.count)
            filtered[0] = samples[0]
            for i in 1..<samples.count {
                filtered[i] = useFMA
                    ? fma(-config.preemph, samples[i - 1], samples[i])
                    : (samples[i] - config.preemph * samples[i - 1])
            }
            samples = filtered
        }
        let padSize = nFFT / 2
        var padded = [Float](repeating: 0, count: samples.count + 2 * padSize)
        if !samples.isEmpty {
            padded.replaceSubrange(padSize..<(padSize + samples.count), with: samples)
        }
        let nFrames = max(0, 1 + (padded.count - nFFT) / config.hopLength)
        guard nFrames > 0 else { return ([], 0, 0) }

        var hann = [Float](repeating: 0, count: config.winLength)
        let denom = Float(config.winLength - 1)
        for n in 0..<config.winLength { hann[n] = 0.5 * (1.0 - cos(2.0 * .pi * Float(n) / denom)) }
        var paddedWindow = [Float](repeating: 0, count: nFFT)
        let padLeft = (nFFT - config.winLength) / 2
        for n in 0..<config.winLength { paddedWindow[padLeft + n] = hann[n] }

        let log2n = vDSP_Length(Int(log2(Double(nFFT))))
        let fftSetup = vDSP.FFT(log2n: log2n, radix: .radix2, ofType: DSPSplitComplex.self)!
        var power = [Float](repeating: 0, count: nBins * nFrames)
        let halfN = nFFT / 2
        var realp = [Float](repeating: 0, count: halfN)
        var imagp = [Float](repeating: 0, count: halfN)
        var windowed = [Float](repeating: 0, count: nFFT)
        padded.withUnsafeBufferPointer { paddedBuf in
            guard let paddedBase = paddedBuf.baseAddress else { return }
            for frame in 0..<nFrames {
                let start = frame * config.hopLength
                vDSP_vmul(paddedBase.advanced(by: start), 1, paddedWindow, 1, &windowed, 1, vDSP_Length(nFFT))
                windowed.withUnsafeBufferPointer { buf in
                    buf.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cbuf in
                        realp.withUnsafeMutableBufferPointer { rBuf in
                            imagp.withUnsafeMutableBufferPointer { iBuf in
                                var split = DSPSplitComplex(realp: rBuf.baseAddress!, imagp: iBuf.baseAddress!)
                                vDSP_ctoz(cbuf, 2, &split, 1, vDSP_Length(halfN))
                            }
                        }
                    }
                }
                realp.withUnsafeMutableBufferPointer { rBuf in
                    imagp.withUnsafeMutableBufferPointer { iBuf in
                        var split = DSPSplitComplex(realp: rBuf.baseAddress!, imagp: iBuf.baseAddress!)
                        fftSetup.forward(input: split, output: &split)
                    }
                }
                let scale: Float = 0.5
                power[0 * nFrames + frame] = pow(abs(realp[0] * scale), config.magPower)
                power[(nBins - 1) * nFrames + frame] = pow(abs(imagp[0] * scale), config.magPower)
                for k in 1..<halfN {
                    let r = realp[k] * scale
                    let im = imagp[k] * scale
                    power[k * nFrames + frame] = r * r + im * im
                }
            }
        }

        // Slaney mel filterbank
        func hzToMel(_ hz: Float) -> Float {
            let fSp: Float = 200.0 / 3.0
            let minLogHz: Float = 1_000.0
            let minLogMel = minLogHz / fSp
            let logStep = log(Float(6.4)) / 27.0
            return hz >= minLogHz ? (minLogMel + log(hz / minLogHz) / logStep) : (hz / fSp)
        }
        func melToHz(_ mel: Float) -> Float {
            let fSp: Float = 200.0 / 3.0
            let minLogHz: Float = 1_000.0
            let minLogMel = minLogHz / fSp
            let logStep = log(Float(6.4)) / 27.0
            return mel >= minLogMel ? (minLogHz * exp(logStep * (mel - minLogMel))) : (fSp * mel)
        }
        let fftFreqs = (0..<nBins).map { Float(config.sampleRate) * Float($0) / Float(nFFT) }
        let melMin = hzToMel(config.fMin)
        let melMax = hzToMel(config.fMax)
        let step = (melMax - melMin) / Float(config.nMels + 1)
        let hzPoints = (0..<(config.nMels + 2)).map { melToHz(melMin + Float($0) * step) }
        var melFilterFlat = [Float](repeating: 0, count: config.nMels * nBins)
        for m in 0..<config.nMels {
            let lower = hzPoints[m], center = hzPoints[m + 1], upper = hzPoints[m + 2]
            let leftDen = max(center - lower, 1e-10), rightDen = max(upper - center, 1e-10)
            let enorm: Float = 2.0 / max(upper - lower, 1e-10)
            for k in 0..<nBins {
                let f = fftFreqs[k]
                if f < lower || f > upper { continue }
                melFilterFlat[m * nBins + k] = ((f <= center) ? (f - lower) / leftDen : (upper - f) / rightDen) * enorm
            }
        }

        var melFlat = [Float](repeating: 0, count: config.nMels * nFrames)
        vDSP_mmul(melFilterFlat, 1, power, 1, &melFlat, 1, vDSP_Length(config.nMels), vDSP_Length(nFrames), vDSP_Length(nBins))
        var mel = [[Float]](repeating: [Float](repeating: 0, count: nFrames), count: config.nMels)
        for m in 0..<config.nMels {
            for f in 0..<nFrames {
                mel[m][f] = log(melFlat[m * nFrames + f] + config.logZeroGuard)
            }
        }
        if validFrames > 1 {
            let count = min(validFrames, nFrames)
            for m in 0..<config.nMels {
                var mean: Float = 0
                for f in 0..<count { mean += mel[m][f] }
                mean /= Float(count)
                var ssq: Float = 0
                for f in 0..<count { let d = mel[m][f] - mean; ssq += d * d }
                var std = sqrt(ssq / Float(count - 1))
                if !std.isFinite { std = 0 }
                let d = std + config.cmvnEpsilon
                for f in 0..<count { mel[m][f] = (mel[m][f] - mean) / d }
            }
        }
        if validFrames < nFrames {
            for m in 0..<config.nMels {
                for f in validFrames..<nFrames { mel[m][f] = 0 }
            }
        }
        return (mel, nFrames, validFrames)
    }

    @Test func sentencePieceDetokenizerAssemblesUTF8ByteFallbackAndStripsSpecialTokens() {
        // "안녕 hello" -> "<0xEC><0x95><0x88><0xEB><0x85><0x95>" + "▁hello"
        let vocab: [Int: String] = [
            0: "<unk>", 3: "<|endoftext|>", 4: "<|startoftranscript|>",
            10: "<0xEC>", 11: "<0x95>", 12: "<0x88>",
            13: "<0xEB>", 14: "<0x85>", 15: "<0x95>",
            16: "\u{2581}hello", 17: "<|en|>", 18: "!",
        ]
        let decoded = CohereTranscribePipeline.convertTokensToText(
            [4, 17, 10, 11, 12, 13, 14, 15, 16, 18, 3],
            vocabulary: vocab
        )
        #expect(decoded == "안녕 hello!")
    }

    @Test func mergeTokenStreamsStitchesOverlapAndIgnoresFalseRepeat() {
        let prefix = [10, 11, 12, 13, 14, 15, 16]
        let suffix = [13, 14, 15, 16, 17, 18]
        #expect(CohereTranscribePipeline.mergeTokenStreams(prefix: prefix, suffix: suffix) == [10, 11, 12, 13, 14, 15, 16, 17, 18])

        // No 4-token overlap -> plain concatenation
        #expect(CohereTranscribePipeline.mergeTokenStreams(prefix: [1, 2, 3], suffix: [4, 5, 6]) == [1, 2, 3, 4, 5, 6])
    }

    @Test func pauseAlignedChunksPreferQuietestBoundary() {
        var audio = [Float](repeating: 0.4, count: 40_000)
        // Put silence at 24_000..<27_200 inside the search window [16_000, 32_000)
        for i in 24_000..<27_200 { audio[i] = 0.0 }
        let chunks = CohereTranscribePipeline.pauseAlignedChunks(
            audio,
            maxChunkSamples: 32_000,
            searchSamples: 16_000,
            windowSamples: 1_600
        )
        #expect(chunks.count == 2)
        #expect((24_000..<27_200).contains(chunks[0].upperBound))
        #expect(chunks[1].upperBound == 40_000)
    }

    @Test func liveChunkerEmitsOnTrailingSilenceMaxDurationAndFlush() throws {
        var chunker = CohereLiveChunker()
        // Pure silence emits nothing
        #expect(chunker.append([Float](repeating: 0, count: 32_000)).isEmpty)
        #expect(chunker.flush() == nil)

        // 1.2s of speech + 0.8s of silence -> emits one utterance
        let speech = [Float](repeating: 0.1, count: 19_200)
        let silence = [Float](repeating: 0, count: 12_800)
        let emitted = chunker.append(speech + silence)
        #expect(emitted.count == 1)
        #expect(emitted[0].count >= CohereLiveChunker.minUtteranceSamples)

        // Continuous speech >= 12s forces a cut and keeps remainder
        let continuous = [Float](repeating: 0.1, count: CohereLiveChunker.maxChunkSamples + 8_000)
        let forced = chunker.append(continuous)
        #expect(forced.count == 1)
        let tail = chunker.flush()
        #expect(tail != nil)
    }

    @Test func livePreviewsKeepAllAudioForTheFinalAndRespectLanguageContext() throws {
        var chunker = CohereLiveChunker()
        let speech = [Float](repeating: 0.1, count: CohereLiveChunker.firstPreviewSamples)
        #expect(chunker.append(speech).isEmpty)
        #expect(chunker.previewIfReady(language: nil) == nil)
        #expect(chunker.previewIfReady(language: .english) == speech)
        #expect(chunker.previewIfReady(language: .english) == nil)

        let continued = [Float](repeating: 0.1, count: CohereLiveChunker.previewIntervalSamples)
        #expect(chunker.append(continued).isEmpty)
        #expect(chunker.previewIfReady(language: .english) == speech + continued)
        let silence = [Float](repeating: 0, count: CohereLiveChunker.trailingSilenceSamples)
        #expect(chunker.append(silence) == [speech + continued + silence])
        #expect(chunker.previewIfReady(language: .english) == nil)

        let autoSpeech = [Float](repeating: 0.1, count: CohereLiveChunker.autoDetectionPreviewSamples)
        #expect(chunker.append(autoSpeech).isEmpty)
        #expect(chunker.previewIfReady(language: nil) == autoSpeech)
    }

    @Test(.timeLimit(.minutes(1)))
    func finalCancelsSlowPreviewWithoutPublishingStaleText() async throws {
        let (started, startedSignal) = AsyncStream<Void>.makeStream()
        let events = CohereTestTranscript()
        let service = CohereLiveTranscriber()
        defer { service.stop() }
        try await service.start(
            model: .transcribe2Nano,
            directory: URL(fileURLWithPath: "/"),
            language: .english,
            transcriptMode: .clean,
            transcribeChunk: { samples, _, _, _, _ in
                if samples.count == CohereLiveChunker.firstPreviewSamples {
                    startedSignal.yield(())
                    try await Task.sleep(for: .seconds(30))
                    return "late preview"
                }
                return "confirmed text"
            },
            previewHandler: { await events.recordPreview($0) }
        ) { await events.recordFinal($0) }
        service.appendSamples([Float](repeating: 0.1, count: CohereLiveChunker.firstPreviewSamples))
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        service.appendSamples([Float](repeating: 0, count: CohereLiveChunker.trailingSilenceSamples))
        await service.finish()
        startedSignal.finish()

        #expect(await events.previews.isEmpty)
        #expect(await events.finals.map(\.text) == ["confirmed text"])
        #expect(await events.failure == nil)
    }

    @Test func sampleBufferExtractionSupportsFloat32AndInt16At16kHz() throws {
        let floatBuf = try makeSampleBuffer(floatSamples: [0.25, -0.5, 2.0, .nan])
        let extractedFloat = try #require(CohereLiveTranscriber.float32Samples(from: floatBuf))
        #expect(extractedFloat == [0.25, -0.5, 1.0, 0.0])

        let intBuf = try makeSampleBuffer(int16Samples: [16_384, -32_767])
        let extractedInt = try #require(CohereLiveTranscriber.float32Samples(from: intBuf))
        #expect(extractedInt.count == 2)
        #expect(abs(extractedInt[0] - 0.5) < 0.001)
        #expect(abs(extractedInt[1] + 1.0) < 0.001)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_COHERE_REAL_TEST"] == "1"))
    func realCoreMLNanoInference() async throws {
        let store = await CohereTranscribeModelStore.shared(for: .transcribe2Nano)
        let modelDir = try await store.install()

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CohereRealAudio-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let enURL = tempDir.appendingPathComponent("en.wav")
        let koURL = tempDir.appendingPathComponent("ko.wav")
        let (enData, _) = try await URLSession.shared.data(
            from: URL(string: "https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano/resolve/5c711e69110b7a9759876fe2e1ad4d831ab7bdc8/tests/audio/en_us-1671__row_000110.wav")!
        )
        let (koData, _) = try await URLSession.shared.data(
            from: URL(string: "https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano/resolve/5c711e69110b7a9759876fe2e1ad4d831ab7bdc8/tests/audio/ko_kr-1670__row_000138.wav")!
        )
        try enData.write(to: enURL)
        try koData.write(to: koURL)

        let enClean = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: enURL, model: .transcribe2Nano, directory: modelDir, language: .english, transcriptMode: .clean
        )
        let enVerbatim = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: enURL, model: .transcribe2Nano, directory: modelDir, language: .english, transcriptMode: .verbatim
        )
        let koClean = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: koURL, model: .transcribe2Nano, directory: modelDir, language: .korean, transcriptMode: .clean
        )
        let koAuto = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: koURL, model: .transcribe2Nano, directory: modelDir, language: nil, transcriptMode: .clean
        )
        await CohereTranscribePipeline.shared.unload()

        print("EN clean (\(String(format: "%.2f", enClean.processingSeconds))s): \(enClean.text)")
        print("EN verbatim (\(String(format: "%.2f", enVerbatim.processingSeconds))s): \(enVerbatim.text)")
        print("KO clean (\(String(format: "%.2f", koClean.processingSeconds))s): \(koClean.text)")
        print("KO auto (\(String(format: "%.2f", koAuto.processingSeconds))s): \(koAuto.text)")

        #expect(enClean.text.localizedCaseInsensitiveContains("congress"))
        #expect(enClean.text.localizedCaseInsensitiveContains("fbi"))
        #expect(!enVerbatim.text.isEmpty)
        #expect(koClean.text.contains("미국"))
        #expect(koClean.text.contains("동굴"))
        #expect(koAuto.text.contains("미국"))
        #expect(koAuto.text.contains("동굴"))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_COHERE_REAL_TEST"] == "1"))
    func realCoreMLKoASRNanoInference() async throws {
        let store = await CohereTranscribeModelStore.shared(for: .koasrNano)
        let modelDir = try await store.install()

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("KoASRRealAudio-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let enURL = tempDir.appendingPathComponent("en.wav")
        let koURL = tempDir.appendingPathComponent("ko.wav")
        let (enData, _) = try await URLSession.shared.data(
            from: URL(string: "https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano/resolve/5c711e69110b7a9759876fe2e1ad4d831ab7bdc8/tests/audio/en_us-1671__row_000110.wav")!
        )
        let (koData, _) = try await URLSession.shared.data(
            from: URL(string: "https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano/resolve/5c711e69110b7a9759876fe2e1ad4d831ab7bdc8/tests/audio/ko_kr-1670__row_000138.wav")!
        )
        try enData.write(to: enURL)
        try koData.write(to: koURL)

        let koClean = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: koURL, model: .koasrNano, directory: modelDir, language: .korean, transcriptMode: .clean
        )
        let koAuto = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: koURL, model: .koasrNano, directory: modelDir, language: nil, transcriptMode: .clean
        )
        let enClean = try await CohereTranscribePipeline.shared.transcribeFile(
            fileURL: enURL, model: .koasrNano, directory: modelDir, language: .english, transcriptMode: .clean
        )
        await CohereTranscribePipeline.shared.unload()

        print("KoASR KO clean (\(String(format: "%.2f", koClean.processingSeconds))s): \(koClean.text)")
        print("KoASR KO auto (\(String(format: "%.2f", koAuto.processingSeconds))s): \(koAuto.text)")
        print("KoASR EN clean (\(String(format: "%.2f", enClean.processingSeconds))s): \(enClean.text)")

        #expect(koClean.text.contains("미국"))
        #expect(koClean.text.contains("동굴"))
        #expect(koAuto.text.contains("미국"))
        #expect(koAuto.text.contains("동굴"))
        #expect(enClean.text.localizedCaseInsensitiveContains("congress"))
        #expect(enClean.text.localizedCaseInsensitiveContains("fbi"))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_COHERE_LIVE_FIXTURE"] != nil))
    func realDevDayReplayShowsEarlierTextWithoutChangingFinals() async throws {
        let fixturePath = try #require(ProcessInfo.processInfo.environment["AIRTRANSLATE_COHERE_LIVE_FIXTURE"])
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: fixturePath))
        let format = file.processingFormat
        try #require(format.sampleRate == 16_000 && format.channelCount == 1 && file.length <= 60 * 16_000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let channel = try #require(buffer.floatChannelData?[0])
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        let store = await CohereTranscribeModelStore.shared(for: .transcribe2Nano)
        let modelDir = try #require(try await store.installedDirectory())

        // 동일 모델을 먼저 실행해 양쪽 모두 따뜻한 상태에서 같은 오디오를 100ms씩 재생한다.
        _ = try await CohereTranscribePipeline.shared.transcribeChunk(
            audio: Array(samples.prefix(48_000)), model: .transcribe2Nano, directory: modelDir,
            language: .english, transcriptMode: .clean
        )
        let baseline = try await replay(samples, modelDir: modelDir, showsPreviews: false)
        let preview = try await replay(samples, modelDir: modelDir, showsPreviews: true)
        #expect(preview.finals.map(\.text) == baseline.finals.map(\.text))
        let baselineFirst = try #require(baseline.finals.first).elapsed
        let previewFirst = try #require(preview.previews.first).elapsed
        let previewFinal = try #require(preview.finals.first).elapsed
        print("DevDay Cohere Nano first text before=\(baselineFirst), after=\(previewFirst), after first final=\(previewFinal); matching finals=\(preview.finals.count)")
        #expect(previewFirst + .milliseconds(750) < baselineFirst)
    }

    private func replay(
        _ samples: [Float],
        modelDir: URL,
        showsPreviews: Bool
    ) async throws -> (previews: [CohereTestTranscript.Event], finals: [CohereTestTranscript.Event]) {
        let service = CohereLiveTranscriber()
        defer { service.stop() }
        let events = CohereTestTranscript()
        let previewHandler: (@Sendable (String) async -> Void)?
        if showsPreviews {
            previewHandler = { await events.recordPreview($0) }
        } else {
            previewHandler = nil
        }
        try await service.start(
            model: .transcribe2Nano, directory: modelDir, language: .english,
            transcriptMode: .clean, previewHandler: previewHandler
        ) { await events.recordFinal($0) }
        let clock = ContinuousClock()
        let start = clock.now
        await events.markStart(start)
        for offset in stride(from: 0, to: samples.count, by: 1_600) {
            let end = min(offset + 1_600, samples.count)
            try await clock.sleep(until: start.advanced(by: .milliseconds(end / 16)))
            service.appendSamples(Array(samples[offset..<end]))
        }
        await service.finish()
        #expect(await events.failure == nil)
        return await (events.previews, events.finals)
    }

    private func makeSampleBuffer(floatSamples: [Float]) throws -> CMSampleBuffer {
        let format = try #require(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false))
        return try makeBuffer(format: format) { ptr in
            _ = floatSamples.withUnsafeBytes { raw in memcpy(ptr, raw.baseAddress!, raw.count) }
        } byteCount: {
            floatSamples.count * MemoryLayout<Float>.size
        }
    }

    private func makeSampleBuffer(int16Samples: [Int16]) throws -> CMSampleBuffer {
        let format = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false))
        return try makeBuffer(format: format) { ptr in
            let little = int16Samples.map(\.littleEndian)
            _ = little.withUnsafeBytes { raw in memcpy(ptr, raw.baseAddress!, raw.count) }
        } byteCount: {
            int16Samples.count * MemoryLayout<Int16>.size
        }
    }

    private func makeBuffer(
        format: AVAudioFormat,
        fill: (UnsafeMutableRawPointer) -> Void,
        byteCount: () -> Int
    ) throws -> CMSampleBuffer {
        let bytes = byteCount()
        var block: CMBlockBuffer?
        let status1 = CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: bytes,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil,
            offsetToData: 0, dataLength: bytes, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block
        )
        #expect(status1 == kCMBlockBufferNoErr)
        let blockBuffer = try #require(block)
        var dataPtr: UnsafeMutablePointer<Int8>?
        let status2 = CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: nil, dataPointerOut: &dataPtr)
        #expect(status2 == kCMBlockBufferNoErr)
        fill(UnsafeMutableRawPointer(try #require(dataPtr)))

        var sampleBuffer: CMSampleBuffer?
        let status3 = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            formatDescription: format.formatDescription,
            sampleCount: CMItemCount(bytes / Int(format.streamDescription.pointee.mBytesPerFrame)),
            presentationTimeStamp: .zero,
            packetDescriptions: nil,
            sampleBufferOut: &sampleBuffer
        )
        #expect(status3 == noErr)
        return try #require(sampleBuffer)
    }
}

private actor CohereTestTranscript {
    struct Event {
        let text: String
        let elapsed: Duration
    }

    private var start = ContinuousClock.now
    private(set) var previews: [Event] = []
    private(set) var finals: [Event] = []
    private(set) var failure: CohereLiveError?

    func markStart(_ instant: ContinuousClock.Instant) { start = instant }

    func recordPreview(_ text: String) {
        previews.append(Event(text: text, elapsed: start.duration(to: .now)))
    }

    func recordFinal(_ result: Result<String, CohereLiveError>) {
        switch result {
        case .success(let text):
            finals.append(Event(text: text, elapsed: start.duration(to: .now)))
        case .failure(let error):
            failure = error
        }
    }
}
