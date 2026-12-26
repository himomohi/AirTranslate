import Foundation

enum OpenAINoiseReductionMode: String, CaseIterable, Identifiable, Sendable {
    case auto
    case nearField = "near_field"
    case farField = "far_field"
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            OpenAICopy.noiseReductionAuto
        case .nearField:
            OpenAICopy.noiseReductionNearField
        case .farField:
            OpenAICopy.noiseReductionFarField
        case .off:
            OpenAICopy.noiseReductionOff
        }
    }

    /// Automatic mode enables `near_field` only for microphone input and turns
    /// noise reduction off for clean macOS system audio captures.
    func resolvedType(for inputSource: AudioInputSource) -> String? {
        switch self {
        case .auto:
            inputSource == .microphone ? Self.nearField.rawValue : nil
        case .nearField:
            Self.nearField.rawValue
        case .farField:
            Self.farField.rawValue
        case .off:
            nil
        }
    }
}

struct OpenAIRealtimeNoiseReduction: Encodable, Equatable, Sendable {
    let type: String
    let strength: Double?

    init(type: String, strength: Double? = nil) {
        self.type = type
        self.strength = strength.map(OpenAIRealtimeSessionOptions.clampNoiseReductionStrength)
    }
}

enum OpenAITranscriptionDelay: String, CaseIterable, Identifiable, Sendable {
    case minimal
    case low
    case medium
    case high
    case xhigh

    var id: String { rawValue }

    var title: String {
        switch self {
        case .minimal:
            OpenAICopy.delayMinimal
        case .low:
            OpenAICopy.delayLow
        case .medium:
            OpenAICopy.delayMedium
        case .high:
            OpenAICopy.delayHigh
        case .xhigh:
            OpenAICopy.delayXHigh
        }
    }
}

enum OpenAITurnDetectionMode: String, CaseIterable, Identifiable, Sendable {
    case semanticVAD = "semantic_vad"
    case serverVAD = "server_vad"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .semanticVAD:
            OpenAICopy.turnDetectionSemanticVAD
        case .serverVAD:
            OpenAICopy.turnDetectionServerVAD
        }
    }
}

enum OpenAISemanticVADEagerness: String, CaseIterable, Identifiable, Sendable {
    case auto
    case low
    case medium
    case high

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            OpenAICopy.eagernessAuto
        case .low:
            OpenAICopy.eagernessLow
        case .medium:
            OpenAICopy.eagernessMedium
        case .high:
            OpenAICopy.eagernessHigh
        }
    }
}

struct OpenAIKeywordSanitizeOutcome: Equatable, Sendable {
    var accepted: [String] = []
    var rejectedDisallowedCount = 0
    var truncatedCount = 0
    var duplicateCount = 0
    var droppedOverLimitCount = 0

    var hasWarnings: Bool {
        rejectedDisallowedCount > 0
            || truncatedCount > 0
            || duplicateCount > 0
            || droppedOverLimitCount > 0
    }
}

enum OpenAIKeywordSanitizer {
    static let maxCount = 50
    static let maxKeywordLength = 64

    /// Splits comma- or newline-delimited raw input, rejects entries containing
    /// protocol-disallowed characters (`<`, `>`, `\r`, `\n`), trims, caps
    /// length, deduplicates preserving order, and limits total count.
    static func sanitize(_ raw: String) -> [String] {
        let entries = splitRaw(raw)
        return sanitize(entries)
    }

    static func sanitize(_ entries: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(min(entries.count, maxCount))

        for entry in entries {
            guard !containsDisallowedCharacter(entry) else { continue }
            var cleaned = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            if cleaned.count > maxKeywordLength {
                cleaned = String(cleaned.prefix(maxKeywordLength))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !cleaned.isEmpty, seen.insert(cleaned).inserted else { continue }
            result.append(cleaned)
            if result.count >= maxCount {
                break
            }
        }
        return result
    }

    /// Merges raw comma- or newline-delimited keywords onto an existing list and
    /// reports rejected, truncated, duplicate, and over-limit counts.
    static func merge(
        raw: String,
        existing: [String]
    ) -> (keywords: [String], outcome: OpenAIKeywordSanitizeOutcome) {
        merge(entries: splitRaw(raw), existing: existing)
    }

    static func merge(
        entries: [String],
        existing: [String]
    ) -> (keywords: [String], outcome: OpenAIKeywordSanitizeOutcome) {
        var result = sanitize(existing)
        var seen = Set(result)
        var outcome = OpenAIKeywordSanitizeOutcome()

        for entry in entries {
            if containsDisallowedCharacter(entry) {
                outcome.rejectedDisallowedCount += 1
                continue
            }
            var cleaned = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            if cleaned.count > maxKeywordLength {
                cleaned = String(cleaned.prefix(maxKeywordLength))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                outcome.truncatedCount += 1
            }
            guard !cleaned.isEmpty else { continue }
            guard seen.insert(cleaned).inserted else {
                outcome.duplicateCount += 1
                continue
            }
            if result.count >= maxCount {
                outcome.droppedOverLimitCount += 1
                continue
            }
            result.append(cleaned)
            outcome.accepted.append(cleaned)
        }
        return (result, outcome)
    }

    private static func splitRaw(_ raw: String) -> [String] {
        raw
            .split(whereSeparator: { $0 == "," || $0 == "\n" || $0 == "\r" })
            .map(String.init)
    }

    private static func containsDisallowedCharacter(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in
            scalar == "<" || scalar == ">" || scalar == "\r" || scalar == "\n"
        }
    }
}

struct OpenAIRealtimeSessionOptions: Equatable, Sendable {
    static let maxPromptLength = 500

    var noiseReductionMode: OpenAINoiseReductionMode
    var noiseReductionStrength: Double
    var transcriptionDelay: OpenAITranscriptionDelay
    var turnDetectionMode: OpenAITurnDetectionMode
    var semanticVADEagerness: OpenAISemanticVADEagerness
    var prompt: String
    var keywords: [String]
    var autoDetectLanguages: Bool
    var includeTranslationInputTranscript: Bool

    init(
        noiseReductionMode: OpenAINoiseReductionMode = .auto,
        noiseReductionStrength: Double = 1.0,
        transcriptionDelay: OpenAITranscriptionDelay = .low,
        turnDetectionMode: OpenAITurnDetectionMode = .semanticVAD,
        semanticVADEagerness: OpenAISemanticVADEagerness = .auto,
        prompt: String = "",
        keywords: [String] = [],
        autoDetectLanguages: Bool = false,
        includeTranslationInputTranscript: Bool = true
    ) {
        self.noiseReductionMode = noiseReductionMode
        self.noiseReductionStrength = Self.clampNoiseReductionStrength(noiseReductionStrength)
        self.transcriptionDelay = transcriptionDelay
        self.turnDetectionMode = turnDetectionMode
        self.semanticVADEagerness = semanticVADEagerness
        self.prompt = Self.normalizePrompt(prompt)
        self.keywords = OpenAIKeywordSanitizer.sanitize(keywords)
        self.autoDetectLanguages = autoDetectLanguages
        self.includeTranslationInputTranscript = includeTranslationInputTranscript
    }

    var clampedNoiseReductionStrength: Double {
        Self.clampNoiseReductionStrength(noiseReductionStrength)
    }

    var normalizedPrompt: String {
        Self.normalizePrompt(prompt)
    }

    var normalizedKeywords: [String] {
        OpenAIKeywordSanitizer.sanitize(keywords)
    }

    func resolvedNoiseReduction(for inputSource: AudioInputSource) -> OpenAIRealtimeNoiseReduction? {
        guard let type = noiseReductionMode.resolvedType(for: inputSource) else {
            return nil
        }
        return OpenAIRealtimeNoiseReduction(type: type, strength: clampedNoiseReductionStrength)
    }

    static func clampNoiseReductionStrength(_ value: Double) -> Double {
        guard value.isFinite else { return 1.0 }
        return min(1.0, max(0.0, value))
    }

    static func normalizePrompt(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxPromptLength else { return trimmed }
        return String(trimmed.prefix(maxPromptLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum OpenAICopy {
    // MARK: - Noise Reduction

    static let noiseReductionTitle = AppText.localized(
        english: "Noise reduction",
        korean: "노이즈 제거",
        japanese: "ノイズリダクション",
        chineseSimplified: "降噪"
    )
    static let noiseReductionTooltip = AppText.localized(
        english: "Auto uses near-field filtering for microphone input and turns filtering off for Mac system audio.",
        korean: "자동 모드는 마이크 입력에만 근거리 필터를 켜고, Mac 시스템 오디오에서는 끕니다.",
        japanese: "自動モードではマイク入力のみ近距離フィルターを有効にし、Macシステム音声では無効にします。",
        chineseSimplified: "自动模式仅在麦克风输入时启用近场降噪，在 Mac 系统音频下关闭。"
    )
    static let noiseReductionAuto = AppText.localized(
        english: "Auto",
        korean: "자동",
        japanese: "自動",
        chineseSimplified: "自动"
    )
    static let noiseReductionNearField = AppText.localized(
        english: "Near-field (headset / mic)",
        korean: "근거리 (헤드셋 · 마이크)",
        japanese: "近距離（ヘッドセット・マイク）",
        chineseSimplified: "近场（耳机 / 麦克风）"
    )
    static let noiseReductionFarField = AppText.localized(
        english: "Far-field (room / speaker)",
        korean: "원거리 (실내 · 스피커)",
        japanese: "遠距離（室内・スピーカー）",
        chineseSimplified: "远场（房间 / 扬声器）"
    )
    static let noiseReductionOff = AppText.localized(
        english: "Off",
        korean: "끔",
        japanese: "オフ",
        chineseSimplified: "关闭"
    )
    static let noiseReductionStrengthTitle = AppText.localized(
        english: "Noise reduction strength",
        korean: "노이즈 제거 강도",
        japanese: "ノイズリダクション強度",
        chineseSimplified: "降噪强度"
    )

    // MARK: - Transcription Delay

    static let delayTitle = AppText.localized(
        english: "Streaming delay",
        korean: "스트리밍 지연",
        japanese: "ストリーミング遅延",
        chineseSimplified: "流式延迟"
    )
    static let delayTooltip = AppText.localized(
        english: "Controls latency versus accuracy on live transcription sessions (gpt-live-transcribe). Not sent on gpt-transcribe.",
        korean: "실시간 전사(gpt-live-transcribe)의 응답 속도와 정확도 균형을 조정합니다. gpt-transcribe에는 전송되지 않습니다.",
        japanese: "リアルタイム文字起こし（gpt-live-transcribe）の遅延と精度のバランスを調整します。gpt-transcribeでは送信されません。",
        chineseSimplified: "调整实时转写（gpt-live-transcribe）的延迟与准确度平衡。不会发送给 gpt-transcribe。"
    )
    static let delayMinimal = AppText.localized(
        english: "Minimal",
        korean: "최소",
        japanese: "最小",
        chineseSimplified: "最低"
    )
    static let delayLow = AppText.localized(
        english: "Low (default)",
        korean: "낮음 (기본)",
        japanese: "低（デフォルト）",
        chineseSimplified: "低（默认）"
    )
    static let delayMedium = AppText.localized(
        english: "Medium",
        korean: "보통",
        japanese: "中",
        chineseSimplified: "中"
    )
    static let delayHigh = AppText.localized(
        english: "High",
        korean: "높음",
        japanese: "高",
        chineseSimplified: "高"
    )
    static let delayXHigh = AppText.localized(
        english: "Extra high",
        korean: "매우 높음",
        japanese: "最高",
        chineseSimplified: "极高"
    )

    // MARK: - Turn Detection (gpt-transcribe)

    static let turnDetectionTitle = AppText.localized(
        english: "Turn detection",
        korean: "발화 종료 감지",
        japanese: "発話終了検知",
        chineseSimplified: "轮次检测"
    )
    static let turnDetectionTooltip = AppText.localized(
        english: "Applies to gpt-transcribe sessions. Live transcription (gpt-live-transcribe) manages turns without server VAD.",
        korean: "gpt-transcribe 세션에 적용됩니다. 실시간 전사(gpt-live-transcribe)는 서버 VAD 없이 동작합니다.",
        japanese: "gpt-transcribeセッションに適用されます。ライブ文字起こし（gpt-live-transcribe）はサーバーVADなしで動作します。",
        chineseSimplified: "仅适用于 gpt-transcribe 会话。实时转写（gpt-live-transcribe）不使用服务端 VAD。"
    )
    static let turnDetectionSemanticVAD = AppText.localized(
        english: "Semantic VAD (default)",
        korean: "의미 기반 VAD (기본)",
        japanese: "セマンティックVAD（デフォルト）",
        chineseSimplified: "语义 VAD（默认）"
    )
    static let turnDetectionServerVAD = AppText.localized(
        english: "Server VAD (silence timing)",
        korean: "서버 VAD (침묵 기준)",
        japanese: "サーバーVAD（無音時間基準）",
        chineseSimplified: "服务端 VAD（静音时长）"
    )
    static let eagernessTitle = AppText.localized(
        english: "Semantic VAD eagerness",
        korean: "의미 기반 VAD 민감도",
        japanese: "セマンティックVADの応答感度",
        chineseSimplified: "语义 VAD 积极度"
    )
    static let eagernessAuto = AppText.localized(
        english: "Auto",
        korean: "자동",
        japanese: "自動",
        chineseSimplified: "自动"
    )
    static let eagernessLow = AppText.localized(
        english: "Low (patient)",
        korean: "낮음 (여유롭게)",
        japanese: "低（長めに待機）",
        chineseSimplified: "低（更耐心）"
    )
    static let eagernessMedium = AppText.localized(
        english: "Medium",
        korean: "보통",
        japanese: "中",
        chineseSimplified: "中"
    )
    static let eagernessHigh = AppText.localized(
        english: "High (fast cutoff)",
        korean: "높음 (빠른 확정)",
        japanese: "高（早めに確定）",
        chineseSimplified: "高（快速截断）"
    )

    // MARK: - Context Hints & Language Detection

    static let promptTitle = AppText.localized(
        english: "Context prompt",
        korean: "맥락 프롬프트",
        japanese: "コンテキストプロンプト",
        chineseSimplified: "上下文提示词"
    )
    static let promptPlaceholder = AppText.localized(
        english: "Describe the topic or domain (up to 500 characters)",
        korean: "주제나 분야를 입력해 주세요 (최대 500자)",
        japanese: "話題や分野を入力してください（最大500文字）",
        chineseSimplified: "描述主题或领域（最多 500 个字符）"
    )
    static let promptTooltip = AppText.localized(
        english: "Topic guidance for gpt-live-transcribe and gpt-transcribe. Not supported on gpt-realtime-translate or gpt-realtime-whisper.",
        korean: "gpt-live-transcribe와 gpt-transcribe에 주제 맥락을 전달합니다. gpt-realtime-translate와 gpt-realtime-whisper에서는 지원되지 않습니다.",
        japanese: "gpt-live-transcribe と gpt-transcribe に話題の文脈を渡します。gpt-realtime-translate と gpt-realtime-whisper では非対応です。",
        chineseSimplified: "为 gpt-live-transcribe 和 gpt-transcribe 提供主题上下文。不支持 gpt-realtime-translate 和 gpt-realtime-whisper。"
    )
    static let keywordsTitle = AppText.localized(
        english: "Keywords",
        korean: "핵심 용어",
        japanese: "キーワード",
        chineseSimplified: "关键词"
    )
    static let keywordsPlaceholder = AppText.localized(
        english: "Comma- or newline-separated terms (names, acronyms)",
        korean: "쉼표나 줄바꿈으로 구분된 고유명사·약어",
        japanese: "カンマまたは改行で区切った固有名詞・略語",
        chineseSimplified: "用逗号或换行分隔的专有名词或缩写"
    )
    static let keywordsTooltip = AppText.localized(
        english: "Up to 50 literal terms (64 characters each). Entries containing <, >, or line breaks are skipped.",
        korean: "최대 50개(각 64자)까지 입력할 수 있습니다. <, >, 줄바꿈이 포함된 항목은 제외됩니다.",
        japanese: "最大50件（各64文字）。<、>、改行を含む項目は除外されます。",
        chineseSimplified: "最多 50 个词条（每条 64 个字符）。包含 <、> 或换行的词条会被忽略。"
    )
    static func keywordFeedbackMessage(for outcome: OpenAIKeywordSanitizeOutcome) -> String? {
        guard outcome.hasWarnings else { return nil }
        var parts: [String] = []
        if outcome.rejectedDisallowedCount > 0 {
            let count = outcome.rejectedDisallowedCount
            parts.append(AppText.localized(
                english: "\(count) rejected (contains < or >)",
                korean: "\(count)개 제외됨 (< 또는 > 포함)",
                japanese: "\(count)件を除外（< または > を含む）",
                chineseSimplified: "已忽略 \(count) 个（包含 < 或 >）"
            ))
        }
        if outcome.truncatedCount > 0 {
            let count = outcome.truncatedCount
            parts.append(AppText.localized(
                english: "\(count) shortened to \(OpenAIKeywordSanitizer.maxKeywordLength) chars",
                korean: "\(count)개 \(OpenAIKeywordSanitizer.maxKeywordLength)자로 축약됨",
                japanese: "\(count)件を\(OpenAIKeywordSanitizer.maxKeywordLength)文字に短縮",
                chineseSimplified: "\(count) 个已截断至 \(OpenAIKeywordSanitizer.maxKeywordLength) 字符"
            ))
        }
        if outcome.duplicateCount > 0 {
            let count = outcome.duplicateCount
            parts.append(AppText.localized(
                english: "\(count) duplicate skipped",
                korean: "중복 \(count)개 건너뜀",
                japanese: "重複 \(count)件をスキップ",
                chineseSimplified: "已跳过 \(count) 个重复项"
            ))
        }
        if outcome.droppedOverLimitCount > 0 {
            let count = outcome.droppedOverLimitCount
            parts.append(AppText.localized(
                english: "\(count) dropped (\(OpenAIKeywordSanitizer.maxCount)-keyword limit)",
                korean: "\(count)개 제외됨 (최대 \(OpenAIKeywordSanitizer.maxCount)개)",
                japanese: "\(count)件を除外（上限\(OpenAIKeywordSanitizer.maxCount)件）",
                chineseSimplified: "已忽略 \(count) 个（上限 \(OpenAIKeywordSanitizer.maxCount) 个）"
            ))
        }
        return parts.joined(separator: " · ")
    }
    static let autoDetectLanguagesTitle = AppText.localized(
        english: "Auto-detect source language",
        korean: "원문 언어 자동 감지",
        japanese: "話されている言語を自動検出",
        chineseSimplified: "自动检测源语言"
    )
    static let autoDetectLanguagesTooltip = AppText.localized(
        english: "Omits explicit language hints so transcription sessions detect spoken languages automatically.",
        korean: "명시적 언어 힌트를 보내지 않고 전사 세션이 발화 언어를 자동으로 감지하도록 합니다.",
        japanese: "明示的な言語ヒントを省略し、文字起こしセッションで言語を自動検出します。",
        chineseSimplified: "省略显式语言提示，由转写会话自动检测说话语言。"
    )
    static let includeTranslationInputTranscriptTitle = AppText.localized(
        english: "Include source transcript",
        korean: "원문 자막 함께 받기",
        japanese: "原文の文字起こしを含める",
        chineseSimplified: "同时获取原文转写"
    )
    static let includeTranslationInputTranscriptTooltip = AppText.localized(
        english: "Requests gpt-realtime-whisper source captions alongside gpt-realtime-translate output. Input transcription may be billed separately by OpenAI.",
        korean: "gpt-realtime-translate 출력과 함께 gpt-realtime-whisper 원문 자막을 요청합니다. 원문 전사 요금은 OpenAI에서 별도로 청구될 수 있습니다.",
        japanese: "gpt-realtime-translate の出力と併せて gpt-realtime-whisper の原文文字起こしを要求します。入力文字起こしは別途課金される場合があります。",
        chineseSimplified: "在 gpt-realtime-translate 输出之外同时请求 gpt-realtime-whisper 原文转写。输入转写可能由 OpenAI 单独计费。"
    )

    // MARK: - Verified Pricing & Billing Notes (2026-12-24)

    static let realtimeTranslatePricingNote = AppText.localized(
        english: "gpt-realtime-translate is billed at a flat $0.034/min of audio duration. Turning off local playback mutes your speaker only; it does not disable audio output generation or billing.",
        korean: "gpt-realtime-translate는 오디오 길이 기준 분당 $0.034 고정 요금으로 청구됩니다. 앱에서 음성 재생을 꺼도 스피커 출력만 음소거되며, 서버 오디오 생성과 요금 청구는 중단되지 않습니다.",
        japanese: "gpt-realtime-translate は音声時間あたり一律 $0.034/分 で課金されます。アプリ内で音声再生をオフにしてもスピーカー出力をミュートするだけで、サーバー側の音声生成や課金は止まりません。",
        chineseSimplified: "gpt-realtime-translate 按音频时长固定计费 $0.034/分钟。关闭本地播放只会静音扬声器，不会停止服务端音频生成或计费。"
    )
    static let liveTranscribePricingNote = AppText.localized(
        english: "gpt-live-transcribe is billed at $0.017/min of audio.",
        korean: "gpt-live-transcribe는 오디오 분당 $0.017로 청구됩니다.",
        japanese: "gpt-live-transcribe は音声 $0.017/分 で課金されます。",
        chineseSimplified: "gpt-live-transcribe 按音频 $0.017/分钟计费。"
    )
    static let gptTranscribePricingNote = AppText.localized(
        english: "gpt-transcribe is billed at $0.0045/min of audio.",
        korean: "gpt-transcribe는 오디오 분당 $0.0045로 청구됩니다.",
        japanese: "gpt-transcribe は音声 $0.0045/分 で課金されます。",
        chineseSimplified: "gpt-transcribe 按音频 $0.0045/分钟计费。"
    )
    static let responsesLunaPricingNote = AppText.localized(
        english: "Text translation via /v1/responses defaults to gpt-6-luna ($0.10 input / $0.50 output / $0.01 cached per 1M tokens).",
        korean: "/v1/responses 텍스트 번역 기본 모델은 gpt-6-luna입니다 (100만 토큰당 입력 $0.10 / 출력 $0.50 / 캐시 $0.01).",
        japanese: "/v1/responses テキスト翻訳のデフォルトは gpt-6-luna です（100万トークンあたり入力 $0.10 / 出力 $0.50 / キャッシュ $0.01）。",
        chineseSimplified: "/v1/responses 文本翻译默认使用 gpt-6-luna（每百万 token 输入 $0.10 / 输出 $0.50 / 缓存 $0.01）。"
    )
    static let backpressureDropNotice = AppText.localized(
        english: "Audio chunks were dropped briefly due to network congestion.",
        korean: "네트워크 지연으로 일부 오디오 청크가 일시적으로 건너뛰어졌습니다.",
        japanese: "ネットワークの混雑により一部の音声チャンクが一時的に破棄されました。",
        chineseSimplified: "由于网络拥塞，部分音频分片被暂时丢弃。"
    )
}
