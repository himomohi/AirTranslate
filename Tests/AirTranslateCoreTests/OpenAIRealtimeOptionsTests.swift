import Foundation
import Testing
@testable import AirTranslate

private final class OpenAIOptionsEventRecorder: LiveSpeechTranscriberDelegate {
    private let lock = NSLock()
    private(set) var errors: [Error] = []
    private(set) var recognized: [String] = []
    private(set) var sourceTranscripts: [String] = []
    private(set) var translatedTranscripts: [String] = []

    func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognize text: String,
        language: LanguageOption,
        confidence: Double
    ) {
        lock.withLock { recognized.append(text) }
    }

    func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognizeSourceTranscript text: String,
        confidence: Double
    ) {
        lock.withLock { sourceTranscripts.append(text) }
    }

    func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didTranslate text: String,
        language: LanguageOption,
        confidence: Double
    ) {
        lock.withLock { translatedTranscripts.append(text) }
    }

    func liveSpeechTranscriber(_ transcriber: LiveSpeechTranscriber, didFail error: Error) {
        lock.withLock { errors.append(error) }
    }
}

@Suite
struct OpenAIRealtimeOptionsTests {
    @Test
    func autoNoiseReductionMapsMicToNearFieldAndSystemAudioToNil() {
        let options = OpenAIRealtimeSessionOptions(noiseReductionMode: .auto, noiseReductionStrength: 0.75)

        #expect(options.resolvedNoiseReduction(for: .microphone) == OpenAIRealtimeNoiseReduction(type: "near_field", strength: 0.75))
        #expect(options.resolvedNoiseReduction(for: .systemAudio) == nil)
    }

    @Test
    func noiseReductionClampsStrengthAndHandlesNonFiniteValues() {
        #expect(OpenAIRealtimeSessionOptions(noiseReductionStrength: -2).clampedNoiseReductionStrength == 0)
        #expect(OpenAIRealtimeSessionOptions(noiseReductionStrength: 2).clampedNoiseReductionStrength == 1)
        #expect(OpenAIRealtimeSessionOptions(noiseReductionStrength: .nan).clampedNoiseReductionStrength == 1)
        #expect(OpenAIRealtimeSessionOptions(noiseReductionMode: .farField, noiseReductionStrength: 0.4)
            .resolvedNoiseReduction(for: .systemAudio) == OpenAIRealtimeNoiseReduction(type: "far_field", strength: 0.4))
        #expect(OpenAIRealtimeSessionOptions(noiseReductionMode: .off).resolvedNoiseReduction(for: .microphone) == nil)
    }

    @Test
    func keywordSanitizerFiltersDisallowedCharsDeduplicatesAndCaps() {
        let raw = "OpenAI, SwiftUI\n<script>\nfoo>bar\nOpenAI,  \t ,  " + String(repeating: "a", count: 80)
        let sanitized = OpenAIKeywordSanitizer.sanitize(raw)

        #expect(sanitized.count == 3)
        #expect(sanitized[0] == "OpenAI")
        #expect(sanitized[1] == "SwiftUI")
        #expect(sanitized[2].count == OpenAIKeywordSanitizer.maxKeywordLength)

        let embeddedNewline = OpenAIKeywordSanitizer.sanitize(["valid", "bad\nline", "bad\rline", "valid"])
        #expect(embeddedNewline == ["valid"])

        let oversized = (1...75).map { "term-\($0)" }
        #expect(OpenAIKeywordSanitizer.sanitize(oversized).count == OpenAIKeywordSanitizer.maxCount)
    }

    @Test
    func keywordSanitizerMergeReportsWarningsAndFeedbackMessage() {
        let clean = OpenAIKeywordSanitizer.merge(raw: "Alpha, Beta", existing: [])
        #expect(clean.keywords == ["Alpha", "Beta"])
        #expect(!clean.outcome.hasWarnings)
        #expect(OpenAICopy.keywordFeedbackMessage(for: clean.outcome) == nil)

        let longTerm = String(repeating: "z", count: OpenAIKeywordSanitizer.maxKeywordLength + 12)
        let mixed = OpenAIKeywordSanitizer.merge(
            raw: "Alpha, <bad>, bad>, \(longTerm), Gamma",
            existing: ["Alpha"]
        )
        #expect(mixed.outcome.accepted == [String(longTerm.prefix(OpenAIKeywordSanitizer.maxKeywordLength)), "Gamma"])
        #expect(mixed.outcome.rejectedDisallowedCount == 2)
        #expect(mixed.outcome.truncatedCount == 1)
        #expect(mixed.outcome.duplicateCount == 1)
        #expect(mixed.outcome.droppedOverLimitCount == 0)
        #expect(mixed.outcome.hasWarnings)
        let message = OpenAICopy.keywordFeedbackMessage(for: mixed.outcome)
        #expect(message != nil)
        #expect(message?.isEmpty == false)

        let existingCap = (1...OpenAIKeywordSanitizer.maxCount).map { "existing-\($0)" }
        let overCap = OpenAIKeywordSanitizer.merge(raw: "extra-1, extra-2", existing: existingCap)
        #expect(overCap.keywords.count == OpenAIKeywordSanitizer.maxCount)
        #expect(overCap.outcome.accepted.isEmpty)
        #expect(overCap.outcome.droppedOverLimitCount == 2)
        #expect(OpenAICopy.keywordFeedbackMessage(for: overCap.outcome) != nil)
    }

    @Test @MainActor
    func sessionAddOpenAIKeywordReturnsOutcomeAndSkipsRedundantWrite() throws {
        let name = "OpenAIRealtimeOptionsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }

        let rejected = session.addOpenAIKeyword("<invalid>")
        #expect(rejected.accepted.isEmpty)
        #expect(rejected.rejectedDisallowedCount == 1)
        #expect(session.openAIRealtimeOptions.keywords.isEmpty)

        let added = session.addOpenAIKeyword("AirTranslate")
        #expect(added.accepted == ["AirTranslate"])
        #expect(!added.hasWarnings)
        #expect(session.openAIRealtimeOptions.keywords == ["AirTranslate"])

        let beforeCount = session.settingsPersistCountForTesting
        let dup = session.addOpenAIKeyword("AirTranslate")
        #expect(dup.duplicateCount == 1)
        #expect(session.settingsPersistCountForTesting == beforeCount)
    }

    @Test
    func promptIsTrimmedAndCapped() {
        let padded = "  " + String(repeating: "x", count: 600) + "  "
        let options = OpenAIRealtimeSessionOptions(prompt: padded)
        #expect(options.prompt.count == OpenAIRealtimeSessionOptions.maxPromptLength)
    }

    @Test
    func webSocketURLBuilderUsesURLComponents() throws {
        let transcriptionURL = try OpenAIRealtimeTranscriber.realtimeWebSocketURL(
            outputMode: .transcription,
            modelID: "gpt-live-transcribe"
        )
        #expect(transcriptionURL.absoluteString == "wss://api.openai.com/v1/realtime?intent=transcription")

        let translationURL = try OpenAIRealtimeTranscriber.realtimeWebSocketURL(
            outputMode: .translationOnly,
            modelID: "gpt-realtime-translate"
        )
        #expect(translationURL.absoluteString == "wss://api.openai.com/v1/realtime/translations?model=gpt-realtime-translate")

        let encodedURL = try OpenAIRealtimeTranscriber.realtimeWebSocketURL(
            outputMode: .translationOnly,
            modelID: "model with spaces&x=1"
        )
        let components = try #require(URLComponents(url: encodedURL, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.first(where: { $0.name == "model" })?.value == "model with spaces&x=1")
    }

    @Test
    func translationSessionUpdateEncodesNullWhenDisabled() throws {
        let options = OpenAIRealtimeSessionOptions(
            noiseReductionMode: .auto,
            prompt: "ignored",
            keywords: ["ignored"],
            includeTranslationInputTranscript: false
        )
        let data = try OpenAIRealtimeTranscriber.translationSessionUpdateData(
            language: LanguageOption(id: "fil-PH", title: "Filipino", locale: Locale(identifier: "fil-PH")),
            options: options,
            inputSource: .systemAudio
        )
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let session = try #require(root["session"] as? [String: Any])
        let audio = try #require(session["audio"] as? [String: Any])
        let input = try #require(audio["input"] as? [String: Any])
        let output = try #require(audio["output"] as? [String: Any])

        #expect(Set(session.keys) == Set(["audio"]))
        #expect(Set(input.keys) == Set(["transcription", "noise_reduction"]))
        #expect(input["transcription"] is NSNull)
        #expect(input["noise_reduction"] is NSNull)
        #expect(Set(output.keys) == Set(["language"]))
        #expect(output["language"] as? String == "fil")
    }

    @Test
    func liveTranscribeSendsNullTurnDetectionAndOptionalContext() throws {
        let options = OpenAIRealtimeSessionOptions(
            noiseReductionMode: .auto,
            noiseReductionStrength: 0.6,
            transcriptionDelay: .medium,
            prompt: "Technical keynote",
            keywords: ["AirTranslate", "gpt-6-luna"],
            autoDetectLanguages: true
        )
        let data = try OpenAIRealtimeTranscriber.transcriptionSessionUpdateData(
            language: .korean,
            modelID: "gpt-live-transcribe",
            options: options,
            inputSource: .microphone
        )
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let session = try #require(root["session"] as? [String: Any])
        let audio = try #require(session["audio"] as? [String: Any])
        let input = try #require(audio["input"] as? [String: Any])
        let transcription = try #require(input["transcription"] as? [String: Any])
        let noiseReduction = try #require(input["noise_reduction"] as? [String: Any])

        #expect(input["turn_detection"] is NSNull)
        #expect(transcription["model"] as? String == "gpt-live-transcribe")
        #expect(transcription["delay"] as? String == "medium")
        #expect(transcription["languages"] == nil)
        #expect(transcription["language"] == nil)
        #expect(transcription["prompt"] as? String == "Technical keynote")
        #expect(transcription["keywords"] as? [String] == ["AirTranslate", "gpt-6-luna"])
        #expect(noiseReduction["type"] as? String == "near_field")
        #expect(noiseReduction["strength"] as? Double == 0.6)
    }

    @Test
    func gptTranscribeOmitsDelayAndConfiguresSemanticOrServerVAD() throws {
        let semanticOptions = OpenAIRealtimeSessionOptions(
            noiseReductionMode: .auto,
            transcriptionDelay: .xhigh,
            turnDetectionMode: .semanticVAD,
            semanticVADEagerness: .high,
            prompt: "Board meeting",
            keywords: ["Q4"]
        )
        let semanticData = try OpenAIRealtimeTranscriber.transcriptionSessionUpdateData(
            language: .english,
            modelID: "gpt-transcribe",
            options: semanticOptions,
            inputSource: .systemAudio
        )
        let semanticRoot = try #require(JSONSerialization.jsonObject(with: semanticData) as? [String: Any])
        let semanticInput = try #require(((semanticRoot["session"] as? [String: Any])?["audio"] as? [String: Any])?["input"] as? [String: Any])
        let semanticTranscription = try #require(semanticInput["transcription"] as? [String: Any])
        let semanticVAD = try #require(semanticInput["turn_detection"] as? [String: Any])

        #expect(semanticTranscription["delay"] == nil)
        #expect(semanticTranscription["languages"] as? [String] == ["en"])
        #expect(semanticVAD["type"] as? String == "semantic_vad")
        #expect(semanticVAD["eagerness"] as? String == "high")
        #expect(semanticInput["noise_reduction"] is NSNull)

        let serverOptions = OpenAIRealtimeSessionOptions(turnDetectionMode: .serverVAD)
        let serverData = try OpenAIRealtimeTranscriber.transcriptionSessionUpdateData(
            language: .english,
            modelID: "gpt-transcribe",
            options: serverOptions,
            inputSource: .microphone
        )
        let serverRoot = try #require(JSONSerialization.jsonObject(with: serverData) as? [String: Any])
        let serverInput = try #require(((serverRoot["session"] as? [String: Any])?["audio"] as? [String: Any])?["input"] as? [String: Any])
        let serverVAD = try #require(serverInput["turn_detection"] as? [String: Any])

        #expect(serverVAD["type"] as? String == "server_vad")
        #expect(serverVAD["threshold"] as? Double == 0.42)
        #expect(serverVAD["prefix_padding_ms"] as? Int == 120)
        #expect(serverVAD["silence_duration_ms"] as? Int == 300)
    }

    @Test
    func transcriptionModePreservesSafeErrorDiagnostics() throws {
        let transcriber = OpenAIRealtimeTranscriber()
        let recorder = OpenAIOptionsEventRecorder()
        transcriber.delegate = recorder

        transcriber.handleEventText(
            #"{"type":"error","error":{"code":"rate_limit_exceeded","param":"keywords","message":"secret user token"}}"#
        )
        let message = try #require(recorder.errors.first?.localizedDescription)
        #expect(message.contains("rate_limit_exceeded"))
        #expect(message.contains("keywords"))
        #expect(!message.contains("secret user token"))
    }

    @Test
    func sessionLifecycleEventsAreTrackedWithoutBlocking() {
        let transcriber = OpenAIRealtimeTranscriber()
        #expect(!transcriber.hasServerSessionCreated)
        #expect(!transcriber.hasServerSessionUpdated)
        #expect(!transcriber.hasServerSessionClosed)

        transcriber.handleEventText(#"{"type":"session.created","session":{"id":"sess_123"}}"#)
        transcriber.handleEventText(#"{"type":"session.updated","session":{"id":"sess_123"}}"#)
        transcriber.handleEventText(#"{"type":"session.closed"}"#)

        #expect(transcriber.hasServerSessionCreated)
        #expect(transcriber.hasServerSessionUpdated)
        #expect(transcriber.hasServerSessionClosed)
        #expect(transcriber.currentServerSessionID == "sess_123")
    }

    @Test
    func stopFlushesPendingTranslationThrottlesBeforeReset() {
        let transcriber = OpenAIRealtimeTranscriber()
        let recorder = OpenAIOptionsEventRecorder()
        transcriber.delegate = recorder
        transcriber.setTranslationModeForTesting(language: .korean)

        // First delta publishes immediately; second delta within 50ms is buffered in trailing flush.
        transcriber.handleEventText(#"{"type":"session.input_transcript.delta","delta":"Hello"}"#)
        transcriber.handleEventText(#"{"type":"session.input_transcript.delta","delta":" world"}"#)
        transcriber.handleEventText(#"{"type":"session.output_transcript.delta","delta":"안녕"}"#)
        transcriber.handleEventText(#"{"type":"session.output_transcript.delta","delta":"하세요"}"#)

        transcriber.stop()

        #expect(recorder.sourceTranscripts.last == "Hello world")
        #expect(recorder.translatedTranscripts.last == "안녕하세요")
    }

    @Test
    func audioOutputSoftLimiterIsLinearBelowThresholdAndBoundsPeaks() {
        #expect(OpenAIRealtimeAudioOutput.softLimit(0.5) == 0.5)
        #expect(OpenAIRealtimeAudioOutput.softLimit(-0.85) == -0.85)

        let loudPositive = OpenAIRealtimeAudioOutput.softLimit(1.6)
        let loudNegative = OpenAIRealtimeAudioOutput.softLimit(-1.6)
        #expect(loudPositive > 0.85 && loudPositive < 1.0)
        #expect(loudNegative < -0.85 && loudNegative > -1.0)
        #expect(OpenAIRealtimeAudioOutput.softLimit(.nan) == 0)
    }

    @Test
    func responsesRequestUsesLunaDefaultWithReasoningNoneAndRedirectsDeprecatedModels() throws {
        #expect(OpenAITranslationService.defaultResponsesModelID == "gpt-6-luna")
        #expect(OpenAITranslationService.resolvedResponsesModelID(requested: "gpt-realtime-translate") == "gpt-6-luna")
        #expect(OpenAITranslationService.resolvedResponsesModelID(requested: "gpt-4o-mini") == "gpt-6-luna")
        #expect(OpenAITranslationService.resolvedResponsesModelID(requested: "gpt-5-nano") == "gpt-6-luna")
        #expect(OpenAITranslationService.resolvedResponsesModelID(requested: "gpt-6.1-terra") == "gpt-6.1-terra")

        let data = try OpenAITranslationService.makeRequestBody(
            modelID: "gpt-realtime-translate",
            instructions: "Translate.",
            input: "Hello",
            streaming: false
        )
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(root["model"] as? String == "gpt-6-luna")
        #expect((root["reasoning"] as? [String: Any])?["effort"] as? String == "none")

        let solData = try OpenAITranslationService.makeRequestBody(
            modelID: "gpt-6.2-sol",
            instructions: "Translate.",
            input: "Hello",
            streaming: false
        )
        let solRoot = try #require(JSONSerialization.jsonObject(with: solData) as? [String: Any])
        #expect(solRoot["model"] as? String == "gpt-6.2-sol")
        #expect(solRoot["reasoning"] == nil)
    }

    @Test
    func responsesErrorRedactsRawMessageAndKeepsAllowlistedCode() {
        let sensitive = Data(#"{"error":{"code":"invalid_api_key","message":"Incorrect API key sk-secret123"}}"#.utf8)
        #expect(OpenAITranslationService.safeErrorCode(from: sensitive) == "invalid_api_key")

        let unknown = Data(#"{"error":{"code":"custom_internal_dump","message":"private data"}}"#.utf8)
        #expect(OpenAITranslationService.safeErrorCode(from: unknown) == nil)
    }
}
