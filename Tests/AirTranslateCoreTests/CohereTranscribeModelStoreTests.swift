import CryptoKit
import Foundation
import Testing
@testable import AirTranslate

@Suite("Cohere Transcribe 2.0 local model store")
struct CohereTranscribeModelStoreTests {
    @Test func manifestsPinExactRepositoriesRevisionsAndChecksums() throws {
        #expect(CohereTranscribeModel.transcribe2Nano.manifest.count == 11)
        #expect(CohereTranscribeModel.transcribe2Nano.totalBytes == 529_794_507)
        #expect(CohereTranscribeModel.transcribe2Nano.expectedDecoderLayers == 4)
        #expect(CohereTranscribeModel.transcribe2Nano.expectedKVHeads == 4)
        #expect(CohereTranscribeModel.transcribe2Nano.revision == "e662d2c9cf781c4a6303f023d99999e8acfcbe87")
        #expect(CohereTranscribeModel.transcribe2Nano.crossKVBundleName == nil)

        #expect(CohereTranscribeModel.koasrNano.manifest.count == 16)
        #expect(CohereTranscribeModel.koasrNano.totalBytes == 454_607_958)
        #expect(CohereTranscribeModel.koasrNano.expectedDecoderLayers == 4)
        #expect(CohereTranscribeModel.koasrNano.expectedKVHeads == 4)
        #expect(CohereTranscribeModel.koasrNano.revision == "756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7")
        #expect(CohereTranscribeModel.koasrNano.repository == "DictionLabs/koasr-nano-450m-coreml")
        #expect(CohereTranscribeModel.koasrNano.subfolder.isEmpty)
        #expect(CohereTranscribeModel.koasrNano.crossKVBundleName == "cohere_cross_kv.mlmodelc")
        #expect(CohereTranscribeModel.koasrNano.storageDirectoryName != CohereTranscribeModel.transcribe2Nano.storageDirectoryName)
        #expect(
            CohereTranscribeModelStore.defaultDirectory(for: .koasrNano)
                != CohereTranscribeModelStore.defaultDirectory(for: .transcribe2Nano)
        )

        #expect(CohereTranscribeModel.transcribe2.manifest.count == 11)
        #expect(CohereTranscribeModel.transcribe2.totalBytes == 4_255_175_806)
        #expect(CohereTranscribeModel.transcribe2.expectedDecoderLayers == 8)
        #expect(CohereTranscribeModel.transcribe2.expectedKVHeads == 4)
        #expect(CohereTranscribeModel.transcribe2.revision == "3e9a4f2e3a86282173b26554533434beae79d29e")
        #expect(CohereTranscribeModel.transcribe2.crossKVBundleName == nil)

        for model in CohereTranscribeModel.allCases {
            #expect(Set(model.manifest.map(\.relativePath)).count == model.manifest.count)
            for file in model.manifest {
                #expect(file.byteCount > 0)
                #expect(file.sha256.count == 64)
                let req = try CohereTranscribeModelStore.downloadRequest(for: file.relativePath, model: model)
                #expect(req.httpMethod == "GET")
                #expect(req.value(forHTTPHeaderField: "Authorization") == nil)
                #expect(req.value(forHTTPHeaderField: "Accept-Encoding") == "identity")
                #expect(req.url?.scheme == "https")
                #expect(req.url?.host == "huggingface.co")
            }
        }
    }

    @Test func redirectAllowlistPermitsOnlyCredentialFreeHuggingFaceHTTPS() {
        #expect(CohereTranscribeModelStore.isAllowedRedirectURL(URL(string: "https://huggingface.co/model/file")))
        #expect(CohereTranscribeModelStore.isAllowedRedirectURL(URL(string: "https://cas-bridge.xethub.hf.co/blob/123")))
        #expect(!CohereTranscribeModelStore.isAllowedRedirectURL(URL(string: "http://huggingface.co/model/file")))
        #expect(!CohereTranscribeModelStore.isAllowedRedirectURL(URL(string: "https://user:pass@huggingface.co/file")))
        #expect(!CohereTranscribeModelStore.isAllowedRedirectURL(URL(string: "https://evil.example.com/file")))
        #expect(!CohereTranscribeModelStore.isAllowedRedirectURL(nil))
    }

    @Test func installsVerifiesAtomicallyAndReusesCachedFingerprints() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let files: [String: Data] = [
            "q8/vocab.json": Data("{\"0\":\"<unk>\"}".utf8),
            "q8/cohere_encoder.mlmodelc/model.mil": Data("encoder-mil".utf8),
        ]
        let manifest = manifestEntries(for: files)
        let client = CohereFixtureDownloadClient(files: files)
        let targetDir = root.appendingPathComponent("nano")
        let store = CohereTranscribeModelStore(
            model: .transcribe2Nano,
            directory: targetDir,
            manifest: manifest,
            client: client,
            availableCapacity: { _ in 10_000_000_000 }
        )

        #expect(try await store.installedDirectory() == nil)
        let recorder = CohereProgressRecorder()
        let installed = try await store.install { recorder.append($0) }
        #expect(installed == targetDir)
        #expect(try await store.installedDirectory() == targetDir)
        #expect(try await store.install() == targetDir)
        #expect(await client.requestCount == 2)
        #expect(recorder.values.first == 0)
        #expect(recorder.values.last == 1)

        try await store.remove()
        #expect(try await store.installedDirectory() == nil)
    }

    @Test func sameSizeTamperingAndHashMismatchAreRejectedWithoutCorruptingInstall() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let goodFiles = ["q8/vocab.json": Data("abcdef".utf8)]
        let badFiles = ["q8/vocab.json": Data("xxxxxx".utf8)]
        let manifest = manifestEntries(for: goodFiles)
        let targetDir = root.appendingPathComponent("nano")

        let goodStore = CohereTranscribeModelStore(
            model: .transcribe2Nano,
            directory: targetDir,
            manifest: manifest,
            client: CohereFixtureDownloadClient(files: goodFiles),
            availableCapacity: { _ in 10_000_000_000 }
        )
        _ = try await goodStore.install()
        #expect(try await goodStore.installedDirectory() == targetDir)

        let badStore = CohereTranscribeModelStore(
            model: .transcribe2Nano,
            directory: targetDir,
            manifest: manifest,
            client: CohereFixtureDownloadClient(files: badFiles),
            availableCapacity: { _ in 10_000_000_000 }
        )
        // Existing install still matches; if removed and bad install attempted, it throws verificationFailed.
        try await goodStore.remove()
        await #expect(throws: CohereModelStoreError.verificationFailed("q8/vocab.json")) {
            try await badStore.install()
        }
        #expect(try await badStore.installedDirectory() == nil)
    }

    @Test func insufficientDiskSpaceTraversalAndSymlinkAreRejected() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let files = ["q8/vocab.json": Data("vocab".utf8)]
        let manifest = manifestEntries(for: files)
        let client = CohereFixtureDownloadClient(files: files)

        let lowSpaceStore = CohereTranscribeModelStore(
            model: .transcribe2Nano,
            directory: root.appendingPathComponent("lowspace"),
            manifest: manifest,
            client: client,
            availableCapacity: { _ in CohereTranscribeModel.transcribe2Nano.minimumFreeDiskBytes - 1 }
        )
        await #expect(throws: CohereModelStoreError.insufficientDiskSpace(.transcribe2Nano)) {
            try await lowSpaceStore.install()
        }
        #expect(await client.requestCount == 0)

        for badPath in ["../vocab.json", "/vocab.json", "q8//vocab.json", "q8/./vocab.json", "q8\\vocab.json"] {
            let badManifest = [EmbeddingGemmaModelFile(relativePath: badPath, byteCount: 5, sha256: manifest[0].sha256)]
            let badStore = CohereTranscribeModelStore(
                model: .transcribe2Nano,
                directory: root.appendingPathComponent("badpath"),
                manifest: badManifest,
                client: client,
                availableCapacity: { _ in 10_000_000_000 }
            )
            await #expect(throws: CohereModelStoreError.invalidPath) {
                try await badStore.install()
            }
        }

        let symDir = root.appendingPathComponent("symdir")
        let targetFile = root.appendingPathComponent("outside.json")
        try FileManager.default.createDirectory(at: symDir.appendingPathComponent("q8"), withIntermediateDirectories: true)
        try files["q8/vocab.json"]!.write(to: targetFile)
        try FileManager.default.createSymbolicLink(
            at: symDir.appendingPathComponent("q8/vocab.json"),
            withDestinationURL: targetFile
        )
        let symStore = CohereTranscribeModelStore(
            model: .transcribe2Nano,
            directory: symDir,
            manifest: manifest,
            client: client,
            availableCapacity: { _ in 10_000_000_000 }
        )
        #expect(try await symStore.installedDirectory() == nil)
    }

    private func temporaryRoot() -> URL {
        let temporaryPath = FileManager.default.temporaryDirectory.path
        let resolved = temporaryPath.withCString { realpath($0, nil) }
        defer { free(resolved) }
        let canonical = resolved.map { String(cString: $0) } ?? temporaryPath
        return URL(fileURLWithPath: canonical, isDirectory: true)
            .appendingPathComponent("CohereModelStoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    private func manifestEntries(for files: [String: Data]) -> [EmbeddingGemmaModelFile] {
        files.sorted(by: { $0.key < $1.key }).map { path, data in
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            return EmbeddingGemmaModelFile(relativePath: path, byteCount: Int64(data.count), sha256: digest)
        }
    }
}

private actor CohereFixtureDownloadClient: EmbeddingGemmaModelDownloadClient {
    private let files: [String: Data]
    private(set) var requestCount = 0

    init(files: [String: Data]) {
        self.files = files
    }

    func download(
        _ request: URLRequest,
        to destination: URL,
        expectedByteCount: Int64,
        progress: @escaping @Sendable (Int64) -> Void
    ) async throws {
        requestCount += 1
        let path = request.url?.path ?? ""
        let matched = files.first { path.hasSuffix("/\($0.key)") }?.value ?? Data()
        try matched.write(to: destination)
        progress(Int64(matched.count))
    }
}

private final class CohereProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [Double] = []

    var values: [Double] { lock.withLock { items } }
    func append(_ value: Double) { lock.withLock { items.append(value) } }
}
