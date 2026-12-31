import Foundation

enum IntelligenceModel: String, CaseIterable, Identifiable {
    case appleSystem = "apple-system"
    case appleOnDevice = "apple-on-device"
    case appleSpeechOnly = "apple-speech-only"

    static var allCases: [IntelligenceModel] {
        [.appleSystem, .appleSpeechOnly]
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleSystem:
            AppText.localized(
                english: "Live Transcription + Translation",
                korean: "실시간 전사 + 번역",
                japanese: "リアルタイム文字起こし + 翻訳",
                chineseSimplified: "实时转写 + 翻译"
            )
        case .appleOnDevice:
            AppText.localized(
                english: "Translation Language Pack",
                korean: "번역 언어팩",
                japanese: "翻訳言語パック",
                chineseSimplified: "翻译语言包"
            )
        case .appleSpeechOnly:
            AppText.localized(
                english: "Transcribe Only",
                korean: "전사만",
                japanese: "文字起こしのみ",
                chineseSimplified: "仅转写"
            )
        }
    }

    var detail: String {
        switch self {
        case .appleSystem:
            AppText.localized(
                english: "Live transcription with SpeechTranscriber, then TranslationSession for the selected language pair.",
                korean: "SpeechTranscriber로 실시간 전사한 뒤 선택한 언어쌍을 TranslationSession으로 번역합니다.",
                japanese: "SpeechTranscriberでリアルタイム文字起こしを行い、選択した言語ペアをTranslationSessionで翻訳します。",
                chineseSimplified: "使用 SpeechTranscriber 实时转写，然后用 TranslationSession 翻译所选语言对。"
            )
        case .appleOnDevice:
            AppText.localized(
                english: "Checks the installed Apple Translation language assets for the selected source and target languages.",
                korean: "선택한 원문/번역 언어쌍의 Apple 번역 언어 자산 설치 상태를 확인합니다.",
                japanese: "選択した原文/翻訳言語ペアのApple翻訳言語アセットのインストール状態を確認します。",
                chineseSimplified: "检查所选原文/译文语言对的 Apple 翻译语言资源安装状态。"
            )
        case .appleSpeechOnly:
            AppText.localized(
                english: "Uses SpeechTranscriber for source-language captions only, without TranslationSession.",
                korean: "TranslationSession 없이 SpeechTranscriber만 사용해 원문 자막을 기록합니다.",
                japanese: "TranslationSessionを使わず、SpeechTranscriberだけで原文字幕を記録します。",
                chineseSimplified: "不使用 TranslationSession，仅用 SpeechTranscriber 记录原文字幕。"
            )
        }
    }

    var checkingDetail: String {
        AppText.localized(
            english: "Checking local assets for \(title)...",
            korean: "\(title) 로컬 자산을 확인하는 중입니다...",
            japanese: "\(title) のローカルアセットを確認中...",
            chineseSimplified: "正在检查 \(title) 的本地资源..."
        )
    }
}

enum OpenAIRealtimeTranscriptionModel: String, CaseIterable, Identifiable {
    case off
    case gptRealtimeWhisper = "gpt-realtime-whisper"
    case gptLiveTranscribe = "gpt-live-transcribe"
    case gptTranscribe = "gpt-transcribe"

    /// Models offered in the UI. `gptRealtimeWhisper` is retained solely for
    /// migrating persisted legacy preferences and translation sidecar requests.
    static let selectableCases: [OpenAIRealtimeTranscriptionModel] = [
        .gptLiveTranscribe,
        .gptTranscribe,
    ]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            AppText.localized(english: "Use Apple Speech", korean: "Apple Speech 사용", japanese: "Apple Speechを使用", chineseSimplified: "使用 Apple Speech")
        case .gptRealtimeWhisper:
            "gpt-realtime-whisper"
        case .gptLiveTranscribe:
            "gpt-live-transcribe"
        case .gptTranscribe:
            "gpt-transcribe"
        }
    }

    var ratePerMinute: String {
        switch self {
        case .off:
            ""
        case .gptRealtimeWhisper, .gptLiveTranscribe:
            "0.017"
        case .gptTranscribe:
            "0.0045"
        }
    }

    var ratePillText: String {
        switch self {
        case .off:
            ""
        case .gptRealtimeWhisper, .gptLiveTranscribe:
            "$0.017/min"
        case .gptTranscribe:
            "$0.0045/min"
        }
    }

    var protocolBadge: String {
        protocolBadge(turnDetectionMode: .semanticVAD)
    }

    func protocolBadge(turnDetectionMode: OpenAITurnDetectionMode) -> String {
        switch self {
        case .off, .gptRealtimeWhisper:
            ""
        case .gptLiveTranscribe:
            AppText.localized(
                english: "Streaming",
                korean: "스트리밍",
                japanese: "ストリーミング",
                chineseSimplified: "流式"
            )
        case .gptTranscribe:
            turnDetectionMode == .serverVAD ? "Server VAD" : "Semantic VAD"
        }
    }

    var isSelectable: Bool {
        self == .gptLiveTranscribe || self == .gptTranscribe
    }

    var isEnabled: Bool {
        self != .off
    }
}

enum OpenAIRealtimeTranslationModel: String, CaseIterable, Identifiable {
    case off
    case gptRealtimeTranslate = "gpt-realtime-translate"
    case gptRealtime21 = "gpt-realtime-2.1"
    case gptRealtime21Mini = "gpt-realtime-2.1-mini"

    static var liveTranslationCases: [OpenAIRealtimeTranslationModel] {
        [.gptRealtimeTranslate]
    }

    static var voiceAgentCases: [OpenAIRealtimeTranslationModel] {
        [.gptRealtime21, .gptRealtime21Mini]
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            AppText.localized(english: "Use Apple Translation", korean: "Apple Translation 사용", japanese: "Apple Translationを使用", chineseSimplified: "使用 Apple Translation")
        case .gptRealtimeTranslate:
            AppText.localized(
                english: "gpt-realtime-translate · translation-only",
                korean: "gpt-realtime-translate · 번역 전용",
                japanese: "gpt-realtime-translate · Live翻訳",
                chineseSimplified: "gpt-realtime-translate · 实时翻译"
            )
        case .gptRealtime21:
            AppText.localized(
                english: "gpt-realtime-2.1 · voice agent",
                korean: "gpt-realtime-2.1 · 보이스 에이전트",
                japanese: "gpt-realtime-2.1 · Voice agent",
                chineseSimplified: "gpt-realtime-2.1 · 语音代理"
            )
        case .gptRealtime21Mini:
            AppText.localized(
                english: "gpt-realtime-2.1-mini · voice agent",
                korean: "gpt-realtime-2.1-mini · 보이스 에이전트",
                japanese: "gpt-realtime-2.1-mini · Voice agent",
                chineseSimplified: "gpt-realtime-2.1-mini · 语音代理"
            )
        }
    }

    var isEnabled: Bool {
        self != .off
    }

    var usesRealtimeAudioTranslation: Bool {
        self == .gptRealtimeTranslate
    }

    var isSupportedLiveTranslationModel: Bool {
        self == .gptRealtimeTranslate
    }

    var apiModelID: String {
        switch self {
        case .off:
            ""
        case .gptRealtimeTranslate, .gptRealtime21, .gptRealtime21Mini:
            rawValue
        }
    }
}

enum GeminiTranslationModel: String, CaseIterable, Identifiable, Sendable {
    case off
    case gemini4LiveTranslate = "gemini-4-live-translate"
    case geminiTranscribeLive1 = "gemini-transcribe-live-1"

    static let legacyTranscribeLiveRawValue = "gemini-3.5-transcribe-live"
    static let legacyLiveTranslateRawValue = "gemini-3.5-live-translate-preview"

    static let selectableCases: [GeminiTranslationModel] = [
        .gemini4LiveTranslate,
        .geminiTranscribeLive1,
    ]

    static let presetVoiceNames: [String] = [
        "Kore",
        "Puck",
        "Charon",
        "Fenrir",
        "Aoede",
        "Leda",
        "Orus",
        "Zephyr",
    ]

    static func fromPersistedRawValue(_ rawValue: String) -> GeminiTranslationModel? {
        if rawValue == legacyLiveTranslateRawValue {
            return .gemini4LiveTranslate
        }
        if rawValue == legacyTranscribeLiveRawValue {
            return .geminiTranscribeLive1
        }
        return GeminiTranslationModel(rawValue: rawValue)
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            AppText.localized(
                english: "Use Apple Translation",
                korean: "Apple Translation 사용",
                japanese: "Apple Translationを使用",
                chineseSimplified: "使用 Apple Translation"
            )
        case .gemini4LiveTranslate:
            "Gemini 4 Live Translate"
        case .geminiTranscribeLive1:
            "Gemini Transcribe Live 1"
        }
    }

    var isEnabled: Bool {
        self != .off
    }

    var isTranslation: Bool {
        self == .gemini4LiveTranslate
    }

    var isTranscription: Bool {
        self == .geminiTranscribeLive1
    }

    var apiModelID: String {
        switch self {
        case .off:
            ""
        case .gemini4LiveTranslate, .geminiTranscribeLive1:
            rawValue
        }
    }
}

enum SpeechSynthesisModel: String, CaseIterable, Identifiable, Sendable {
    case appleSystem = "apple-system"
    case gemini38Flash = "gemini-3.8-flash-tts"
    case gemini38FlashLite = "gemini-3.8-flash-lite-tts"
    case qwenAudio4TTS = "qwen-audio-4-tts"
    case maiVoice21 = "microsoft/mai-voice-2.1"
    case maiVoice21Flash = "microsoft/mai-voice-2.1-flash"

    static let defaultQwenTTSVoiceID = "longanlingxin_v4"
    static let qwenAudio4TTSVoices: [(id: String, name: String)] = [
        ("longanlingxin_v4", "Longan Lingxin (Flagship)"),
        ("longanhuan_v4", "Longan Huan"),
        ("longanlingxi_v4", "Longan Lingxi"),
        ("longanfengyue_v4", "Longan Fengyue"),
        ("xunanchuan_v4", "Xu Nanchuan (Male)"),
        ("tangxiaoning_v4", "Tang Xiaoning"),
    ]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleSystem:
            AppText.localized(
                english: "Apple System Voice",
                korean: "Apple 시스템 음성",
                japanese: "Appleシステム音声",
                chineseSimplified: "Apple 系统语音"
            )
        case .gemini38Flash:
            "Gemini 3.8 Flash TTS"
        case .gemini38FlashLite:
            "Gemini 3.8 Flash-Lite TTS"
        case .qwenAudio4TTS:
            "Qwen Audio 4 TTS"
        case .maiVoice21:
            "MAI-Voice-2.1"
        case .maiVoice21Flash:
            "MAI-Voice-2.1-Flash"
        }
    }

    var isGeminiTTS: Bool {
        self == .gemini38Flash || self == .gemini38FlashLite
    }

    var isQwenTTS: Bool {
        self == .qwenAudio4TTS
    }

    var isMAIVoice: Bool {
        self == .maiVoice21 || self == .maiVoice21Flash
    }

    var apiModelID: String? {
        self == .appleSystem ? nil : rawValue
    }
}

enum MetaTranscriptionModel: String, CaseIterable, Identifiable, Sendable {
    case off
    case museVoiceTranscribe = "muse-voice-transcribe-1.0"

    static let selectableCases: [MetaTranscriptionModel] = [.museVoiceTranscribe]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            AppText.localized(
                english: "Use Apple Speech",
                korean: "Apple Speech 사용",
                japanese: "Apple Speechを使用",
                chineseSimplified: "使用 Apple Speech"
            )
        case .museVoiceTranscribe:
            "Muse Voice Transcribe 1.0"
        }
    }

    var isEnabled: Bool {
        self != .off
    }

    var apiModelID: String {
        isEnabled ? rawValue : ""
    }
}
