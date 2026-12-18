import Foundation
import HuggingFace
import MLXAudioTTS

@MainActor
final class OmniVoiceSpeechOutput {
    private let synthesizer = OmniVoiceSynthesizer()
    private let player = OpenAIRealtimeAudioOutput()
    private var worker: Task<Void, Never>?
    private var active: Speech?
    private var pending: Speech?

    var onFailure: ((Error) -> Void)?

    private struct Speech: Equatable {
        let text: String
        let language: String
    }

    func install() async throws {
        try await synthesizer.prepare(allowDownload: true)
    }

    func setOutputDevice(uid: String?) { player.setOutputDevice(uid: uid) }
    func setVolume(_ volume: Double) { player.setVolume(volume) }

    func speak(_ text: String, language: LanguageOption) {
        let speech = Speech(text: text, language: OmniVoiceSynthesizer.languageCode(for: language))
        guard active != speech, pending != speech else { return }
        pending = speech
        startWorker()
    }

    var hasPendingAudio: Bool { active != nil || pending != nil || player.hasPendingAudio }

    func stop() {
        active = nil
        pending = nil
        worker?.cancel()
        player.stop()
    }

    private func startWorker() {
        guard worker == nil, pending != nil else { return }
        worker = Task { [weak self] in
            guard let self else { return }
            defer {
                active = nil
                worker = nil
                startWorker()
            }
            while !Task.isCancelled, let speech = pending {
                pending = nil
                active = speech
                do {
                    let audio = try await synthesizer.synthesize(speech.text, language: speech.language)
                    try Task.checkCancellation()
                    player.playSamples(audio.samples, sampleRate: audio.sampleRate)
                } catch {
                    if !Task.isCancelled { onFailure?(error) }
                }
                active = nil
            }
        }
    }
}

actor OmniVoiceSynthesizer {
    private static let repository = "mlx-community/OmniVoice-8bit"
    private static let revision = "b222e4d82e7bc20323be736ef05fcfc50defb71b"
    private static let localRepository = "airtranslate/omnivoice-8bit-\(revision)"
    private static let modelDirectory = HubCache.default.cacheDirectory.appendingPathComponent(
        "mlx-audio/\(localRepository.replacingOccurrences(of: "/", with: "_"))", isDirectory: true
    )
    private static let files: [EmbeddingGemmaModelFile] = [
        .init(relativePath: "config.json", byteCount: 2_238, sha256: "5e359117e13b420c5e0c925d4aba650d624767131f1d1746928f8b850d5dc372"),
        .init(relativePath: "tokenizer_config.json", byteCount: 533, sha256: "49f78845596a82bf15c83673794bdf9f76f812b11f60ab6a2239d9be65b00676"),
        .init(relativePath: "tokenizer.json", byteCount: 11_423_986, sha256: "408f669b7e2b045fdf54201d815bd364e6667dbd845115da81239c40bc6dcfd1"),
        .init(relativePath: "model.safetensors", byteCount: 631_840_520, sha256: "6ff9d1a74a6d8c07700627661d2254968e5a322a63a8d5759c0906e1818f1000"),
        .init(relativePath: "audio_tokenizer/config.json", byteCount: 2_531, sha256: "eefb20806f7104e77c9a5277c9df0f9bb8826b08eb1d4e8ab2b9829b6ef9fac1"),
        .init(relativePath: "audio_tokenizer/model.safetensors", byteCount: 805_665_628, sha256: "fe7c5e8785e0a05833e1bfc3e002ec7f55af21e306b2e7154a448c1f54ccfb0d"),
        .init(relativePath: "audio_tokenizer/LICENSE", byteCount: 9_171, sha256: "ac933dc084d119bd20401956b90d11ae87c248b2da62622cd580d82cdf2fa049")
    ]
    private static let store = EmbeddingGemmaModelStore(directory: modelDirectory, manifest: files, request: {
        try EmbeddingGemmaModelStore.downloadRequest(for: $0, repository: repository, revision: revision)
    })
    private var model: OmniVoiceModel?
    private var preparation: Task<OmniVoiceModel, Error>?

    nonisolated static var isInstalled: Bool {
        files.allSatisfy { file in
            let values = try? modelDirectory.appendingPathComponent(file.relativePath)
                .resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            guard values?.isRegularFile == true, let size = values?.fileSize else { return false }
            return size == file.byteCount
        }
    }

    private struct Snapshot: Encodable {
        struct File: Encodable {
            let rfilename: String
            let size: Int64
        }

        let revision: String
        let files: [File]
    }

    nonisolated static func languageCode(for language: LanguageOption) -> String {
        language.locale.language.languageCode?.identifier ?? "en"
    }

    nonisolated static func hasShaders(resources: URL?, executableDirectory: URL?) -> Bool {
        let bundlePath = "mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib"
        return [resources?.appendingPathComponent(bundlePath),
                executableDirectory?.appendingPathComponent(bundlePath),
                executableDirectory?.appendingPathComponent("mlx.metallib")]
            .compactMap { $0 }.contains { FileManager.default.fileExists(atPath: $0.path) }
    }

    func prepare(allowDownload: Bool) async throws {
        if model != nil { return }
        if let preparation {
            model = try await preparation.value
            return
        }
        guard allowDownload || Self.isInstalled else { throw OmniVoiceError.modelMissing }
        guard Self.hasShaders(resources: Bundle.main.resourceURL,
                              executableDirectory: Bundle.main.executableURL?.deletingLastPathComponent()) else {
            throw OmniVoiceError.runtimeMissing
        }
        let task = Task {
            if allowDownload {
                _ = try await Self.store.install()
            } else if try await Self.store.installedDirectory() == nil {
                throw OmniVoiceError.modelMissing
            }
            // MLX Audio Swift resolves models through its Hugging Face cache. Supply its
            // snapshot metadata for the verified files so inference uses the local copy.
            let snapshot = Snapshot(revision: Self.revision, files: Self.files.map {
                .init(rfilename: $0.relativePath, size: $0.byteCount)
            })
            try JSONEncoder().encode(snapshot).write(
                to: Self.modelDirectory.appendingPathComponent(".mlx-audio-snapshot.json"), options: .atomic
            )
            return try await OmniVoiceModel.fromPretrained(Self.localRepository)
        }
        preparation = task
        defer { preparation = nil }
        model = try await task.value
    }

    func synthesize(_ text: String, language: String) async throws -> (samples: [Float], sampleRate: Double) {
        try await prepare(allowDownload: false)
        try Task.checkCancellation()
        guard let model else { throw OmniVoiceError.modelMissing }
        let audio = try await model.generate(text: text, voice: "female", language: language, ovParameters: .fast)
        let samples = audio.asArray(Float.self)
        guard !samples.isEmpty else { throw OmniVoiceError.emptyAudio }
        return (samples, Double(model.sampleRate))
    }
}

enum OmniVoiceError: LocalizedError {
    case modelMissing, runtimeMissing, emptyAudio

    var errorDescription: String? {
        switch self {
        case .modelMissing: String(localized: "Download OmniVoice before using it for speech output.")
        case .runtimeMissing: String(localized: "This AirTranslate build is missing the OmniVoice Metal runtime.")
        case .emptyAudio: String(localized: "OmniVoice produced no speech audio.")
        }
    }
}
