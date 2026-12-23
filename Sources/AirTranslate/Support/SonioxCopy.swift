import Foundation

enum SonioxCopy {
    static let title = "Soniox STT & Translation"
    static let provider = "Soniox"

    static let modelLabel = AppText.localized(
        english: "Soniox model",
        korean: "Soniox 모델",
        japanese: "Sonioxモデル",
        chineseSimplified: "Soniox 模型"
    )

    static let configurationRequired = AppText.localized(
        english: "Save a Soniox API key in API Keys settings.",
        korean: "API 키 설정에서 Soniox API 키를 저장하세요.",
        japanese: "APIキー設定でSoniox APIキーを保存してください。",
        chineseSimplified: "请在 API 密钥设置中保存 Soniox API 密钥。"
    )

    static let configureService = AppText.localized(
        english: "Configure Soniox",
        korean: "Soniox 설정",
        japanese: "Sonioxを設定",
        chineseSimplified: "配置 Soniox"
    )

    static let keyInvalid = AppText.localized(
        english: "Enter a valid Soniox API key.",
        korean: "올바른 Soniox API 키를 입력하세요.",
        japanese: "有効なSoniox APIキーを入力してください。",
        chineseSimplified: "请输入有效的 Soniox API 密钥。"
    )

    static let languageUnsupported = AppText.localized(
        english: "Choose a language supported by Soniox STT RT v6.",
        korean: "Soniox STT RT v6가 지원하는 언어를 선택하세요.",
        japanese: "Soniox STT RT v6が対応する言語を選択してください。",
        chineseSimplified: "请选择 Soniox STT RT v6 支持的语言。"
    )

    static let connecting = AppText.localized(
        english: "Connecting to Soniox…",
        korean: "Soniox 연결 중…",
        japanese: "Sonioxに接続中…",
        chineseSimplified: "正在连接 Soniox…"
    )

    static let finishing = AppText.localized(
        english: "Finishing the last Soniox audio segment…",
        korean: "Soniox 마지막 오디오 구간 처리 중…",
        japanese: "最後のSoniox音声区間を処理中…",
        chineseSimplified: "正在处理最后的 Soniox 音频片段…"
    )

    static let interrupted = AppText.localized(
        english: "The Soniox connection was interrupted. Check your network and restart.",
        korean: "Soniox 연결이 끊겼습니다. 네트워크를 확인하고 다시 시작하세요.",
        japanese: "Sonioxの接続が切断されました。ネットワークを確認して再開してください。",
        chineseSimplified: "Soniox 连接已中断。请检查网络后重新开始。"
    )

    static let detail = AppText.localized(
        english: "Soniox stt-rt-v6 streams microphone or Mac audio for real-time transcription and optional direct one-way translation over a single WebSocket. Billing is token-based (transcription is listed at roughly $0.12/hr; translation adds output tokens — check soniox.com/pricing).",
        korean: "Soniox stt-rt-v6는 단일 WebSocket으로 마이크나 Mac 오디오를 실시간 전사하고 필요하면 곧바로 단방향 번역합니다. 요금은 토큰 기준이며 실시간 전사는 시간당 약 $0.12 기준, 번역은 출력 토큰이 추가됩니다(최신 요금은 soniox.com/pricing 확인).",
        japanese: "Soniox stt-rt-v6は単一のWebSocketでマイクまたはMac音声をリアルタイムに文字起こしし、必要に応じて一方向翻訳を直接行います。課金はトークン単位です（文字起こしは約$0.12/時間目安、翻訳時は出力トークンが加算されます。最新料金は soniox.com/pricing をご確認ください）。",
        chineseSimplified: "Soniox stt-rt-v6 通过单个 WebSocket 实时流式传输麦克风或 Mac 音频进行转写，并可选直接单向翻译。按 token 计费（实时转写参考价约 $0.12/小时，开启翻译会增加输出 token；最新价格请查看 soniox.com/pricing）。"
    )

    static let authenticationFailed = AppText.localized(
        english: "Soniox rejected the API key. Check your key in API Keys settings.",
        korean: "Soniox에서 API 키가 거부되었습니다. API 키 설정에서 키를 확인하세요.",
        japanese: "SonioxがAPIキーを拒否しました。APIキー設定で確認してください。",
        chineseSimplified: "Soniox 拒绝了此 API 密钥。请在 API 密钥设置中检查。"
    )

    static let rateLimited = AppText.localized(
        english: "Soniox rate limit or quota was reached. Check your account usage before retrying.",
        korean: "Soniox 요청 한도 또는 할당량에 도달했습니다. 계정 사용량을 확인한 뒤 다시 시도하세요.",
        japanese: "Sonioxのレート制限または利用枠に達しました。アカウントの使用量を確認してから再試行してください。",
        chineseSimplified: "已达到 Soniox 速率限制或配额上限。请检查账户用量后重试。"
    )

    static let serviceUnavailable = AppText.localized(
        english: "Soniox could not process the session. Check API access, quota and service status before restarting.",
        korean: "Soniox가 세션을 처리하지 못했습니다. API 접근 권한·할당량·서비스 상태를 확인한 뒤 다시 시작하세요.",
        japanese: "Sonioxがセッションを処理できませんでした。API権限・利用枠・サービス状態を確認して再開してください。",
        chineseSimplified: "Soniox 无法处理此会话。请检查 API 权限、配额和服务状态后重试。"
    )

    static let audioFormatError = AppText.localized(
        english: "Soniox requires 16 kHz mono PCM audio.",
        korean: "Soniox 입력은 16 kHz 모노 PCM 오디오여야 합니다.",
        japanese: "Sonioxには16 kHzモノラルPCM音声が必要です。",
        chineseSimplified: "Soniox 需要 16 kHz 单声道 PCM 音频。"
    )

    static let backlogError = AppText.localized(
        english: "Soniox reached the audio queue limit. Restart capture when ready.",
        korean: "Soniox 오디오 대기열 한도에 도달했습니다. 준비되면 캡처를 다시 시작하세요.",
        japanese: "Sonioxの音声キューが上限に達しました。準備ができたら再開してください。",
        chineseSimplified: "Soniox 音频队列已达上限。请在准备好后重新开始。"
    )

    static let invalidResponse = AppText.localized(
        english: "Soniox returned an inconsistent response. Captions already received are preserved.",
        korean: "Soniox 응답이 일관되지 않습니다. 이미 받은 자막은 보존됩니다.",
        japanese: "Sonioxの応答に不整合があります。受信済み字幕は保持されます。",
        chineseSimplified: "Soniox 响应不一致。已收到的字幕会保留。"
    )

    static let finishTimeout = AppText.localized(
        english: "Soniox did not finish in time. The last caption may be incomplete.",
        korean: "Soniox가 제한 시간 안에 완료되지 않았습니다. 마지막 자막이 불완전할 수 있습니다.",
        japanese: "Sonioxが制限時間内に完了しませんでした。最後の字幕が不完全な可能性があります。",
        chineseSimplified: "Soniox 未在时限内完成。最后的字幕可能不完整。"
    )
}
