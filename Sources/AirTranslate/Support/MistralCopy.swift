import Foundation

enum MistralCopy {
    static let title = "Mistral Voxtral STT"
    static let provider = "Mistral AI"

    static let modelLabel = AppText.localized(
        english: "Mistral transcription model",
        korean: "Mistral 전사 모델",
        japanese: "Mistral文字起こしモデル",
        chineseSimplified: "Mistral 转写模型"
    )

    static let billingSummary = AppText.localized(
        english: "Public Preview: voxtral-mini-transcribe-realtime-3-1, 46 languages and dialects, $0.008/min input audio.",
        korean: "Public Preview: voxtral-mini-transcribe-realtime-3-1, 46개 언어·방언 지원, 입력 오디오 분당 $0.008.",
        japanese: "Public Preview: voxtral-mini-transcribe-realtime-3-1、46の言語・方言に対応、入力音声1分あたり$0.008。",
        chineseSimplified: "Public Preview：voxtral-mini-transcribe-realtime-3-1，支持 46 种语言和方言，输入音频每分钟 $0.008。"
    )

    static let detail = AppText.localized(
        english: "Voxtral Mini Transcribe Realtime 3.1 (Public Preview) streams microphone or Mac audio to Mistral AI for sub-500ms live transcription across 46 languages and dialects ($0.008/min). Translation optionally uses Apple or Hy-MT translation.",
        korean: "Voxtral Mini Transcribe Realtime 3.1(Public Preview)로 마이크나 Mac 오디오를 Mistral AI에 보내 46개 언어·방언을 500ms 미만 지연으로 실시간 전사합니다(분당 $0.008). 번역을 켜면 Apple 또는 Hy-MT 번역을 사용합니다.",
        japanese: "Voxtral Mini Transcribe Realtime 3.1（Public Preview）でマイクまたはMac音声をMistral AIに送信し、46の言語・方言を500ms未満の遅延でリアルタイム文字起こしします（$0.008/分）。翻訳にはAppleまたはHy-MT翻訳を使用できます。",
        chineseSimplified: "使用 Voxtral Mini Transcribe Realtime 3.1（Public Preview）将麦克风或 Mac 音频发送到 Mistral AI，以低于 500ms 的延迟实时转写 46 种语言和方言（$0.008/分钟）。可选使用 Apple 或 Hy-MT 翻译。"
    )

    static let configurationRequired = AppText.localized(
        english: "Save a Mistral AI API key in API Keys settings.",
        korean: "API 키 설정에서 Mistral AI API 키를 저장하세요.",
        japanese: "APIキー設定でMistral AI APIキーを保存してください。",
        chineseSimplified: "请在 API 密钥设置中保存 Mistral AI API 密钥。"
    )

    static let configureSpeech = AppText.localized(
        english: "Configure Mistral STT",
        korean: "Mistral STT 설정",
        japanese: "Mistral STTを設定",
        chineseSimplified: "配置 Mistral STT"
    )

    static let apiKeyLabel = AppText.localized(
        english: "Mistral AI API key",
        korean: "Mistral AI API 키",
        japanese: "Mistral AI APIキー",
        chineseSimplified: "Mistral AI API 密钥"
    )

    static let keyDescription = AppText.localized(
        english: "Your personal key is stored only in macOS Keychain and sent to the Mistral AI API when this mode is used. Enter and save a new key to replace it.",
        korean: "개인 키는 macOS Keychain에만 저장되며 이 모드를 사용할 때 Mistral AI API에 전송됩니다. 새 키를 입력하고 저장하면 교체됩니다.",
        japanese: "個人キーはmacOS Keychainにのみ保存され、このモードの利用時にMistral AI APIへ送信されます。新しいキーを入力して保存すると置き換えます。",
        chineseSimplified: "个人密钥仅保存在 macOS 钥匙串中，使用此模式时会发送到 Mistral AI API。输入并保存新密钥即可替换。"
    )

    static let keyInvalid = AppText.localized(
        english: "Enter a valid Mistral AI API key.",
        korean: "올바른 Mistral AI API 키를 입력하세요.",
        japanese: "有効なMistral AI APIキーを入力してください。",
        chineseSimplified: "请输入有效的 Mistral AI API 密钥。"
    )

    static let languageUnsupported = AppText.localized(
        english: "Choose a source language supported by Mistral Voxtral STT.",
        korean: "Mistral Voxtral STT가 지원하는 원문 언어를 선택하세요.",
        japanese: "Mistral Voxtral STTに対応した原文言語を選択してください。",
        chineseSimplified: "请选择 Mistral Voxtral STT 支持的源语言。"
    )

    static let autoDetectDetail = AppText.localized(
        english: "Voxtral detects the spoken language automatically across 46 languages and dialects. Turn this off to pin a single source language.",
        korean: "Voxtral은 46개 언어·방언에서 음성 언어를 자동 감지합니다. 끄면 선택한 단일 원문 언어로 고정합니다.",
        japanese: "Voxtralは46の言語・方言から音声言語を自動検出します。オフにすると選択した単一の原文言語に固定します。",
        chineseSimplified: "Voxtral 可在 46 种语言和方言中自动检测语音语言。关闭后将固定为所选的单一源语言。"
    )

    static let connecting = AppText.localized(
        english: "Connecting to Mistral Voxtral STT…",
        korean: "Mistral Voxtral STT 연결 중…",
        japanese: "Mistral Voxtral STTに接続中…",
        chineseSimplified: "正在连接 Mistral Voxtral STT…"
    )

    static let finishing = AppText.localized(
        english: "Finishing the last Mistral audio segment…",
        korean: "Mistral 마지막 오디오 구간 처리 중…",
        japanese: "最後のMistral音声区間を処理中…",
        chineseSimplified: "正在处理最后的 Mistral 音频片段…"
    )

    static let reconnecting = AppText.localized(
        english: "Reconnecting to Mistral Voxtral STT…",
        korean: "Mistral Voxtral STT 다시 연결 중…",
        japanese: "Mistral Voxtral STTに再接続中…",
        chineseSimplified: "正在重新连接 Mistral Voxtral STT…"
    )

    static let interrupted = AppText.localized(
        english: "The Mistral Voxtral STT connection was interrupted. Check your network and restart transcription.",
        korean: "Mistral Voxtral STT 연결이 끊겼습니다. 네트워크를 확인하고 전사를 다시 시작하세요.",
        japanese: "Mistral Voxtral STTの接続が切断されました。ネットワークを確認して文字起こしを再開してください。",
        chineseSimplified: "Mistral Voxtral STT 连接已中断。请检查网络并重新开始转写。"
    )

    static let translationLanguageUnavailable = AppText.localized(
        english: "Mistral did not return a supported language. Original captions are preserved; select a source language to translate.",
        korean: "Mistral이 지원 가능한 언어 정보를 반환하지 않았습니다. 원문 자막은 보존됩니다. 번역하려면 원문 언어를 선택하세요.",
        japanese: "Mistralが対応する言語情報を返しませんでした。原文字幕は保持されます。翻訳には原文言語を選択してください。",
        chineseSimplified: "Mistral 未返回支持的语言信息。原文字幕已保留；请选择源语言进行翻译。"
    )
}
