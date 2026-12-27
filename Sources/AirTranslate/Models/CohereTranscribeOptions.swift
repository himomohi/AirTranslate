import Foundation

enum CohereTranscribeModel: String, CaseIterable, Identifiable, Sendable {
    case transcribe2Nano = "cohere-transcribe-2.0-nano"
    case koasrNano = "koasr-nano-450m"
    case transcribe2 = "cohere-transcribe-2.0"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transcribe2Nano:
            AppText.localized(
                english: "Cohere Transcribe 2.0 Nano (450M · ~505 MB)",
                korean: "Cohere Transcribe 2.0 Nano (450M · 약 505 MB)",
                japanese: "Cohere Transcribe 2.0 Nano (450M · 約505 MB)",
                chineseSimplified: "Cohere Transcribe 2.0 Nano (450M · 约 505 MB)"
            )
        case .koasrNano:
            AppText.localized(
                english: "KoASR Nano 450M (Korean/EN · ~455 MB)",
                korean: "KoASR Nano 450M (한국어·한영 특화 · 약 455 MB)",
                japanese: "KoASR Nano 450M (韓国語・韓英特化 · 約455 MB)",
                chineseSimplified: "KoASR Nano 450M (韩语/韩英优化 · 约 455 MB)"
            )
        case .transcribe2:
            AppText.localized(
                english: "Cohere Transcribe 2.0 (2B · ~4.1 GB)",
                korean: "Cohere Transcribe 2.0 (2B · 약 4.1 GB)",
                japanese: "Cohere Transcribe 2.0 (2B · 約4.1 GB)",
                chineseSimplified: "Cohere Transcribe 2.0 (2B · 约 4.1 GB)"
            )
        }
    }

    var shortTitle: String {
        switch self {
        case .transcribe2Nano: "Cohere 2.0 Nano"
        case .koasrNano: "KoASR Nano 450M"
        case .transcribe2: "Cohere 2.0 (2B)"
        }
    }

    var downloadSizeLabel: String {
        switch self {
        case .transcribe2Nano: "~505 MB"
        case .koasrNano: "~455 MB"
        case .transcribe2: "~4.1 GB"
        }
    }

    var repository: String {
        switch self {
        case .transcribe2Nano: "FluidInference/cohere-transcribe-2.0-nano-coreml"
        case .koasrNano: "DictionLabs/koasr-nano-450m-coreml"
        case .transcribe2: "FluidInference/cohere-transcribe-2.0-coreml"
        }
    }

    var revision: String {
        switch self {
        case .transcribe2Nano: "e662d2c9cf781c4a6303f023d99999e8acfcbe87"
        case .koasrNano: "756ff2f3e3d9c7cc71064356d7f67e5cfb89b0e7"
        case .transcribe2: "3e9a4f2e3a86282173b26554533434beae79d29e"
        }
    }

    var subfolder: String {
        switch self {
        case .transcribe2Nano: "q8"
        case .koasrNano: ""
        case .transcribe2: "f16"
        }
    }

    var storageDirectoryName: String {
        switch self {
        case .transcribe2Nano: "nano-q8"
        case .koasrNano: "koasr-nano-int8"
        case .transcribe2: "full-f16"
        }
    }

    var encoderBundleName: String {
        switch self {
        case .koasrNano: "cohere_encoder_v3.mlmodelc"
        case .transcribe2Nano, .transcribe2: "cohere_encoder.mlmodelc"
        }
    }

    var crossKVBundleName: String? {
        switch self {
        case .koasrNano: "cohere_cross_kv.mlmodelc"
        case .transcribe2Nano, .transcribe2: nil
        }
    }

    var decoderBundleName: String {
        switch self {
        case .koasrNano: "cohere_decoder_cache_external_v5_int8.mlmodelc"
        case .transcribe2Nano, .transcribe2: "cohere_decoder_cache_external_v3.mlmodelc"
        }
    }

    var expectedDecoderLayers: Int {
        switch self {
        case .transcribe2Nano, .koasrNano: 4
        case .transcribe2: 8
        }
    }

    var expectedKVHeads: Int { 4 }

    var minimumFreeDiskBytes: Int64 {
        switch self {
        case .transcribe2Nano, .koasrNano: 1_500_000_000
        case .transcribe2: 6_000_000_000
        }
    }

    var manifest: [EmbeddingGemmaModelFile] {
        switch self {
        case .transcribe2Nano:
            Self.nanoManifest
        case .koasrNano:
            Self.koasrNanoManifest
        case .transcribe2:
            Self.fullManifest
        }
    }

    var totalBytes: Int64 {
        manifest.reduce(0) { $0 + $1.byteCount }
    }

    var huggingFaceURL: URL {
        URL(string: "https://huggingface.co/\(repository)")!
    }

    var referenceLinkURL: URL {
        switch self {
        case .koasrNano:
            URL(string: "https://huggingface.co/minpeter/koasr-nano-450m")!
        case .transcribe2Nano, .transcribe2:
            URL(string: "https://huggingface.co/spaces/CohereLabs/cohere-transcribe-2.0")!
        }
    }

    var referenceLinkLabel: String {
        switch self {
        case .koasrNano:
            "minpeter/koasr-nano-450m (Hugging Face)"
        case .transcribe2Nano, .transcribe2:
            CohereCopy.spaceLinkLabel
        }
    }

    private static let nanoManifest: [EmbeddingGemmaModelFile] = [
        .init(
            relativePath: "q8/cohere_decoder_cache_external_v3.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "59e1059c7766ca10b1bb9117628781d57bbce5109e99dd43a8bef008ddcc62ad"
        ),
        .init(
            relativePath: "q8/cohere_decoder_cache_external_v3.mlmodelc/coremldata.bin",
            byteCount: 1_127,
            sha256: "4aee9019bf9be03b38543480feb7a76e01a415762bd96474f8f2f591705dd277"
        ),
        .init(
            relativePath: "q8/cohere_decoder_cache_external_v3.mlmodelc/metadata.json",
            byteCount: 8_727,
            sha256: "2b0cea92a591f7870656c67c443da500fd7fcaae1cdb9988f09d077533e8cf45"
        ),
        .init(
            relativePath: "q8/cohere_decoder_cache_external_v3.mlmodelc/model.mil",
            byteCount: 198_499,
            sha256: "664cb97f69c9385d15f3fec2d14dea3fb67bd0d69fed42cbcc83d88182a34d4f"
        ),
        .init(
            relativePath: "q8/cohere_decoder_cache_external_v3.mlmodelc/weights/weight.bin",
            byteCount: 167_981_120,
            sha256: "466109cd7329c4c821a9dcd6fe100280aa07a64c7f2882a40788243d6403417f"
        ),
        .init(
            relativePath: "q8/cohere_encoder.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "c150fc09c261bf8463ba41155267c03c19dbf2be7312077f32c618e26aee574d"
        ),
        .init(
            relativePath: "q8/cohere_encoder.mlmodelc/coremldata.bin",
            byteCount: 540,
            sha256: "576fc238202d7677759121887a2fc97c904a330cafc08d40dbf77b4d83608769"
        ),
        .init(
            relativePath: "q8/cohere_encoder.mlmodelc/metadata.json",
            byteCount: 2_869,
            sha256: "f8514a5765b65fcb6851df62365d1d93b1f2399b587834039532d6e4bf3ee5de"
        ),
        .init(
            relativePath: "q8/cohere_encoder.mlmodelc/model.mil",
            byteCount: 1_301_280,
            sha256: "2b6bcd7b39131ff3b87268781fdcaa14a8c13cef2fd6cb8b48500e23be20c5b8"
        ),
        .init(
            relativePath: "q8/cohere_encoder.mlmodelc/weights/weight.bin",
            byteCount: 359_977_728,
            sha256: "6c7432dab450c7ada136c3b7efaceaac68cbddfba32c0cf664b07e79c8229475"
        ),
        .init(
            relativePath: "q8/vocab.json",
            byteCount: 322_131,
            sha256: "43439bf10b6818ed8df748a119abd0c8bd8d4d783baf5fa470d3a16903311076"
        ),
    ]

    private static let koasrNanoManifest: [EmbeddingGemmaModelFile] = [
        .init(
            relativePath: "cohere_cross_kv.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "e0b1e10e6d2d1a3deb265e72464559436f762282f21d2b93a4c2bc81512739dc"
        ),
        .init(
            relativePath: "cohere_cross_kv.mlmodelc/coremldata.bin",
            byteCount: 719,
            sha256: "c6849120ac2717334392e78fcddee821b9e49a2ccf9339e89914e4d759a8bfc8"
        ),
        .init(
            relativePath: "cohere_cross_kv.mlmodelc/metadata.json",
            byteCount: 4_236,
            sha256: "554eaabf43abde3244ea95f386584a0b191def5f448092b09dc3c6ab5e94b517"
        ),
        .init(
            relativePath: "cohere_cross_kv.mlmodelc/model.mil",
            byteCount: 22_966,
            sha256: "5cc4f4359eb5b95e4225f921ed0afb2ff066fe045841219a4b6f795d40e83f98"
        ),
        .init(
            relativePath: "cohere_cross_kv.mlmodelc/weights/weight.bin",
            byteCount: 16_781_184,
            sha256: "5289e6124335804a54832bfd1bbb66bd560736e04656efc1150d735f8ecab054"
        ),
        .init(
            relativePath: "cohere_decoder_cache_external_v5_int8.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "ff71782f95b93e14271431418689fadfcc6e4118d8f54e4ba925515cdf361ec2"
        ),
        .init(
            relativePath: "cohere_decoder_cache_external_v5_int8.mlmodelc/coremldata.bin",
            byteCount: 1_322,
            sha256: "de69a1f17577bfd70cba396c0ee2d569772aa5b1f210eba964a6502ebf64c08f"
        ),
        .init(
            relativePath: "cohere_decoder_cache_external_v5_int8.mlmodelc/metadata.json",
            byteCount: 10_950,
            sha256: "6f0f0133896923d3be2317d79b86d39327776d835fece90c1a8c085a675814fb"
        ),
        .init(
            relativePath: "cohere_decoder_cache_external_v5_int8.mlmodelc/model.mil",
            byteCount: 185_082,
            sha256: "170711f09fc05b54b04db351edfb46bc5f346a361ce51108b019a711f4235a31"
        ),
        .init(
            relativePath: "cohere_decoder_cache_external_v5_int8.mlmodelc/weights/weight.bin",
            byteCount: 75_859_328,
            sha256: "5a1cb4b04739979569f309b37675b37221bb1123d5c5ec6a0d991208e0e6a2f2"
        ),
        .init(
            relativePath: "cohere_encoder_v3.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "1b4ceb9fa9106fa211992f8fd766d95136d8f49026e1e9e00115424edda18c8f"
        ),
        .init(
            relativePath: "cohere_encoder_v3.mlmodelc/coremldata.bin",
            byteCount: 541,
            sha256: "a4e2859033d3cdada258abe948c5746320de3a943c01935867b8985ac25c581a"
        ),
        .init(
            relativePath: "cohere_encoder_v3.mlmodelc/metadata.json",
            byteCount: 2_714,
            sha256: "30cfd04bacd4a95bac91b7b41549925790367dd7cc5b26a907e6eb53bed834c8"
        ),
        .init(
            relativePath: "cohere_encoder_v3.mlmodelc/model.mil",
            byteCount: 1_238_906,
            sha256: "beda9e700822c8c9b42c9b4820cd3632034e18296b50b36d1f5ae416782de1f8"
        ),
        .init(
            relativePath: "cohere_encoder_v3.mlmodelc/weights/weight.bin",
            byteCount: 360_193_536,
            sha256: "ff6fca5e9d0e6fc20cce151f0f33b1bbb3e681073f33cebb5964f8828b5d1e96"
        ),
        .init(
            relativePath: "vocab.json",
            byteCount: 305_745,
            sha256: "6789f3c260661ac352b06d88c68430256bb85d9f0a9e09ae94f016dd9d36b455"
        ),
    ]

    private static let fullManifest: [EmbeddingGemmaModelFile] = [
        .init(
            relativePath: "f16/cohere_decoder_cache_external_v3.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "ceee88110bdce7450ccb21e0f7286af986c5acb8f6e7721488776845c14e947f"
        ),
        .init(
            relativePath: "f16/cohere_decoder_cache_external_v3.mlmodelc/coremldata.bin",
            byteCount: 1_623,
            sha256: "d9a0aa9779e24b34c2ea1b26b6dd64aad71794c0f5ae46ddc7e7f212e601555d"
        ),
        .init(
            relativePath: "f16/cohere_decoder_cache_external_v3.mlmodelc/metadata.json",
            byteCount: 13_820,
            sha256: "b6129b912736a3bdfe623f6250a867bdf6f195b462bbcbdd73dcc5ca61738fc5"
        ),
        .init(
            relativePath: "f16/cohere_decoder_cache_external_v3.mlmodelc/model.mil",
            byteCount: 384_935,
            sha256: "55ba0e3730db1446d0fe64ec5bebc6e747acb13643ef199c10b97399cd9b588e"
        ),
        .init(
            relativePath: "f16/cohere_decoder_cache_external_v3.mlmodelc/weights/weight.bin",
            byteCount: 302_232_128,
            sha256: "d71006f19f7e9cd97f866df295583a691e7613a2de032f30d108628291e433b0"
        ),
        .init(
            relativePath: "f16/cohere_encoder.mlmodelc/analytics/coremldata.bin",
            byteCount: 243,
            sha256: "36d7fd4ffdf65c7ce919526544c90c3f3676b511b2bc64fd28105de67568f1d2"
        ),
        .init(
            relativePath: "f16/cohere_encoder.mlmodelc/coremldata.bin",
            byteCount: 540,
            sha256: "fa871747683994d31cb6458a4a0a3628a33cf24ce6d8dedc61475d2d63d2f1e3"
        ),
        .init(
            relativePath: "f16/cohere_encoder.mlmodelc/metadata.json",
            byteCount: 2_813,
            sha256: "f51096fb5eac61672ab66a69614ec5eef7f1b31ce706b42f40f61d44e1df08c9"
        ),
        .init(
            relativePath: "f16/cohere_encoder.mlmodelc/model.mil",
            byteCount: 2_321_010,
            sha256: "2d40435845772c5c5295200276528a98d0e86517376208648fd9e43792c91953"
        ),
        .init(
            relativePath: "f16/cohere_encoder.mlmodelc/weights/weight.bin",
            byteCount: 3_949_896_320,
            sha256: "60d281eac35b82692881902d0bdb6cb2eeadd0ccd9d56268f69a350f764fac25"
        ),
        .init(
            relativePath: "f16/vocab.json",
            byteCount: 322_131,
            sha256: "43439bf10b6818ed8df748a119abd0c8bd8d4d783baf5fa470d3a16903311076"
        ),
    ]
}

enum CohereCaptionPacing: String, CaseIterable, Identifiable, Sendable {
    case modelDefault
    case fast
    case confirmed

    var id: String { rawValue }

    func showsPreviews(for model: CohereTranscribeModel) -> Bool {
        switch self {
        case .modelDefault: model != .transcribe2
        case .fast: true
        case .confirmed: false
        }
    }

    var title: String {
        switch self {
        case .modelDefault:
            AppText.localized(english: "Model default", korean: "모델 권장", japanese: "モデル推奨", chineseSimplified: "模型推荐")
        case .fast:
            AppText.localized(english: "Fast captions", korean: "빠른 자막", japanese: "高速字幕", chineseSimplified: "快速字幕")
        case .confirmed:
            AppText.localized(english: "Confirmed only", korean: "확정 자막만", japanese: "確定字幕のみ", chineseSimplified: "仅显示已确认字幕")
        }
    }
}

enum CohereTranscriptMode: String, CaseIterable, Identifiable, Sendable {
    case clean
    case verbatim

    var id: String { rawValue }

    var tokenId: Int {
        switch self {
        case .verbatim: CoherePromptBuilder.SpecialTokens.verbatim
        case .clean: CoherePromptBuilder.SpecialTokens.clean
        }
    }

    var title: String {
        switch self {
        case .clean:
            AppText.localized(
                english: "Clean",
                korean: "깔끔하게 (Clean)",
                japanese: "クリーン (Clean)",
                chineseSimplified: "精简 (Clean)"
            )
        case .verbatim:
            AppText.localized(
                english: "Verbatim",
                korean: "발화 그대로 (Verbatim)",
                japanese: "逐語 (Verbatim)",
                chineseSimplified: "逐字 (Verbatim)"
            )
        }
    }

    var detail: String {
        switch self {
        case .clean:
            AppText.localized(
                english: "Removes speech fillers and repetitions.",
                korean: "간투사·더듬거림·반복 표현을 정리해 전사합니다.",
                japanese: "フィラーや言い直しを除いて文字起こしします。",
                chineseSimplified: "移除语气词和重复内容。"
            )
        case .verbatim:
            AppText.localized(
                english: "Preserves fillers, false starts, and repetitions as spoken.",
                korean: "간투사와 반복 발화까지 들리는 그대로 기록합니다.",
                japanese: "フィラーや繰り返しも含めて発話通りに記録します。",
                chineseSimplified: "按原样保留语气词、停顿和重复。"
            )
        }
    }
}

enum CohereLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case korean = "ko"
    case japanese = "ja"
    case chinese = "zh"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case vietnamese = "vi"
    case italian = "it"
    case portuguese = "pt"
    case dutch = "nl"
    case polish = "pl"
    case greek = "el"
    case arabic = "ar"

    var id: String { rawValue }

    var tokenId: Int {
        switch self {
        case .arabic: 28
        case .chinese: 50
        case .dutch: 60
        case .english: 62
        case .french: 69
        case .german: 76
        case .greek: 77
        case .italian: 97
        case .japanese: 98
        case .korean: 110
        case .polish: 148
        case .portuguese: 149
        case .spanish: 169
        case .vietnamese: 194
        }
    }

    var writesWithoutSpaces: Bool {
        self == .japanese || self == .chinese
    }

    init?(languageOption: LanguageOption) {
        let code = languageOption.id.lowercased().split(separator: "-").first.map(String.init) ?? ""
        self.init(rawValue: code)
    }

    static let languageOptions = LanguageOption.supported + [
        LanguageOption(id: "it-IT", title: "Italian", locale: Locale(identifier: "it-IT")),
        LanguageOption(id: "pt-PT", title: "Portuguese", locale: Locale(identifier: "pt-PT")),
        LanguageOption(id: "nl-NL", title: "Dutch", locale: Locale(identifier: "nl-NL")),
        LanguageOption(id: "pl-PL", title: "Polish", locale: Locale(identifier: "pl-PL")),
        LanguageOption(id: "el-GR", title: "Greek", locale: Locale(identifier: "el-GR")),
        LanguageOption(id: "ar-SA", title: "Arabic", locale: Locale(identifier: "ar-SA")),
    ]

    var localizedTitle: String {
        switch self {
        case .english:
            AppText.localized(english: "English", korean: "영어", japanese: "英語", chineseSimplified: "英语")
        case .korean:
            AppText.localized(english: "Korean", korean: "한국어", japanese: "韓国語", chineseSimplified: "韩语")
        case .japanese:
            AppText.localized(english: "Japanese", korean: "일본어", japanese: "日本語", chineseSimplified: "日语")
        case .chinese:
            AppText.localized(english: "Chinese (Mandarin)", korean: "중국어 (표준)", japanese: "中国語 (標準)", chineseSimplified: "中文（普通话）")
        case .spanish:
            AppText.localized(english: "Spanish", korean: "스페인어", japanese: "スペイン語", chineseSimplified: "西班牙语")
        case .french:
            AppText.localized(english: "French", korean: "프랑스어", japanese: "フランス語", chineseSimplified: "法语")
        case .german:
            AppText.localized(english: "German", korean: "독일어", japanese: "ドイツ語", chineseSimplified: "德语")
        case .vietnamese:
            AppText.localized(english: "Vietnamese", korean: "베트남어", japanese: "ベトナム語", chineseSimplified: "越南语")
        case .italian:
            AppText.localized(english: "Italian", korean: "이탈리아어", japanese: "イタリア語", chineseSimplified: "意大利语")
        case .portuguese:
            AppText.localized(english: "Portuguese", korean: "포르투갈어", japanese: "ポルトガル語", chineseSimplified: "葡萄牙语")
        case .dutch:
            AppText.localized(english: "Dutch", korean: "네덜란드어", japanese: "オランダ語", chineseSimplified: "荷兰语")
        case .polish:
            AppText.localized(english: "Polish", korean: "폴란드어", japanese: "ポーランド語", chineseSimplified: "波兰语")
        case .greek:
            AppText.localized(english: "Greek", korean: "그리스어", japanese: "ギリシャ語", chineseSimplified: "希腊语")
        case .arabic:
            AppText.localized(english: "Arabic", korean: "아랍어", japanese: "アラビア語", chineseSimplified: "阿拉伯语")
        }
    }
}

enum CoherePromptBuilder {
    enum SpecialTokens {
        static let unkToken = 0
        static let noSpeechToken = 1
        static let padToken = 2
        static let eosToken = 3
        static let startToken = 4
        static let pnc = 5
        static let startOfContext = 7
        static let unknownLanguage = 21
        static let verbatim = 221
        static let clean = 222
        static let wordBoundary = 13_764
    }

    static func promptSequence(language: CohereLanguage?, mode: CohereTranscriptMode) -> [Int] {
        [
            SpecialTokens.wordBoundary,
            SpecialTokens.startOfContext,
            SpecialTokens.startToken,
            SpecialTokens.pnc,
            mode.tokenId,
            language?.tokenId ?? SpecialTokens.unknownLanguage,
        ]
    }

    static func encoderValidFrames(featureLength: Int, encoderSeqLen: Int) -> Int {
        guard featureLength > 0, encoderSeqLen > 0 else { return 1 }
        var n = featureLength
        for _ in 0..<3 {
            n = (n - 1) / 2 + 1
        }
        return max(1, min(n, encoderSeqLen))
    }
}
