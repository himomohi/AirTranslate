import Foundation
import Testing
@testable import AirTranslate

private final class OpenAIRealtimeProxyRecorder: LiveSpeechTranscriberDelegate {
    private(set) var transcriberIDs: [ObjectIdentifier] = []
    private(set) var transcripts: [String] = []

    func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognize text: String,
        language: LanguageOption,
        confidence: Double
    ) {
        transcriberIDs.append(ObjectIdentifier(transcriber))
        transcripts.append(text)
    }

    func liveSpeechTranscriber(_ transcriber: LiveSpeechTranscriber, didFail error: Error) {}
}

@Suite
struct OpenAIRealtimeTranscriberProxyTests {
    @Test
    func completedEventsReuseDelegateProxy() {
        let transcriber = OpenAIRealtimeTranscriber()
        let recorder = OpenAIRealtimeProxyRecorder()
        transcriber.delegate = recorder

        transcriber.handleEventText(
            #"{"type":"conversation.item.input_audio_transcription.completed","transcript":"First"}"#
        )
        transcriber.handleEventText(
            #"{"type":"conversation.item.input_audio_transcription.completed","transcript":"Second"}"#
        )

        #expect(recorder.transcripts == ["First", "Second"])
        #expect(recorder.transcriberIDs.count == 2)
        #expect(Set(recorder.transcriberIDs).count == 1)
    }

    @Test
    func whitespaceOnlyTranscriptsAreIgnored() {
        let transcriber = OpenAIRealtimeTranscriber()
        let recorder = OpenAIRealtimeProxyRecorder()
        transcriber.delegate = recorder

        transcriber.handleEventText(
            #"{"type":"conversation.item.input_audio_transcription.completed","transcript":"   \n\t  "}"#
        )
        let throttle = RealtimeTranscriptPublishThrottle(publishInterval: 0.05)
        throttle.append("   ") { _ in }
        #expect(throttle.takeCompletedText(finalText: "  \t ") == nil)
        #expect(recorder.transcripts.isEmpty)
    }

    @Test
    func backpressureDropCallbackReportsCumulativeCount() {
        final class DropRecorder: @unchecked Sendable {
            private let lock = NSLock()
            private var storage: [Int] = []
            func append(_ count: Int) { lock.withLock { storage.append(count) } }
            var values: [Int] { lock.withLock { storage } }
        }

        let transcriber = OpenAIRealtimeTranscriber()
        let recorder = DropRecorder()
        transcriber.onAudioBackpressureDrop = { count in
            recorder.append(count)
        }

        for _ in 0..<48 {
            #expect(transcriber.reserveAudioSendSlot(audioByteCount: 160))
        }
        #expect(!transcriber.reserveAudioSendSlot(audioByteCount: 160))
        #expect(!transcriber.reserveAudioSendSlot(audioByteCount: 160))
        #expect(recorder.values == [1, 2])
    }
}
