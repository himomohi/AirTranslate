import Foundation

// 공식 요금 확인 근거와 과금 조건은 docs/processing-mode-pricing.md에 기록한다.
struct ProcessingModeInfo {
    static let pricingCheckedOn = "2026-12-24"

    let modelID: String
    let summary: String
    let price: String

    var tooltip: String { "\(summary)\n\(price)" }

    static var pricingNote: String {
        AppText.localized(
            english: "USD · audio duration / tokens · checked \(pricingCheckedOn)",
            korean: "USD · 오디오 길이·토큰 기준 · \(pricingCheckedOn)",
            japanese: "USD · 音声時間・トークン基準 · \(pricingCheckedOn)",
            chineseSimplified: "USD · 按音频时长或令牌计费 · \(pricingCheckedOn)"
        )
    }

    static func information(
        for engine: ProcessingEngine,
        hyMTModel: HyMTLocalModel = .hyMT2_1_8B,
        cohereModel: CohereTranscribeModel = .transcribe2Nano,
        openAIOutputMode: LiveOutputMode = .translation,
        openAITranscriptionModel: OpenAIRealtimeTranscriptionModel = .gptLiveTranscribe,
        geminiModel: GeminiTranslationModel = .gemini4LiveTranslate,
        nariModel: NariTranscriptionModel = .qwen3ASRFast,
        qwenModel: QwenTranslationModel = .liveTranslateFlashRealtime,
        sonioxModel: SonioxTranslationModel = .sttRTV6,
        mistralModel: MistralTranscriptionModel = .voxtralMiniRealtime31,
        azureModel: AzureTranscriptionModel = .transcribe2
    ) -> Self {
        switch engine {
        case .hyMT:
            let modelID = hyMTModel.modelFileName.replacingOccurrences(of: ".gguf", with: "")
            return Self(modelID: modelID, summary: HyMTCopy.detail(for: hyMTModel), price: HyMTCopy.price)
        case .cohere:
            return Self(modelID: cohereModel.rawValue, summary: CohereCopy.modeSummary(for: cohereModel), price: CohereCopy.price)
        case .qwen:
            return Self(modelID: qwenModel.rawValue, summary: QwenCopy.detail(for: qwenModel), price: QwenCopy.price(for: qwenModel))
        case .soniox:
            let active = sonioxModel.isEnabled ? sonioxModel : .sttRTV6
            return Self(
                modelID: active.rawValue,
                summary: copy(
                    "Soniox stt-rt-v6 · live transcription & one-way translation",
                    "Soniox stt-rt-v6 · 실시간 전사 및 단방향 번역",
                    "Soniox stt-rt-v6 · リアルタイム文字起こし・一方向翻訳",
                    "Soniox stt-rt-v6 · 实时转写与单向翻译"
                ),
                price: copy(
                    "Token-based · ~US$0.12/hr STT",
                    "토큰 기준 · 전사 약 US$0.12/시간",
                    "トークン基準 · 文字起こし約US$0.12/時間",
                    "按令牌计费 · 转写约 US$0.12/小时"
                )
            )
        case .mistral:
            let active = mistralModel.isEnabled ? mistralModel : .voxtralMiniRealtime31
            return Self(
                modelID: active.rawValue,
                summary: copy(
                    "Voxtral Mini 3.1 Preview · 46 languages streaming STT",
                    "Voxtral Mini 3.1 미리 보기 · 46개 언어 실시간 전사",
                    "Voxtral Mini 3.1 プレビュー · 46言語ストリーミング文字起こし",
                    "Voxtral Mini 3.1 预览 · 46 种语言流式转写"
                ),
                price: perMinute("0.008")
            )
        case .apple:
            return Self(modelID: "apple-system",
                 summary: copy("On-device transcription & translation", "기기 내 음성 전사·번역", "デバイス内で文字起こし・翻訳", "设备端语音转写与翻译"),
                 price: copy("Free · no API usage fee", "무료 · API 사용료 없음", "無料 · API利用料なし", "免费 · 无 API 使用费"))
        case .openAI:
            if openAIOutputMode == .transcription {
                let model = openAITranscriptionModel.isSelectable ? openAITranscriptionModel : .gptLiveTranscribe
                let modelID = model.rawValue
                return Self(modelID: modelID,
                     summary: copy("Source captions · \(modelID)", "원문 전사 · \(modelID)", "原文字幕 · \(modelID)", "原文转写 · \(modelID)"),
                     price: perMinute(model.ratePerMinute))
            } else {
                let modelID = OpenAIRealtimeTranslationModel.gptRealtimeTranslate.rawValue
                return Self(modelID: modelID,
                     summary: copy("Speech translation · \(modelID)", "음성 번역 · \(modelID)", "音声翻訳 · \(modelID)", "语音翻译 · \(modelID)"),
                     price: perMinute("0.034"))
            }
        case .gemini:
            if geminiModel.isTranscription {
                return Self(modelID: GeminiTranslationModel.geminiTranscribeLive1.rawValue,
                     summary: copy("Gemini Transcribe Live 1 · live transcription", "Gemini Transcribe Live 1 · 실시간 원문 전사", "Gemini Transcribe Live 1 · リアルタイム文字起こし", "Gemini Transcribe Live 1 · 实时转写"),
                     price: estimatedPerMinute("0.0064"))
            } else {
                return Self(modelID: GeminiTranslationModel.gemini4LiveTranslate.rawValue,
                     summary: copy("Gemini 4 · speech translation", "Gemini 4 · 실시간 음성 번역", "Gemini 4 · リアルタイム音声翻訳", "Gemini 4 · 实时语音翻译"),
                     price: estimatedPerMinute("0.0368"))
            }
        case .meta:
            return Self(modelID: "muse-voice-transcribe-1.0",
                 summary: copy("Live transcription with speaker labels", "화자를 구분하는 실시간 전사", "話者を区別するリアルタイム文字起こし", "区分说话人的实时转写"),
                 price: perHour("0.18"))
        case .azure:
            if azureModel.isStreaming {
                return Self(modelID: azureModel.rawValue,
                     summary: copy("MAI streaming transcription · partial captions", "MAI 스트리밍 전사 · 중간 자막", "MAI ストリーミング文字起こし · 中間字幕", "MAI 流式转写 · 中间字幕"),
                     price: perHour("0.54"))
            }
            if azureModel == .transcribe2_5 {
                return Self(modelID: azureModel.rawValue,
                     summary: copy("MAI-Transcribe-2.5 Preview · 65 languages · 5s chunks", "MAI-Transcribe-2.5 미리 보기 · 65개 언어 · 5초 구간", "MAI-Transcribe-2.5 プレビュー · 65言語 · 5秒単位", "MAI-Transcribe-2.5 预览 · 65 种语言 · 每5秒分段"),
                     price: copy("Usage-based · check Azure Speech pricing", "사용량 기준 · Azure Speech 요금 확인", "従量課金 · Azure Speech 料金を確認", "按量计费 · 请查看 Azure Speech 定价"))
            }
            return Self(modelID: azureModel.rawValue,
                 summary: copy("MAI-Transcribe-2 · 5-second audio chunks", "MAI-Transcribe-2 · 5초 구간 전사", "MAI-Transcribe-2 · 5秒単位の文字起こし", "MAI-Transcribe-2 · 每5秒分段转写"),
                 price: perHour("0.10") + copy(" · promo to 2026-12-31", " · 할인 ~2026-12-31", " · 割引は2026-12-31まで", " · 优惠至2026-12-31"))
        case .nari:
            if nariModel.isLegacyFreeEndpoint {
                return Self(modelID: nariModel.rawValue,
                     summary: copy("Qwen3-ASR · retired free beta", "Qwen3-ASR · 종료된 무료 베타", "Qwen3-ASR · 無料ベータ終了", "Qwen3-ASR · 免费测试已结束"),
                     price: copy("Unavailable · choose a GA model", "사용 불가 · GA 모델 선택 필요", "利用不可 · GAモデルを選択", "不可用 · 请选择 GA 模型"))
            } else if nariModel == .qwen3ASR {
                return Self(modelID: NariTranscriptionModel.qwen3ASR.rawValue,
                     summary: copy("Qwen3-ASR · low-cost live transcription", "Qwen3-ASR · 경제적인 실시간 전사", "Qwen3-ASR · 低コストのリアルタイム文字起こし", "Qwen3-ASR · 低成本实时转写"),
                     price: perHour("0.06"))
            } else {
                return Self(modelID: NariTranscriptionModel.qwen3ASRFast.rawValue,
                     summary: copy("Qwen3-ASR Fast · low-latency transcription", "Qwen3-ASR Fast · 빠른 실시간 전사", "Qwen3-ASR Fast · 低遅延文字起こし", "Qwen3-ASR Fast · 低延迟转写"),
                     price: perHour("0.12"))
            }
        case .grok:
            return Self(modelID: "grok-voice-transcribe-2.0",
                 summary: copy("Grok Voice 2.0 · streaming transcription", "Grok Voice 2.0 · 실시간 음성 전사", "Grok Voice 2.0 · リアルタイム文字起こし", "Grok Voice 2.0 · 实时语音转写"),
                 price: perHour("0.20"))
        }
    }

    private static func perMinute(_ amount: String) -> String {
        copy("US$\(amount)/min", "US$\(amount)/분", "US$\(amount)/分", "US$\(amount)/分钟")
    }

    private static func perHour(_ amount: String) -> String {
        copy("US$\(amount)/hr", "US$\(amount)/시간", "US$\(amount)/時間", "US$\(amount)/小时")
    }

    private static func estimatedPerMinute(_ amount: String) -> String {
        copy("Paid ≈ US$\(amount)/min · token-based", "유료 약 US$\(amount)/분 · 토큰 기준", "有料 約US$\(amount)/分 · トークン基準", "付费约 US$\(amount)/分钟 · 按令牌计费")
    }

    private static func copy(_ english: String, _ korean: String, _ japanese: String, _ chinese: String) -> String {
        AppText.localized(english: english, korean: korean, japanese: japanese, chineseSimplified: chinese)
    }
}

extension ProcessingEngine {
    @MainActor
    func information(in session: TranslationSessionStore) -> ProcessingModeInfo {
        ProcessingModeInfo.information(
            for: self,
            hyMTModel: session.selectedHyMTModel,
            cohereModel: session.cohereTranscribeModel,
            openAIOutputMode: session.openAIOutputMode,
            openAITranscriptionModel: session.preferredOpenAITranscriptionModel,
            geminiModel: session.geminiTranslationModel.isEnabled ? session.geminiTranslationModel : session.preferredGeminiModel,
            nariModel: session.nariTranscriptionModel.isEnabled ? session.nariTranscriptionModel : .qwen3ASRFast,
            qwenModel: session.qwenTranslationModel,
            sonioxModel: session.sonioxTranslationModel,
            mistralModel: session.mistralTranscriptionModel,
            azureModel: session.azureTranscriptionModel
        )
    }
}
