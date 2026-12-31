import Foundation

enum ModelLicenseCategory: String, CaseIterable, Identifiable, Sendable {
    case includedCode
    case optionalLocalModels
    case appleFrameworks
    case cloudAPIProviders

    var id: String { rawValue }

    var title: String {
        switch self {
        case .includedCode:
            AppText.localized(
                english: "App & Included Open-Source Code",
                korean: "앱 및 포함 오픈소스 코드",
                japanese: "アプリ・同梱オープンソースコード",
                chineseSimplified: "应用与随附开源代码"
            )
        case .optionalLocalModels:
            AppText.localized(
                english: "Optional On-Device Models (Downloaded on Request)",
                korean: "선택형 온디바이스 모델 (요청 시 다운로드)",
                japanese: "任意のオンデバイスモデル（リクエスト時ダウンロード）",
                chineseSimplified: "可选端侧模型（按需下载）"
            )
        case .appleFrameworks:
            AppText.localized(
                english: "Apple System Frameworks",
                korean: "Apple 시스템 프레임워크",
                japanese: "Apple システムフレームワーク",
                chineseSimplified: "Apple 系统框架"
            )
        case .cloudAPIProviders:
            AppText.localized(
                english: "Optional Cloud API Providers (BYOK · Proprietary)",
                korean: "선택형 클라우드 API 제공자 (개인 키 · 독점 모델)",
                japanese: "任意のクラウド API プロバイダー（BYOK・独自モデル）",
                chineseSimplified: "可选云端 API 提供商（自带密钥 · 专有模型）"
            )
        }
    }
}

struct ModelLicenseEntry: Identifiable, Sendable {
    let id: String
    let category: ModelLicenseCategory
    let name: String
    let models: String
    let licenseBadge: String
    let summary: String
    let urlString: String
}

enum ModelLicenseCatalog {
    static let githubLicenseURL = URL(string: "https://github.com/himomohi/AirTranslate/blob/master/LICENSE")!
    static let githubNoticeURL = URL(string: "https://github.com/himomohi/AirTranslate/blob/master/NOTICE")!
    static let githubThirdPartyNoticesURL = URL(string: "https://github.com/himomohi/AirTranslate/blob/master/THIRD_PARTY_NOTICES.md")!

    static var sectionTitle: String {
        AppText.localized(
            english: "Licenses & Model Terms",
            korean: "라이선스 및 모델 약관",
            japanese: "ライセンスとモデル規約",
            chineseSimplified: "许可证与模型条款"
        )
    }

    static var overviewText: String {
        AppText.localized(
            english: "AirTranslate source code is Apache-2.0. Cloud model weights are never bundled; optional API engines use your own keys under each provider's terms.",
            korean: "AirTranslate 소스 코드는 Apache-2.0입니다. 클라우드 모델 가중치는 앱에 포함되지 않으며, 선택형 API 엔진은 사용자 개인 키와 각 제공자 약관이 적용됩니다.",
            japanese: "AirTranslate のソースコードは Apache-2.0 です。クラウドモデルの重みは同梱されず、任意の API エンジンはご利用のキーと各プロバイダー規約が適用されます。",
            chineseSimplified: "AirTranslate 源代码采用 Apache-2.0 协议。应用不打包任何云端模型权重；可选 API 引擎使用您自己的密钥并适用各提供商条款。"
        )
    }

    static var viewFullButtonTitle: String {
        AppText.localized(
            english: "View Full Licenses & Model Terms",
            korean: "전체 라이선스·모델 약관 보기",
            japanese: "すべてのライセンス・モデル規約を表示",
            chineseSimplified: "查看完整许可证与模型条款"
        )
    }

    static var openGitHubNoticesTitle: String {
        AppText.localized(
            english: "Open on GitHub (THIRD_PARTY_NOTICES.md)",
            korean: "GitHub에서 열기 (THIRD_PARTY_NOTICES.md)",
            japanese: "GitHub で開く (THIRD_PARTY_NOTICES.md)",
            chineseSimplified: "在 GitHub 打开 (THIRD_PARTY_NOTICES.md)"
        )
    }

    static var closeTitle: String {
        AppText.localized(english: "Done", korean: "닫기", japanese: "閉じる", chineseSimplified: "完成")
    }

    static var maiSummaryLine: String {
        AppText.localized(
            english: "Commercial Azure Speech / Foundry / OpenRouter APIs (not MAI Labs personal playground). Preview models carry no SLA.",
            korean: "상업용 Azure Speech / Foundry / OpenRouter API 사용(개인용 MAI Labs 체험판 아님). Preview 모델은 SLA 미제공.",
            japanese: "商用の Azure Speech / Foundry / OpenRouter API を利用（個人向け MAI Labs 体験版ではありません）。Preview は SLA なし。",
            chineseSimplified: "通过商用 Azure Speech / Foundry / OpenRouter API 调用（非个人用 MAI Labs 体验版）。Preview 无 SLA。"
        )
    }

    static var entries: [ModelLicenseEntry] {
        [
            // Included code
            ModelLicenseEntry(
                id: "airtranslate",
                category: .includedCode,
                name: "AirTranslate",
                models: "Copyright 2026 himomohi",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "AirTranslate application source code and macOS/Windows packaging.",
                    korean: "AirTranslate 앱 소스 코드 및 배포 구성.",
                    japanese: "AirTranslate アプリ本体ソースコード。",
                    chineseSimplified: "AirTranslate 应用源代码。"
                ),
                urlString: "https://github.com/himomohi/AirTranslate/blob/master/LICENSE"
            ),
            ModelLicenseEntry(
                id: "llama-cpp",
                category: .includedCode,
                name: "llama.cpp & ggml (b12317)",
                models: "ggml-org/llama.cpp @ e0949d09",
                licenseBadge: "MIT",
                summary: AppText.localized(
                    english: "On-device Hy-MT2 and Hy-MT3 inference runtime bundled in the app.",
                    korean: "온디바이스 Hy-MT2/Hy-MT3 추론에 사용되는 내장 런타임.",
                    japanese: "オンデバイス Hy-MT2/Hy-MT3 推論用の同梱ランタイム。",
                    chineseSimplified: "内置用于端侧 Hy-MT2/Hy-MT3 推理的运行时。"
                ),
                urlString: "https://github.com/ggml-org/llama.cpp/tree/e0949d09b130707b3fa93d2cff616024231cf939"
            ),
            ModelLicenseEntry(
                id: "fluidaudio",
                category: .includedCode,
                name: "FluidInference / FluidAudio",
                models: "Adapted Core ML pipeline @ 5ce73147",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "Adapted Cohere audio preprocessing and decoding pipeline.",
                    korean: "Cohere 오디오 전처리 및 디코딩 파이프라인 일부 적용.",
                    japanese: "Cohere 音声前処理・デコード処理の一部を適用。",
                    chineseSimplified: "改编自 FluidAudio 的 Cohere 音频预处理与解码流程。"
                ),
                urlString: "https://github.com/FluidInference/FluidAudio/tree/5ce731476a5e815c42635ea79e58bf37642fcb5c"
            ),
            ModelLicenseEntry(
                id: "eg2-transcribe",
                category: .includedCode,
                name: "john-rocky / eg2-transcribe",
                models: "Adapted Core AI pipeline @ e9c1c265",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "Adapted log-Mel feature extraction and Core AI file transcription.",
                    korean: "log-Mel 특징 추출 및 Core AI 파일 전사 파이프라인 일부 적용.",
                    japanese: "log-Mel 特徴抽出および Core AI ファイル文字起こしの一部を適用。",
                    chineseSimplified: "改编的 log-Mel 特征提取与 Core AI 文件转写流程。"
                ),
                urlString: "https://github.com/john-rocky/eg2-transcribe/tree/e9c1c2653ff2ebe81447394b3cf22e407433dbed"
            ),

            // Optional local models
            ModelLicenseEntry(
                id: "hymt",
                category: .optionalLocalModels,
                name: "Tencent Hy-MT2 & Hy-MT3",
                models: "Hy-MT2 1.8B · Hy-MT3 1.8B · Hy-MT3 7B (GGUF Q4_K_M)",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "Downloaded on request from Tencent Hugging Face repositories. License texts are bundled in Contents/Resources/ThirdParty.",
                    korean: "요청 시 Tencent Hugging Face에서 별도 다운로드. 원문 라이선스는 앱 내 ThirdParty 폴더에 포함.",
                    japanese: "リクエスト時に Tencent Hugging Face からダウンロード。ライセンス原文はアプリ内 ThirdParty フォルダに同梱。",
                    chineseSimplified: "按需从 Tencent Hugging Face 下载。许可证原文随应用 ThirdParty 目录提供。"
                ),
                urlString: "https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF"
            ),
            ModelLicenseEntry(
                id: "cohere",
                category: .optionalLocalModels,
                name: "Cohere Transcribe 2.0 (Nano & 2B)",
                models: "FluidInference Core ML conversions",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "Downloaded on request from FluidInference. Derived from Cohere Labs open-weight models.",
                    korean: "요청 시 FluidInference에서 다운로드. Cohere Labs 공개 가중치 기반 변환본.",
                    japanese: "リクエスト時に FluidInference からダウンロード。Cohere Labs 公開重みからの変換モデル。",
                    chineseSimplified: "按需从 FluidInference 下载，基于 Cohere Labs 开源权重转换。"
                ),
                urlString: "https://huggingface.co/CohereLabs/cohere-transcribe-2.0"
            ),
            ModelLicenseEntry(
                id: "koasr",
                category: .optionalLocalModels,
                name: "KoASR Nano 450M (V5.1.3)",
                models: "DictionLabs Core ML · minpeter/koasr-nano-450m",
                licenseBadge: "Apache-2.0",
                summary: AppText.localized(
                    english: "Commercial-safe Korean fine-tune (0% AI Hub / 0% CC-BY-NC data declared by upstream author).",
                    korean: "상업적 이용 가능 한국어 파인튜닝 모델(원작자 기준 AI Hub 0% · CC-BY-NC 0%).",
                    japanese: "商用利用可能な韓国語ファインチューンモデル（AI Hub 0%・CC-BY-NC 0% と作者明記）。",
                    chineseSimplified: "可商用韩语微调模型（上游作者声明不含 AI Hub 及 CC-BY-NC 数据）。"
                ),
                urlString: "https://huggingface.co/minpeter/koasr-nano-450m"
            ),
            ModelLicenseEntry(
                id: "embeddinggemma2",
                category: .optionalLocalModels,
                name: "EmbeddingGemma 2 Transcribe",
                models: "mlboydaisuke/EmbeddingGemma-2-Transcribe-CoreAI",
                licenseBadge: "Apache-2.0 + Policy",
                summary: AppText.localized(
                    english: "Apache-2.0 weights; EmbeddingGemma 2 deployments must comply with Google's Gemma Prohibited Use Policy.",
                    korean: "Apache-2.0 가중치이나 Google의 Gemma Prohibited Use Policy(금지 사용 정책)를 준수해야 합니다.",
                    japanese: "Apache-2.0 重みですが、Google の Gemma Prohibited Use Policy を遵守する必要があります。",
                    chineseSimplified: "权重采用 Apache-2.0，但部署须遵守 Google Gemma 禁止使用政策。"
                ),
                urlString: "https://ai.google.dev/gemma/prohibited_use_policy"
            ),

            // Apple system frameworks
            ModelLicenseEntry(
                id: "apple-frameworks",
                category: .appleFrameworks,
                name: "Apple macOS Frameworks",
                models: "Speech · Translation · Core ML · Core AI · ScreenCaptureKit",
                licenseBadge: "Apple SLA",
                summary: AppText.localized(
                    english: "System-provided frameworks and on-device language packs managed by macOS under Apple's license agreement.",
                    korean: "macOS가 제공하는 시스템 프레임워크와 언어 팩으로 Apple 사용권 계약이 적용됩니다.",
                    japanese: "macOS が提供するシステムフレームワークおよび言語パックであり、Apple の使用許諾契約が適用されます。",
                    chineseSimplified: "由 macOS 提供的系统框架和语言包，适用 Apple 软件许可协议。"
                ),
                urlString: "https://www.apple.com/legal/sla/"
            ),

            // Cloud API providers (BYOK)
            ModelLicenseEntry(
                id: "microsoft-mai",
                category: .cloudAPIProviders,
                name: "Microsoft AI (MAI)",
                models: "MAI-Transcribe-2 · MAI-Transcribe-2.5 · MAI-Transcribe-2-Streaming · MAI-Voice-2.1 · MAI-Voice-2.1-Flash",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Closed-weight commercial cloud APIs via Azure Speech / Microsoft Foundry and OpenRouter — NOT the personal/non-commercial MAI Labs web playground. Public Preview models (2.5, Streaming) have no SLA under Microsoft Azure Preview Terms. Obtain speaker consent before recording or transcribing others.",
                    korean: "비공개 상업용 클라우드 API(Azure Speech / Microsoft Foundry 및 OpenRouter)로 호출하며, 개인용·비상업용 MAI Labs 웹 체험판과 무관합니다. Public Preview 모델(2.5, Streaming)은 Azure Preview 약관상 SLA가 없습니다. 타인 음성 전사 시 사전 동의를 확인해야 합니다.",
                    japanese: "非公開の商用クラウド API（Azure Speech / Microsoft Foundry、OpenRouter）経由で利用し、個人・非商用限定の MAI Labs Web 体験版とは異なります。Public Preview（2.5、Streaming）は SLA 非対象です。他者音声の文字起こしには事前同意が必要です。",
                    chineseSimplified: "通过商用 Azure Speech / Microsoft Foundry 和 OpenRouter 调用的闭源专有云端 API，并非仅限个人非商用的 MAI Labs 网页体验版。Public Preview（2.5、Streaming）按 Azure Preview 条款无 SLA。转写他人语音前须取得同意。"
                ),
                urlString: "https://azure.microsoft.com/support/legal/preview-supplemental-terms/"
            ),
            ModelLicenseEntry(
                id: "openai",
                category: .cloudAPIProviders,
                name: "OpenAI",
                models: "gpt-realtime-translate · gpt-live-transcribe · gpt-transcribe · gpt-6-luna",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your OpenAI API key. No model weights are bundled in AirTranslate.",
                    korean: "사용자 OpenAI API 키로 직접 호출합니다. 모델 가중치는 앱에 포함되지 않습니다.",
                    japanese: "ご利用の OpenAI API キーで直接呼び出します。重みは同梱されません。",
                    chineseSimplified: "使用您的 OpenAI API 密钥直接调用，不随应用打包权重。"
                ),
                urlString: "https://openai.com/policies/terms-of-use/"
            ),
            ModelLicenseEntry(
                id: "gemini",
                category: .cloudAPIProviders,
                name: "Google Gemini",
                models: "gemini-4-live-translate · gemini-transcribe-live-1 · gemini-3.8-flash(-lite)-tts",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your Gemini API key under Google Gemini API Additional Terms.",
                    korean: "사용자 Gemini API 키로 직접 호출하며 Google Gemini API 추가 약관이 적용됩니다.",
                    japanese: "ご利用の Gemini API キーで直接呼び出し、Google Gemini API 追加規約が適用されます。",
                    chineseSimplified: "使用您的 Gemini API 密钥直接调用，适用 Google Gemini API 附加条款。"
                ),
                urlString: "https://ai.google.dev/gemini-api/terms"
            ),
            ModelLicenseEntry(
                id: "meta",
                category: .cloudAPIProviders,
                name: "Meta",
                models: "muse-voice-transcribe-1.0",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your Meta API key under Meta developer API terms.",
                    korean: "사용자 Meta API 키로 직접 호출하며 Meta 개발자 API 약관이 적용됩니다.",
                    japanese: "ご利用の Meta API キーで直接呼び出し、Meta 開発者 API 規約が適用されます。",
                    chineseSimplified: "使用您的 Meta API 密钥直接调用，适用 Meta 开发者 API 条款。"
                ),
                urlString: "https://dev.meta.ai/docs/overview"
            ),
            ModelLicenseEntry(
                id: "nari",
                category: .cloudAPIProviders,
                name: "Nari Labs",
                models: "qwen3-asr-fast · qwen3-asr",
                licenseBadge: "Proprietary API · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your Nari API key under Nari's API terms. Free beta endpoints are retired.",
                    korean: "사용자 Nari API 키로 직접 호출하며 Nari API 약관이 적용됩니다. 무료 베타는 종료되었습니다.",
                    japanese: "ご利用の Nari API キーで直接呼び出します。無料ベータは終了しています。",
                    chineseSimplified: "使用您的 Nari API 密钥直接调用，免费测试版已停用。"
                ),
                urlString: "https://narilabs.com/pricing/"
            ),
            ModelLicenseEntry(
                id: "xai",
                category: .cloudAPIProviders,
                name: "SpaceXAI (xAI)",
                models: "grok-voice-transcribe-2.0",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your xAI API key under xAI Terms of Service.",
                    korean: "사용자 xAI API 키로 직접 호출하며 xAI 서비스 약관이 적용됩니다.",
                    japanese: "ご利用の xAI API キーで直接呼び出し、xAI 利用規約が適用されます。",
                    chineseSimplified: "使用您的 xAI API 密钥直接调用，适用 xAI 服务条款。"
                ),
                urlString: "https://x.ai/legal/terms-of-service"
            ),
            ModelLicenseEntry(
                id: "qwencloud",
                category: .cloudAPIProviders,
                name: "Alibaba Cloud · QwenCloud",
                models: "qwen3.8-livetranslate · qwen-audio-4 (live/asr/tts) · qwen-audio-3.1",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your Singapore region API key under Alibaba Cloud / QwenCloud Model Studio terms.",
                    korean: "사용자 싱가포르 리전 API 키로 직접 호출하며 Alibaba Cloud / QwenCloud Model Studio 약관이 적용됩니다.",
                    japanese: "シンガポールリージョンの API キーで直接呼び出し、Alibaba Cloud / QwenCloud Model Studio 規約が適用されます。",
                    chineseSimplified: "使用新加坡区域 API 密钥直接调用，适用阿里云 / QwenCloud Model Studio 条款。"
                ),
                urlString: "https://docs.qwencloud.com/developer-guides/getting-started/introduction"
            ),
            ModelLicenseEntry(
                id: "soniox",
                category: .cloudAPIProviders,
                name: "Soniox",
                models: "stt-rt-v6",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Accessed directly with your Soniox API key under Soniox terms of service.",
                    korean: "사용자 Soniox API 키로 직접 호출하며 Soniox 서비스 약관이 적용됩니다.",
                    japanese: "ご利用の Soniox API キーで直接呼び出し、Soniox 利用規約が適用されます。",
                    chineseSimplified: "使用您的 Soniox API 密钥直接调用，适用 Soniox 服务条款。"
                ),
                urlString: "https://soniox.com/pricing"
            ),
            ModelLicenseEntry(
                id: "mistral",
                category: .cloudAPIProviders,
                name: "Mistral AI",
                models: "voxtral-mini-transcribe-realtime-3-1 (Public Preview)",
                licenseBadge: "Proprietary · Preview",
                summary: AppText.localized(
                    english: "Accessed directly with your Mistral API key under Mistral AI terms. Public Preview availability applies.",
                    korean: "사용자 Mistral API 키로 직접 호출하며 Mistral AI 약관과 Public Preview 조건이 적용됩니다.",
                    japanese: "ご利用の Mistral API キーで直接呼び出し、Mistral AI 規約および Public Preview 条件が適用されます。",
                    chineseSimplified: "使用您的 Mistral API 密钥直接调用，适用 Mistral AI 条款及 Public Preview 条件。"
                ),
                urlString: "https://mistral.ai/terms/"
            ),
            ModelLicenseEntry(
                id: "typesafe-jev",
                category: .cloudAPIProviders,
                name: "TypeSafe (Jev)",
                models: "/v1/systemone (experimental, off by default)",
                licenseBadge: "Proprietary · BYOK",
                summary: AppText.localized(
                    english: "Experimental opt-in text candidate selector using your TypeSafe API key under TypeSafe terms.",
                    korean: "기본 꺼짐 상태의 실험적 전사 후보 선택 기능으로 TypeSafe 약관이 적용됩니다.",
                    japanese: "既定でオフの実験的機能であり、TypeSafe 利用規約が適用されます。",
                    chineseSimplified: "默认关闭的实验性候选选择功能，适用 TypeSafe 服务条款。"
                ),
                urlString: "https://github.com/himomohi/AirTranslate/blob/master/THIRD_PARTY_NOTICES.md"
            ),
        ]
    }
}
