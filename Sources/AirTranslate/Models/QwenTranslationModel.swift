import Foundation

enum QwenTranslationModel: String, CaseIterable, Identifiable, Sendable {
    case off
    case liveTranslateFlashRealtime = "qwen3.8-livetranslate-flash-realtime"
    case audio4Live = "qwen-audio-4-live"
    case audio31RealtimePlus = "qwen-audio-3.1-realtime-plus"
    case audio31RealtimeFlash = "qwen-audio-3.1-realtime-flash"
    case audio4ASRStreaming = "qwen-audio-4-asr-streaming"

    static let selectableCases: [QwenTranslationModel] = [
        .liveTranslateFlashRealtime,
        .audio4Live,
        .audio31RealtimePlus,
        .audio31RealtimeFlash,
        .audio4ASRStreaming,
    ]

    var id: String { rawValue }
    var isEnabled: Bool { self != .off }
    var requiresWorkspaceID: Bool { self == .liveTranslateFlashRealtime }
    var usesRealtimeAudioProtocol: Bool {
        self == .audio31RealtimePlus || self == .audio31RealtimeFlash
    }
    var usesLiveProtocol: Bool { self == .audio4Live }
    var usesStreamingASRProtocol: Bool { self == .audio4ASRStreaming }
    var isTranscriptionOnly: Bool { self == .audio4ASRStreaming }
    var isRealtimeTranslation: Bool { isEnabled && !isTranscriptionOnly }

    var title: String {
        switch self {
        case .off: AppText.localized(english: "Off", korean: "끔", japanese: "オフ", chineseSimplified: "关闭")
        case .liveTranslateFlashRealtime: "Qwen3.8 LiveTranslate"
        case .audio4Live: "Qwen Audio 4 Live"
        case .audio31RealtimePlus: "Qwen Audio 3.1 Realtime Plus"
        case .audio31RealtimeFlash: "Qwen Audio 3.1 Realtime Flash"
        case .audio4ASRStreaming: "Qwen Audio 4 ASR Streaming"
        }
    }

    // 워크스페이스는 고정된 싱가포르 서비스 호스트의 단일 DNS 레이블이다.
    static func isValidWorkspaceID(_ value: String) -> Bool {
        value.range(of: "^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$", options: .regularExpression) == value.startIndex..<value.endIndex
    }
}

// delta를 그대로 이어 붙이고, final은 현재 발화만 교체한다.
// 서로 같은 단어가 반복되어도 중복으로 판단해 제거하지 않는다.
struct QwenCaptionTranscript {
    private(set) var completed = ""
    private(set) var partial = ""
    private(set) var isFinal = false
    var text: String { completed + partial }

    mutating func receive(_ value: String, isFinal: Bool) {
        if isFinal {
            let final = value
            completed += final
            if !final.isEmpty && !final.hasSuffix("\n") { completed += "\n" }
            partial = ""
        } else {
            partial += value
        }
        self.isFinal = isFinal
    }
}
