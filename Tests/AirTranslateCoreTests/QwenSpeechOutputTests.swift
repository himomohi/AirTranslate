import Foundation
import Testing
@testable import AirTranslate

@Suite("Qwen Audio 4 TTS")
struct QwenSpeechOutputTests {
    @Test func speechModelMetadataAndVoicesMatchOfficialIDs() {
        #expect(SpeechSynthesisModel.qwenAudio4TTS.rawValue == "qwen-audio-4-tts")
        #expect(SpeechSynthesisModel.qwenAudio4TTS.isQwenTTS)
        #expect(!SpeechSynthesisModel.qwenAudio4TTS.isGeminiTTS)
        #expect(!SpeechSynthesisModel.qwenAudio4TTS.isMAIVoice)
        #expect(SpeechSynthesisModel.qwenAudio4TTS.apiModelID == "qwen-audio-4-tts")
        #expect(SpeechSynthesisModel.qwenAudio4TTSVoices.contains { $0.id == "longanlingxin_v4" })
        #expect(SpeechSynthesisModel.qwenAudio4TTSVoices.contains { $0.id == "longanhuan_v4" })
    }

    @Test func makeRequestUsesOfficialEndpointAndKeepsKeyInHeader() throws {
        let request = try QwenSpeechOutput.makeRequest(
            text: "Hello Qwen",
            voice: "longanhuan_v4",
            apiKey: "test-key"
        )
        let url = try #require(request.url)
        #expect(url == QwenSpeechOutput.endpoint)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.value(forHTTPHeaderField: "X-DashScope-SSE") == "enable")
        #expect(!url.absoluteString.contains("test-key"))

        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == "qwen-audio-4-tts")
        let input = try #require(json["input"] as? [String: Any])
        #expect(input["text"] as? String == "Hello Qwen")
        #expect(input["voice"] as? String == "longanhuan_v4")
        #expect(input["format"] as? String == "pcm")
        #expect(input["sample_rate"] as? Int == 24_000)
    }

    @Test func decodeSSEAudioAssemblesPCMChunksIntoWAV() throws {
        let chunk1 = Data([0x01, 0x00, 0x02, 0x00]).base64EncodedString()
        let chunk2 = Data([0x03, 0x00, 0x04, 0x00]).base64EncodedString()
        let sse = """
        event:result
        data:{"output":{"type":"sentence-begin","audio":{"data":""}}}

        event:result
        data:{"output":{"type":"sentence-synthesis","audio":{"data":"\(chunk1)"}}}

        event:result
        data:{"output":{"type":"sentence-synthesis","audio":{"data":"\(chunk2)"}}}

        event:result
        data:{"output":{"finish_reason":"stop","audio":{"data":""}}}
        """
        let wav = try QwenSpeechOutput.decodeSSEAudio(Data(sse.utf8))
        #expect(wav.starts(with: Data("RIFF".utf8)))
        #expect(wav.count == 44 + 8)
        #expect(Data(wav.suffix(8)) == Data([0x01, 0x00, 0x02, 0x00, 0x03, 0x00, 0x04, 0x00]))
    }

    @Test func decodeSSEAudioRejectsEmptyOrMalformedData() {
        #expect(throws: QwenSpeechOutputError.invalidAudio) {
            try QwenSpeechOutput.decodeSSEAudio(Data("data:{\"output\":{\"audio\":{\"data\":\"\"}}}".utf8))
        }
        #expect(throws: QwenSpeechOutputError.invalidAudio) {
            try QwenSpeechOutput.decodeSSEAudio(Data("data:{\"output\":{\"audio\":{\"data\":\"!bad!\"}}}".utf8))
        }
    }
}
