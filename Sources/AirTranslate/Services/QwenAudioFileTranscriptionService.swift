import Foundation

protocol QwenFileTranscriptionHTTPClient: Sendable {
    func send(_ request: URLRequest, maximumBytes: Int) async throws -> (Data, Int)
}

extension QwenFileTranscriptionHTTPClient {
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        try await send(request, maximumBytes: QwenAudioFileTranscriptionService.maximumTranscriptBytes)
    }
}

private final class QwenFileTranscriptionURLSession: QwenFileTranscriptionHTTPClient, @unchecked Sendable {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.httpShouldSetCookies = false
        session = URLSession(configuration: configuration, delegate: QwenFileTranscriptionRejectRedirects(), delegateQueue: nil)
    }

    func send(_ request: URLRequest, maximumBytes: Int) async throws -> (Data, Int) {
        let (bytes, response) = try await session.bytes(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw QwenFileTranscriptionError.invalidResponse
        }
        if response.expectedContentLength > Int64(maximumBytes) {
            throw QwenFileTranscriptionError.transcriptTooLarge
        }
        var data = Data()
        let initialCapacity = response.expectedContentLength > 0
            ? min(Int(response.expectedContentLength), maximumBytes)
            : 4_096
        data.reserveCapacity(initialCapacity)
        for try await byte in bytes {
            if data.count >= maximumBytes {
                throw QwenFileTranscriptionError.transcriptTooLarge
            }
            data.append(byte)
        }
        return (data, response.statusCode)
    }
}

private final class QwenFileTranscriptionRejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        // Do not forward the API-key header to a redirected host.
        completionHandler(nil)
    }
}

enum QwenAudioFileTranscriptionModel: String, CaseIterable, Identifiable, Sendable {
    case audio4ASR = "qwen-audio-4-asr"
    case audio31ASRFlashFiletrans = "qwen-audio-3.1-asr-flash-filetrans"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .audio4ASR:
            AppText.localized(
                english: "Qwen Audio 4 ASR (≤ 5 min, sync)",
                korean: "Qwen Audio 4 ASR (5분 이하, 동기)",
                japanese: "Qwen Audio 4 ASR（5分以下・同期）",
                chineseSimplified: "Qwen Audio 4 ASR（5 分钟内，同步）"
            )
        case .audio31ASRFlashFiletrans:
            AppText.localized(
                english: "Qwen Audio 3.1 Flash Filetrans (≤ 12 hr, async)",
                korean: "Qwen Audio 3.1 Flash Filetrans (12시간 이하, 비동기)",
                japanese: "Qwen Audio 3.1 Flash Filetrans（12時間以下・非同期）",
                chineseSimplified: "Qwen Audio 3.1 Flash Filetrans（12 小时内，异步）"
            )
        }
    }
}

final class QwenAudioFileTranscriptionService: Sendable {
    static let modelID = "qwen-audio-3.1-asr-flash-filetrans"
    static let maximumURLBytes = 2_048
    static let maximumTranscriptBytes = 2 * 1_024 * 1_024
    static let endpoint = URL(string: "https://maas.qwencloudapi.com/api/v1/services/audio/asr/transcription")!
    static let tasksEndpoint = URL(string: "https://maas.qwencloudapi.com/api/v1/tasks")!
    static let syncASREndpoint = URL(string: "https://ap-southeast-1.maas.qwencloudapi.com/api/v1/services/aigc/multimodal-generation/generation")!

    private let keyProvider: @Sendable () throws -> String?
    private let httpClient: any QwenFileTranscriptionHTTPClient
    private let pollInterval: Duration
    private let maximumPollCount: Int

    init(
        keyProvider: @escaping @Sendable () throws -> String? = { try QwenAPIKeyStore.readAPIKey() },
        httpClient: any QwenFileTranscriptionHTTPClient = QwenFileTranscriptionURLSession(),
        pollInterval: Duration = .seconds(5),
        maximumPollCount: Int = 1_440
    ) {
        self.keyProvider = keyProvider
        self.httpClient = httpClient
        self.pollInterval = pollInterval
        self.maximumPollCount = maximumPollCount
    }

    func transcribe(fileURL value: String, model: QwenAudioFileTranscriptionModel = .audio31ASRFlashFiletrans) async throws -> String {
        let fileURL = try Self.publicAudioURL(value)
        let key: String
        do {
            key = try keyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            throw QwenFileTranscriptionError.missingKey
        }
        guard !key.isEmpty, key.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw QwenFileTranscriptionError.missingKey
        }

        if model == .audio4ASR {
            let request = try Self.syncASRRequest(fileURL: fileURL, key: key)
            let (data, status) = try await httpClient.send(request, maximumBytes: Self.maximumTranscriptBytes)
            guard (200..<300).contains(status) else {
                throw QwenFileTranscriptionError.serviceUnavailable
            }
            let result = try Self.syncASRTranscriptText(from: data)
            guard result.utf8.count <= Self.maximumTranscriptBytes else {
                throw QwenFileTranscriptionError.transcriptTooLarge
            }
            return result
        }

        let taskID = try await submit(fileURL: fileURL, key: key)
        for _ in 0..<maximumPollCount {
            try Task.checkCancellation()
            let task = try await fetchTask(taskID: taskID, key: key)
            switch task.status {
            case "PENDING", "RUNNING":
                try await Task.sleep(for: pollInterval)
            case "SUCCEEDED":
                guard !task.resultURLs.isEmpty else { throw QwenFileTranscriptionError.invalidResponse }
                var transcripts: [String] = []
                for resultURL in task.resultURLs {
                    try Task.checkCancellation()
                    let safeURL = try Self.validatedResultURL(resultURL.absoluteString)
                    let (data, status) = try await httpClient.send(
                        URLRequest(url: safeURL),
                        maximumBytes: Self.maximumTranscriptBytes
                    )
                    guard (200..<300).contains(status) else { throw QwenFileTranscriptionError.serviceUnavailable }
                    transcripts.append(try Self.transcriptText(from: data))
                }
                let result = transcripts.filter { !$0.isEmpty }.joined(separator: "\n\n")
                guard !result.isEmpty else { throw QwenFileTranscriptionError.emptyTranscript }
                guard result.utf8.count <= Self.maximumTranscriptBytes else { throw QwenFileTranscriptionError.transcriptTooLarge }
                return result
            case "FAILED":
                throw QwenFileTranscriptionError.transcriptionFailed
            default:
                throw QwenFileTranscriptionError.invalidResponse
            }
        }
        throw QwenFileTranscriptionError.timeout
    }

    static let allowedResultHostSuffixes = [
        ".aliyuncs.com",
        ".qwencloudapi.com",
        ".qwencloud.com",
    ]

    static func validatedResultURL(_ value: String) throws -> URL {
        let url = try publicAudioURL(value)
        guard let host = url.host?.lowercased(),
              allowedResultHostSuffixes.contains(where: { host.hasSuffix($0) && host.count > $0.count }) else {
            throw QwenFileTranscriptionError.invalidResponse
        }
        return url
    }

    static func publicAudioURL(_ value: String) throws -> URL {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= maximumURLBytes,
              let components = URLComponents(string: text),
              components.scheme?.lowercased() == "https",
              components.user == nil, components.password == nil,
              components.port == nil || components.port == 443,
              let host = components.host?.lowercased(), host.contains("."),
              host.range(of: "^[a-z0-9.-]+$", options: .regularExpression) != nil,
              !isIPv4Literal(host),
              host != "localhost", !host.hasSuffix(".localhost"), !host.hasSuffix(".local"),
              !host.hasSuffix(".internal"), !host.hasSuffix(".test"),
              let url = components.url else {
            throw QwenFileTranscriptionError.invalidFileURL
        }
        return url
    }

    private static func isIPv4Literal(_ host: String) -> Bool {
        let parts = host.split(separator: ".")
        return parts.count == 4 && parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
    }

    static func syncASRFormat(for fileURL: URL) -> String {
        let supported: Set<String> = ["wav", "mp3", "opus", "flac", "m4a", "ogg", "aac", "pcm"]
        let ext = fileURL.pathExtension.lowercased()
        return supported.contains(ext) ? ext : "wav"
    }

    static func syncASRRequest(fileURL: URL, key: String, format: String? = nil) throws -> URLRequest {
        guard !key.isEmpty, key.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw QwenFileTranscriptionError.missingKey
        }
        let resolvedFormat = format ?? syncASRFormat(for: fileURL)
        var request = URLRequest(url: syncASREndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("disable", forHTTPHeaderField: "X-DashScope-SSE")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": QwenAudioFileTranscriptionModel.audio4ASR.rawValue,
            "input": [
                "messages": [[
                    "role": "user",
                    "content": [[
                        "type": "input_audio",
                        "input_audio": ["data": fileURL.absoluteString],
                    ]],
                ]],
            ],
            "parameters": ["format": resolvedFormat],
        ], options: [.sortedKeys])
        return request
    }

    static func syncASRTranscriptText(from data: Data) throws -> String {
        guard data.count <= maximumTranscriptBytes,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw QwenFileTranscriptionError.invalidResponse
        }
        if let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return text
        }
        if let sentences = json["sentences"] as? [[String: Any]] {
            let text = sentences.compactMap { ($0["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
            if !text.isEmpty { return text }
        }
        if let sentence = json["sentence"] as? [String: Any],
           let text = (sentence["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return text
        }
        if let output = json["output"] as? [String: Any] {
            if let text = (output["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                return text
            }
            if let choices = output["choices"] as? [[String: Any]],
               let message = choices.first?["message"] as? [String: Any],
               let content = message["content"] as? [[String: Any]] {
                let text = content.compactMap { ($0["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n")
                if !text.isEmpty { return text }
            }
        }
        if json["text"] != nil || json["sentences"] != nil || json["sentence"] != nil {
            throw QwenFileTranscriptionError.emptyTranscript
        }
        throw QwenFileTranscriptionError.invalidResponse
    }

    static func submitRequest(fileURL: URL, key: String) throws -> URLRequest {
        guard !key.isEmpty, key.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw QwenFileTranscriptionError.missingKey
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("enable", forHTTPHeaderField: "X-DashScope-Async")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": modelID,
            "input": ["file_urls": [fileURL.absoluteString]],
            "parameters": ["channel_id": [0]],
        ], options: [.sortedKeys])
        return request
    }

    private func submit(fileURL: URL, key: String) async throws -> String {
        let request = try Self.submitRequest(fileURL: fileURL, key: key)
        let (data, status) = try await httpClient.send(request)
        guard (200..<300).contains(status),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let output = json["output"] as? [String: Any],
              let taskID = output["task_id"] as? String,
              Self.isValidTaskID(taskID) else {
            throw QwenFileTranscriptionError.serviceUnavailable
        }
        return taskID
    }

    private func fetchTask(taskID: String, key: String) async throws -> TaskResult {
        guard Self.isValidTaskID(taskID) else { throw QwenFileTranscriptionError.invalidResponse }
        let url = Self.tasksEndpoint.appendingPathComponent(taskID)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("enable", forHTTPHeaderField: "X-DashScope-Async")
        let (data, status) = try await httpClient.send(request)
        guard (200..<300).contains(status),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let output = json["output"] as? [String: Any],
              let taskStatus = output["task_status"] as? String else {
            throw QwenFileTranscriptionError.serviceUnavailable
        }
        guard taskStatus == "SUCCEEDED" else { return TaskResult(status: taskStatus, resultURLs: []) }
        guard let results = output["results"] as? [[String: Any]], !results.isEmpty else {
            throw QwenFileTranscriptionError.invalidResponse
        }
        let resultURLs = try results.map { result -> URL in
            guard result["subtask_status"] as? String == "SUCCEEDED",
                  let value = result["transcription_url"] as? String else {
                throw QwenFileTranscriptionError.transcriptionFailed
            }
            return try Self.validatedResultURL(value)
        }
        return TaskResult(status: taskStatus, resultURLs: resultURLs)
    }

    private static func isValidTaskID(_ value: String) -> Bool {
        value.range(of: "^[A-Za-z0-9_-]{1,256}$", options: .regularExpression) != nil
    }

    static func transcriptText(from data: Data) throws -> String {
        guard data.count <= maximumTranscriptBytes,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let transcripts = json["transcripts"] as? [[String: Any]], !transcripts.isEmpty else {
            throw QwenFileTranscriptionError.invalidResponse
        }
        let values = transcripts.compactMap { transcript -> String? in
            if let sentences = transcript["sentences"] as? [[String: Any]] {
                let text = sentences.compactMap { $0["text"] as? String }
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { return text }
            }
            return (transcript["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let text = values.filter { !$0.isEmpty }.joined(separator: "\n\n")
        guard !text.isEmpty else { throw QwenFileTranscriptionError.emptyTranscript }
        return text
    }

    private struct TaskResult {
        let status: String
        let resultURLs: [URL]
    }
}

enum QwenFileTranscriptionError: LocalizedError, Equatable, Sendable {
    case invalidFileURL, missingKey, serviceUnavailable, invalidResponse
    case transcriptionFailed, emptyTranscript, transcriptTooLarge, timeout

    var errorDescription: String? {
        switch self {
        case .invalidFileURL: QwenCopy.fileTranscriptionInvalidURL
        case .missingKey: QwenCopy.keyInvalid
        case .serviceUnavailable: QwenCopy.fileTranscriptionUnavailable
        case .invalidResponse: QwenCopy.fileTranscriptionInvalidResponse
        case .transcriptionFailed: QwenCopy.fileTranscriptionFailed
        case .emptyTranscript: QwenCopy.fileTranscriptionEmpty
        case .transcriptTooLarge: QwenCopy.fileTranscriptionTooLarge
        case .timeout: QwenCopy.fileTranscriptionTimeout
        }
    }
}
