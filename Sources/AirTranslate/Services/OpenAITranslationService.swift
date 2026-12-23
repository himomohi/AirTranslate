import Foundation

actor OpenAITranslationService {
    private let endpoint = URL(string: "https://api.openai.com/v1/responses")!

    static let defaultResponsesModelID = "gpt-6-luna"

    private static let maximumRetryAfterDelay: TimeInterval = 10
    private static let retryJitterRange: ClosedRange<TimeInterval> = 0.5...1.5
    private static let streamProgressPublishInterval: Duration = .milliseconds(80)
    private static let maximumErrorBodyBytes = 8_192
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()
    private static let safeErrorCodes: Set<String> = [
        "invalid_api_key",
        "insufficient_quota",
        "rate_limit_exceeded",
        "model_not_found",
        "invalid_request_error",
        "context_length_exceeded",
        "server_error",
        "invalid_value",
        "unknown_parameter"
    ]
    private static let httpDateFormats = [
        "EEE, dd MMM yyyy HH:mm:ss zzz",
        "EEEE, dd-MMM-yy HH:mm:ss zzz",
        "EEE MMM d HH:mm:ss yyyy"
    ]

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        return URLSession(
            configuration: configuration,
            delegate: OpenAITranslationRejectRedirects(),
            delegateQueue: nil
        )
    }()

    private enum StreamAttemptResult {
        case completed(String)
        case fallback(allowRetry: Bool)
        case failed(statusCode: Int, safeCode: String?)
    }

    private final class StreamProgressCoalescer: @unchecked Sendable {
        private let lock = NSLock()
        private let handler: @MainActor @Sendable (String) -> Void
        private var latestText: String?
        private var isScheduled = false
        private var stopped = false

        init(_ handler: @escaping @MainActor @Sendable (String) -> Void) {
            self.handler = handler
        }

        func publish(_ text: String) {
            let shouldSchedule = lock.withLock {
                guard !stopped else { return false }
                latestText = text
                if isScheduled { return false }
                isScheduled = true
                return true
            }
            guard shouldSchedule else { return }
            Task { @MainActor [weak self] in
                self?.drainOnMainActor()
            }
        }

        func stop() {
            lock.withLock {
                stopped = true
                latestText = nil
            }
        }

        @MainActor
        private func drainOnMainActor() {
            while true {
                let next: String? = lock.withLock {
                    guard !stopped, let text = latestText else {
                        isScheduled = false
                        return nil
                    }
                    latestText = nil
                    return text
                }
                guard let next else { return }
                handler(next)
            }
        }
    }

    func translate(
        _ text: String,
        source: LanguageOption,
        target: LanguageOption,
        model selectedModel: OpenAIRealtimeTranslationModel,
        responsesModelID: String = OpenAITranslationService.defaultResponsesModelID,
        progress: (@MainActor @Sendable (String) -> Void)? = nil
    ) async throws -> String {
        guard !text.isEmpty else { return text }
        guard selectedModel.isEnabled else { return text }
        guard let apiKey = try OpenAIAPIKeyStore.readAPIKey(), !apiKey.isEmpty else {
            throw OpenAITranslationError.missingAPIKey
        }

        let resolvedModelID = Self.resolvedResponsesModelID(requested: responsesModelID)
        var allowFallbackRetry = true
        if let progress {
            let streamingRequest = try makeRequest(
                apiKey: apiKey,
                text: text,
                source: source,
                target: target,
                modelID: resolvedModelID,
                streaming: true
            )
            switch try await streamTranslation(streamingRequest, progress: progress) {
            case let .completed(streamedText):
                return streamedText.trimmingCharacters(in: .whitespacesAndNewlines)
            case let .fallback(allowRetry):
                allowFallbackRetry = allowRetry
            case let .failed(statusCode, safeCode):
                throw OpenAITranslationError.requestFailed(
                    statusCode: statusCode,
                    message: safeCode
                )
            }
        }

        let request = try makeRequest(
            apiKey: apiKey,
            text: text,
            source: source,
            target: target,
            modelID: resolvedModelID,
            streaming: false
        )
        let (data, httpResponse) = try await send(request, allowRetry: allowFallbackRetry)
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw OpenAITranslationError.requestFailed(
                statusCode: httpResponse.statusCode,
                message: Self.safeErrorCode(from: data)
            )
        }

        let responseBody = try Self.decoder.decode(OpenAIResponseBody.self, from: data)
        guard let outputText = responseBody.combinedOutputText else {
            throw OpenAITranslationError.emptyOutput
        }
        return outputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func resolvedResponsesModelID(requested: String) -> String {
        let trimmed = requested.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return defaultResponsesModelID }
        let blockedPrefixes = ["gpt-realtime", "gpt-4o", "gpt-4.1", "gpt-5-nano", "gpt-5-mini", "gpt-5-pro"]
        if trimmed == "gpt-5" || blockedPrefixes.contains(where: { trimmed.hasPrefix($0) }) {
            return defaultResponsesModelID
        }
        return trimmed
    }

    static func makeRequestBody(
        modelID: String,
        instructions: String,
        input: String,
        streaming: Bool
    ) throws -> Data {
        let resolvedModelID = resolvedResponsesModelID(requested: modelID)
        let reasoning: OpenAIReasoningConfig? = resolvedModelID == "gpt-6-luna"
            ? OpenAIReasoningConfig(effort: "none")
            : nil
        return try Self.encoder.encode(
            OpenAIResponseRequest(
                model: resolvedModelID,
                instructions: instructions,
                input: input,
                store: false,
                stream: streaming ? true : nil,
                reasoning: reasoning
            )
        )
    }

    static func safeErrorCode(from data: Data) -> String? {
        guard let errorResponse = try? Self.decoder.decode(OpenAIErrorResponse.self, from: data),
              let code = errorResponse.error.code,
              safeErrorCodes.contains(code)
        else {
            return nil
        }
        return code
    }

    private func makeRequest(
        apiKey: String,
        text: String,
        source: LanguageOption,
        target: LanguageOption,
        modelID: String,
        streaming: Bool
    ) throws -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try Self.makeRequestBody(
            modelID: modelID,
            instructions: AppText.openAITranslationInstructions(
                source: source.localizedTitle,
                target: target.localizedTitle
            ),
            input: text,
            streaming: streaming
        )
        return request
    }

    // Returns fallback whenever the streaming attempt cannot produce usable text, so the
    // caller falls back to the non-streaming request (which owns error reporting).
    private func streamTranslation(
        _ request: URLRequest,
        progress: @escaping @MainActor @Sendable (String) -> Void
    ) async throws -> StreamAttemptResult {
        let bytes: URLSession.AsyncBytes
        let response: URLResponse
        do {
            (bytes, response) = try await Self.session.bytes(for: request)
        } catch {
            if error is CancellationError || Task.isCancelled { throw CancellationError() }
            return .fallback(allowRetry: true)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            return .fallback(allowRetry: true)
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            if Self.isRetryableStatusCode(httpResponse.statusCode) {
                let delay = Self.retryDelay(retryAfterHeader: httpResponse.value(forHTTPHeaderField: "Retry-After"))
                try await Task.sleep(for: .seconds(delay))
                return .fallback(allowRetry: false)
            }
            var errorBody = Data()
            errorBody.reserveCapacity(1024)
            do {
                for try await byte in bytes {
                    errorBody.append(byte)
                    if errorBody.count >= Self.maximumErrorBodyBytes {
                        break
                    }
                }
            } catch {
                if error is CancellationError || Task.isCancelled { throw CancellationError() }
            }
            return .failed(
                statusCode: httpResponse.statusCode,
                safeCode: Self.safeErrorCode(from: errorBody)
            )
        }

        var parser = OpenAITranslationStreamParser()
        var lastProgressPublishAt: ContinuousClock.Instant?
        let coalescer = StreamProgressCoalescer(progress)
        defer { coalescer.stop() }

        do {
            for try await line in bytes.lines {
                try Task.checkCancellation()
                guard let partialText = parser.consume(line: line) else {
                    if parser.didEncounterFailureEvent { return .fallback(allowRetry: true) }
                    continue
                }

                let now = ContinuousClock.now
                let trimmedPartialText = partialText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedPartialText.isEmpty,
                      lastProgressPublishAt.map({ now - $0 >= Self.streamProgressPublishInterval }) ?? true
                else { continue }
                lastProgressPublishAt = now
                coalescer.publish(trimmedPartialText)
            }
        } catch {
            if error is CancellationError || Task.isCancelled { throw CancellationError() }
            return .fallback(allowRetry: true)
        }

        guard let finalText = parser.finalText else {
            return .fallback(allowRetry: true)
        }
        return .completed(finalText)
    }

    private func send(_ request: URLRequest, allowRetry: Bool) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await Self.session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenAITranslationError.invalidResponse
        }
        guard allowRetry, Self.isRetryableStatusCode(httpResponse.statusCode) else {
            return (data, httpResponse)
        }

        let delay = Self.retryDelay(retryAfterHeader: httpResponse.value(forHTTPHeaderField: "Retry-After"))
        try await Task.sleep(for: .seconds(delay))

        let (retriedData, retriedResponse) = try await Self.session.data(for: request)
        guard let retriedHTTPResponse = retriedResponse as? HTTPURLResponse else {
            throw OpenAITranslationError.invalidResponse
        }
        return (retriedData, retriedHTTPResponse)
    }

    static func isRetryableStatusCode(_ statusCode: Int) -> Bool {
        statusCode == 429 || (500...599).contains(statusCode)
    }

    static func retryDelay(retryAfterHeader: String?, now: Date = Date()) -> TimeInterval {
        if let retryAfterHeader {
            let trimmed = retryAfterHeader.trimmingCharacters(in: .whitespacesAndNewlines)
            if let seconds = TimeInterval(trimmed), seconds.isFinite, seconds >= 0 {
                return min(seconds, maximumRetryAfterDelay)
            }
            if let date = parseHTTPDate(trimmed) {
                let interval = date.timeIntervalSince(now)
                return max(0, min(interval, maximumRetryAfterDelay))
            }
        }
        return TimeInterval.random(in: retryJitterRange)
    }

    private static func parseHTTPDate(_ value: String) -> Date? {
        guard !value.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in httpDateFormats {
            formatter.dateFormat = format
            if let date = formatter.date(from: value) {
                return date
            }
        }
        return nil
    }
}

private struct OpenAIReasoningConfig: Encodable {
    let effort: String
}

private struct OpenAIResponseRequest: Encodable {
    let model: String
    let instructions: String
    let input: String
    let store: Bool
    let stream: Bool?
    let reasoning: OpenAIReasoningConfig?
}

private struct OpenAIResponseBody: Decodable {
    let outputText: String?
    let output: [OpenAIOutputItem]?

    var combinedOutputText: String? {
        if let outputText, !outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return outputText
        }

        let parts = output?
            .flatMap(\.content)
            .compactMap(\.text)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? []
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: "\n")
    }

    private enum CodingKeys: String, CodingKey {
        case outputText = "output_text"
        case output
    }
}

private struct OpenAIOutputItem: Decodable {
    let content: [OpenAIContentItem]
}

private struct OpenAIContentItem: Decodable {
    let text: String?
}

struct OpenAITranslationStreamParser {
    private(set) var didEncounterFailureEvent = false
    private var accumulatedDeltaText = ""
    private var doneText: String?
    private var completedText: String?
    private static let decoder = JSONDecoder()

    init() {}

    // Returns the accumulated output text whenever the line carried a new text delta.
    mutating func consume(line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        let payload = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
        guard !payload.isEmpty,
              let payloadData = payload.data(using: .utf8),
              let event = try? Self.decoder.decode(OpenAIStreamEvent.self, from: payloadData)
        else { return nil }

        switch event.type {
        case "response.output_text.delta":
            guard let delta = event.delta, !delta.isEmpty else { return nil }
            accumulatedDeltaText += delta
            return accumulatedDeltaText
        case "response.output_text.done":
            doneText = event.text
        case "response.completed":
            completedText = event.response?.combinedOutputText
        case "response.failed", "response.incomplete", "error":
            didEncounterFailureEvent = true
        default:
            break
        }
        return nil
    }

    var finalText: String? {
        guard !didEncounterFailureEvent else { return nil }
        if let completedText, !completedText.isEmpty {
            return completedText
        }
        if let doneText, !doneText.isEmpty {
            return doneText
        }
        let trimmedDeltaText = accumulatedDeltaText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedDeltaText.isEmpty ? nil : accumulatedDeltaText
    }
}

private struct OpenAIStreamEvent: Decodable {
    let type: String
    let delta: String?
    let text: String?
    let response: OpenAIResponseBody?
}

private struct OpenAIErrorResponse: Decodable {
    let error: OpenAIErrorBody
}

private struct OpenAIErrorBody: Decodable {
    let code: String?
}

enum OpenAITranslationError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case emptyOutput
    case requestFailed(statusCode: Int, message: String?)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            AppText.openAIAPIKeyMissing
        case .invalidResponse:
            AppText.openAIInvalidResponse
        case .emptyOutput:
            AppText.openAIEmptyOutput
        case let .requestFailed(statusCode, message):
            AppText.openAIRequestFailed(statusCode: statusCode, message: message)
        }
    }
}

private final class OpenAITranslationRejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
