import CryptoKit
import Foundation

actor CohereTranscribeModelStore {
    private static let sharedRegistry = CohereModelStoreRegistry()

    static func shared(for model: CohereTranscribeModel) async -> CohereTranscribeModelStore {
        await sharedRegistry.store(for: model)
    }

    nonisolated static func defaultDirectory(for model: CohereTranscribeModel) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AirTranslate/Models/CohereTranscribe2", isDirectory: true)
            .appendingPathComponent(model.storageDirectoryName, isDirectory: true)
            .appendingPathComponent(model.revision, isDirectory: true)
    }

    nonisolated static let maxConcurrentDownloads = 3

    private let model: CohereTranscribeModel
    private let directory: URL
    private let files: [EmbeddingGemmaModelFile]
    private let client: any EmbeddingGemmaModelDownloadClient
    private let availableCapacity: @Sendable (URL) throws -> Int64
    private var verifiedFingerprints: [String: VerifiedModelFileFingerprint] = [:]

    init(
        model: CohereTranscribeModel,
        directory: URL? = nil,
        manifest: [EmbeddingGemmaModelFile]? = nil,
        client: any EmbeddingGemmaModelDownloadClient = CohereModelURLSessionClient(),
        availableCapacity: @escaping @Sendable (URL) throws -> Int64 = { location in
            let values = try location.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            if let available = values.volumeAvailableCapacityForImportantUsage { return available }
            let attributes = try FileManager.default.attributesOfFileSystem(forPath: location.path)
            return (attributes[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        }
    ) {
        self.model = model
        self.directory = directory ?? Self.defaultDirectory(for: model)
        self.files = manifest ?? model.manifest
        self.client = client
        self.availableCapacity = availableCapacity
    }

    func installedDirectory() async throws -> URL? {
        do {
            try Task.checkCancellation()
            try validateManifest()
            try Self.rejectSymbolicLinks(in: directory)
            if verifiedFingerprints.isEmpty {
                verifiedFingerprints = VerifiedModelFileFingerprint.loadCache(in: directory)
            }

            var nextFingerprints: [String: VerifiedModelFileFingerprint] = [:]
            var didRehash = false
            for file in files {
                try Task.checkCancellation()
                let url = try Self.fileURL(for: file.relativePath, inside: directory)
                let fingerprint = try Self.verifiedFingerprint(of: url, expectedSize: file.byteCount, sha256: file.sha256)
                if verifiedFingerprints[file.relativePath] != fingerprint {
                    try Self.verify(file, inside: directory)
                    guard try Self.verifiedFingerprint(of: url, expectedSize: file.byteCount, sha256: file.sha256) == fingerprint else {
                        throw CohereModelStoreError.verificationFailed(file.relativePath)
                    }
                    didRehash = true
                }
                nextFingerprints[file.relativePath] = fingerprint
            }
            verifiedFingerprints = nextFingerprints
            if didRehash {
                VerifiedModelFileFingerprint.saveCache(nextFingerprints, in: directory)
            }
            return directory
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            verifiedFingerprints.removeAll()
            return nil
        }
    }

    func install(progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> URL {
        try Task.checkCancellation()
        let key = directory.resolvingSymlinksInPath().path
        guard await CohereModelMutationCoordinator.shared.acquire(key) else {
            throw CohereModelStoreError.operationInProgress
        }
        do {
            let result = try await installExclusively(progress: progress)
            await CohereModelMutationCoordinator.shared.release(key)
            return result
        } catch {
            await CohereModelMutationCoordinator.shared.release(key)
            throw error
        }
    }

    func remove() async throws {
        try Task.checkCancellation()
        let key = directory.resolvingSymlinksInPath().path
        guard await CohereModelMutationCoordinator.shared.acquire(key) else {
            throw CohereModelStoreError.operationInProgress
        }
        do {
            try Task.checkCancellation()
            try validateManifest()
            try Self.rejectSymbolicLinks(in: directory)
            if FileManager.default.fileExists(atPath: directory.path) {
                try FileManager.default.removeItem(at: directory)
            }
            verifiedFingerprints.removeAll()
            await CohereModelMutationCoordinator.shared.release(key)
        } catch {
            await CohereModelMutationCoordinator.shared.release(key)
            throw error
        }
    }

    private func installExclusively(progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        try Task.checkCancellation()
        try validateManifest()
        try Self.rejectSymbolicLinks(in: directory)
        if let installed = try await installedDirectory() {
            progress(1)
            return installed
        }

        let manager = FileManager.default
        let parent = directory.deletingLastPathComponent()
        try manager.createDirectory(at: parent, withIntermediateDirectories: true)
        try Self.rejectSymbolicLinks(in: parent)
        guard try availableCapacity(parent) >= model.minimumFreeDiskBytes else {
            throw CohereModelStoreError.insufficientDiskSpace(model)
        }

        let staging = parent.appendingPathComponent(".cohere-download-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: staging) }

        let total = files.reduce(Int64(0)) { $0 + $1.byteCount }
        let tracker = ModelDownloadProgressTracker(total: total, progress: progress)
        let client = self.client
        let model = self.model
        progress(0)

        var nextFileIndex = 0
        var stagedFingerprints: [String: VerifiedModelFileFingerprint] = [:]
        try await withThrowingTaskGroup(of: (String, VerifiedModelFileFingerprint).self) { group in
            let initialBatch = min(Self.maxConcurrentDownloads, files.count)
            for _ in 0..<initialBatch {
                let file = files[nextFileIndex]
                nextFileIndex += 1
                group.addTask {
                    try Task.checkCancellation()
                    let destination = try Self.fileURL(for: file.relativePath, inside: staging)
                    try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let request = try Self.downloadRequest(for: file.relativePath, model: model)
                    try await client.download(request, to: destination, expectedByteCount: file.byteCount) { received in
                        tracker.update(file: file.relativePath, received: received, expected: file.byteCount)
                    }
                    try Task.checkCancellation()
                    try Self.verify(file, inside: staging)
                    tracker.update(file: file.relativePath, received: file.byteCount, expected: file.byteCount)
                    let fp = try Self.verifiedFingerprint(of: destination, expectedSize: file.byteCount, sha256: file.sha256)
                    return (file.relativePath, fp)
                }
            }
            while let (relativePath, fp) = try await group.next() {
                stagedFingerprints[relativePath] = fp
                if nextFileIndex < files.count {
                    let file = files[nextFileIndex]
                    nextFileIndex += 1
                    group.addTask {
                        try Task.checkCancellation()
                        let destination = try Self.fileURL(for: file.relativePath, inside: staging)
                        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                        let request = try Self.downloadRequest(for: file.relativePath, model: model)
                        try await client.download(request, to: destination, expectedByteCount: file.byteCount) { received in
                            tracker.update(file: file.relativePath, received: received, expected: file.byteCount)
                        }
                        try Task.checkCancellation()
                        try Self.verify(file, inside: staging)
                        tracker.update(file: file.relativePath, received: file.byteCount, expected: file.byteCount)
                        let fp = try Self.verifiedFingerprint(of: destination, expectedSize: file.byteCount, sha256: file.sha256)
                        return (file.relativePath, fp)
                    }
                }
            }
        }

        try Task.checkCancellation()
        try Self.rejectSymbolicLinks(in: directory)

        let backup = parent.appendingPathComponent(".cohere-previous-\(UUID().uuidString)", isDirectory: true)
        let hadPrevious = manager.fileExists(atPath: directory.path)
        if hadPrevious { try manager.moveItem(at: directory, to: backup) }
        do {
            try manager.moveItem(at: staging, to: directory)
        } catch {
            if hadPrevious { try? manager.moveItem(at: backup, to: directory) }
            throw error
        }
        if hadPrevious { try? manager.removeItem(at: backup) }

        verifiedFingerprints = stagedFingerprints
        VerifiedModelFileFingerprint.saveCache(stagedFingerprints, in: directory)
        progress(1)
        return directory
    }

    private func validateManifest() throws {
        guard directory.isFileURL, !directory.path.isEmpty, directory.path != "/",
              !files.isEmpty, Set(files.map(\.relativePath)).count == files.count else {
            throw CohereModelStoreError.invalidManifest
        }
        for file in files {
            _ = try Self.fileURL(for: file.relativePath, inside: directory)
            guard file.byteCount > 0, file.sha256.count == 64,
                  file.sha256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else {
                throw CohereModelStoreError.invalidManifest
            }
        }
    }

    nonisolated static func fileURL(for relativePath: String, inside root: URL) throws -> URL {
        let components = relativePath.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty, components.allSatisfy({ component in
            !component.isEmpty && component != "." && component != ".." && component.utf8.allSatisfy {
                (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
                    || $0 == 45 || $0 == 46 || $0 == 95
            }
        }) else {
            throw CohereModelStoreError.invalidPath
        }
        return components.reduce(root) { $0.appendingPathComponent(String($1)) }
    }

    nonisolated static func downloadRequest(for relativePath: String, model: CohereTranscribeModel) throws -> URLRequest {
        let base = URL(string: "https://huggingface.co/\(model.repository)/resolve/\(model.revision)")!
        var request = URLRequest(url: try fileURL(for: relativePath, inside: base))
        request.httpMethod = "GET"
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    nonisolated static func isAllowedRedirectURL(_ url: URL?) -> Bool {
        guard let url, let host = url.host?.lowercased(), url.scheme == "https",
              url.user == nil, url.password == nil else {
            return false
        }
        return host == "huggingface.co" || host.hasSuffix(".huggingface.co")
            || host == "hf.co" || host.hasSuffix(".hf.co")
    }

    private struct FileFingerprint: Equatable {
        let size: Int64
        let modificationDate: Date
        let inode: UInt64
        let device: UInt64
    }

    nonisolated private static func rejectSymbolicLinks(in url: URL) throws {
        let components = url.path.split(separator: "/", omittingEmptySubsequences: true)
        guard url.isFileURL, url.path.hasPrefix("/"),
              components.allSatisfy({ $0 != "." && $0 != ".." }) else {
            throw CohereModelStoreError.invalidPath
        }
        var current = ""
        for component in components {
            current += "/" + component
            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: current)
                guard attributes[.type] as? FileAttributeType != .typeSymbolicLink else {
                    throw CohereModelStoreError.invalidPath
                }
            } catch let error as NSError where error.domain == NSCocoaErrorDomain && [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) {
                // 아직 없는 설치 디렉터리도 기존 상위 경로는 끝까지 확인한다.
            }
        }
    }

    nonisolated private static func verifiedFingerprint(of url: URL, expectedSize: Int64, sha256: String) throws -> VerifiedModelFileFingerprint {
        let fp = try fingerprint(of: url, expectedSize: expectedSize)
        return VerifiedModelFileFingerprint(
            sha256: sha256,
            size: fp.size,
            modificationTime: fp.modificationDate.timeIntervalSince1970,
            inode: fp.inode,
            device: fp.device
        )
    }

    nonisolated private static func fingerprint(of url: URL, expectedSize: Int64) throws -> FileFingerprint {
        try rejectSymbolicLinks(in: url)
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        guard attributes[.type] as? FileAttributeType == .typeRegular,
              let size = (attributes[.size] as? NSNumber)?.int64Value, size == expectedSize,
              let date = attributes[.modificationDate] as? Date,
              let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value,
              let device = (attributes[.systemNumber] as? NSNumber)?.uint64Value else {
            throw CohereModelStoreError.verificationFailed(url.lastPathComponent)
        }
        return FileFingerprint(size: size, modificationDate: date, inode: inode, device: device)
    }

    nonisolated private static func verify(_ file: EmbeddingGemmaModelFile, inside directory: URL) throws {
        let url = try fileURL(for: file.relativePath, inside: directory)
        let before = try fingerprint(of: url, expectedSize: file.byteCount)
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
        }
        try Task.checkCancellation()
        let digest = hash.finalize().map { String(format: "%02x", $0) }.joined()
        guard digest == file.sha256, try fingerprint(of: url, expectedSize: file.byteCount) == before else {
            throw CohereModelStoreError.verificationFailed(file.relativePath)
        }
    }
}

enum CohereModelStoreError: Error, Equatable, LocalizedError {
    case invalidManifest
    case invalidPath
    case verificationFailed(String)
    case downloadFailed(Int)
    case invalidResponse
    case operationInProgress
    case insufficientDiskSpace(CohereTranscribeModel)

    var errorDescription: String? {
        switch self {
        case .invalidManifest, .invalidPath:
            return AppText.localized(
                english: "The Cohere model location or file list is invalid.",
                korean: "Cohere 모델 경로나 파일 목록이 올바르지 않습니다.",
                japanese: "Cohere モデルのパスまたはファイル一覧が無効です。",
                chineseSimplified: "Cohere 模型路径或文件列表无效。"
            )
        case .verificationFailed:
            return AppText.localized(
                english: "Cohere model verification failed. Download the model again.",
                korean: "Cohere 모델 무결성 확인에 실패했습니다. 모델을 다시 다운로드해 주세요.",
                japanese: "Cohere モデルの整合性検証に失敗しました。モデルを再ダウンロードしてください。",
                chineseSimplified: "Cohere 模型校验失败。请重新下载模型。"
            )
        case .downloadFailed, .invalidResponse:
            return AppText.localized(
                english: "The Cohere model download failed. Check the connection and try again.",
                korean: "Cohere 모델 다운로드에 실패했습니다. 연결을 확인하고 다시 시도해 주세요.",
                japanese: "Cohere モデルのダウンロードに失敗しました。接続を確認して再試行してください。",
                chineseSimplified: "Cohere 模型下载失败。请检查网络连接并重试。"
            )
        case .operationInProgress:
            return AppText.localized(
                english: "Another Cohere model operation is running.",
                korean: "다른 Cohere 모델 작업이 진행 중입니다.",
                japanese: "別の Cohere モデル操作が実行中です。",
                chineseSimplified: "另一个 Cohere 模型操作正在进行中。"
            )
        case .insufficientDiskSpace(let model):
            let spaceLabel = model == .transcribe2 ? "6 GB" : "1.5 GB"
            return AppText.localized(
                english: "At least \(spaceLabel) of free disk space is required to install \(model.shortTitle).",
                korean: "\(model.shortTitle) 모델을 설치하려면 여유 공간이 \(spaceLabel) 이상 필요합니다.",
                japanese: "\(model.shortTitle) をインストールするには \(spaceLabel) 以上の空き容量が必要です。",
                chineseSimplified: "安装 \(model.shortTitle) 至少需要 \(spaceLabel) 可用磁盘空间。"
            )
        }
    }
}

private actor CohereModelStoreRegistry {
    private var stores: [CohereTranscribeModel: CohereTranscribeModelStore] = [:]

    func store(for model: CohereTranscribeModel) -> CohereTranscribeModelStore {
        if let existing = stores[model] {
            return existing
        }
        let created = CohereTranscribeModelStore(model: model)
        stores[model] = created
        return created
    }
}

private actor CohereModelMutationCoordinator {
    static let shared = CohereModelMutationCoordinator()
    private var activePaths: Set<String> = []
    func acquire(_ path: String) -> Bool { activePaths.insert(path).inserted }
    func release(_ path: String) { activePaths.remove(path) }
}

struct CohereModelURLSessionClient: EmbeddingGemmaModelDownloadClient {
    func download(
        _ request: URLRequest,
        to destination: URL,
        expectedByteCount: Int64,
        progress: @escaping @Sendable (Int64) -> Void
    ) async throws {
        let operation = CohereModelDownloadOperation(
            destination: destination,
            expectedByteCount: expectedByteCount,
            progress: progress
        )
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            try await operation.run(request)
        } onCancel: {
            operation.cancel()
        }
    }
}

private final class CohereModelDownloadOperation: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private let destination: URL
    private let expectedByteCount: Int64
    private let progress: @Sendable (Int64) -> Void
    private var continuation: CheckedContinuation<Void, any Error>?
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var isCancelled = false
    private var terminalError: Error?
    private var lastProgressUptime: TimeInterval = 0

    init(destination: URL, expectedByteCount: Int64, progress: @escaping @Sendable (Int64) -> Void) {
        self.destination = destination
        self.expectedByteCount = expectedByteCount
        self.progress = progress
    }

    func run(_ request: URLRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let download: URLSessionDownloadTask? = lock.withLock {
                guard !isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return nil
                }
                self.continuation = continuation
                let configuration = URLSessionConfiguration.ephemeral
                configuration.urlCache = nil
                configuration.urlCredentialStorage = nil
                configuration.httpCookieStorage = nil
                configuration.httpShouldSetCookies = false
                configuration.timeoutIntervalForRequest = 60
                configuration.timeoutIntervalForResource = 3_600
                let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
                self.session = session
                let download = session.downloadTask(with: request)
                self.task = download
                return download
            }
            download?.resume()
        }
    }

    func cancel() {
        let download = lock.withLock {
            isCancelled = true
            return task
        }
        download?.cancel()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(CohereTranscribeModelStore.isAllowedRedirectURL(request.url) ? request : nil)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard !lock.withLock({ isCancelled }) else { return }
        guard totalBytesWritten <= expectedByteCount else {
            lock.withLock { terminalError = CohereModelStoreError.verificationFailed(destination.lastPathComponent) }
            downloadTask.cancel()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastProgressUptime >= 0.1 || totalBytesWritten == expectedByteCount {
            lastProgressUptime = now
            progress(totalBytesWritten)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        do {
            if lock.withLock({ isCancelled }) { throw CancellationError() }
            guard let response = downloadTask.response as? HTTPURLResponse else {
                throw CohereModelStoreError.invalidResponse
            }
            guard response.statusCode == 200 else {
                throw CohereModelStoreError.downloadFailed(response.statusCode)
            }
            let size = try location.resourceValues(forKeys: [.fileSizeKey]).fileSize
            guard Int64(size ?? -1) == expectedByteCount else {
                throw CohereModelStoreError.verificationFailed(destination.lastPathComponent)
            }
            try FileManager.default.moveItem(at: location, to: destination)
        } catch {
            lock.withLock { terminalError = error }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let result: (CheckedContinuation<Void, any Error>?, Error?) = lock.withLock {
            let continuation = self.continuation
            self.continuation = nil
            self.task = nil
            self.session = nil
            return (continuation, isCancelled ? CancellationError() : (terminalError ?? error))
        }
        session.finishTasksAndInvalidate()
        if let error = result.1 { result.0?.resume(throwing: error) }
        else { result.0?.resume() }
    }
}
