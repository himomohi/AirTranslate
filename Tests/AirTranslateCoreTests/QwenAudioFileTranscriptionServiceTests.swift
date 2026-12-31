import Foundation
import Testing
@testable import AirTranslate

@Suite("Qwen Audio file transcription")
struct QwenAudioFileTranscriptionServiceTests {
    @Test func submitUsesOfficialModelAndOnlyPublicFileURL() throws {
        let fileURL = try QwenAudioFileTranscriptionService.publicAudioURL(" https://media.example.org/meeting.wav?sig=abc ")
        let request = try QwenAudioFileTranscriptionService.submitRequest(fileURL: fileURL, key: "test-key")
        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let input = try #require(json["input"] as? [String: Any])

        #expect(request.url == QwenAudioFileTranscriptionService.endpoint)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.value(forHTTPHeaderField: "X-DashScope-Async") == "enable")
        #expect(json["model"] as? String == "qwen-audio-3.1-asr-flash-filetrans")
        #expect(input["file_urls"] as? [String] == ["https://media.example.org/meeting.wav?sig=abc"])
    }

    @Test func rejectsNonPublicOrCredentialBearingURL() {
        for value in [
            "http://media.example.org/audio.wav",
            "https://localhost/audio.wav",
            "https://127.0.0.1/audio.wav",
            "https://speaker.local/audio.wav",
            "https://user:secret@media.example.org/audio.wav",
            "https://media.example.org:8443/audio.wav",
            "not-a-url",
        ] {
            #expect(throws: QwenFileTranscriptionError.invalidFileURL) {
                try QwenAudioFileTranscriptionService.publicAudioURL(value)
            }
        }
    }

    @Test func pollsTaskAndLoadsTranscriptWithoutForwardingAPIKey() async throws {
        let client = QwenAudioFileTranscriptionTestClient()
        let service = QwenAudioFileTranscriptionService(
            keyProvider: { "test-key" },
            httpClient: client,
            pollInterval: .milliseconds(1),
            maximumPollCount: 3
        )

        let transcript = try await service.transcribe(fileURL: "https://media.example.org/meeting.wav")
        #expect(transcript == "Hello world.\nNext line.")
        #expect(await client.didAvoidKeyOnTranscriptFetch)
        #expect(await client.submittedModel == "qwen-audio-3.1-asr-flash-filetrans")
        #expect(await client.pollCount == 2)
        #expect(await client.pollMethod == "POST")
        #expect(await client.pollAsyncHeader == "enable")
    }

    @Test func mapsFailedTaskToSafeError() async throws {
        let client = QwenAudioFileTranscriptionTestClient(taskStatus: "FAILED")
        let service = QwenAudioFileTranscriptionService(
            keyProvider: { "test-key" },
            httpClient: client,
            pollInterval: .milliseconds(1),
            maximumPollCount: 2
        )

        await #expect(throws: QwenFileTranscriptionError.transcriptionFailed) {
            try await service.transcribe(fileURL: "https://media.example.org/meeting.wav")
        }
    }

    @Test func parsesSentenceSegmentsAndTranscriptFallback() throws {
        let sentenceData = try JSONSerialization.data(withJSONObject: [
            "transcripts": [["sentences": [["text": "Hello "], ["text": "world."]]]]
        ])
        let fallbackData = try JSONSerialization.data(withJSONObject: [
            "transcripts": [["text": "Full transcript."]]
        ])

        #expect(try QwenAudioFileTranscriptionService.transcriptText(from: sentenceData) == "Hello\nworld.")
        #expect(try QwenAudioFileTranscriptionService.transcriptText(from: fallbackData) == "Full transcript.")
    }

    @Test func syncAudio4ASRRequestAndResponseParsing() throws {
        let fileURL = try QwenAudioFileTranscriptionService.publicAudioURL("https://media.example.org/clip.mp3")
        let request = try QwenAudioFileTranscriptionService.syncASRRequest(fileURL: fileURL, key: "test-key")
        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(request.url == QwenAudioFileTranscriptionService.syncASREndpoint)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.value(forHTTPHeaderField: "X-DashScope-SSE") == "disable")
        #expect(json["model"] as? String == "qwen-audio-4-asr")
        #expect((json["parameters"] as? [String: String])?["format"] == "mp3")

        let topLevel = try JSONSerialization.data(withJSONObject: ["text": " Sync transcript. "])
        #expect(try QwenAudioFileTranscriptionService.syncASRTranscriptText(from: topLevel) == "Sync transcript.")

        let sentences = try JSONSerialization.data(withJSONObject: [
            "sentences": [["text": "Line 1."], ["text": "Line 2."]]
        ])
        #expect(try QwenAudioFileTranscriptionService.syncASRTranscriptText(from: sentences) == "Line 1.\nLine 2.")

        let empty = try JSONSerialization.data(withJSONObject: ["text": "   "])
        #expect(throws: QwenFileTranscriptionError.emptyTranscript) {
            try QwenAudioFileTranscriptionService.syncASRTranscriptText(from: empty)
        }
    }
}

private actor QwenAudioFileTranscriptionTestClient: QwenFileTranscriptionHTTPClient {
    private let taskStatus: String
    private(set) var pollCount = 0
    private(set) var submittedModel: String?
    private(set) var pollMethod: String?
    private(set) var pollAsyncHeader: String?
    private(set) var didAvoidKeyOnTranscriptFetch = false

    init(taskStatus: String = "SUCCEEDED") {
        self.taskStatus = taskStatus
    }

    func send(_ request: URLRequest, maximumBytes: Int) async throws -> (Data, Int) {
        guard let url = request.url else { return (Data(), 400) }
        if url == QwenAudioFileTranscriptionService.endpoint {
            if let body = request.httpBody,
               let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                submittedModel = json["model"] as? String
            }
            return (try JSONSerialization.data(withJSONObject: ["output": ["task_id": "task-123"]]), 200)
        }
        if url == QwenAudioFileTranscriptionService.tasksEndpoint.appendingPathComponent("task-123") {
            pollCount += 1
            pollMethod = request.httpMethod
            pollAsyncHeader = request.value(forHTTPHeaderField: "X-DashScope-Async")
            let status = taskStatus == "SUCCEEDED" && pollCount == 1 ? "RUNNING" : taskStatus
            var output: [String: Any] = ["task_status": status]
            if status == "SUCCEEDED" {
                output["results"] = [[
                    "subtask_status": "SUCCEEDED",
                    "transcription_url": "https://dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com/transcript.json",
                ]]
            }
            return (try JSONSerialization.data(withJSONObject: ["output": output]), 200)
        }
        if url.host == "dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com" {
            didAvoidKeyOnTranscriptFetch = request.value(forHTTPHeaderField: "Authorization") == nil
            return (try JSONSerialization.data(withJSONObject: [
                "transcripts": [[
                    "sentences": [["text": "Hello world."], ["text": "Next line."]]
                ]]
            ]), 200)
        }
        return (Data(), 404)
    }
}

@Suite("Qwen result URL SSRF validation")
struct QwenResultURLValidationTests {
    @Test
    func allowsTrustedProviderHosts() throws {
        let allowed = [
            "https://dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com/transcript.json",
            "https://results.qwencloudapi.com/v1/file.json",
            "https://cdn.qwencloud.com/out.json",
        ]
        for raw in allowed {
            let url = try QwenAudioFileTranscriptionService.validatedResultURL(raw)
            #expect(url.scheme == "https")
        }
    }

    @Test
    func rejectsUntrustedHostsSchemesPortsAndIPLiterals() {
        let rejected = [
            "http://dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com/transcript.json",
            "https://results.qwencloud.example/transcript.json",
            "https://evil.aliyuncs.com.attacker.com/transcript.json",
            "https://aliyuncs.com/transcript.json",
            "https://127.0.0.1/transcript.json",
            "https://localhost/transcript.json",
            "https://dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com:8443/transcript.json",
            "https://user:pass@dashscope-result-sgp.oss-ap-southeast-1.aliyuncs.com/transcript.json",
        ]
        for raw in rejected {
            #expect(throws: QwenFileTranscriptionError.self) {
                _ = try QwenAudioFileTranscriptionService.validatedResultURL(raw)
            }
        }
    }
}
