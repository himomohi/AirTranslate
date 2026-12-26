import Foundation

enum ReadinessChecklistStatus: Equatable, Sendable {
    case ready
    case attention
    case blocked

    var statusBadgeSystemImage: String {
        switch self {
        case .ready: "checkmark.circle.fill"
        case .attention: "exclamationmark.triangle.fill"
        case .blocked: "xmark.circle.fill"
        }
    }

    var accessibleStatusLabel: String {
        switch self {
        case .ready:
            AppText.localized(english: "Ready", korean: "준비됨", japanese: "準備完了", chineseSimplified: "就绪")
        case .attention:
            AppText.localized(english: "Attention needed", korean: "확인 필요", japanese: "確認が必要", chineseSimplified: "需要注意")
        case .blocked:
            AppText.localized(english: "Action required", korean: "설정 필요", japanese: "設定が必要", chineseSimplified: "需要处理")
        }
    }
}

enum WorkflowPresetKind: String, CaseIterable, Identifiable, Sendable {
    case appleOnDevice
    case cohereLocal
    case geminiLiveTranslate
    case geminiTranscribeLive

    var id: String { rawValue }
}

enum ReadinessSurfaceAction: Equatable, Sendable {
    case startCapture
    case setupPermissions
    case openAPIKeySettings(CredentialProvider?)
    case openGeneralSettings
    case selectPreset(WorkflowPresetKind)
    case toggleFloatingCaptions
    case relaunchApp
}

struct ReadinessChecklistItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let compactStatusText: String
    let status: ReadinessChecklistStatus
    let systemImage: String
    let action: ReadinessSurfaceAction?
}

struct WorkflowPresetSpec: Identifiable, Equatable, Sendable {
    let kind: WorkflowPresetKind
    let title: String
    let compactTitle: String
    let subtitle: String
    let systemImage: String
    let isActive: Bool
    let isReady: Bool
    let isEnabled: Bool
    let action: ReadinessSurfaceAction

    var id: String { kind.id }
}

struct WorkspaceReadinessSurfaceSpec: Equatable, Sendable {
    let title: String
    let subtitle: String
    let checklist: [ReadinessChecklistItem]
    let primaryActionTitle: String
    let primaryActionSystemImage: String
    let primaryAction: ReadinessSurfaceAction
    let isPrimaryActionEnabled: Bool
    let presets: [WorkflowPresetSpec]

    var requiresRecovery: Bool {
        primaryAction != .startCapture
    }
}

/// Declarative A2UI-inspired readiness and workflow surface specification derived
/// directly from `TranslationSessionStore` state and live permission status.
enum WorkspaceReadinessSurfaceBuilder {
    typealias PermissionReader = (PrivacySettingsPane) -> CapturePermissionStatus

    @MainActor
    static func build(
        session: TranslationSessionStore,
        isFloatingCaptionVisible: Bool = false,
        permissionReader: PermissionReader = CapturePermissionStatus.read
    ) -> WorkspaceReadinessSurfaceSpec {
        let permissionItem = buildPermissionItem(session: session, permissionReader: permissionReader)
        let assessment = session.startReadinessAssessment()
        let engineItem = buildEngineItem(session: session, assessment: assessment)
        let outputItem = buildOutputItem(session: session, isFloatingCaptionVisible: isFloatingCaptionVisible)

        let primary = resolvePrimaryAction(
            session: session,
            permissionItem: permissionItem,
            assessment: assessment
        )

        let presets = buildPresets(session: session)
        let subtitle = "\(session.languageSummary) · \(session.processingEngineTitle)"

        return WorkspaceReadinessSurfaceSpec(
            title: session.isStarting ? AppText.preparingToListen : AppText.readyToStartListening,
            subtitle: subtitle,
            checklist: [permissionItem, engineItem, outputItem],
            primaryActionTitle: primary.title,
            primaryActionSystemImage: primary.systemImage,
            primaryAction: primary.action,
            isPrimaryActionEnabled: primary.isEnabled,
            presets: presets
        )
    }

    @MainActor
    private static func buildPermissionItem(
        session: TranslationSessionStore,
        permissionReader: PermissionReader
    ) -> ReadinessChecklistItem {
        let steps = session.capturePermissionSteps
        let statuses = steps.map { ($0, permissionReader($0)) }
        let inputLabel = session.audioInputSource == .microphone
            ? copy("Microphone", "마이크", "マイク", "麦克风")
            : copy("Mac Audio", "PC 소리", "Mac音声", "Mac 音频")

        if statuses.allSatisfy({ $0.1 == .allowed }) {
            return ReadinessChecklistItem(
                id: "permission",
                title: inputLabel,
                detail: copy("Permission ready", "권한 허용됨", "権限許可済み", "权限已就绪"),
                compactStatusText: copy("Allowed", "허용", "許可", "已允许"),
                status: .ready,
                systemImage: session.audioInputSource == .microphone ? "mic.fill" : "speaker.wave.2.fill",
                action: nil
            )
        }

        let isHardBlocked = statuses.contains { _, status in
            switch status {
            case .denied, .restricted, .notGranted:
                return true
            case .allowed, .notDetermined, .unknown:
                return false
            }
        }

        if isHardBlocked {
            return ReadinessChecklistItem(
                id: "permission",
                title: inputLabel,
                detail: copy("System approval needed", "권한 설정 필요", "システム許可が必要", "需要系统授权"),
                compactStatusText: copy("Needs access", "권한 필요", "要許可", "需授权"),
                status: .blocked,
                systemImage: "lock.shield.fill",
                action: .setupPermissions
            )
        }

        return ReadinessChecklistItem(
            id: "permission",
            title: inputLabel,
            detail: copy("Prompt on first start", "시작 시 권한 요청", "初回開始時に許可", "首次启动时请求"),
            compactStatusText: copy("Prompt", "요청 예정", "開始時", "将请求"),
            status: .attention,
            systemImage: "hand.raised.fill",
            action: .setupPermissions
        )
    }

    @MainActor
    private static func buildEngineItem(
        session: TranslationSessionStore,
        assessment: StartReadinessAssessment
    ) -> ReadinessChecklistItem {
        let engine = ProcessingEngine.current(for: session)
        let title = engine.title

        guard let issue = assessment.issue else {
            let isLocal = engine.credentialProvider == nil
            let detail = isLocal
                ? copy("On-device ready", "로컬 준비됨", "ローカル準備完了", "本地就绪")
                : copy("API key ready", "API 키 준비됨", "APIキー準備完了", "API 密钥就绪")
            let compact = isLocal
                ? copy("Ready", "준비", "準備完了", "就绪")
                : copy("Key ready", "키 준비", "キー準備", "密钥就绪")
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: detail,
                compactStatusText: compact,
                status: .ready,
                systemImage: isLocal ? "desktopcomputer" : "key.fill",
                action: nil
            )
        }

        switch issue {
        case .openAIAPIKeyMissing, .geminiAPIKeyMissing, .azureConfigurationMissing,
             .qwenConfigurationMissing, .sonioxAPIKeyMissing, .mistralAPIKeyMissing,
             .grokAPIKeyMissing, .nariAPIKeyMissing, .metaAPIKeyMissing:
            let hasKey = engine.hasRequiredKey(in: session)
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: hasKey
                    ? session.statusMessage(for: assessment)
                    : copy("Add API key", "API 키 입력 필요", "APIキーが必要", "需填写 API 密钥"),
                compactStatusText: hasKey
                    ? copy("Setup", "설정 필요", "要設定", "需配置")
                    : copy("Add key", "키 필요", "キー必要", "需密钥"),
                status: .blocked,
                systemImage: hasKey ? "gearshape.fill" : "key.slash.fill",
                action: .openAPIKeySettings(engine.credentialProvider)
            )
        case .hyMTModelMissing, .cohereModelMissing, .nariLegacyFreeModelSelected,
             .sonioxLanguageUnsupported, .mistralLanguageUnsupported,
             .grokLanguageUnsupported, .nariLanguageUnsupported:
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: session.statusMessage(for: assessment),
                compactStatusText: copy("Setup", "설정 필요", "要設定", "需设置"),
                status: .attention,
                systemImage: "arrow.down.circle.fill",
                action: .openGeneralSettings
            )
        case .localAssetsChecking:
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: copy("Checking language packs", "언어팩 확인 중", "言語パック確認中", "正在检查语言包"),
                compactStatusText: copy("Checking", "확인 중", "確認中", "检查中"),
                status: .attention,
                systemImage: "arrow.triangle.2.circlepath",
                action: nil
            )
        case .localAssetsDownloadRequired:
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: copy("Downloads on start", "시작 시 언어팩 다운로드", "開始時に言語取得", "启动时下载语言包"),
                compactStatusText: copy("Download", "다운로드", "取得必要", "待下载"),
                status: .attention,
                systemImage: "arrow.down.circle",
                action: .openGeneralSettings
            )
        case .localAssetsUnavailable:
            return ReadinessChecklistItem(
                id: "engine",
                title: title,
                detail: copy("Check language packs", "언어팩 확인 필요", "言語パックを確認", "需检查语言包"),
                compactStatusText: copy("Unavailable", "확인 필요", "要確認", "需检查"),
                status: .blocked,
                systemImage: "exclamationmark.circle.fill",
                action: .openGeneralSettings
            )
        }
    }

    @MainActor
    private static func buildOutputItem(
        session: TranslationSessionStore,
        isFloatingCaptionVisible: Bool
    ) -> ReadinessChecklistItem {
        let isSourceOnly = session.isTranscribeOnlyMode || session.isUsingGeminiTranscriptionMode
        let title = isSourceOnly
            ? copy("Source Captions", "원문 자막", "原文字幕", "原文字幕")
            : session.languageSummary
        let detail = isFloatingCaptionVisible
            ? copy("Floating overlay on", "플로팅 자막 켜짐", "フローティング字幕オン", "悬浮字幕已开启")
            : copy("Click to toggle overlay", "플로팅 자막 켜기/끄기", "フローティング字幕を切替", "点击切换悬浮字幕")
        return ReadinessChecklistItem(
            id: "output",
            title: title,
            detail: detail,
            compactStatusText: isFloatingCaptionVisible
                ? copy("On", "켜짐", "オン", "已开启")
                : copy("Off", "꺼짐", "オフ", "已关闭"),
            status: .ready,
            systemImage: isFloatingCaptionVisible ? "captions.bubble.fill" : "captions.bubble",
            action: .toggleFloatingCaptions
        )
    }

    @MainActor
    private static func resolvePrimaryAction(
        session: TranslationSessionStore,
        permissionItem: ReadinessChecklistItem,
        assessment: StartReadinessAssessment
    ) -> (title: String, systemImage: String, action: ReadinessSurfaceAction, isEnabled: Bool) {
        if session.isStarting {
            return (
                title: session.statusMessage,
                systemImage: "hourglass",
                action: .startCapture,
                isEnabled: false
            )
        }

        if permissionItem.status == .blocked {
            return (
                title: PermissionSetupCopy.start,
                systemImage: "lock.shield.fill",
                action: .setupPermissions,
                isEnabled: !session.capturePermissionSetup.isRequesting
            )
        }

        if let issue = assessment.issue {
            switch issue {
            case .openAIAPIKeyMissing, .geminiAPIKeyMissing, .azureConfigurationMissing,
                 .qwenConfigurationMissing, .sonioxAPIKeyMissing, .mistralAPIKeyMissing,
                 .grokAPIKeyMissing, .nariAPIKeyMissing, .metaAPIKeyMissing:
                let provider = ProcessingEngine.current(for: session).credentialProvider
                return (
                    title: AppText.openAPIKeySettings,
                    systemImage: "key.fill",
                    action: .openAPIKeySettings(provider),
                    isEnabled: true
                )
            case .hyMTModelMissing, .cohereModelMissing, .nariLegacyFreeModelSelected,
                 .sonioxLanguageUnsupported, .mistralLanguageUnsupported,
                 .grokLanguageUnsupported, .nariLanguageUnsupported, .localAssetsUnavailable:
                return (
                    title: copy("Open Setup", "설정에서 준비하기", "設定を開く", "打开设置"),
                    systemImage: "gearshape.fill",
                    action: .openGeneralSettings,
                    isEnabled: true
                )
            case .localAssetsChecking, .localAssetsDownloadRequired:
                break
            }
        }

        return (
            title: copy("Start Listening · ⌘↩", "듣기 시작 · ⌘↩", "聞き取り開始 · ⌘↩", "开始监听 · ⌘↩"),
            systemImage: "play.fill",
            action: .startCapture,
            isEnabled: session.captureControlState.canToggleCapture
        )
    }

    @MainActor
    private static func buildPresets(session: TranslationSessionStore) -> [WorkflowPresetSpec] {
        let engine = ProcessingEngine.current(for: session)
        let canSwitch = !session.isRunning && !session.isStarting
        let appleActive = engine == .apple && !session.isTranscribeOnlyMode
        let appleReadiness = session.engineReadiness(for: .apple, usePreset: true)
        let cohereReadiness = session.engineReadiness(for: .cohere)
        let cohereActive = engine == .cohere
        let geminiTranslateActive = engine == .gemini && session.geminiTranslationModel == .gemini4LiveTranslate
        let geminiTranscribeActive = engine == .gemini && session.geminiTranslationModel == .geminiTranscribeLive1

        return [
            WorkflowPresetSpec(
                kind: .appleOnDevice,
                title: copy("Apple On-Device", "Apple 온디바이스", "Apple オンデバイス", "Apple 本地"),
                compactTitle: "Apple",
                subtitle: appleReadiness.canStart
                    ? copy("Free · private", "무료 · 오프라인", "無料 · オフライン", "免费 · 离线")
                    : session.statusMessage(for: appleReadiness),
                systemImage: "desktopcomputer",
                isActive: appleActive,
                isReady: appleReadiness.canStart,
                isEnabled: canSwitch,
                action: .selectPreset(.appleOnDevice)
            ),
            WorkflowPresetSpec(
                kind: .cohereLocal,
                title: "Cohere 2.0",
                compactTitle: "Cohere",
                subtitle: cohereReadiness.canStart
                    ? copy("Local · 14 langs", "로컬 · 14개 언어", "ローカル · 14言語", "本地 · 14 种语言")
                    : session.statusMessage(for: cohereReadiness),
                systemImage: "waveform.badge.magnifyingglass",
                isActive: cohereActive,
                isReady: cohereReadiness.canStart,
                isEnabled: canSwitch,
                action: session.isCohereModelInstalled ? .selectPreset(.cohereLocal) : .openGeneralSettings
            ),
            WorkflowPresetSpec(
                kind: .geminiLiveTranslate,
                title: "Gemini 4 Live",
                compactTitle: "Gemini 4",
                subtitle: session.hasGeminiAPIKey
                    ? copy("Speech translate", "실시간 음성 번역", "音声翻訳", "实时语音翻译")
                    : copy("Needs Gemini key", "Gemini 키 필요", "Geminiキー必要", "需 Gemini 密钥"),
                systemImage: "sparkles",
                isActive: geminiTranslateActive,
                isReady: session.hasGeminiAPIKey,
                isEnabled: canSwitch,
                action: session.hasGeminiAPIKey ? .selectPreset(.geminiLiveTranslate) : .openAPIKeySettings(.gemini)
            ),
            WorkflowPresetSpec(
                kind: .geminiTranscribeLive,
                title: "Gemini Transcribe 1",
                compactTitle: "Transcribe",
                subtitle: session.hasGeminiAPIKey
                    ? copy("Verbatim source", "발화 단위 원문 전사", "発話単位の文字起こし", "逐句原文字幕")
                    : copy("Needs Gemini key", "Gemini 키 필요", "Geminiキー必要", "需 Gemini 密钥"),
                systemImage: "text.bubble",
                isActive: geminiTranscribeActive,
                isReady: session.hasGeminiAPIKey,
                isEnabled: canSwitch,
                action: session.hasGeminiAPIKey ? .selectPreset(.geminiTranscribeLive) : .openAPIKeySettings(.gemini)
            ),
        ]
    }

    private static func copy(_ english: String, _ korean: String, _ japanese: String, _ chinese: String) -> String {
        AppText.localized(english: english, korean: korean, japanese: japanese, chineseSimplified: chinese)
    }
}
