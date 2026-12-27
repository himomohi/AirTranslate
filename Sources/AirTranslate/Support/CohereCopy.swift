import Foundation

enum CohereCopy {
    static let title = "Cohere Transcribe 2.0"

    static let previewTranslation = AppText.localized(
        english: "Translation preview", korean: "임시 번역", japanese: "仮訳", chineseSimplified: "翻译预览"
    )
    static let previewTranslationDetail = AppText.localized(
        english: "With fast captions and a fixed input language, preview stable words before the sentence ends. Only final translations are saved or spoken.",
        korean: "입력 언어를 지정하고 빠른 자막을 사용하면 발화가 끝나기 전에 일치하는 구절을 번역합니다. 저장과 음성 출력에는 확정 번역만 사용합니다.",
        japanese: "入力言語を指定し高速字幕を使うと、発話中に安定した部分を仮訳します。保存と読み上げは確定した翻訳のみです。",
        chineseSimplified: "指定输入语言并使用快速字幕时，可在说完前预览稳定部分的翻译。仅保存和朗读已确认的译文。"
    )

    static let price = AppText.localized(
        english: "Free · local model",
        korean: "무료 · 로컬 모델",
        japanese: "無料 · ローカルモデル",
        chineseSimplified: "免费 · 本地模型"
    )

    static func modeSummary(for model: CohereTranscribeModel) -> String {
        switch model {
        case .transcribe2Nano:
            AppText.localized(
                english: "On-device ASR (450M) · 14 languages · Apache 2.0",
                korean: "온디바이스 음성 전사 (450M) · 14개 언어 · Apache 2.0",
                japanese: "オンデバイスASR (450M) · 14言語 · Apache 2.0",
                chineseSimplified: "本地语音转写 (450M) · 14种语言 · Apache 2.0"
            )
        case .koasrNano:
            AppText.localized(
                english: "On-device Korean/EN ASR (450M) · ko/en/ja/zh/de/fr · Apache 2.0",
                korean: "온디바이스 한국어·한영 전사 (450M) · ko/en/ja/zh/de/fr · Apache 2.0",
                japanese: "オンデバイス韓国語・韓英ASR (450M) · ko/en/ja/zh/de/fr · Apache 2.0",
                chineseSimplified: "本地韩语/韩英语音转写 (450M) · ko/en/ja/zh/de/fr · Apache 2.0"
            )
        case .transcribe2:
            AppText.localized(
                english: "On-device ASR (2B) · 14 languages · Apache 2.0",
                korean: "온디바이스 음성 전사 (2B) · 14개 언어 · Apache 2.0",
                japanese: "オンデバイスASR (2B) · 14言語 · Apache 2.0",
                chineseSimplified: "本地语音转写 (2B) · 14种语言 · Apache 2.0"
            )
        }
    }

    static let detail = AppText.localized(
        english: "Optional local speech recognition using Cohere Transcribe 2.0 on Core ML (14 languages, auto-detect, Clean/Verbatim modes). Runs completely on this Mac with no API key; translated with Apple when translation is enabled.",
        korean: "Core ML로 Mac 안에서 실행되는 선택형 로컬 음성 인식입니다(14개 언어, 자동 감지, 깔끔/원문 그대로 모드). API 키 없이 기기 내에서 전사하며, 번역 켜짐 시 Apple 번역으로 번역합니다.",
        japanese: "Core ML でこの Mac 上に完全ローカル実行される任意の音声認識です（14言語・自動検出・クリーン/逐語モード）。API キー不要で文字起こしし、翻訳有効時は Apple 翻訳で翻訳します。",
        chineseSimplified: "基于 Core ML 在本地 Mac 运行的可选语音识别（支持 14 种语言、自动检测、精简/逐字模式）。无需 API 密钥即可本地转写，开启翻译时使用 Apple 翻译。"
    )

    static let modelLabel = AppText.localized(
        english: "Cohere model",
        korean: "Cohere 모델",
        japanese: "Cohere モデル",
        chineseSimplified: "Cohere 模型"
    )

    static let modelDetail = AppText.localized(
        english: "Use Nano for lightweight 14-language transcription, KoASR Nano 450M for Korean and Korean–English speech, or 2B when speech frequently switches languages.",
        korean: "Nano는 가벼운 14개 언어 전사, KoASR Nano 450M은 한국어·한영 혼용 발화, 2B는 다국어 전환이 잦은 발화에 적합합니다.",
        japanese: "Nanoは軽量な14言語対応、KoASR Nano 450Mは韓国語・韓英混在発話、2Bは言語切替が多い会話に適しています。",
        chineseSimplified: "Nano 适合轻量 14 语种转写，KoASR Nano 450M 针对韩语及韩英混说优化，2B 适合频繁切换多语言的场景。"
    )

    static let captionPacingLabel = AppText.localized(
        english: "Live caption timing", korean: "실시간 자막 표시",
        japanese: "ライブ字幕の表示", chineseSimplified: "实时字幕显示"
    )

    static let captionPacingDetail = AppText.localized(
        english: "Fast captions show a draft while you speak. Confirmed only waits for a speech boundary. Model default uses fast captions on Nano and confirmed captions on 2B.",
        korean: "빠른 자막은 발화 중 임시 원문을 표시합니다. 확정 자막만 선택하면 발화 경계에서 표시합니다. 모델 권장은 Nano에서 빠른 자막, 2B에서 확정 자막을 사용합니다.",
        japanese: "高速字幕は話している途中に下書きを表示し、確定字幕は区切りで表示します。モデル推奨では Nano は高速字幕、2B は確定字幕です。",
        chineseSimplified: "快速字幕在说话时显示临时文本，已确认字幕在语音分段后显示。模型推荐为 Nano 使用快速字幕，2B 使用已确认字幕。"
    )

    static let liveLanguageLabel = AppText.localized(
        english: "Live audio language", korean: "실시간 입력 언어",
        japanese: "ライブ入力言語", chineseSimplified: "实时输入语言"
    )

    static let transcriptModeLabel = AppText.localized(
        english: "Transcript style",
        korean: "전사 스타일",
        japanese: "文字起こしスタイル",
        chineseSimplified: "转写风格"
    )

    static let autoDetectDetail = AppText.localized(
        english: "Lets Cohere Transcribe 2.0 detect any of its 14 supported languages automatically instead of fixing the source language. For clips under ~4 seconds, choosing the language explicitly is more reliable.",
        korean: "원문 언어를 고정하지 않고 Cohere 2.0이 14개 지원 언어를 자동 감지합니다. 4초 미만의 짧은 발화는 원문 언어를 직접 지정하는 편이 더 정확합니다.",
        japanese: "入力言語を固定せず、Cohere 2.0 が対応する14言語を自動検出します。約4秒未満の短い発話では言語を明示する方が安定します。",
        chineseSimplified: "不固定源语言，由 Cohere 2.0 自动检测其支持的 14 种语言。短于约 4 秒的片段建议手动指定语言。"
    )

    static let checking = AppText.localized(
        english: "Checking local Cohere model…",
        korean: "로컬 Cohere 모델 확인 중…",
        japanese: "ローカル Cohere モデルを確認中…",
        chineseSimplified: "正在检查本地 Cohere 模型…"
    )

    static let ready = AppText.localized(
        english: "Model installed and verified",
        korean: "모델 설치 및 검증 완료",
        japanese: "モデルのインストール・検証済み",
        chineseSimplified: "模型已安装并校验"
    )

    static let notInstalled = AppText.localized(
        english: "Not downloaded",
        korean: "다운로드되지 않음",
        japanese: "未ダウンロード",
        chineseSimplified: "未下载"
    )

    static func download(for model: CohereTranscribeModel) -> String {
        AppText.localized(
            english: "Download \(model.shortTitle) (\(model.downloadSizeLabel))",
            korean: "\(model.shortTitle) 다운로드 (\(model.downloadSizeLabel))",
            japanese: "\(model.shortTitle) をダウンロード (\(model.downloadSizeLabel))",
            chineseSimplified: "下载 \(model.shortTitle) (\(model.downloadSizeLabel))"
        )
    }

    static let downloading = AppText.localized(
        english: "Downloading Core ML model files…",
        korean: "Core ML 모델 파일 다운로드 중…",
        japanese: "Core ML モデルをダウンロード中…",
        chineseSimplified: "正在下载 Core ML 模型文件…"
    )

    static let cancel = AppText.localized(
        english: "Cancel",
        korean: "취소",
        japanese: "中止",
        chineseSimplified: "取消"
    )

    static let remove = AppText.localized(
        english: "Remove Model",
        korean: "모델 삭제",
        japanese: "モデルを削除",
        chineseSimplified: "删除模型"
    )

    static let removeDetail = AppText.localized(
        english: "Remove the downloaded Cohere Transcribe 2.0 Core ML files from this Mac?",
        korean: "이 Mac에 저장된 Cohere Transcribe 2.0 Core ML 모델 파일을 삭제할까요?",
        japanese: "この Mac に保存されている Cohere Transcribe 2.0 Core ML ファイルを削除しますか？",
        chineseSimplified: "要从此 Mac 删除已下载的 Cohere Transcribe 2.0 Core ML 模型文件吗？"
    )

    static let required = AppText.localized(
        english: "Download the selected Cohere Transcribe 2.0 model in General settings before starting.",
        korean: "시작하기 전에 일반 설정에서 선택한 Cohere Transcribe 2.0 모델을 다운로드해 주세요.",
        japanese: "開始する前に「一般」設定で選択した Cohere Transcribe 2.0 モデルをダウンロードしてください。",
        chineseSimplified: "开始前请在“通用”设置中下载所选的 Cohere Transcribe 2.0 模型。"
    )

    static let loadingModel = AppText.localized(
        english: "Loading Cohere Core ML model (first run may compile for Neural Engine)…",
        korean: "Cohere Core ML 모델 불러오는 중 (첫 실행 시 Neural Engine 컴파일로 시간이 걸릴 수 있음)…",
        japanese: "Cohere Core ML モデルを読み込み中（初回は Neural Engine 用コンパイルに時間がかかる場合があります）…",
        chineseSimplified: "正在加载 Cohere Core ML 模型（首次运行可能需要编译神经网络引擎）…"
    )

    static let finishing = AppText.localized(
        english: "Finishing local Cohere transcription…",
        korean: "로컬 Cohere 전사 마무리 중…",
        japanese: "ローカル Cohere 文字起こしを完了中…",
        chineseSimplified: "正在完成本地 Cohere 转写…"
    )

    static let translationFinishTimedOut = AppText.localized(
        english: "Capture stopped. Some final translations did not finish in time; the source transcript was saved.",
        korean: "캡처를 중지했습니다. 일부 마지막 번역이 제한 시간 안에 끝나지 않았으며 원문 전사는 저장했습니다.",
        japanese: "キャプチャを停止しました。一部の最終翻訳が時間内に完了しませんでした。原文は保存しました。",
        chineseSimplified: "已停止捕获。部分最终翻译未能及时完成，原文转写已保存。"
    )

    static let translationLanguageUnavailable = AppText.localized(
        english: "Could not identify the spoken language for translation.",
        korean: "번역할 발화 언어를 판별하지 못했습니다.",
        japanese: "翻訳元の言語を特定できませんでした。",
        chineseSimplified: "无法识别用于翻译的语音语言。"
    )

    static let fileSectionTitle = AppText.localized(
        english: "Cohere Transcribe 2.0 Local File Transcription",
        korean: "Cohere Transcribe 2.0 로컬 파일 전사",
        japanese: "Cohere Transcribe 2.0 ローカルファイル文字起こし",
        chineseSimplified: "Cohere Transcribe 2.0 本地文件转写"
    )

    static let fileSectionDetail = AppText.localized(
        english: "Transcribe any local audio file (up to 60 minutes / 2 GB) across 14 languages using the installed Cohere Core ML model.",
        korean: "설치된 Cohere Core ML 모델로 최대 60분 / 2GB 로컬 오디오 파일을 14개 언어로 전사합니다.",
        japanese: "インストール済みの Cohere Core ML モデルで、14言語のローカル音声ファイル（最大60分 / 2GB）を文字起こしします。",
        chineseSimplified: "使用已安装的 Cohere Core ML 模型转写本地音频文件（支持 14 种语言，最长 60 分钟 / 2 GB）。"
    )

    static let fileLanguageLabel = AppText.localized(
        english: "Audio language",
        korean: "음원 언어",
        japanese: "音声の言語",
        chineseSimplified: "音频语言"
    )

    static let autoLanguageOption = AppText.localized(
        english: "Auto-detect",
        korean: "자동 감지",
        japanese: "自動検出",
        chineseSimplified: "自动检测"
    )

    static let chooseAudio = AppText.localized(
        english: "Choose Audio File…",
        korean: "음원 파일 선택…",
        japanese: "音声ファイルを選択…",
        chineseSimplified: "选择音频文件…"
    )

    static let startFileTranscription = AppText.localized(
        english: "Transcribe File Locally",
        korean: "로컬 파일 전사 시작",
        japanese: "ローカル文字起こし開始",
        chineseSimplified: "开始本地转写"
    )

    static let transcribingFile = AppText.localized(
        english: "Transcribing audio locally…",
        korean: "로컬에서 음원 전사 중…",
        japanese: "ローカルで文字起こし中…",
        chineseSimplified: "正在本地转写音频…"
    )

    static let stopping = AppText.localized(
        english: "Stopping…",
        korean: "중지 중…",
        japanese: "停止中…",
        chineseSimplified: "正在停止…"
    )

    static let emptyResult = AppText.localized(
        english: "No speech detected in this audio.",
        korean: "오디오에서 음성을 찾지 못했습니다.",
        japanese: "音声が検出されませんでした。",
        chineseSimplified: "未检测到语音内容。"
    )

    static let copyResult = AppText.localized(
        english: "Copy Transcript",
        korean: "전사 복사",
        japanese: "文字起こしをコピー",
        chineseSimplified: "复制转写结果"
    )

    static let saveResult = AppText.localized(
        english: "Save Text…",
        korean: "텍스트 저장…",
        japanese: "テキスト保存…",
        chineseSimplified: "保存文本…"
    )

    static let captureActive = AppText.localized(
        english: "Stop live capture before downloading models or transcribing a file.",
        korean: "모델 다운로드 또는 파일 전사를 실행하려면 먼저 실시간 캡처를 중지하세요.",
        japanese: "モデルのダウンロードやファイル文字起こしの前にライブキャプチャを停止してください。",
        chineseSimplified: "下载模型或转写文件前请先停止实时捕获。"
    )

    static let spaceLinkLabel = AppText.localized(
        english: "CohereLabs/cohere-transcribe-2.0 (Hugging Face)",
        korean: "CohereLabs/cohere-transcribe-2.0 (Hugging Face)",
        japanese: "CohereLabs/cohere-transcribe-2.0 (Hugging Face)",
        chineseSimplified: "CohereLabs/cohere-transcribe-2.0 (Hugging Face)"
    )

    static func measurements(duration: Double, elapsed: Double) -> String {
        let dur = String(format: "%.1f", duration)
        let sec = String(format: "%.2f", elapsed)
        let rtfx = elapsed > 0 ? String(format: "%.1f", duration / elapsed) : "—"
        return AppText.localized(
            english: "Audio \(dur)s · Processed in \(sec)s (\(rtfx)× real-time)",
            korean: "음원 \(dur)초 · 처리 \(sec)초 (\(rtfx)× 실시간)",
            japanese: "音声 \(dur)秒 · 処理 \(sec)秒 (リアルタイム比 \(rtfx)×)",
            chineseSimplified: "音频 \(dur)秒 · 处理耗时 \(sec)秒 (\(rtfx)× 实时)"
        )
    }

    static let transcribeOnlyOutputDetail = AppText.localized(
        english: "Cohere Transcribe 2.0 is set to source transcription only. Switch Session workflow to Translate with Apple to translate captions locally.",
        korean: "현재 Cohere Transcribe 2.0 원문 전사만 사용 중입니다. 로컬 번역을 추가하려면 세션 방식을 Apple 번역 포함으로 전환하세요.",
        japanese: "Cohere Transcribe 2.0 の原文文字起こしのみが有効です。ローカル翻訳を有効にするにはセッション方式を切り替えてください。",
        chineseSimplified: "当前 Cohere Transcribe 2.0 仅用于原文转写。如需本地翻译，请将会话模式切换为含 Apple 翻译。"
    )
}
