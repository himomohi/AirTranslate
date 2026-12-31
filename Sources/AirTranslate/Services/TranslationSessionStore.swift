import AVFAudio
import AppKit
import AirTranslateCore
import CoreAudio
import CryptoKit
import Foundation
import NaturalLanguage
import Observation
import SwiftUI

enum PrivacySettingsPane: Equatable {
    case screenRecording
    case microphone
    case speechRecognition

    fileprivate var anchor: String {
        switch self {
        case .screenRecording:
            "Privacy_ScreenCapture"
        case .microphone:
            "Privacy_Microphone"
        case .speechRecognition:
            "Privacy_SpeechRecognition"
        }
    }
}

enum CaptureStartRecoveryAction: Equatable {
    case apiKeys
    case generalSettings
    case privacy(PrivacySettingsPane)
    case retry

    static func forFailure(_ error: Error, audioInputSource _: AudioInputSource) -> Self {
        if let grokError = error as? GrokTranscriptionError, grokError == .missingKey { return .apiKeys }
        if let sonioxError = error as? SonioxTranslationError {
            switch sonioxError {
            case .missingKey, .authentication: return .apiKeys
            default: return .retry
            }
        }
        if let mistralError = error as? MistralTranscriptionError {
            switch mistralError {
            case .missingKey, .authentication: return .apiKeys
            default: return .retry
            }
        }
        if let nariError = error as? NariTranscriptionError {
            switch nariError {
            case .missingKey, .authentication: return .apiKeys
            default: return .retry
            }
        }
        if let captureError = error as? CaptureError {
            switch captureError {
            case .screenRecordingNotGranted:
                return .privacy(.screenRecording)
            case .microphoneNotGranted:
                return .privacy(.microphone)
            case .microphoneUnavailable, .microphoneInterrupted, .microphoneRuntimeFailure, .noDisplay:
                return .retry
            }
        }
        if let speechError = error as? SpeechError {
            switch speechError {
            case .notAuthorized:
                return .privacy(.speechRecognition)
            case .recognizerUnavailable:
                return .retry
            }
        }
        return .retry
    }

    static func forReadiness(_ readiness: StartReadinessAssessment) -> Self? {
        switch readiness.issue {
        case .openAIAPIKeyMissing, .geminiAPIKeyMissing, .metaAPIKeyMissing, .azureConfigurationMissing, .nariAPIKeyMissing, .grokAPIKeyMissing, .sonioxAPIKeyMissing, .mistralAPIKeyMissing, .qwenConfigurationMissing:
            .apiKeys
        case .nariLegacyFreeModelSelected, .hyMTModelMissing, .cohereModelMissing:
            .generalSettings
        case .localAssetsChecking, .localAssetsUnavailable, .nariLanguageUnsupported, .grokLanguageUnsupported, .sonioxLanguageUnsupported, .mistralLanguageUnsupported:
            .retry
        case .localAssetsDownloadRequired, nil:
            nil
        }
    }
}

private enum SettingsKey {
    static let sourceLanguageID = "sourceLanguageID"
    static let targetLanguageID = "targetLanguageID"
    static let selectedModelID = "selectedModelID"
    static let openAITranscriptionModelID = "openAITranscriptionModelID"
    static let openAITranslationModelID = "openAITranslationModelID"
    static let preferredOpenAITranscriptionModelID = "preferredOpenAITranscriptionModelID"
    static let openAINoiseReductionMode = "openAINoiseReductionMode"
    static let openAINoiseReductionStrength = "openAINoiseReductionStrength"
    static let openAITranscriptionDelay = "openAITranscriptionDelay"
    static let openAITurnDetectionMode = "openAITurnDetectionMode"
    static let openAISemanticVADEagerness = "openAISemanticVADEagerness"
    static let openAIPrompt = "openAIPrompt"
    static let openAIKeywords = "openAIKeywords"
    static let openAIAutoDetectLanguages = "openAIAutoDetectLanguages"
    static let openAIIncludeTranslationInputTranscript = "openAIIncludeTranslationInputTranscript"
    static let geminiTranslationModelID = "geminiTranslationModelID"
    static let preferredOpenAIOutputMode = "preferredOpenAIOutputMode"
    static let preferredGeminiModelID = "preferredGeminiModelID"
    static let geminiLiveVoiceName = "geminiLiveVoiceName"
    static let metaTranscriptionModelID = "metaTranscriptionModelID"
    static let nariTranscriptionModelID = "nariTranscriptionModelID"
    static let grokTranscriptionModelID = "grokTranscriptionModelID"
    static let sonioxTranslationModelID = "sonioxTranslationModelID"
    static let mistralTranscriptionModelID = "mistralTranscriptionModelID"
    static let nariSourceAutoDetectionEnabled = "nariSourceAutoDetectionEnabled"
    static let grokSourceAutoDetectionEnabled = "grokSourceAutoDetectionEnabled"
    static let sonioxSourceAutoDetectionEnabled = "sonioxSourceAutoDetectionEnabled"
    static let mistralSourceAutoDetectionEnabled = "mistralSourceAutoDetectionEnabled"
    static let hyMTModelID = "hyMTModelID"
    static let metaSpeakerLabelsEnabled = "metaSpeakerLabelsEnabled"
    static let isDubbingEnabled = "isDubbingEnabled"
    static let appleVoiceOutputEnabled = "appleVoiceOutputEnabled"
    static let providerVoiceOutputEnabled = "providerVoiceOutputEnabled"
    static let speechSynthesisModelID = "speechSynthesisModelID"
    static let qwenTTSVoiceName = "qwenTTSVoiceName"
    static let translatedVoiceVolume = "translatedVoiceVolume"
    static let appleTranslationQuality = "appleTranslationQuality"
    static let appleFastCaptionsEnabled = "appleFastCaptionsEnabled"
    static let appleProtectedTermsText = "appleProtectedTermsText"
    static let isJevSelectionEnabled = "isJevSelectionEnabled"
    static let isTranscriptLintEnabled = "isTranscriptLintEnabled"
    static let isTranscriptPersistenceEnabled = "isTranscriptPersistenceEnabled"
    static let floatingCaptionDisplayMode = "floatingCaptionDisplayMode"
    static let floatingCaptionTextSize = "floatingCaptionTextSize"
    static let floatingCaptionLineCount = "floatingCaptionLineCount"
    static let keepsFloatingCaptionAboveOtherWindows = "keepsFloatingCaptionAboveOtherWindows"
    static let alwaysShowFloatingCaptionControls = "alwaysShowFloatingCaptionControls"
    static let floatingCaptionStability = "floatingCaptionStability"
    static let floatingCaptionTextAlignment = "floatingCaptionTextAlignment"
    static let floatingCaptionCustomPointSize = "floatingCaptionCustomPointSize"
    static let floatingCaptionTextColorHex = "floatingCaptionTextColorHex"
    static let floatingCaptionBackgroundColorHex = "floatingCaptionBackgroundColorHex"
    static let floatingCaptionBackgroundOpacity = "floatingCaptionBackgroundOpacity"
    static let floatingCaptionStyle = "floatingCaptionStyle"
    static let paragraphBreakSilenceInterval = "paragraphBreakSilenceInterval"
    static let savedTranscriptContentMode = "savedTranscriptContentMode"
    static let sessionDurationMode = "sessionDurationMode"
    static let audioInputSource = "audioInputSource"
    static let systemWideAudioTapEnabled = "systemWideAudioTapEnabled"
    static let selectedMicrophoneInputDeviceID = "selectedMicrophoneInputDeviceID"
    static let isAppleSourceAutoDetectionEnabled = "isAppleSourceAutoDetectionEnabled"
    static let captionHistorySize = "captionHistorySize"
    static let cohereEnabled = "cohereEnabled"
    static let cohereTranscribeModel = "cohereTranscribeModel"
    static let cohereTranscriptMode = "cohereTranscriptMode"
    static let cohereCaptionPacing = "cohereCaptionPacing"
    static let coherePreviewTranslationEnabled = "coherePreviewTranslationEnabled"
    static let cohereSourceLanguageID = "cohereSourceLanguageID"
    static let cohereSourceAutoDetectionEnabled = "cohereSourceAutoDetectionEnabled"
    static let speechOutputDeviceID = "speechOutputDeviceID"
    static let speechOutputDeviceName = "speechOutputDeviceName"
}

private struct TranslationRequest {
    let requestID = UUID()
    let enqueuedAtUptime = ProcessInfo.processInfo.systemUptime
    let generation: Int
    let pipelineGeneration: UInt64
    let line: CaptionLine
    let sourceText: String
    let translationSourceText: String
    let source: LanguageOption
    let target: LanguageOption
    let preservesOrdering: Bool
    let bypassesDebounce: Bool
    let appleIdentity: AppleTranslationRequestIdentity?
    var jevInput: JevTranscriptSelectionInput? = nil

    var isAppleSilenceFallback: Bool {
        preservesOrdering && appleIdentity?.isFinal == false
    }
}

private struct ActiveTranslationRequest {
    let request: TranslationRequest
    var startedAtUptime: TimeInterval?
    var terminalStage: String?
    var didApply = false
    var hasCoalescedFinal = false
}

#if DEBUG
struct TranslationInvocationForTesting: Sendable {
    let text: String
    let progress: @MainActor @Sendable (String) -> Void
}
#endif

private struct PendingCaptionPresentation {
    let lineID: UUID
    let sourceText: String
    let isFinal: Bool
    let source: LanguageOption
    let target: LanguageOption
    let metadata: AppleSpeechRecognitionMetadata?
}

private struct PendingRecognizedCaption {
    let sourceText: String
    let recognizedLanguage: LanguageOption
    let confidence: Double
    let metadata: AppleSpeechRecognitionMetadata?
}

struct StartConfiguration: Equatable {
    let audioInputSource: AudioInputSource
    let microphoneDeviceUniqueID: String?
    let sourceLanguage: LanguageOption
    let targetLanguage: LanguageOption
    let selectedModel: IntelligenceModel
    let openAITranscriptionModel: OpenAIRealtimeTranscriptionModel
    let openAITranslationModel: OpenAIRealtimeTranslationModel
    let openAIRealtimeOptions: OpenAIRealtimeSessionOptions
    let geminiTranslationModel: GeminiTranslationModel
    let geminiLiveVoiceName: String
    let metaTranscriptionModel: MetaTranscriptionModel
    let nariTranscriptionModel: NariTranscriptionModel
    let grokTranscriptionModel: GrokTranscriptionModel
    let sonioxTranslationModel: SonioxTranslationModel
    let mistralTranscriptionModel: MistralTranscriptionModel
    let qwenTranslationModel: QwenTranslationModel
    let qwenWorkspaceID: String
    let qwenAudioOutputEnabled: Bool
    let usesNariSourceAutoDetection: Bool
    let usesGrokSourceAutoDetection: Bool
    let usesSonioxSourceAutoDetection: Bool
    let usesMistralSourceAutoDetection: Bool
    let azureMAIEnabled: Bool
    let azureSpeechEndpoint: String
    let azureTranscriptionModel: AzureTranscriptionModel
    let maiStreamingEndpoint: String
    let maiStreamingDeployment: String
    let usesMetaSpeakerLabels: Bool
    let usesAppleSourceAutoDetection: Bool
    let usesJevSelection: Bool
    let usesAppleFastCaptions: Bool
    let appleTranslationOptions: AppleTranslationOptions
    let hyMTEnabled: Bool
    let hyMTModel: HyMTLocalModel
    let hyMTTerminologyText: String
    let cohereEnabled: Bool
    let cohereTranscribeModel: CohereTranscribeModel
    let cohereTranscriptMode: CohereTranscriptMode
    let cohereCaptionPacing: CohereCaptionPacing
    let usesCohereSourceAutoDetection: Bool
    let usesSystemWideAudioTap: Bool

    init(
        audioInputSource: AudioInputSource,
        microphoneDeviceUniqueID: String?,
        sourceLanguage: LanguageOption,
        targetLanguage: LanguageOption,
        selectedModel: IntelligenceModel,
        openAITranscriptionModel: OpenAIRealtimeTranscriptionModel,
        openAITranslationModel: OpenAIRealtimeTranslationModel,
        openAIRealtimeOptions: OpenAIRealtimeSessionOptions = .init(),
        geminiTranslationModel: GeminiTranslationModel,
        geminiLiveVoiceName: String = "",
        metaTranscriptionModel: MetaTranscriptionModel = .off,
        qwenTranslationModel: QwenTranslationModel = .off,
        qwenWorkspaceID: String = "",
        qwenAudioOutputEnabled: Bool = false,
        grokTranscriptionModel: GrokTranscriptionModel = .off,
        usesGrokSourceAutoDetection: Bool = true,
        sonioxTranslationModel: SonioxTranslationModel = .off,
        usesSonioxSourceAutoDetection: Bool = true,
        mistralTranscriptionModel: MistralTranscriptionModel = .off,
        usesMistralSourceAutoDetection: Bool = true,
        nariTranscriptionModel: NariTranscriptionModel = .off,
        usesNariSourceAutoDetection: Bool = false,
        azureMAIEnabled: Bool = false,
        azureSpeechEndpoint: String = "",
        azureTranscriptionModel: AzureTranscriptionModel = .transcribe2,
        maiStreamingEndpoint: String = "",
        maiStreamingDeployment: String = "",
        usesMetaSpeakerLabels: Bool = true,
        usesAppleSourceAutoDetection: Bool,
        usesJevSelection: Bool = false,
        usesAppleFastCaptions: Bool = false,
        appleTranslationOptions: AppleTranslationOptions = .init(),
        hyMTEnabled: Bool = false,
        hyMTModel: HyMTLocalModel = .hyMT2_1_8B,
        hyMTTerminologyText: String = "",
        cohereEnabled: Bool = false,
        cohereTranscribeModel: CohereTranscribeModel = .transcribe2Nano,
        cohereTranscriptMode: CohereTranscriptMode = .clean,
        cohereCaptionPacing: CohereCaptionPacing = .modelDefault,
        usesCohereSourceAutoDetection: Bool = false,
        usesSystemWideAudioTap: Bool = false
    ) {
        self.audioInputSource = audioInputSource
        self.microphoneDeviceUniqueID = microphoneDeviceUniqueID
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.selectedModel = selectedModel
        self.openAITranscriptionModel = openAITranscriptionModel
        self.openAITranslationModel = openAITranslationModel
        self.openAIRealtimeOptions = openAIRealtimeOptions
        self.geminiTranslationModel = geminiTranslationModel
        self.geminiLiveVoiceName = geminiLiveVoiceName
        self.metaTranscriptionModel = metaTranscriptionModel
        self.qwenTranslationModel = qwenTranslationModel
        self.qwenWorkspaceID = qwenWorkspaceID
        self.qwenAudioOutputEnabled = qwenAudioOutputEnabled
        self.grokTranscriptionModel = grokTranscriptionModel
        self.usesGrokSourceAutoDetection = usesGrokSourceAutoDetection
        self.sonioxTranslationModel = sonioxTranslationModel
        self.usesSonioxSourceAutoDetection = usesSonioxSourceAutoDetection
        self.mistralTranscriptionModel = mistralTranscriptionModel
        self.usesMistralSourceAutoDetection = usesMistralSourceAutoDetection
        self.nariTranscriptionModel = nariTranscriptionModel
        self.usesNariSourceAutoDetection = usesNariSourceAutoDetection
        self.azureMAIEnabled = azureMAIEnabled
        self.azureSpeechEndpoint = azureSpeechEndpoint
        self.azureTranscriptionModel = azureTranscriptionModel
        self.maiStreamingEndpoint = maiStreamingEndpoint
        self.maiStreamingDeployment = maiStreamingDeployment
        self.usesMetaSpeakerLabels = usesMetaSpeakerLabels
        self.usesAppleSourceAutoDetection = usesAppleSourceAutoDetection
        self.usesJevSelection = usesJevSelection
        self.usesAppleFastCaptions = usesAppleFastCaptions
        self.appleTranslationOptions = appleTranslationOptions
        self.hyMTEnabled = hyMTEnabled
        self.hyMTModel = hyMTModel
        self.hyMTTerminologyText = hyMTTerminologyText
        self.cohereEnabled = cohereEnabled
        self.cohereTranscribeModel = cohereTranscribeModel
        self.cohereTranscriptMode = cohereTranscriptMode
        self.cohereCaptionPacing = cohereCaptionPacing
        self.usesCohereSourceAutoDetection = usesCohereSourceAutoDetection
        self.usesSystemWideAudioTap = usesSystemWideAudioTap
    }

    var isUsingGPTTranscriptionMode: Bool {
        openAITranscriptionModel.isSelectable
    }

    var isTranscribeOnlyMode: Bool {
        selectedModel == .appleSpeechOnly
            || isUsingGPTTranscriptionMode
            || geminiTranslationModel.isTranscription
    }

    var sampleRate: Int {
        openAITranscriptionModel.isEnabled
            || openAITranslationModel.usesRealtimeAudioTranslation
            || metaTranscriptionModel.isEnabled
            ? 24_000
            : 16_000
    }
}

enum PipelineLifecyclePhase: Equatable {
    case stopped
    case starting
    case running
}

enum PipelineStartValidation: Equatable {
    case valid
    case staleGeneration
    case configurationChanged
}

struct PipelineLifecycleState {
    private(set) var generation: UInt64 = 0
    private(set) var phase = PipelineLifecyclePhase.stopped
    private(set) var startConfiguration: StartConfiguration?

    mutating func beginStart(configuration: StartConfiguration) -> UInt64 {
        generation &+= 1
        phase = .starting
        startConfiguration = configuration
        return generation
    }

    mutating func validateStart(
        generation expectedGeneration: UInt64,
        currentConfiguration: StartConfiguration
    ) -> PipelineStartValidation {
        guard generation == expectedGeneration, phase == .starting else {
            return .staleGeneration
        }
        guard startConfiguration == currentConfiguration else {
            generation &+= 1
            phase = .stopped
            startConfiguration = nil
            return .configurationChanged
        }
        return .valid
    }

    mutating func markRunning(
        generation expectedGeneration: UInt64,
        currentConfiguration: StartConfiguration
    ) -> PipelineStartValidation {
        let validation = validateStart(
            generation: expectedGeneration,
            currentConfiguration: currentConfiguration
        )
        if validation == .valid {
            phase = .running
        }
        return validation
    }

    mutating func fail(generation expectedGeneration: UInt64) -> Bool {
        guard generation == expectedGeneration, phase != .stopped else {
            return false
        }
        stop()
        return true
    }

    mutating func failCurrent() -> Bool {
        guard phase != .stopped else { return false }
        stop()
        return true
    }

    mutating func stop() {
        generation &+= 1
        phase = .stopped
        startConfiguration = nil
    }

    func acceptsSample(generation expectedGeneration: UInt64) -> Bool {
        generation == expectedGeneration && phase == .running
    }

    func isActive(generation expectedGeneration: UInt64) -> Bool {
        generation == expectedGeneration && phase != .stopped
    }
}

private enum PipelineStartError: LocalizedError {
    case configurationChanged

    var errorDescription: String? {
        switch self {
        case .configurationChanged:
            AppText.localized(
                english: "Capture settings changed while starting. Start again.",
                korean: "시작하는 동안 캡처 설정이 변경되었습니다. 다시 시작해 주세요.",
                japanese: "開始中にキャプチャ設定が変更されました。もう一度開始してください。",
                chineseSimplified: "启动期间捕获设置已更改。请重新启动。"
            )
        }
    }
}

private struct RealtimeAudioTransportError: LocalizedError {
    let degradation: RealtimeAudioTransportDegradation

    var errorDescription: String? {
        AppText.localized(
            english: "Realtime audio could not keep up, so capture was stopped to avoid missing captions.",
            korean: "실시간 오디오 전송이 입력을 따라가지 못해 자막 누락을 막기 위해 캡처를 중지했습니다.",
            japanese: "リアルタイム音声転送が入力に追いつかなかったため、字幕の欠落を防ぐためにキャプチャを停止しました。",
            chineseSimplified: "实时音频传输无法跟上输入，已停止捕获以避免字幕缺失。"
        )
    }
}

private final class AudioSamplePipelineRegistry: @unchecked Sendable {
    private struct Pipeline {
        let generation: UInt64
        let transcriber: LiveSpeechTranscriber
        let openAITranscriber: OpenAIRealtimeTranscriber
        let geminiLiveTranslator: GeminiLiveTranslationService
        let azureMAITranscriber: AzureMAITranscriber
        let metaVoiceTranscriber: MetaVoiceTranscribeService
        let grokTranscriber: GrokRealtimeTranscriber
        let sonioxService: SonioxRealtimeTranslationService
        let mistralTranscriber: MistralRealtimeTranscriber
        let nariTranscriber: NariRealtimeTranscriber
        let qwenTranslator: QwenRealtimeTranslationService
        let cohereTranscriber: CohereLiveTranscriber
    }

    private let condition = NSCondition()
    private var pipeline: Pipeline?
    private var inFlightAppendCount = 0

    func publish(
        generation: UInt64,
        transcriber: LiveSpeechTranscriber,
        openAITranscriber: OpenAIRealtimeTranscriber,
        geminiLiveTranslator: GeminiLiveTranslationService,
        metaVoiceTranscriber: MetaVoiceTranscribeService,
        azureMAITranscriber: AzureMAITranscriber,
        grokTranscriber: GrokRealtimeTranscriber,
        sonioxService: SonioxRealtimeTranslationService,
        mistralTranscriber: MistralRealtimeTranscriber,
        nariTranscriber: NariRealtimeTranscriber,
        qwenTranslator: QwenRealtimeTranslationService,
        cohereTranscriber: CohereLiveTranscriber
    ) {
        condition.lock()
        pipeline = Pipeline(
            generation: generation,
            transcriber: transcriber,
            openAITranscriber: openAITranscriber,
            geminiLiveTranslator: geminiLiveTranslator,
            azureMAITranscriber: azureMAITranscriber,
            metaVoiceTranscriber: metaVoiceTranscriber,
            grokTranscriber: grokTranscriber,
            sonioxService: sonioxService,
            mistralTranscriber: mistralTranscriber,
            nariTranscriber: nariTranscriber,
            qwenTranslator: qwenTranslator,
            cohereTranscriber: cohereTranscriber
        )
        condition.unlock()
    }

    func clear() {
        condition.lock()
        pipeline = nil
        while inFlightAppendCount > 0 {
            condition.wait()
        }
        condition.unlock()
    }

    func append(_ sampleBuffer: CMSampleBuffer, generation: UInt64) {
        condition.lock()
        guard let pipeline, pipeline.generation == generation else {
            condition.unlock()
            return
        }
        inFlightAppendCount += 1
        condition.unlock()
        defer {
            condition.lock()
            inFlightAppendCount -= 1
            if inFlightAppendCount == 0 {
                condition.broadcast()
            }
            condition.unlock()
        }

        // Release the lock before PCM/Base64/JSON/WebSocket work so capture callbacks do not stall
        // teardown checks or other writers, while clear() still waits for active appends to drain.
        pipeline.transcriber.append(sampleBuffer)
        pipeline.openAITranscriber.append(sampleBuffer)
        pipeline.geminiLiveTranslator.append(sampleBuffer)
        pipeline.metaVoiceTranscriber.append(sampleBuffer)
        pipeline.azureMAITranscriber.append(sampleBuffer)
        pipeline.grokTranscriber.append(sampleBuffer)
        pipeline.sonioxService.append(sampleBuffer)
        pipeline.mistralTranscriber.append(sampleBuffer)
        pipeline.nariTranscriber.append(sampleBuffer)
        pipeline.qwenTranslator.append(sampleBuffer)
        pipeline.cohereTranscriber.append(sampleBuffer)
    }
}

private struct OpenAITerminalTranscript: Sendable {
    let text: String
    let language: LanguageOption
    let confidence: Double
    let transcriber: OpenAIRealtimeTranscriber
}

private final class OpenAITerminalTranscriptMailbox: @unchecked Sendable {
    private let lock = NSLock()
    private var transcripts: [OpenAITerminalTranscript] = []

    func append(_ transcript: OpenAITerminalTranscript) {
        lock.lock()
        transcripts.append(transcript)
        lock.unlock()
    }

    func drain() -> [OpenAITerminalTranscript] {
        lock.lock()
        let drained = transcripts
        transcripts.removeAll()
        lock.unlock()
        return drained
    }
}

struct AutoDetectionLanguageChangeConfirmation: Equatable {
    let currentLanguage: LanguageOption
    let detectedLanguage: LanguageOption
    let targetLanguage: LanguageOption
    let sourceText: String
    let confidence: Double
}

enum AutoDetectionLanguageChangePolicy {
    static func shouldRequestConfirmation(
        isAutoDetectionEnabled: Bool,
        activeLanguage: LanguageOption?,
        detectedLanguage: LanguageOption,
        confidence: Double,
        hadLongSilence: Bool,
        hasVisibleTranscript: Bool,
        minimumSwitchConfidence: Double
    ) -> Bool {
        guard isAutoDetectionEnabled,
              hasVisibleTranscript,
              hadLongSilence,
              confidence >= minimumSwitchConfidence,
              let activeLanguage,
              activeLanguage != detectedLanguage
        else {
            return false
        }

        return true
    }
}

@Observable
@MainActor
final class TranslationSessionStore {
    private static let maxTranslationCacheEntries = 2_000
    private static let largeTranscriptPresentationCharacterLimit = 4_000
    private static let largeTranscriptPresentationInterval: TimeInterval = 0.35
    private static let largeTranscriptRecognitionDeliveryInterval: TimeInterval = 0.25
    private static let appleCaptionRolloverCharacterLimit = 600
    private static let appleCaptionRolloverSilenceCharacterLimit = 160
    private static let appleCaptionRolloverMinimumUnits = 2
    private static let appleRolloverReplayGuardUnitCount = 2
    private static let translationCacheHitYieldInterval = 32
    private static let largeTranscriptTranslationCharacterLimit = 4_000
    private static let veryLargeTranscriptTranslationCharacterLimit = 10_000
    private static let defaultTranscriptCheckpointInterval: TimeInterval = 30
    private static let transcribeOnlyNoticeDisplayDuration: TimeInterval = 10
    static let geminiSessionRefreshInterval: TimeInterval = 570
    private static let geminiLiveCaptionRolloverByteCount = 4_000
    private static let openAIRealtimeCaptionRolloverByteCount = 4_000
    private static let openAIMaxReconnectAttempts = 2
    private static let openAIMaxNonFatalDroppedChunks = 64
    static let metaSessionRefreshInterval: TimeInterval = 3_300
    private static let appleAutoDetectionMinimumConfidence = 0.35
    private static let appleAutoDetectionLanguageSwitchMinimumConfidence = 0.72
    private static let isAppleSourceAutoDetectionTemporarilyDisabled = true

    private static let leadingCommaRegex = try! NSRegularExpression(pattern: #"(^|[\s,，])[,，]{1,}(\s*[,，]+)*"#)
    private static let spaceBeforePunctuationRegex = try! NSRegularExpression(pattern: #"\s+([,.!?。！？])"#)
    private static let spaceAfterPunctuationRegex = try! NSRegularExpression(pattern: #"([,.!?])(?=\S)"#)
    private static let nonSpellableWordCharacterRegex = try! NSRegularExpression(pattern: #"[/\\@#_]"#)

    private enum CaptionRolloverContext {
        case sentenceBoundary
        case longSilence
    }

    var isRunning = false { didSet { if !isRunning { cancelSpeechDeadlines() } } }
    var isStarting = false
    var isPaused = false { didSet { if isPaused { cancelSpeechDeadlines() } } }
    var speechSynthesisModel = SpeechSynthesisModel.appleSystem {
        didSet {
            guard speechSynthesisModel != oldValue else { return }
            persistSelectedSettings()
            stopSpeaking()
        }
    }
    var isDubbingEnabled = false {
        didSet {
            guard isDubbingEnabled != oldValue else { return }
            if !isApplyingVoiceOutputDefault {
                rememberVoiceOutputPreference(isDubbingEnabled)
            }
            persistSelectedSettings()
            if isDubbingEnabled {
                if isUsingProviderRealtimeTranslation {
                    openAIRealtimeAudioOutput.stop()
                } else {
                    primeDubbingBaselineToCurrentTranslation()
                }
            } else {
                stopSpeaking()
                dubbingSpeechProgress.reset()
            }
        }
    }
    var translatedVoiceVolume = 1.0 {
        didSet {
            let clampedVolume = Self.clampedVolume(translatedVoiceVolume)
            guard translatedVoiceVolume == clampedVolume else {
                translatedVoiceVolume = clampedVolume
                return
            }

            persistSingleSetting { $0.set(translatedVoiceVolume, forKey: SettingsKey.translatedVoiceVolume) }
            applyTranslatedVoiceVolume()
        }
    }
    private var standardSourceLanguage = LanguageOption.english
    private var storedCohereSourceLanguage: LanguageOption?
    var sourceLanguage: LanguageOption {
        get { isUsingCohere ? storedCohereSourceLanguage ?? standardSourceLanguage : standardSourceLanguage }
        set {
            if isUsingCohere {
                storedCohereSourceLanguage = newValue
            } else {
                standardSourceLanguage = newValue
            }
            persistSelectedSettings()
            resetTranslationCache()
            resetDubbingProgress()
            refreshModelAvailability()
            syncLiveOutputModeWithLanguagePair()
        }
    }
    var sourceLanguageChoices: [LanguageOption] {
        isUsingCohere ? CohereLanguage.languageOptions : LanguageOption.supported
    }
    var targetLanguage = LanguageOption.supported[1] {
        didSet {
            persistSelectedSettings()
            resetTranslationCache()
            resetDubbingProgress()
            refreshModelAvailability()
            syncLiveOutputModeWithLanguagePair()
        }
    }
    var selectedModel = IntelligenceModel.appleSystem {
        didSet {
            guard selectedModel != oldValue else { return }
            persistSelectedSettings()
            resetTranslationCache()
            resetDubbingProgress()
            refreshModelAvailability()
        }
    }
    private var hyMTEnabled = false
    var isUsingHyMT: Bool {
        get { hyMTEnabled }
        set {
            guard !isRunning, !isStarting, newValue != hyMTEnabled else { return }
            performBatchedSettingsUpdate {
                hyMTEnabled = newValue
                if newValue {
                    deactivateOtherProviders(keeping: .hyMT)
                    if !isRestoringSelectedSettings {
                        if selectedModel != .appleSystem {
                            selectedModel = .appleSystem
                        }
                        restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                    }
                } else {
                    Task { await hyMTTranslator.unload() }
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
            }
        }
    }
    private var storedHyMTModel: HyMTLocalModel = .hyMT2_1_8B
    var selectedHyMTModel: HyMTLocalModel {
        get { storedHyMTModel }
        set { selectHyMTModel(newValue) }
    }
    private(set) var isHyMTModelInstalled = false
    private(set) var isHyMTModelChecking = false
    private(set) var isHyMTModelDownloading = false
    private(set) var hyMTDownloadProgress = 0.0
    private(set) var hyMTModelMessage: String?
    @ObservationIgnored private var hyMTModelTask: Task<Void, Never>?
    private let hyMTTranslator = HyMTTranslationService()
    private(set) var isFinishingHyMT = false
    @ObservationIgnored private var hyMTFinishTask: Task<Void, Never>?
    private var storedHyMTTerminologyText = ""
    var hyMTTerminologyText: String {
        get { storedHyMTTerminologyText }
        set {
            guard !isRunning, !isStarting, !isFinishingHyMT else { return }
            let bounded = String(newValue.prefix(4_000))
            guard bounded != storedHyMTTerminologyText else { return }
            storedHyMTTerminologyText = bounded
            persistSelectedSettings()
            resetTranslationCache()
        }
    }
    private struct CompletedHyMTTranslation {
        let sourceText: String
        let translatedText: String
        let sourceLanguageID: String
        let targetLanguageID: String
    }
    private var completedHyMTTranslations: [UUID: CompletedHyMTTranslation] = [:]
    private var hyMTTranslationFailureMessage: String?
#if DEBUG
    var hyMTTranslationForTesting: (@MainActor (String) async throws -> String)?
    var hyMTStopTimeoutForTesting: Duration?
    var hyMTCaptureStopForTesting: (@MainActor @Sendable () async -> Void)?
#endif

    func useHyMTMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            isUsingHyMT = true
            applyAppleVoiceOutputDefault()
            if sourceLanguage == targetLanguage {
                targetLanguage = fallbackTargetLanguage(excluding: sourceLanguage, preferred: .korean)
            }
            refreshHyMTModel()
        }
    }

    func selectHyMTModel(_ model: HyMTLocalModel) {
        guard !isRunning, !isStarting, !isFinishingHyMT,
              !isHyMTModelDownloading,
              model != storedHyMTModel else { return }
        hyMTModelTask?.cancel()
        hyMTModelTask = nil
        isHyMTModelChecking = false
        storedHyMTModel = model
        isHyMTModelInstalled = false
        hyMTDownloadProgress = 0
        hyMTModelMessage = nil
        Task { await hyMTTranslator.unload() }
        persistSelectedSettings()
        resetTranslationCache()
        refreshHyMTModel()
    }

    func refreshHyMTModel() {
        guard !isHyMTModelDownloading, !isHyMTModelChecking else { return }
        let model = storedHyMTModel
        isHyMTModelChecking = true
        hyMTModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.storedHyMTModel == model {
                    isHyMTModelChecking = false
                    hyMTModelTask = nil
                }
            }
            do {
                let installed = try await HyMTModelStore.store(for: model).installedModel()
                guard !Task.isCancelled, self.storedHyMTModel == model else { return }
                isHyMTModelInstalled = installed != nil
                if isHyMTModelInstalled { hyMTModelMessage = nil }
            } catch {
                guard !Task.isCancelled, self.storedHyMTModel == model else { return }
                isHyMTModelInstalled = false
                hyMTModelMessage = error.localizedDescription
            }
        }
    }

    func downloadHyMTModel() {
        guard !isRunning, !isStarting, !isHyMTModelDownloading, !isHyMTModelChecking else { return }
        let model = storedHyMTModel
        isHyMTModelDownloading = true
        hyMTDownloadProgress = 0
        hyMTModelMessage = nil
        hyMTModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.storedHyMTModel == model {
                    isHyMTModelDownloading = false
                    hyMTModelTask = nil
                }
            }
            do {
                _ = try await HyMTModelStore.store(for: model).install { [weak self] value in
                    Task { @MainActor in
                        guard let self, self.isHyMTModelDownloading, self.storedHyMTModel == model else { return }
                        self.hyMTDownloadProgress = value
                    }
                }
                guard !Task.isCancelled, self.storedHyMTModel == model else { return }
                isHyMTModelInstalled = true
                hyMTDownloadProgress = 1
            } catch {
                if !Task.isCancelled, self.storedHyMTModel == model { hyMTModelMessage = error.localizedDescription }
            }
        }
    }

    func cancelHyMTModelDownload() { hyMTModelTask?.cancel() }

    func removeHyMTModel() {
        guard !isRunning, !isStarting, !isHyMTModelDownloading, !isHyMTModelChecking else { return }
        let model = storedHyMTModel
        isHyMTModelChecking = true
        hyMTModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.storedHyMTModel == model {
                    isHyMTModelChecking = false
                    hyMTModelTask = nil
                }
            }
            do {
                await hyMTTranslator.unload()
                try await HyMTModelStore.store(for: model).remove()
                guard !Task.isCancelled, self.storedHyMTModel == model else { return }
                isHyMTModelInstalled = false
                hyMTModelMessage = nil
                resetTranslationCache()
            } catch {
                if self.storedHyMTModel == model { hyMTModelMessage = error.localizedDescription }
            }
        }
    }

    private var cohereEnabled = false
    var isUsingCohere: Bool {
        get { cohereEnabled }
        set {
            guard !isRunning, !isStarting, newValue != cohereEnabled else { return }
            performBatchedSettingsUpdate {
                cohereEnabled = newValue
                if newValue {
                    deactivateOtherProviders(keeping: .cohere)
                    if !isRestoringSelectedSettings {
                        if selectedModel != .appleSystem {
                            selectedModel = .appleSystem
                        }
                        restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                    }
                } else {
                    Task { await CohereTranscribePipeline.shared.unload() }
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
            }
        }
    }
    private var storedCohereTranscribeModel = CohereTranscribeModel.transcribe2Nano
    var cohereTranscribeModel: CohereTranscribeModel {
        get { storedCohereTranscribeModel }
        set {
            guard !isRunning, !isStarting, !isCohereModelChecking, !isCohereModelDownloading,
                  newValue != storedCohereTranscribeModel else { return }
            storedCohereTranscribeModel = newValue
            isCohereModelInstalled = false
            cohereModelMessage = nil
            persistSelectedSettings()
            refreshCohereModel()
        }
    }
    private var storedCohereTranscriptMode = CohereTranscriptMode.clean
    var cohereTranscriptMode: CohereTranscriptMode {
        get { storedCohereTranscriptMode }
        set {
            guard !isRunning, !isStarting, newValue != storedCohereTranscriptMode else { return }
            storedCohereTranscriptMode = newValue
            persistSelectedSettings()
        }
    }
    private var storedCohereCaptionPacing = CohereCaptionPacing.modelDefault
    var cohereCaptionPacing: CohereCaptionPacing {
        get { storedCohereCaptionPacing }
        set {
            guard !isRunning, !isStarting, newValue != storedCohereCaptionPacing else { return }
            storedCohereCaptionPacing = newValue
            persistSelectedSettings()
        }
    }
    private var storedCoherePreviewTranslationEnabled = false
    var coherePreviewTranslationEnabled: Bool {
        get { storedCoherePreviewTranslationEnabled }
        set {
            guard !isRunning, !isStarting, newValue != storedCoherePreviewTranslationEnabled else { return }
            storedCoherePreviewTranslationEnabled = newValue
            persistSelectedSettings()
        }
    }
    var supportsCoherePreviewTranslation: Bool {
        !isCohereSourceAutoDetectionEnabled && cohereCaptionPacing.showsPreviews(for: cohereTranscribeModel)
    }
    private var storedCohereSourceAutoDetectionEnabled = false
    var isCohereSourceAutoDetectionEnabled: Bool {
        get { storedCohereSourceAutoDetectionEnabled }
        set {
            guard !isRunning, !isStarting, newValue != storedCohereSourceAutoDetectionEnabled else { return }
            storedCohereSourceAutoDetectionEnabled = newValue
            persistSelectedSettings()
        }
    }
    private(set) var isCohereModelInstalled = false
    private(set) var isCohereModelChecking = false
    private(set) var isCohereModelDownloading = false
    private(set) var cohereDownloadProgress = 0.0
    private(set) var cohereModelMessage: String?
    @ObservationIgnored private var cohereModelTask: Task<Void, Never>?
    var isFinishingCohere = false
    @ObservationIgnored private var cohereFinishTask: Task<Void, Never>?
    @ObservationIgnored private var cohereTranscriber = CohereLiveTranscriber()
    @ObservationIgnored private var coherePreviewLineID: UUID?
    @ObservationIgnored private var coherePreviewTranslationTask: Task<Void, Never>?
    @ObservationIgnored private var coherePreviewPrefix: String?
    @ObservationIgnored private lazy var coherePreviewTranslator = AppleTranslationService()
    private var cohereSavedTranscriptText = ""
#if DEBUG
    var cohereTranslationForTesting: (@MainActor (String) async throws -> String)?
    var cohereTranscribeChunkForTesting: CohereLiveTranscriber.ChunkTranscriber?
    var cohereModelAvailabilityForTesting: (@MainActor (CohereTranscribeModel) async throws -> Bool)?
#endif

    func useCohereMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            isUsingCohere = true
            applyAppleVoiceOutputDefault()
            if !isCohereSourceAutoDetectionEnabled, sourceLanguage == targetLanguage {
                targetLanguage = fallbackTargetLanguage(excluding: sourceLanguage, preferred: .korean)
            }
            refreshCohereModel()
        }
    }

    func refreshCohereModel() {
        guard !isPreparingApplicationTermination, !isCohereModelChecking, !isCohereModelDownloading else { return }
        isCohereModelChecking = true
        let targetModel = cohereTranscribeModel
        cohereModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isCohereModelChecking = false
                self.cohereModelTask = nil
            }
            do {
                let installed = try await self.isCohereModelAvailable(targetModel)
                guard !Task.isCancelled else { return }
                self.isCohereModelInstalled = installed
                if installed { self.cohereModelMessage = nil }
            } catch {
                guard !Task.isCancelled else { return }
                self.isCohereModelInstalled = false
                self.cohereModelMessage = error.localizedDescription
            }
        }
    }

    private func isCohereModelAvailable(_ model: CohereTranscribeModel) async throws -> Bool {
#if DEBUG
        if let cohereModelAvailabilityForTesting {
            return try await cohereModelAvailabilityForTesting(model)
        }
#endif
        let store = await CohereTranscribeModelStore.shared(for: model)
        return try await store.installedDirectory() != nil
    }

    func downloadCohereModel() {
        guard !isRunning, !isStarting, !isCohereModelDownloading, !isCohereModelChecking else { return }
        isCohereModelDownloading = true
        cohereDownloadProgress = 0
        cohereModelMessage = nil
        let targetModel = cohereTranscribeModel
        cohereModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isCohereModelDownloading = false
                self.cohereModelTask = nil
            }
            do {
                let store = await CohereTranscribeModelStore.shared(for: targetModel)
                _ = try await store.install { [weak self] value in
                    Task { @MainActor in
                        guard let self, self.isCohereModelDownloading else { return }
                        self.cohereDownloadProgress = value
                    }
                }
                guard !Task.isCancelled else { return }
                if self.cohereTranscribeModel == targetModel {
                    self.isCohereModelInstalled = true
                }
                self.cohereDownloadProgress = 1
            } catch {
                if !Task.isCancelled {
                    self.cohereModelMessage = error.localizedDescription
                }
            }
        }
    }

    func cancelCohereModelDownload() {
        guard isCohereModelDownloading else { return }
        cohereModelTask?.cancel()
    }

    func removeCohereModel() {
        guard !isRunning, !isStarting, !isCohereModelDownloading, !isCohereModelChecking else { return }
        isCohereModelChecking = true
        let targetModel = cohereTranscribeModel
        cohereModelTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isCohereModelChecking = false
                self.cohereModelTask = nil
            }
            do {
                await CohereTranscribePipeline.shared.unload()
                let store = await CohereTranscribeModelStore.shared(for: targetModel)
                try await store.remove()
                guard self.cohereTranscribeModel == targetModel else { return }
                self.isCohereModelInstalled = false
                self.cohereModelMessage = nil
            } catch {
                self.cohereModelMessage = error.localizedDescription
            }
        }
    }

    @ObservationIgnored private var isApplyingAsyncKeychainSnapshot = false
    @ObservationIgnored private var mutatedAPIKeyProperties: Set<String> = []
    @ObservationIgnored private var pendingCoalescedSettingsPersistTask: Task<Void, Never>?
    @ObservationIgnored private let transcriptAutosaveQueue = DispatchQueue(label: "AirTranslate.TranscriptAutosave", qos: .utility)
    @ObservationIgnored private var lastAutosaveSignature: (baseFileName: String, source: String, translation: String)?
    @ObservationIgnored private var cachedTranscriptPreviews: [String: (date: Date, size: Int64, preview: String)] = [:]
    @ObservationIgnored private var savedTranscriptLoadGeneration: UInt64 = 0

    var hasOpenAIAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("openAI") } }
    }
    var hasGeminiAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("gemini") } }
    }
    var hasAzureSpeechAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("azure") } }
    }
    var hasOpenRouterAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("openRouter") } }
    }
    var hasJevAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("jev") } }
    }
    var jevSelectionStatus = JevCopy.ready
    @ObservationIgnored private let jevSelector = JevTranscriptSelector()
    // 이미 큐에 있던 확정 요청의 판단만 다음 번역까지 보관한다. 다른 세션이나 입력에 재사용하지 않는다.
    @ObservationIgnored private var bufferedJevSelections: [UUID: JevTranscriptSelection] = [:]
    var hasNariAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("nari") } }
    }
    var nariTranscriptionModel = NariTranscriptionModel.off {
        didSet {
            guard nariTranscriptionModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if nariTranscriptionModel.isEnabled {
                    deactivateOtherProviders(keeping: .nari)
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
                if !nariTranscriptionModel.isLegacyFreeEndpoint,
                   statusMessage == NariCopy.legacyFreeModelEnded {
                    dismissCaptureStartFailure()
                    statusMessage = AppText.ready
                }
            }
        }
    }
    var isNariSourceAutoDetectionEnabled = false {
        didSet { persistSelectedSettings() }
    }
    var isFinishingNariSTT = false
    var isReconnectingNariSTT = false
    @ObservationIgnored private var nariTranscriber = NariRealtimeTranscriber()
    @ObservationIgnored private var nariTransitionTask: Task<Void, Never>?
#if DEBUG
    var nariTranslationForTesting: (@MainActor (String) async throws -> String)?
#endif
    private var nariTurnLineIDs: [String: UUID] = [:]
    private var nariFinalizedItemIDs: Set<String> = []
    private var nariItemOrder: [String] = []
    private var nariSavedTranscriptText = ""
    var hasQwenAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("qwen") } }
    }
    var qwenWorkspaceID = "" {
        didSet { persistSelectedSettings() }
    }
    var qwenTTSVoiceName = SpeechSynthesisModel.defaultQwenTTSVoiceID {
        didSet { persistSelectedSettings() }
    }
    private(set) var preferredQwenModel = QwenTranslationModel.liveTranslateFlashRealtime
    var qwenTranslationModel = QwenTranslationModel.off {
        didSet {
            guard qwenTranslationModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if qwenTranslationModel.isEnabled {
                    preferredQwenModel = qwenTranslationModel
                    deactivateOtherProviders(keeping: .qwen)
                    if !isRestoringSelectedSettings {
                        if selectedModel != .appleSystem {
                            selectedModel = .appleSystem
                        }
                        if qwenTranslationModel == .audio4ASRStreaming, !isTranscribeOnlyMode, sourceLanguage == targetLanguage {
                            updateLanguagePair(
                                source: sourceLanguage,
                                target: fallbackTargetLanguage(excluding: sourceLanguage, preferred: .korean)
                            )
                        }
                        restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                    }
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
                if oldValue.isEnabled, !isRunning, !isStarting,
                   captureStartFailureMessage == QwenCopy.configurationRequired(for: oldValue) {
                    if qwenTranslationModel.isEnabled && !hasQwenConfiguration {
                        presentCaptureStartFailure(
                            QwenCopy.configurationRequired(for: qwenTranslationModel),
                            recoveryAction: .apiKeys
                        )
                    } else {
                        dismissCaptureStartFailure()
                        if statusMessage == QwenCopy.configurationRequired(for: oldValue) { statusMessage = AppText.ready }
                    }
                }
            }
        }
    }
    var isFinishingQwenTranslation = false
    var isReconnectingQwenTranslation = false
    private var qwenVoiceOutputEnabled = false
    @ObservationIgnored private var qwenTranslator = QwenRealtimeTranslationService()
    @ObservationIgnored private var qwenTransitionTask: Task<Void, Never>?
    private var qwenSourceTranscript = QwenCaptionTranscript()
    private var qwenTranslationTranscript = QwenCaptionTranscript()
    private var qwenASRStreamingSavedTranscriptText = ""

    var isUsingQwenTranslation: Bool { qwenTranslationModel.isEnabled }
    var isUsingQwenRealtimeTranslation: Bool { qwenTranslationModel.isRealtimeTranslation }
    var isUsingQwenASRStreaming: Bool { qwenTranslationModel.usesStreamingASRProtocol }
    var hasQwenConfiguration: Bool {
        let model = qwenTranslationModel.isEnabled ? qwenTranslationModel : preferredQwenModel
        let hasRequiredWorkspace = !model.requiresWorkspaceID || QwenTranslationModel.isValidWorkspaceID(qwenWorkspaceID)
        return hasQwenAPIKey && hasRequiredWorkspace
    }

    var hasSonioxAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("soniox") } }
    }
    var sonioxTranslationModel = SonioxTranslationModel.off {
        didSet {
            guard sonioxTranslationModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if sonioxTranslationModel.isEnabled {
                    deactivateOtherProviders(keeping: .soniox)
                    if !isRestoringSelectedSettings {
                        if selectedModel != .appleSystem {
                            selectedModel = .appleSystem
                        }
                        restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                    }
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
                if oldValue.isEnabled, !sonioxTranslationModel.isEnabled,
                   !isRunning, !isStarting,
                   let failure = captureStartFailureMessage,
                   failure == SonioxCopy.configurationRequired || failure == SonioxCopy.languageUnsupported {
                    dismissCaptureStartFailure()
                    if statusMessage == failure { statusMessage = AppText.ready }
                }
            }
        }
    }
    var isSonioxSourceAutoDetectionEnabled = true {
        didSet { persistSelectedSettings() }
    }
    var isFinishingSoniox = false
    var isReconnectingSoniox = false
    @ObservationIgnored private var sonioxService = SonioxRealtimeTranslationService()
    @ObservationIgnored private var sonioxTransitionTask: Task<Void, Never>?
    private var sonioxTurnLineIDs: [String: UUID] = [:]
    private var sonioxFinalizedSourceItemIDs: Set<String> = []
    private var sonioxFinalizedTranslationItemIDs: Set<String> = []
    private var sonioxItemOrder: [String] = []
    private var sonioxSavedSourceText = ""
    private var sonioxSavedTranslationText = ""

    var hasMistralAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("mistral") } }
    }
    var mistralTranscriptionModel = MistralTranscriptionModel.off {
        didSet {
            guard mistralTranscriptionModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if mistralTranscriptionModel.isEnabled {
                    deactivateOtherProviders(keeping: .mistral)
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
                if oldValue.isEnabled, !mistralTranscriptionModel.isEnabled,
                   !isRunning, !isStarting,
                   let failure = captureStartFailureMessage,
                   failure == MistralCopy.configurationRequired || failure == MistralCopy.languageUnsupported {
                    dismissCaptureStartFailure()
                    if statusMessage == failure { statusMessage = AppText.ready }
                }
            }
        }
    }
    var isMistralSourceAutoDetectionEnabled = true {
        didSet { persistSelectedSettings() }
    }
    var isFinishingMistralSTT = false
    var isReconnectingMistralSTT = false
    @ObservationIgnored private var mistralTranscriber = MistralRealtimeTranscriber()
    @ObservationIgnored private var mistralTransitionTask: Task<Void, Never>?
#if DEBUG
    var mistralTranslationForTesting: (@MainActor (String) async throws -> String)?
#endif
    private var mistralTurnLineIDs: [String: UUID] = [:]
    private var mistralFinalizedItemIDs: Set<String> = []
    private var mistralItemOrder: [String] = []
    private var mistralSavedTranscriptText = ""

    var hasGrokAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("grok") } }
    }
    var grokTranscriptionModel = GrokTranscriptionModel.off {
        didSet {
            guard grokTranscriptionModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if grokTranscriptionModel.isEnabled {
                    deactivateOtherProviders(keeping: .grok)
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
                if oldValue.isEnabled, !grokTranscriptionModel.isEnabled,
                   !isRunning, !isStarting,
                   let failure = captureStartFailureMessage,
                   failure == GrokCopy.configurationRequired || failure == GrokCopy.languageUnsupported {
                    dismissCaptureStartFailure()
                    if statusMessage == failure { statusMessage = AppText.ready }
                }
            }
        }
    }
    var isGrokSourceAutoDetectionEnabled = true {
        didSet { persistSelectedSettings() }
    }
    var isFinishingGrokSTT = false
    var isReconnectingGrokSTT = false
    @ObservationIgnored private var grokTranscriber = GrokRealtimeTranscriber()
    @ObservationIgnored private var grokTransitionTask: Task<Void, Never>?
#if DEBUG
    var grokTranslationForTesting: (@MainActor (String) async throws -> String)?
#endif
    private var grokTurnLineIDs: [String: UUID] = [:]
    private var grokFinalizedItemIDs: Set<String> = []
    private var grokItemOrder: [String] = []
    private var grokSavedTranscriptText = ""
    private var selectedAzureTranscriptionModel = AzureTranscriptionModel.transcribe2
    var azureTranscriptionModel: AzureTranscriptionModel {
        get { selectedAzureTranscriptionModel }
        set {
            guard !isRunning, !isStarting, selectedAzureTranscriptionModel != newValue else { return }
            selectedAzureTranscriptionModel = newValue
            persistSelectedSettings()
        }
    }
    var maiStreamingEndpoint = "" { didSet { persistSelectedSettings() } }
    var maiStreamingDeployment = "" { didSet { persistSelectedSettings() } }
    var azureSelectedEndpoint: String { azureTranscriptionModel.isStreaming ? maiStreamingEndpoint : azureSpeechEndpoint }
    var hasValidAzureEndpoint: Bool { (try? azureTranscriptionModel.validateEndpoint(azureSelectedEndpoint)) != nil }
    var hasAzureConfiguration: Bool {
        hasValidAzureEndpoint && (!azureTranscriptionModel.isStreaming || !maiStreamingDeployment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    var maiVoiceName = "" {
        didSet { persistSelectedSettings(); stopSpeaking() }
    }
    private(set) var availableMAIVoices: [String] = []
    private(set) var maiVoiceCatalogMessage: String?

    func refreshMAIVoices() async {
        guard speechSynthesisModel.isMAIVoice else { return }
        let model = speechSynthesisModel
        let languageID = targetLanguage.id
        maiVoiceCatalogMessage = MAIVoiceCopy.loadingVoices
        availableMAIVoices = []
        do {
            let voices = try await MAIVoiceCatalog.shared.voices(for: model)
            guard !Task.isCancelled, model == speechSynthesisModel, languageID == targetLanguage.id else { return }
            availableMAIVoices = MAIVoiceCatalog.matchingVoices(voices, languageID: languageID)
                .map { $0.split(separator: ":").first.map(String.init) ?? $0 }
            maiVoiceCatalogMessage = availableMAIVoices.isEmpty ? MAIVoiceCopy.languageUnsupported : nil
        } catch {
            guard !Task.isCancelled, model == speechSynthesisModel, languageID == targetLanguage.id else { return }
            maiVoiceCatalogMessage = MAIVoiceCopy.catalogFailed
        }
    }

    var azureSpeechEndpoint = "" {
        didSet { persistSelectedSettings() }
    }
    var isUsingAzureMAI = false {
        didSet {
            guard isUsingAzureMAI != oldValue else { return }
            performBatchedSettingsUpdate {
                if isUsingAzureMAI {
                    deactivateOtherProviders(keeping: .azureMAI)
                    if selectedModel != .appleSystem {
                        selectedModel = .appleSystem
                    }
                }
                persistSelectedSettings()
                refreshModelAvailability()
            }
        }
    }
    var isFinishingAzureMAI = false
    @ObservationIgnored private var azureMAITranscriber = AzureMAITranscriber()
    @ObservationIgnored private var azureFinishTask: Task<Void, Never>?
    private var azureSavedTranscriptText = ""
    private var azurePartialLineID: UUID?
#if DEBUG
    var azureTranslationForTesting: (@MainActor (String) async throws -> String)?
#endif
    var hasMetaAPIKey = false {
        didSet { if !isApplyingAsyncKeychainSnapshot { mutatedAPIKeyProperties.insert("meta") } }
    }
    var requestedSettingsCategoryID: String?
    var requestedAPIKeyProvider: CredentialProvider?
    private(set) var preferredOpenAIOutputMode = LiveOutputMode.translation {
        didSet {
            guard preferredOpenAIOutputMode != oldValue else { return }
            persistSelectedSettings()
        }
    }

    var openAIOutputMode: LiveOutputMode {
        isUsingOpenAIRealtime ? liveOutputMode : preferredOpenAIOutputMode
    }

    var preferredOpenAITranscriptionModel = OpenAIRealtimeTranscriptionModel.gptLiveTranscribe {
        didSet {
            guard preferredOpenAITranscriptionModel.isSelectable else {
                preferredOpenAITranscriptionModel = .gptLiveTranscribe
                return
            }
            guard preferredOpenAITranscriptionModel != oldValue else { return }
            persistSelectedSettings()
        }
    }

    var openAIRealtimeOptions = OpenAIRealtimeSessionOptions() {
        didSet {
            guard openAIRealtimeOptions != oldValue else { return }
            var withoutStrength = openAIRealtimeOptions
            withoutStrength.noiseReductionStrength = oldValue.noiseReductionStrength
            if withoutStrength == oldValue {
                persistSelectedSettingsCoalesced()
            } else {
                persistSelectedSettings()
            }
        }
    }

    var isFinishingOpenAI = false
    var isReconnectingOpenAI = false
    @ObservationIgnored private var openAIFinishTask: Task<Void, Never>?
    @ObservationIgnored private var openAIReconnectTask: Task<Void, Never>?
    @ObservationIgnored private var openAIReconnectAttempt = 0
    @ObservationIgnored private var lastOpenAIBackpressureToastCount = 0

    @discardableResult
    func addOpenAIKeyword(_ raw: String) -> OpenAIKeywordSanitizeOutcome {
        let merged = OpenAIKeywordSanitizer.merge(raw: raw, existing: openAIRealtimeOptions.keywords)
        if merged.keywords != openAIRealtimeOptions.keywords {
            openAIRealtimeOptions.keywords = merged.keywords
        }
        return merged.outcome
    }

    func removeOpenAIKeyword(_ keyword: String) {
        openAIRealtimeOptions.keywords.removeAll { $0 == keyword }
    }

    func resetOpenAIRealtimeOptions() {
        openAIRealtimeOptions = .init()
    }

    var openAITranscriptionModel = OpenAIRealtimeTranscriptionModel.off {
        didSet {
            guard openAITranscriptionModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if openAITranscriptionModel.isSelectable {
                    preferredOpenAITranscriptionModel = openAITranscriptionModel
                }
                if openAITranscriptionModel.isEnabled {
                    deactivateOtherProviders(keeping: .openAITranscription)
                }
                persistSelectedSettings()
                resetTranslationCache()
                refreshModelAvailability()
            }
        }
    }
    var openAITranslationModel = OpenAIRealtimeTranslationModel.off {
        didSet {
            if openAITranslationModel.isEnabled, !openAITranslationModel.isSupportedLiveTranslationModel {
                openAITranslationModel = .gptRealtimeTranslate
                return
            }
            guard openAITranslationModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if openAITranslationModel.isEnabled {
                    deactivateOtherProviders(keeping: .openAITranslation)
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
            }
        }
    }
    var geminiTranslationModel = GeminiTranslationModel.off {
        didSet {
            guard geminiTranslationModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if geminiTranslationModel.isEnabled {
                    deactivateOtherProviders(keeping: .gemini)
                    if selectedModel != .appleSystem {
                        selectedModel = .appleSystem
                    }
                    preferredGeminiModel = geminiTranslationModel
                    if geminiTranslationModel.isTranscription {
                        prepareTranscribeOnlyPresentation()
                    } else {
                        restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                    }
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
            }
        }
    }
    private(set) var preferredGeminiModel = GeminiTranslationModel.gemini4LiveTranslate
    var geminiLiveVoiceName = "" {
        didSet {
            guard geminiLiveVoiceName != oldValue else { return }
            persistSelectedSettings()
        }
    }
    var metaTranscriptionModel = MetaTranscriptionModel.off {
        didSet {
            guard metaTranscriptionModel != oldValue else { return }
            performBatchedSettingsUpdate {
                if metaTranscriptionModel.isEnabled {
                    deactivateOtherProviders(keeping: .meta)
                    if selectedModel != .appleSystem {
                        selectedModel = .appleSystem
                    }
                    restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                }
                persistSelectedSettings()
                resetTranslationCache()
                resetDubbingProgress()
                refreshModelAvailability()
            }
        }
    }
    var isMetaSpeakerLabelsEnabled = true {
        didSet { persistSelectedSettings() }
    }
    private var storedAppleTranslationQuality: AppleTranslationQuality = .realtime
    private var storedAppleFastCaptionsEnabled = false
    private(set) var nextAppleCaptionProfile: AppleCaptionProfile?
    private(set) var isUsingAppleRealtimeFallback = false
    private(set) var didKeepOriginalForAppleProtectedTerms = false
    var appleTranslationQuality: AppleTranslationQuality {
        get { storedAppleTranslationQuality }
        set {
            updateAppleCaptionPreferences(quality: newValue, fast: storedAppleFastCaptionsEnabled)
        }
    }
    var appleFastCaptionsEnabled: Bool {
        get { storedAppleFastCaptionsEnabled }
        set {
            updateAppleCaptionPreferences(quality: storedAppleTranslationQuality, fast: newValue)
        }
    }

    var canUseAppleFastCaptions: Bool {
        ProcessingEngine.current(for: self) == .apple && !isTranscribeOnlyMode
    }

    var isUsingAppleFastCaptions: Bool { appleFastCaptionsEnabled && canUseAppleFastCaptions }

    var activeAppleCaptionProfile: AppleCaptionProfile? {
        guard canUseAppleFastCaptions else { return nil }
        if isUsingAppleFastCaptions { return .fast }
        return appleTranslationQuality == .highQuality || !supportsAppleTranslationOptions ? .quality : .realtime
    }

    func selectAppleCaptionProfile(_ profile: AppleCaptionProfile) {
        guard canUseAppleFastCaptions else { return }
        if isStarting || isRunning {
            nextAppleCaptionProfile = profile == activeAppleCaptionProfile ? nil : profile
            return
        }
        nextAppleCaptionProfile = nil
        let quality: AppleTranslationQuality = switch profile {
        case .realtime: .realtime
        case .quality: supportsAppleTranslationOptions ? .highQuality : appleTranslationQuality
        case .fast: appleTranslationQuality
        }
        updateAppleCaptionPreferences(quality: quality, fast: profile == .fast)
    }

    private func applyNextAppleCaptionProfile() {
        if let nextAppleCaptionProfile { selectAppleCaptionProfile(nextAppleCaptionProfile) }
    }

    private func updateAppleCaptionPreferences(quality: AppleTranslationQuality, fast: Bool) {
        guard !isRunning, !isStarting,
              quality != storedAppleTranslationQuality || fast != storedAppleFastCaptionsEnabled else { return }
        nextAppleCaptionProfile = nil
        storedAppleTranslationQuality = quality
        storedAppleFastCaptionsEnabled = fast
        isUsingAppleRealtimeFallback = false
        persistSelectedSettings()
        resetTranslationCache()
        resetDubbingProgress()
        if !isRestoringSelectedSettings { refreshModelAvailability() }
    }

    private var storedAppleProtectedTermsText = ""
    var appleProtectedTermsText: String {
        get { storedAppleProtectedTermsText }
        set {
            guard !isRunning, !isStarting else { return }
            let bounded = String(newValue.prefix(8_000))
            guard bounded != storedAppleProtectedTermsText else { return }
            storedAppleProtectedTermsText = bounded
            didKeepOriginalForAppleProtectedTerms = false
            persistSelectedSettings()
            resetTranslationCache()
        }
    }
    var appleTranslationOptions: AppleTranslationOptions {
        AppleTranslationOptions(
            quality: isUsingAppleFastCaptions ? .realtime : appleTranslationQuality,
            protectedTerms: AppleTranslationOptions.parseProtectedTerms(appleProtectedTermsText)
        )
    }
    var supportsAppleTranslationOptions: Bool {
        if #available(macOS 26.4, *) { return true }
        return false
    }
    var isUsingAppleTextTranslation: Bool {
        !isUsingHyMT && !isTranscribeOnlyMode && !openAITranslationModel.isEnabled
            && !geminiTranslationModel.isEnabled && !isUsingQwenTranslation && !isUsingSoniox
    }
    var isJevSelectionEnabled = false {
        didSet {
            persistSelectedSettings()
            jevSelectionStatus = JevCopy.ready
        }
    }
    var isJevSelectionAvailable: Bool {
        !isTranscribeOnlyMode && usesAppleSpeechTranscriber(for: currentStartConfiguration())
    }
    var processingEngineTitle: String {
        let mode = ProcessingEngine.current(for: self).title + (isUsingJevSelection ? " + Jev" : "")
        if isUsingAppleFastCaptions { return mode + " · " + AppleTranslationCopy.fastCaptions }
        let quality = isUsingAppleTextTranslation && appleTranslationOptions.effectiveQuality == .highQuality
            ? " · " + (isUsingAppleRealtimeFallback ? AppleTranslationCopy.fallbackTitle : AppleTranslationCopy.title(for: .highQuality)) : ""
        return mode + quality
    }
    var isUsingJevSelection: Bool { isJevSelectionEnabled && isJevSelectionAvailable }

    var isTranscriptLintEnabled = false {
        didSet {
            guard isTranscriptLintEnabled != oldValue else { return }
            persistSelectedSettings()
        }
    }
    var isTranscriptPersistenceEnabled = false {
        didSet {
            persistSelectedSettings()
            guard !isTranscriptPersistenceEnabled else { return }

            transcriptCheckpointTask?.cancel()
            transcriptCheckpointTask = nil
            activeAutosaveSourceText = ""
            activeAutosaveTranslatedText = ""
            activeAutosaveBaseFileName = nil
            lastAutosaveSignature = nil
        }
    }
    var floatingCaptionDisplayMode = FloatingCaptionDisplayMode.originalAndTranslation {
        didSet {
            if isTranscribeOnlyMode, floatingCaptionDisplayMode != .original {
                floatingCaptionDisplayMode = .original
                return
            }
            if oldValue != floatingCaptionDisplayMode { resetFloatingCaptionHistory() }
            persistSelectedSettings()
        }
    }
    var floatingCaptionTextSize = FloatingCaptionTextSize.medium {
        didSet { persistSelectedSettings() }
    }
    var floatingCaptionCustomPointSize = FloatingCaptionAppearance.defaultCustomPointSize {
        didSet {
            let clamped = FloatingCaptionAppearance.clampedCustomPointSize(floatingCaptionCustomPointSize)
            guard floatingCaptionCustomPointSize == clamped else {
                floatingCaptionCustomPointSize = clamped
                return
            }
            persistSingleSetting { $0.set(Double(floatingCaptionCustomPointSize), forKey: SettingsKey.floatingCaptionCustomPointSize) }
        }
    }
    var floatingCaptionLineCount = FloatingCaptionLineCount.three {
        didSet { persistSelectedSettings() }
    }
    var keepsFloatingCaptionAboveOtherWindows = true {
        didSet { persistSelectedSettings() }
    }
    var alwaysShowFloatingCaptionControls = false {
        didSet { persistSelectedSettings() }
    }
    var isFloatingCaptionHUDVisible = false
    func copyLatestFloatingCaption() -> Bool {
        let primary = floatingCaptionDisplayMode == .original
            ? floatingSourceText
            : (!floatingTranslationText.isEmpty ? floatingTranslationText : floatingSourceText)
        let trimmed = primary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != AppText.translating else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(trimmed, forType: .string)
    }
    func cycleFloatingCaptionBackdrop() {
        let cases = FloatingCaptionBackdrop.allCases
        guard let index = cases.firstIndex(of: floatingCaptionStyle.backdrop), !cases.isEmpty else { return }
        floatingCaptionStyle.backdrop = cases[(index + 1) % cases.count]
    }
    var floatingCaptionStability = FloatingCaptionStability.balanced {
        didSet { persistSelectedSettings() }
    }
    var floatingCaptionTextAlignment = FloatingCaptionTextAlignment.center {
        didSet { persistSelectedSettings() }
    }
    var floatingCaptionStyle = FloatingCaptionStyle.standard {
        didSet { persistSelectedSettings() }
    }
    var isPreviewingFloatingCaptions = false {
        didSet {
            if oldValue != isPreviewingFloatingCaptions { resetFloatingCaptionHistory() }
        }
    }
    var floatingCaptionTextColorHex = FloatingCaptionAppearance.defaultTextColorHex {
        didSet { persistSingleSetting { $0.set(floatingCaptionTextColorHex, forKey: SettingsKey.floatingCaptionTextColorHex) } }
    }
    var floatingCaptionBackgroundColorHex = FloatingCaptionAppearance.defaultBackgroundColorHex {
        didSet { persistSingleSetting { $0.set(floatingCaptionBackgroundColorHex, forKey: SettingsKey.floatingCaptionBackgroundColorHex) } }
    }
    var floatingCaptionBackgroundOpacity = FloatingCaptionAppearance.defaultBackgroundOpacity {
        didSet {
            let clamped = FloatingCaptionAppearance.clampedOpacity(floatingCaptionBackgroundOpacity)
            guard floatingCaptionBackgroundOpacity == clamped else {
                floatingCaptionBackgroundOpacity = clamped
                return
            }
            persistSingleSetting { $0.set(floatingCaptionBackgroundOpacity, forKey: SettingsKey.floatingCaptionBackgroundOpacity) }
        }
    }
    /// Text width the floating window currently offers, reported by the view so
    /// captions wrap to the real width instead of a per-size estimate. `0` means
    /// unknown and falls back to the estimate.
    var floatingCaptionMeasuredTextWidth: CGFloat = 0
    /// Available caption content height reported by the floating window. Extreme
    /// font and line-count combinations reduce their effective line count to
    /// stay inside the current window instead of clipping a fixed block.
    var floatingCaptionMeasuredContentHeight: CGFloat = 0
    var paragraphBreakSilenceInterval = 5.0 {
        didSet { persistSelectedSettings() }
    }
    var savedTranscriptContentMode = SavedTranscriptContentMode.original {
        didSet { persistSelectedSettings() }
    }
    var sessionDurationMode = SessionDurationMode.standard {
        didSet { persistSelectedSettings() }
    }
    var isAppleSourceAutoDetectionEnabled = false {
        didSet {
            persistSelectedSettings()
            resetTranslationCache()
            resetDubbingProgress()
            refreshModelAvailability()
        }
    }
    var audioInputSource = AudioInputSource.systemAudio {
        didSet { persistSelectedSettings() }
    }
    /// Off until the user turns it on: the tap hears everything the Mac plays, calls included. Read when capture starts.
    var isSystemWideAudioTapEnabled = false {
        didSet { persistSelectedSettings() }
    }
    var selectedMicrophoneInputDeviceID = MicrophoneInputDevice.systemDefaultID {
        didSet { persistSelectedSettings() }
    }
    var microphoneInputDevices = MicrophoneDeviceCatalog.availableInputDevices()
    /// Speaker for translated speech. Changing it applies at once, even during capture.
    var speechOutputDeviceID = SpeechOutputDevice.systemDefaultID {
        didSet {
            if let device = speechOutputDevices.first(where: { $0.id == speechOutputDeviceID }), device.isConnected {
                speechOutputDeviceName = device.name
            }
            persistSelectedSettings()
            refreshSpeechOutputDevices()
        }
    }
    /// Name of the chosen speaker, kept to show it while it is disconnected.
    private(set) var speechOutputDeviceName = ""
    var speechOutputDevices: [SpeechOutputDevice] = []
    var selectedSpeechOutputDevice: SpeechOutputDevice? {
        speechOutputDevices.first { $0.id == speechOutputDeviceID }
    }
    @ObservationIgnored nonisolated(unsafe) private var speechOutputDeviceListener: AudioObjectPropertyListenerBlock?
    var statusMessage = AppText.ready
    var captureStartFailureMessage: String?
    var captureStartRecoveryAction: CaptureStartRecoveryAction?
    let capturePermissionSetup = CapturePermissionSetup()
    var toastMessage: String?
    var toastSequence = 0
    var floatingNoticeText: String?
    var captionHistorySize = CaptionHistorySize.recent {
        didSet {
            guard !isRestoringSelectedSettings, !screenshotDemoEnabled, captionHistorySize != oldValue else { return }
            settingsDefaults.set(captionHistorySize.rawValue, forKey: SettingsKey.captionHistorySize)
        }
    }
    var lines: [CaptionLine] = []
    @ObservationIgnored private var hasGeminiLiveCaptionStream = false
    var savedTranscripts: [SavedTranscript] = []
    @ObservationIgnored private var isTranscriptLibraryPresented = false
    @ObservationIgnored private var openedTranscriptDigests: [String: SHA256.Digest] = [:]
    var transcriptLibraryError: String?
    var selectedSavedTranscriptID: String?
    var savedDraftSourceText = ""
    var savedDraftTranslationText = ""
    var pendingAutoDetectionLanguageChange: AutoDetectionLanguageChangeConfirmation?
    var isFoundationTranscriptCleanupRunning = false
    private(set) var latestAudioLevel: Float?
    @ObservationIgnored private var lastAudioLevelUpdateUptime: TimeInterval = 0
    @ObservationIgnored private var lineIndexByID: [UUID: Int] = [:]
    let captionTiming = LiveCaptionTiming()
    @ObservationIgnored private(set) var diagnosticsSessionID = UUID()
    var modelAvailabilityByModelID = Dictionary(
        uniqueKeysWithValues: IntelligenceModel.allCases.map {
            ($0.id, ModelAvailability.checking(for: $0))
        }
    )

    private let systemAudioCapture: SystemAudioCapture
    private let microphoneAudioCapture = MicrophoneAudioCapture()
    @ObservationIgnored private var transcriber = LiveSpeechTranscriber()
    @ObservationIgnored private let floatingCaptionLayoutCache = FloatingCaptionLayoutCache()
    @ObservationIgnored private var openAITranscriber = OpenAIRealtimeTranscriber()
    @ObservationIgnored private var geminiLiveTranslator = GeminiLiveTranslationService()
    @ObservationIgnored private var geminiSessionRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var metaVoiceTranscriber = MetaVoiceTranscribeService()
    @ObservationIgnored private var metaSessionRefreshTask: Task<Void, Never>?
    @ObservationIgnored nonisolated private let audioSamplePipelineRegistry = AudioSamplePipelineRegistry()
    @ObservationIgnored nonisolated private let openAITerminalTranscriptMailbox =
        OpenAITerminalTranscriptMailbox()
    private let translator: AppleTranslationService
    private let openAITranslator = OpenAITranslationService()
    private let foundationTranscriptPolisher = FoundationTranscriptPolisher()
    private let speechOutput = TranslatedSpeechOutput()
    private(set) var replayLineID: UUID?
    @ObservationIgnored private var isReplayQueued = false
    @ObservationIgnored private var replayTask: Task<Void, Never>?
    @ObservationIgnored private(set) var replayGeneration: UInt64 = 0
    private let geminiSpeechOutput = GeminiSpeechOutput()
    private let qwenSpeechOutput = QwenSpeechOutput()
    private let maiSpeechOutput = MAIVoiceSpeechOutput()
    private let openAIRealtimeAudioOutput = OpenAIRealtimeAudioOutput()
    private let spellChecker = NSSpellChecker.shared
    private let spellDocumentTag = NSSpellChecker.uniqueSpellDocumentTag()
    private let modelAvailabilityProvider: ((LanguageOption, LanguageOption) async -> [String: ModelAvailability])?
    private let modelAssetDownloader: ((IntelligenceModel, LanguageOption, LanguageOption) async throws -> Void)?
    private let translationAssetDownloader = TranslationAssetDownloader()
    private let translationSessionPreparer: (
        @Sendable (LanguageOption, LanguageOption, IntelligenceModel) async throws -> Void
    )?
    private let transcriptsDirectoryOverride: URL?
    private let settingsDefaults: UserDefaults
    private let screenshotDemoEnabled: Bool
    @ObservationIgnored private var audioSampleCount = 0
    private var lastRecognizedText = ""
    private var lastRecognizedWasFinal = false
    private var lastRecognitionAt = Date.distantPast
    private var currentLineID: UUID?
    private var lastCaptionPresentationUpdateAt = Date.distantPast
    private var pendingCaptionPresentation: PendingCaptionPresentation?
    private var captionPresentationTask: Task<Void, Never>?
    private var pendingRecognizedCaption: PendingRecognizedCaption?
    private var recognizedCaptionDeliveryTask: Task<Void, Never>?
    private var lastRecognizedCaptionDeliveryAt = Date.distantPast
    private var isLargeTranscriptRecognitionCoalescingActive = false
#if DEBUG
    var usesManualCaptionDeliveryForTesting = false
    var jevSelectionForTesting: (@MainActor @Sendable (JevTranscriptSelectionInput) async throws -> JevTranscriptSelection)?
    var jevBatchSelectionForTesting: (@MainActor @Sendable ([JevTranscriptSelectionInput]) async throws -> [JevTranscriptSelection])?
    var bufferedJevSelectionCountForTesting: Int { bufferedJevSelections.count }
    var translationForTesting: (@MainActor @Sendable (TranslationInvocationForTesting) async throws -> String)?
    var translationEventForTesting: ((String, UUID, [String: Double]) -> Void)?

    var pendingTranslationSourceTextForTesting: String { pendingTranslationSourceText }
    @ObservationIgnored private(set) var floatingPresentationWorkCountForTesting = 0
    var floatingPresentationHasPendingTasksForTesting: Bool {
        floatingPresentationTask != nil || floatingTranslationHoldTask != nil || floatingHistoryExpiryTask != nil
    }
    var floatingHistoryHasPendingExpiryForTesting: Bool { floatingHistoryExpiryTask != nil }
    @ObservationIgnored private(set) var floatingHistoryExpirySchedulesForTesting = 0

    func completeFloatingHistoryExpiryForTesting(scheduledFor deadline: Date, now: Date) {
        completeFloatingHistoryExpiry(scheduledFor: deadline, now: now)
    }

    func receiveCaptionForTesting(_ text: String, metadata: AppleSpeechRecognitionMetadata? = nil) {
        enqueueRecognizedCaption(sourceText: text, recognizedLanguage: .english, confidence: 0.9, metadata: metadata)
    }

    func flushCaptionDeliveryForTesting() {
        flushPendingRecognizedCaption()
        flushPendingCaptionPresentation()
    }

    func completeAppleTranslationForTesting(_ text: String, requestedLine: CaptionLine, metadata: AppleSpeechRecognitionMetadata) {
        updateTranslation(text, for: requestedLine, matching: requestedLine.sourceText, appleIdentity: AppleTranslationRequestIdentity(
            lineID: requestedLine.id, sourceText: requestedLine.sourceText,
            segmentID: metadata.segmentID, revision: metadata.revision, isFinal: metadata.isFinal
        ))
    }

    func unspokenAppleTextForTesting(_ text: String, lineID: UUID) -> String? {
        unspokenTranslatedText(text, isFinal: true, appleLineID: lineID)
    }
#endif
    private var transcriptCleanupTask: Task<Void, Never>?
    private var translationTask: Task<Void, Never>?
    private var translationDriverID: UUID?
    private var translationOperationTask: Task<String, Error>?
    private var activeTranslationRequest: ActiveTranslationRequest?
    private var translationTaskGeneration = 0
    private var translationSessionWarmupTask: Task<Void, Never>?
    private var translationSessionWarmupGeneration: UInt64?
    private var latestTranslationRequest: TranslationRequest?
    private var orderedTranslationRequests: [TranslationRequest] = []
    private var translationBurstStartedAt = Date.distantPast
    @ObservationIgnored private var lastUnfinalizedPartialAt = Date.distantPast
    @ObservationIgnored private var unavailableTranslationLineIDs: Set<UUID> = []
    private var committedSourceText = ""
    private var currentPartialText = ""
    private var currentPartialLanguage: LanguageOption?
    private var appleRolloverReplayGuard: (lineID: UUID, units: [TranscriptUnit])?
    private var pendingParagraphBreakBeforePartial = false
    private(set) var isFloatingCaptionPresentationActive = false
    private(set) var floatingCaptionHistory = FloatingCaptionHistory()
    @ObservationIgnored private var floatingAppleCaptionOrder = FloatingAppleCaptionOrder()
    private var floatingRecognitionIdentity: FloatingCaptionIdentity?
    private var floatingPresentedSourceIdentity: FloatingCaptionIdentity?
    private var floatingQueuedSourceIdentity: FloatingCaptionIdentity?
    @ObservationIgnored private var floatingQueuedSourceLineID: UUID?
    private var floatingDisplayTranslationIdentity: FloatingCaptionIdentity?
    private var floatingQueuedTranslationIdentity: FloatingCaptionIdentity?
    @ObservationIgnored private var floatingQueuedTranslationLineID: UUID?
    @ObservationIgnored private var floatingHistoryExpiryTask: Task<Void, Never>?
    @ObservationIgnored private var floatingHistoryScheduledExpiry: Date?
    private var floatingCommittedSourceText = ""
    private var floatingCurrentPartialText = ""
    private var pendingFloatingParagraphBreakBeforePartial = false
    private var floatingPresentedSourceText = ""
    private var floatingQueuedSourceText = ""
    private var floatingPresentedAt = Date.distantPast
    private var floatingPresentedUnreadLength = 0
    private var appleAutoDetectionPreferredLanguage: LanguageOption?
    private var floatingDisplayTranslationText = ""
    private var floatingDisplayTranslationSourceText = ""
    private var floatingQueuedTranslationText = ""
    private var floatingQueuedTranslationSourceText = ""
    private var floatingTranslationPresentedAt = Date.distantPast
    private var floatingTranslationUnreadLength = 0
    private var floatingTranslationHoldTask: Task<Void, Never>?
    private var floatingPresentationTask: Task<Void, Never>?
    private var sourceLanguageByLineID: [UUID: LanguageOption] = [:]
    private var pendingTranslationSourceText = ""
    private var translationSegmentCache = TranslationSegmentCache(
        capacity: TranslationSessionStore.maxTranslationCacheEntries
    )
    private let standardAppleRecognitionPolicy = AppleRecognitionTranslationPolicy()
    private let fastAppleRecognitionPolicy = AppleRecognitionTranslationPolicy(
        partialCadence: 0.16,
        smallPartialSilenceFallback: 0.30,
        firstSmallPartialSilenceFallback: 0.15
    )
    private var appleRecognitionTranslationPolicy: AppleRecognitionTranslationPolicy {
        isUsingAppleFastCaptions ? fastAppleRecognitionPolicy : standardAppleRecognitionPolicy
    }
    private var appleRecognitionTranslationState = AppleRecognitionTranslationPolicy.State()
    private var appleSpeechSegmentIDByLineID: [UUID: String] = [:]
    @ObservationIgnored private var unfinishedAppleLineBySegment: [String: UUID] = [:]
    /// 번역이 누락된 Apple 줄을 원문마다 한 번만 다시 요청해 무한 재시도를 막는다.
    @ObservationIgnored private var recoveredAppleTranslationKeys: Set<String> = []
    private var appleSpeechRevisionByLineID: [UUID: Int] = [:]
    private var appleSmallPartialFlushTasksBySegmentID: [String: Task<Void, Never>] = [:]
    private var realtimeTranslationSourceText = ""
    private var realtimeTranslationOnlyText = ""
    private var geminiLiveInputTranscriptText = ""
    private var geminiLiveOutputTranscriptText = ""
    private var metaActiveTurnID: Int32?
    private var metaTurnLineIDs: [Int32: UUID] = [:]
    private var metaTurnSpeakerLabels: [Int32: String] = [:]
    private var metaSavedTranscriptText = ""
    private var activeAutosaveSourceText = ""
    private var activeAutosaveTranslatedText = ""
    private var activeAutosaveBaseFileName: String?
    private var transcriptCheckpointTask: Task<Void, Never>?
    private let transcriptCheckpointInterval: TimeInterval
    private var isRestoringSelectedSettings = false
    private var isUpdatingLanguagePair = false
    private var modelAvailabilityTask: Task<Void, Never>?
    private var modelAssetDownloadTask: Task<Void, Never>?
    private var modelAssetDownloadRequest: ModelAssetDownloadRequest?

    private struct ModelAssetDownloadRequest {
        let id = UUID()
        let model: IntelligenceModel
        let configuration: StartConfiguration
        let startsAfterDownload: Bool

        var affectedModels: [IntelligenceModel] {
            model == .appleSystem ? [.appleSystem, .appleSpeechOnly, .appleOnDevice] : [model, .appleSystem]
        }
    }

    var isDownloadingModelAssets: Bool { modelAssetDownloadRequest != nil }
    private var toastDismissTask: Task<Void, Never>?
    private var transcribeOnlyNoticeDismissTask: Task<Void, Never>?
    private var captureStartTask: Task<Void, Never>?
    private var activeCaptureStartGeneration: UInt64?
#if DEBUG
    private var permissionSuspendedStartContinuations: [UInt64: CheckedContinuation<Void, Never>] = [:]
#endif
    private var captureStopTask: Task<Void, Never>?
    @ObservationIgnored private var isPreparingApplicationTermination = false
    @ObservationIgnored let appUpdate = AppUpdateModel()

    var canDownloadAndRestart: Bool {
        canRestartForUpdate && !hasTranscriptContent
    }

    var canRestartForUpdate: Bool {
        !isPreparingApplicationTermination && !isRunning && !isStarting && !isPaused
            && !isFinishingHyMT && !isFinishingCohere && !isFinishingNariSTT && !isFinishingOpenAI
            && !isFinishingQwenTranslation && !isFinishingSoniox && !isFinishingMistralSTT && !isFinishingGrokSTT && !isFinishingAzureMAI
            && !isFoundationTranscriptCleanupRunning && !capturePermissionSetup.isRequesting
            && !isDownloadingModelAssets && !isHyMTModelDownloading && !isCohereModelDownloading
            && !isHyMTModelChecking && !isCohereModelChecking
            && (!isTranscriptPersistenceEnabled || activeAutosaveSourceText.isEmpty)
    }
    private var pipelineLifecycle = PipelineLifecycleState()
    private var activeCaptionerGeneration: UInt64?
    private var speechDeadlines: [UUID: Task<Void, Never>] = [:]

    private func cancelSpeechDeadlines() {
        for (id, task) in speechDeadlines {
            task.cancel()
            appleDubbingProgressByLineID[id]?.cancelPending()
        }
        speechDeadlines.removeAll()
    }

    private var dubbingSpeechProgress = DubbingSpeechProgress()
    private var appleDubbingProgressByLineID: [UUID: DubbingSpeechProgress] = [:]
    private var appleDubbingLineOrder: [UUID] = []
    private var hasShownTranscribeOnlyNoticeForCurrentActivation = false
    private var floatingCaptionDisplayModeBeforeTranscribeOnly: FloatingCaptionDisplayMode?
    private var appleVoiceOutputEnabled = false
    private var providerVoiceOutputEnabled = true
    private var isApplyingVoiceOutputDefault = false

    private enum SavedTranscriptPart {
        case original
        case translation
    }

    private var usesLongSessionMode: Bool {
        sessionDurationMode == .thirtyMinutesOrMore
    }

    var shouldCoalesceTranscriptAutoScroll: Bool {
        isRunning || usesLongSessionMode
    }

    var isUsingOpenAIRealtime: Bool {
        openAITranscriptionModel.isEnabled || openAITranslationModel.isSupportedLiveTranslationModel
    }

    var isUsingGPTTranscriptionMode: Bool {
        openAITranscriptionModel.isSelectable
    }

    var isUsingOpenAIRealtimeTranslation: Bool {
        openAITranslationModel.usesRealtimeAudioTranslation
    }

    var isUsingGeminiTranslation: Bool {
        geminiTranslationModel.isTranslation
    }

    var isUsingGemini: Bool {
        geminiTranslationModel.isEnabled
    }

    var isUsingGeminiTranscriptionMode: Bool {
        geminiTranslationModel.isTranscription
    }

    var isUsingMetaScribe: Bool {
        metaTranscriptionModel.isEnabled
    }

    var isUsingNariSTT: Bool {
        nariTranscriptionModel.isEnabled
    }

    var isUsingSoniox: Bool {
        sonioxTranslationModel.isEnabled
    }

    var isUsingMistralSTT: Bool {
        mistralTranscriptionModel.isEnabled
    }

    var isUsingGrokSTT: Bool {
        grokTranscriptionModel.isEnabled
    }

    private var usesAppleCaptionRollover: Bool {
        isRunning
            && !isUsingOpenAIRealtime
            && !isUsingGeminiTranscriptionMode
            && !isUsingMetaScribe
            && !isUsingAzureMAI
            && !isUsingNariSTT
            && !isUsingGrokSTT
            && !isUsingSoniox
            && !isUsingMistralSTT
            && !isUsingQwenTranslation
            && !isUsingCohere
    }

    var isUsingProviderTranscriptionMode: Bool {
        isUsingGPTTranscriptionMode || isUsingGeminiTranscriptionMode
    }

    var isUsingProviderRealtimeTranslation: Bool {
        isUsingQwenRealtimeTranslation || (isUsingSoniox && !isTranscribeOnlyMode) || isUsingOpenAIRealtimeTranslation || isUsingGeminiTranslation
    }

    var isTranscribeOnlyMode: Bool {
        selectedModel == .appleSpeechOnly || isUsingProviderTranscriptionMode
    }

    var liveOutputMode: LiveOutputMode {
        isTranscribeOnlyMode ? .transcription : .translation
    }

    private struct SavedTranscriptFile {
        let fileName: String
        let previewText: String
        let updatedAt: Date
    }

    private struct PartialSavedTranscript {
        var original: SavedTranscriptFile?
        var translation: SavedTranscriptFile?
    }

    init(
        appleTranslationService: AppleTranslationService = AppleTranslationService(),
        modelAvailabilityProvider: ((LanguageOption, LanguageOption) async -> [String: ModelAvailability])? = nil,
        modelAssetDownloader: ((IntelligenceModel, LanguageOption, LanguageOption) async throws -> Void)? = nil,
        translationSessionPreparer: (
            @Sendable (LanguageOption, LanguageOption, IntelligenceModel) async throws -> Void
        )? = nil,
        settingsDefaults: UserDefaults = .standard,
        systemAudioCapture: SystemAudioCapture = SystemAudioCapture(),
        transcriptsDirectoryURL: URL? = nil,
        screenshotDemoEnabled: Bool = ProcessInfo.processInfo.environment["AIRTRANSLATE_PRODUCT_HUNT_SCREENSHOTS"] == "1",
        transcriptCheckpointInterval: TimeInterval = TranslationSessionStore.defaultTranscriptCheckpointInterval
    ) {
        self.translator = appleTranslationService
        self.modelAvailabilityProvider = modelAvailabilityProvider
        self.modelAssetDownloader = modelAssetDownloader
        self.translationSessionPreparer = translationSessionPreparer
        self.settingsDefaults = settingsDefaults
        self.systemAudioCapture = systemAudioCapture
        self.screenshotDemoEnabled = screenshotDemoEnabled
        // 데모의 열기·수정·삭제도 일반 보관함과 같은 파일 경로 선택을 거친다.
        self.transcriptsDirectoryOverride = screenshotDemoEnabled
            ? FileManager.default.temporaryDirectory.appendingPathComponent("AirTranslate-Demo-\(UUID().uuidString)", isDirectory: true)
            : transcriptsDirectoryURL
        self.transcriptCheckpointInterval = transcriptCheckpointInterval
        restoreSelectedSettings()
        geminiSpeechOutput.onFailure = { [weak self] in
            self?.statusMessage = AppText.geminiSpeechOutputFailed
        }
        qwenSpeechOutput.onFailure = { [weak self] in
            self?.statusMessage = QwenCopy.ttsSpeechOutputFailed
        }
        maiSpeechOutput.onFailure = { [weak self] error in
            self?.statusMessage = error.localizedDescription
        }
        openAIRealtimeAudioOutput.onFailure = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.isUsingOpenAIRealtimeTranslation || self.isUsingGeminiTranslation else { return }
                self.statusMessage = AppText.localized(
                    english: "Could not play translated audio on the selected output device.",
                    korean: "선택한 출력 장치에서 번역 음성을 재생하지 못했습니다.",
                    japanese: "選択した出力デバイスで翻訳音声を再生できませんでした。",
                    chineseSimplified: "无法在所选输出设备上播放翻译音频。"
                )
            }
        }
        applyTranslatedVoiceVolume()
        refreshSpeechOutputDevices()
        observeSpeechOutputDeviceChanges()
        syncLiveOutputModeWithLanguagePair()
        systemAudioCapture.delegate = self
        microphoneAudioCapture.delegate = self
        transcriber.delegate = self
        openAITranscriber.delegate = self
        configureOpenAITerminalTranscriptDelivery(for: openAITranscriber)
        geminiLiveTranslator.delegate = self
        metaVoiceTranscriber.delegate = self
        do {
            try ensureTranscriptDirectoryExists()
        } catch {
            transcriptLibraryError = error.localizedDescription
        }
        if screenshotDemoEnabled {
            loadProductHuntScreenshotDemo()
        } else {
            startAsyncAPIKeyPresenceRefresh()
        }
        refreshModelAvailability()
        if isUsingHyMT { refreshHyMTModel() }
        if isUsingCohere { refreshCohereModel() }
    }

    private func startAsyncAPIKeyPresenceRefresh() {
        Task.detached(priority: .userInitiated) { [weak self] in
            let snapshot = (
                openAI: OpenAIAPIKeyStore.hasAPIKey(),
                gemini: GeminiAPIKeyStore.hasAPIKey(),
                azure: AzureSpeechAPIKeyStore.hasAPIKey(),
                openRouter: OpenRouterAPIKeyStore.hasAPIKey(),
                jev: JevAPIKeyStore.hasAPIKey(),
                nari: NariAPIKeyStore.hasAPIKey(),
                qwen: QwenAPIKeyStore.hasAPIKey(),
                soniox: SonioxAPIKeyStore.hasAPIKey(),
                mistral: MistralAPIKeyStore.hasAPIKey(),
                grok: GrokAPIKeyStore.hasAPIKey(),
                meta: MetaAPIKeyStore.hasAPIKey()
            )
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isApplyingAsyncKeychainSnapshot = true
                defer { self.isApplyingAsyncKeychainSnapshot = false }
                if !self.mutatedAPIKeyProperties.contains("openAI") { self.hasOpenAIAPIKey = snapshot.openAI }
                if !self.mutatedAPIKeyProperties.contains("gemini") { self.hasGeminiAPIKey = snapshot.gemini }
                if !self.mutatedAPIKeyProperties.contains("azure") { self.hasAzureSpeechAPIKey = snapshot.azure }
                if !self.mutatedAPIKeyProperties.contains("openRouter") { self.hasOpenRouterAPIKey = snapshot.openRouter }
                if !self.mutatedAPIKeyProperties.contains("jev") { self.hasJevAPIKey = snapshot.jev }
                if !self.mutatedAPIKeyProperties.contains("nari") { self.hasNariAPIKey = snapshot.nari }
                if !self.mutatedAPIKeyProperties.contains("qwen") { self.hasQwenAPIKey = snapshot.qwen }
                if !self.mutatedAPIKeyProperties.contains("soniox") { self.hasSonioxAPIKey = snapshot.soniox }
                if !self.mutatedAPIKeyProperties.contains("mistral") { self.hasMistralAPIKey = snapshot.mistral }
                if !self.mutatedAPIKeyProperties.contains("grok") { self.hasGrokAPIKey = snapshot.grok }
                if !self.mutatedAPIKeyProperties.contains("meta") { self.hasMetaAPIKey = snapshot.meta }
            }
        }
    }

    private func loadProductHuntScreenshotDemo() {
        let now = Date()
        hasOpenAIAPIKey = false
        let examples = [
            ("Welcome to our weekly product meeting.", "주간 제품 회의에 오신 걸 환영합니다."),
            ("We have two updates from the research team.", "리서치팀에서 두 가지 소식을 전해 왔습니다."),
            ("The first one is about remote interviews.", "첫 번째는 원격 인터뷰에 관한 내용입니다."),
            ("We spoke with twelve people last week.", "지난주에 열두 분을 인터뷰했습니다."),
            ("They often watch presentations in a second language.", "참여자들은 외국어로 진행되는 발표를 자주 봅니다."),
            ("Several people wanted to review a name or a number.", "이름이나 숫자를 다시 확인하고 싶다는 분이 많았습니다."),
            ("They also wanted to keep the speaker in view.", "발표자의 모습도 계속 보고 싶다고 했습니다."),
            ("Let’s look at a short example together.", "짧은 예시를 함께 보겠습니다."),
            ("The original sentence stays above the translation.", "원문은 번역문 위에 표시됩니다."),
            ("You can scroll back while the speaker continues.", "발표가 진행되는 동안 이전 자막을 읽을 수 있습니다."),
            ("We can return to the latest sentence at any time.", "언제든 최신 문장으로 돌아올 수 있습니다."),
            ("Next, we’ll take a look at saved transcripts.", "다음으로 저장된 기록을 살펴보겠습니다."),
            ("The speaker is explaining how live translation fits into the product roadmap.", "발표자가 실시간 번역을 제품 계획에 어떻게 반영할지 설명하고 있습니다."),
            ("AirTranslate keeps captions visible while you watch a lecture, interview, stream, or video on your Mac.", "AirTranslate는 Mac에서 강의, 인터뷰, 방송이나 영상을 볼 때 자막을 계속 표시합니다.")
        ]
        let bilingual = sourceLanguage == .english && targetLanguage == .korean && !isTranscribeOnlyMode
        let rows = bilingual ? examples[...] : examples.suffix(2)
        lines = rows.enumerated().map { index, pair in
            CaptionLine(
                sourceText: pair.0,
                translatedText: bilingual ? pair.1 : pair.0,
                translatedSourceText: pair.0,
                createdAt: now.addingTimeInterval(-Double(rows.count - 1 - index) * 6),
                isFinal: true
            )
        }
        rebuildLineIndex()

        guard let example = lines.last else { return }
        do {
            try example.sourceText.write(to: transcriptURL(fileName: "product-hunt-demo_original.txt"), atomically: true, encoding: .utf8)
            try example.translatedText.write(to: transcriptURL(fileName: "product-hunt-demo_translation.txt"), atomically: true, encoding: .utf8)
            loadSavedTranscripts()
            selectSavedTranscript("product-hunt-demo.txt")
        } catch {
            transcriptLibraryError = error.localizedDescription
        }
    }

    private enum StartSubtaskOutcome {
        case captioners
        case capture
    }

    func start() {
        guard !isPreparingApplicationTermination else { return }
        isPreviewingFloatingCaptions = false
        guard !isRunning, !isStarting, !capturePermissionSetup.isRequesting else { return }
        capturePermissionSetup.dismissPendingSetup()
        applyNextAppleCaptionProfile()

        let readiness = startReadinessAssessment()
        guard readiness.canStart else {
            if readiness.issue == .localAssetsDownloadRequired,
               let model = requiredLocalModelForStart {
                dismissCaptureStartFailure()
                downloadRequiredModelAssetsThenStart(model)
                return
            }
            presentCaptureStartFailure(
                statusMessage(for: readiness),
                recoveryAction: recoveryAction(for: readiness)
            )
            return
        }

        captureStartFailureMessage = nil
        captureStartRecoveryAction = nil
        invalidateCaptureStartAttempt()
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.beginStart(configuration: configuration)
        activeCaptureStartGeneration = generation
        isPaused = false
        setCaptionersPaused(false)
        isStarting = true
        statusMessage = configuration.audioInputSource == .microphone
            ? AppText.checkingMicrophonePermission
            : AppText.checkingScreenPermission

        captureStartTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.completeCaptureStartAttempt(generation: generation) }
            do {
                if let captureStopTask {
                    await captureStopTask.value
                    self.captureStopTask = nil
                }
                try validatePipelineStart(generation: generation, configuration: configuration)
                if configuration.audioInputSource == .systemAudio {
                    try systemAudioCapture.requestScreenRecordingAccess()
                }
                try validatePipelineStart(generation: generation, configuration: configuration)
                if configuration.isUsingGPTTranscriptionMode {
                    statusMessage = AppText.connectingGPTTranscription
                } else if configuration.geminiTranslationModel.isEnabled {
                    statusMessage = AppText.connectingGeminiLiveTranslation
                } else if configuration.cohereEnabled {
                    statusMessage = CohereCopy.loadingModel
                } else if configuration.metaTranscriptionModel.isEnabled {
                    statusMessage = AppText.connectingMetaScribe
                } else if configuration.qwenTranslationModel.isEnabled {
                    statusMessage = QwenCopy.connecting
                } else if configuration.sonioxTranslationModel.isEnabled {
                    statusMessage = SonioxCopy.connecting
                } else if configuration.mistralTranscriptionModel.isEnabled {
                    statusMessage = MistralCopy.connecting
                } else if configuration.grokTranscriptionModel.isEnabled {
                    statusMessage = GrokCopy.connecting
                } else if configuration.nariTranscriptionModel.isEnabled {
                    statusMessage = NariCopy.connecting
                } else {
                    statusMessage = AppText.checkingSpeechPermission
                }
                warmTranslationSession()
                let captionersTask = Task { @MainActor in
                    try await self.startCaptioners(
                        configuration: configuration,
                        generation: generation
                    )
                    return StartSubtaskOutcome.captioners
                }
                let captureTask = Task { @MainActor in
                    try await self.startAudioCapture(
                        configuration: configuration,
                        generation: generation
                    )
                    return StartSubtaskOutcome.capture
                }
                try await withThrowingTaskGroup(of: StartSubtaskOutcome.self) { group in
                    group.addTask {
                        try await withTaskCancellationHandler {
                            try await captionersTask.value
                        } onCancel: {
                            captionersTask.cancel()
                        }
                    }
                    group.addTask {
                        try await withTaskCancellationHandler {
                            try await captureTask.value
                        } onCancel: {
                            captureTask.cancel()
                        }
                    }

                    while let completed = try await group.next() {
                        try validatePipelineStart(generation: generation, configuration: configuration)
                        if completed == .captioners {
                            audioSamplePipelineRegistry.publish(
                                generation: generation,
                                transcriber: transcriber,
                                openAITranscriber: openAITranscriber,
                                geminiLiveTranslator: geminiLiveTranslator,
                                metaVoiceTranscriber: metaVoiceTranscriber,
                                azureMAITranscriber: azureMAITranscriber,
                                grokTranscriber: grokTranscriber,
                                sonioxService: sonioxService,
                                mistralTranscriber: mistralTranscriber,
                                nariTranscriber: nariTranscriber,
                                qwenTranslator: qwenTranslator,
                                cohereTranscriber: cohereTranscriber
                            )
                            statusMessage = AppText.startingCapture(for: configuration.audioInputSource)
                        }
                    }
                }
                try validatePipelineStart(generation: generation, configuration: configuration)
                let promotion = pipelineLifecycle.markRunning(
                    generation: generation,
                    currentConfiguration: currentStartConfiguration()
                )
                switch promotion {
                case .valid:
                    break
                case .configurationChanged:
                    throw PipelineStartError.configurationChanged
                case .staleGeneration:
                    throw CancellationError()
                }
                resetLiveSessionState(clearsVisibleLines: true)
                isRunning = true
                isStarting = false
                captureStartFailureMessage = nil
                captureStartRecoveryAction = nil
                statusMessage = AppText.listeningForSpeech(from: configuration.audioInputSource)
                PipelineDiagnostics.record(
                    "capture.running",
                    sessionID: diagnosticsSessionID,
                    values: ["generation": Double(generation)]
                )
            } catch let error as CancellationError {
                await handleCancelledCaptureStart(
                    generation: generation,
                    error: error
                )
            } catch let error as PipelineStartError {
                await handlePipelineStartError(
                    error,
                    generation: generation
                )
            } catch {
                await handleCaptureStartFailure(
                    error,
                    generation: generation,
                    configuration: configuration
                )
            }
        }
    }

    private func startAudioCapture(
        configuration: StartConfiguration,
        generation: UInt64
    ) async throws {
        switch configuration.audioInputSource {
        case .systemAudio:
            try await systemAudioCapture.start(
                sampleRate: configuration.sampleRate,
                generation: generation,
                usesSystemWideTap: configuration.usesSystemWideAudioTap
            )
        case .microphone:
            try await microphoneAudioCapture.start(
                sampleRate: configuration.sampleRate,
                deviceUniqueID: configuration.microphoneDeviceUniqueID,
                generation: generation
            )
        }
    }

    func stop() {
        guard isRunning || isStarting else { return }
        if isUsingHyMT, isRunning {
            finishHyMTCapture()
            return
        }
        if isUsingQwenTranslation, isRunning {
            finishQwenCapture()
            return
        }
        if isUsingSoniox, isRunning {
            finishSonioxCapture()
            return
        }
        if isUsingMistralSTT, isRunning {
            finishMistralCapture()
            return
        }
        if isUsingGrokSTT, isRunning {
            finishGrokCapture()
            return
        }
        if isUsingNariSTT, isRunning {
            finishNariCapture()
            return
        }
        if isUsingAzureMAI, isRunning {
            guard !isFinishingAzureMAI else { return }
            isFinishingAzureMAI = true
            statusMessage = AzureMAICopy.finishing
            audioSamplePipelineRegistry.clear()
            let service = azureMAITranscriber
            azureFinishTask = Task { @MainActor [weak self] in
                guard let self else { return }
                await stopCapture()
                await service.finish()
                guard !Task.isCancelled, service === azureMAITranscriber, isRunning else { return }
                let translated: Bool
                do { translated = try await drainAzureTranslations() }
                catch { return }
                guard !Task.isCancelled, service === azureMAITranscriber, isRunning else { return }
                isFinishingAzureMAI = false
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: translated ? nil : AzureMAICopy.translationFinishTimedOut)
                azureFinishTask = nil
            }
            return
        }
        if isUsingCohere, isRunning {
            finishCohereCapture()
            return
        }
        if isUsingOpenAIRealtime, isRunning, openAITranscriber.hasActiveWebSocketConnection {
            finishOpenAICapture()
            return
        }
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    private func finishHyMTCapture() {
        guard isRunning, !isFinishingHyMT else { return }
        let generation = pipelineLifecycle.generation
        isFinishingHyMT = true
        statusMessage = AppText.localized(
            english: "Finishing the last local translation…", korean: "마지막 로컬 번역을 마무리하는 중…",
            japanese: "最後のローカル翻訳を完了しています…", chineseSimplified: "正在完成最后的本地翻译…"
        )
        // 입력은 즉시 닫고 번역 세대는 마지막 결과를 받을 때까지 유지한다.
        freezeHyMTRecognition()
        scheduleCaptureStop()
        flushPendingRecognizedCaption()
        flushPendingCaptionPresentation()
        transcriptCleanupTask?.cancel()
        transcriptCleanupTask = nil
        cancelAppleSmallPartialFlushTasks()
        commitCurrentPartial()
        finalizeHyMTCaptionsForStop()
        stopSpeaking()
        if translationTask == nil, latestTranslationRequest == nil, orderedTranslationRequests.isEmpty {
            completeHyMTStop(generation: generation, timedOut: false)
            return
        }
        var timeout: Duration = .seconds(25)
#if DEBUG
        timeout = hyMTStopTimeoutForTesting ?? timeout
#endif
        let deadline = ContinuousClock.now.advanced(by: timeout)
        hyMTFinishTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                while translationTask != nil || latestTranslationRequest != nil || !orderedTranslationRequests.isEmpty {
                    try Task.checkCancellation()
                    guard isFinishingHyMT, pipelineLifecycle.acceptsSample(generation: generation) else { return }
                    if ContinuousClock.now >= deadline {
                        completeHyMTStop(generation: generation, timedOut: true)
                        return
                    }
                    try await Task.sleep(for: .milliseconds(20))
                }
                try Task.checkCancellation()
                completeHyMTStop(generation: generation, timedOut: false)
            } catch is CancellationError {
                // 종료·실패·세대 변경은 해당 진입점이 저장과 정리를 책임진다.
            } catch {
                guard isFinishingHyMT, pipelineLifecycle.acceptsSample(generation: generation) else { return }
                hyMTTranslationFailureMessage = error.localizedDescription
                completeHyMTStop(generation: generation, timedOut: false)
            }
        }
    }

    private func freezeHyMTRecognition() {
        audioSamplePipelineRegistry.clear()
        activeCaptionerGeneration = nil
        transcriber.delegate = nil
        transcriber.stop()
    }

    private func finalizeHyMTCaptionsForStop() {
        for index in lines.indices where !lines[index].isFinal {
            let line = lines[index]
            let finalLine = CaptionLine(id: line.id, sourceText: line.sourceText,
                translatedText: line.translatedText, translatedSourceText: line.translatedSourceText,
                createdAt: line.createdAt, isFinal: true, revision: line.revision + 1,
                speakerLabel: line.speakerLabel, usesLongSessionDisplay: usesLongSessionMode)
            lines[index] = finalLine
            guard completedHyMTTranslations[line.id]?.sourceText != line.sourceText else { continue }
            let identity = AppleTranslationRequestIdentity(lineID: line.id, sourceText: line.sourceText,
                segmentID: appleSpeechSegmentIDByLineID[line.id],
                revision: appleSpeechRevisionByLineID[line.id] ?? 0, isFinal: true)
            requestTranslation(for: finalLine, source: sourceLanguageByLineID[line.id] ?? sourceLanguage,
                target: targetLanguage, preservesOrdering: true, bypassesDebounce: true,
                force: true, appleIdentity: identity)
        }
    }

    private func completeHyMTStop(generation: UInt64, timedOut: Bool) {
        guard isFinishingHyMT, isRunning, pipelineLifecycle.acceptsSample(generation: generation) else { return }
        let failure = timedOut ? AppText.localized(
            english: "The last local translation timed out. Incomplete translations were not saved.",
            korean: "마지막 로컬 번역 대기 시간이 초과되었습니다. 불완전한 번역은 저장하지 않았습니다.",
            japanese: "最後のローカル翻訳がタイムアウトしました。不完全な翻訳は保存されませんでした。",
            chineseSimplified: "最后的本地翻译等待超时，未保存不完整的翻译。"
        ) : hyMTTranslationFailureMessage
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: failure)
    }

    private func settleHyMTTranslationsForStop() {
        for index in lines.indices {
            let line = lines[index]
            let completed = completedHyMTTranslations[line.id].flatMap {
                $0.sourceText == line.sourceText ? $0 : nil
            }
            let text = completed?.translatedText ?? AppText.translationCancelled
            guard line.translatedText != text || line.translatedSourceText != (completed?.sourceText ?? "") else { continue }
            lines[index] = CaptionLine(id: line.id, sourceText: line.sourceText,
                translatedText: text, translatedSourceText: completed?.sourceText ?? "",
                createdAt: line.createdAt, isFinal: line.isFinal, revision: line.revision + 1,
                speakerLabel: line.speakerLabel, usesLongSessionDisplay: usesLongSessionMode)
        }
    }

    private func drainAzureTranslations() async throws -> Bool {
        guard !isTranscribeOnlyMode else { return true }
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while translationTask != nil, ContinuousClock.now < deadline {
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(20))
        }
        return translationTask == nil
    }

    private func finishCohereCapture() {
        guard isRunning, !isFinishingCohere else { return }
        isFinishingCohere = true
        statusMessage = CohereCopy.finishing
        audioSamplePipelineRegistry.clear()
        let service = cohereTranscriber
        cohereFinishTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            await service.finish()
            guard !Task.isCancelled, service === cohereTranscriber, isRunning else { return }
            let translated: Bool
            do { translated = try await drainCohereTranslations() }
            catch { return }
            guard !Task.isCancelled, service === cohereTranscriber, isRunning else { return }
            isFinishingCohere = false
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: translated ? nil : CohereCopy.translationFinishTimedOut)
            cohereFinishTask = nil
        }
    }

    private func drainCohereTranslations() async throws -> Bool {
        try await drainAzureTranslations()
    }

    private func finishPipeline(statusOverride: String?) {
        let captureAlreadyStoppingForHyMT = isFinishingHyMT
        hyMTFinishTask?.cancel()
        hyMTFinishTask = nil
        isFinishingHyMT = false
        cohereFinishTask?.cancel()
        cohereFinishTask = nil
        isFinishingCohere = false
        isFinishingQwenTranslation = false
        isReconnectingQwenTranslation = false
        isFinishingSoniox = false
        isReconnectingSoniox = false
        isFinishingMistralSTT = false
        isReconnectingMistralSTT = false
        isFinishingGrokSTT = false
        isReconnectingGrokSTT = false
        isFinishingNariSTT = false
        isReconnectingNariSTT = false
        isFinishingAzureMAI = false
        openAIFinishTask?.cancel()
        openAIFinishTask = nil
        openAIReconnectTask?.cancel()
        openAIReconnectTask = nil
        isFinishingOpenAI = false
        isReconnectingOpenAI = false
        openAIReconnectAttempt = 0
        lastOpenAIBackpressureToastCount = 0
        invalidateCaptureStartAttempt()
        cancelTranslationSessionWarmup()
        if cancelModelAssetDownload() {
            refreshModelAvailability()
        }
        transcriptCheckpointTask?.cancel()
        transcriptCheckpointTask = nil
        flushOpenAIPendingTextIfNeeded()
        openAITranscriber.stop()
        flushOpenAITerminalTranscriptMailbox()
        flushPendingRecognizedCaption()
        flushPendingCaptionPresentation()
        discardCoherePreview()
        if isUsingHyMT { settleHyMTTranslationsForStop() }
        let hadTranscriptToSave = isTranscriptPersistenceEnabled
            && (!visibleTranscript().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !activeAutosaveSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            )
        let didSaveTranscript = flushPendingTranscriptSave()
        resetLiveSessionState(clearsVisibleLines: false)
        isPaused = false
        setCaptionersPaused(false)
        isStarting = false
        isRunning = false
        applyNextAppleCaptionProfile()
        if let statusOverride {
            statusMessage = statusOverride
        } else if didSaveTranscript {
            statusMessage = AppText.transcriptSavedToast
        } else if !hadTranscriptToSave {
            statusMessage = AppText.stopped
        }
        stopCaptioners(openAITranscriberAlreadyStopped: true)
        if didSaveTranscript {
            showToast(AppText.transcriptSavedToast)
        }

        if !captureAlreadyStoppingForHyMT { scheduleCaptureStop() }
    }

    private func scheduleCaptureStop() {
        let previousStopTask = captureStopTask
        captureStopTask = Task { @MainActor in
            if let previousStopTask { await previousStopTask.value }
            await stopCapture()
        }
    }

    private func invalidateCaptureStartAttempt() {
        activeCaptureStartGeneration = nil
        captureStartTask?.cancel()
        captureStartTask = nil
    }

    private func completeCaptureStartAttempt(generation: UInt64) {
        guard activeCaptureStartGeneration == generation else { return }
        activeCaptureStartGeneration = nil
        captureStartTask = nil
        if !isRunning {
            isStarting = false
        }
    }

    private func handleCancelledCaptureStart(
        generation: UInt64,
        error: Error
    ) async {
        if translationSessionWarmupGeneration == generation {
            cancelTranslationSessionWarmup()
        }
        guard pipelineLifecycle.fail(generation: generation) else {
            // stop() may have invalidated this task while a permission prompt
            // was suspended. It must not affect a newer generation, but it can
            // still have resumed and initialized the old captioners.
            stopCaptionersIfOwned(by: generation)
            return
        }

        isStarting = false
        isRunning = false
        stopCaptioners()
        await stopCapture()
        statusMessage = AppText.startFailed(error.localizedDescription)
    }

    private func handlePipelineStartError(
        _ error: PipelineStartError,
        generation: UInt64
    ) async {
        if translationSessionWarmupGeneration == generation {
            cancelTranslationSessionWarmup()
        }
        if pipelineLifecycle.isActive(generation: generation) {
            _ = pipelineLifecycle.fail(generation: generation)
        }
        guard activeCaptureStartGeneration == generation else {
            stopCaptionersIfOwned(by: generation)
            return
        }

        isStarting = false
        isRunning = false
        stopCaptioners()
        await stopCapture()
        presentCaptureStartFailure(
            AppText.startFailed(error.localizedDescription),
            recoveryAction: .retry
        )
    }

    private func stopCaptionersIfOwned(by generation: UInt64) {
        guard activeCaptionerGeneration == generation else { return }
        stopCaptioners()
    }

    private func currentStartConfiguration() -> StartConfiguration {
        StartConfiguration(
            audioInputSource: audioInputSource,
            microphoneDeviceUniqueID: selectedMicrophoneDevice.uniqueID,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            selectedModel: selectedModel,
            openAITranscriptionModel: openAITranscriptionModel,
            openAITranslationModel: openAITranslationModel,
            openAIRealtimeOptions: openAIRealtimeOptions,
            geminiTranslationModel: geminiTranslationModel,
            geminiLiveVoiceName: geminiLiveVoiceName,
            metaTranscriptionModel: metaTranscriptionModel,
            qwenTranslationModel: qwenTranslationModel,
            qwenWorkspaceID: qwenWorkspaceID,
            qwenAudioOutputEnabled: isUsingQwenRealtimeTranslation && isDubbingEnabled,
            grokTranscriptionModel: grokTranscriptionModel,
            usesGrokSourceAutoDetection: isGrokSourceAutoDetectionEnabled,
            sonioxTranslationModel: sonioxTranslationModel,
            usesSonioxSourceAutoDetection: isSonioxSourceAutoDetectionEnabled,
            mistralTranscriptionModel: mistralTranscriptionModel,
            usesMistralSourceAutoDetection: isMistralSourceAutoDetectionEnabled,
            nariTranscriptionModel: nariTranscriptionModel,
            usesNariSourceAutoDetection: isNariSourceAutoDetectionEnabled,
            azureMAIEnabled: isUsingAzureMAI,
            azureSpeechEndpoint: azureSpeechEndpoint,
            azureTranscriptionModel: azureTranscriptionModel,
            maiStreamingEndpoint: maiStreamingEndpoint,
            maiStreamingDeployment: maiStreamingDeployment,
            usesMetaSpeakerLabels: isMetaSpeakerLabelsEnabled,
            usesAppleSourceAutoDetection: isUsingAppleSourceAutoDetection,
            usesJevSelection: isJevSelectionEnabled,
            usesAppleFastCaptions: isUsingAppleFastCaptions,
            appleTranslationOptions: appleTranslationOptions,
            hyMTEnabled: isUsingHyMT,
            hyMTModel: selectedHyMTModel,
            hyMTTerminologyText: hyMTTerminologyText,
            cohereEnabled: isUsingCohere,
            cohereTranscribeModel: cohereTranscribeModel,
            cohereTranscriptMode: cohereTranscriptMode,
            cohereCaptionPacing: cohereCaptionPacing,
            usesCohereSourceAutoDetection: isCohereSourceAutoDetectionEnabled,
            usesSystemWideAudioTap: isSystemWideAudioTapEnabled
        )
    }

    private func validatePipelineStart(
        generation: UInt64,
        configuration: StartConfiguration
    ) throws {
        guard !Task.isCancelled, isStarting else {
            throw CancellationError()
        }

        switch pipelineLifecycle.validateStart(
            generation: generation,
            currentConfiguration: currentStartConfiguration()
        ) {
        case .valid:
            guard configuration == currentStartConfiguration() else {
                throw PipelineStartError.configurationChanged
            }
        case .staleGeneration:
            throw CancellationError()
        case .configurationChanged:
            throw PipelineStartError.configurationChanged
        }
    }

    private func handleFatalPipelineError(
        _ error: Error,
        generation: UInt64? = nil
    ) {
        let didEndLifecycle: Bool
        if let generation {
            didEndLifecycle = pipelineLifecycle.fail(generation: generation)
        } else {
            didEndLifecycle = pipelineLifecycle.failCurrent()
        }
        guard didEndLifecycle, isRunning || isStarting else { return }

        finishPipeline(statusOverride: error.localizedDescription)
    }

    private func handleSystemAudioCaptureStoppedByUser(generation: UInt64) {
        if isUsingHyMT, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishHyMTCapture()
            return
        }
        if isUsingQwenTranslation, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishQwenCapture()
            return
        }
        if isUsingSoniox, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishSonioxCapture()
            return
        }
        if isUsingMistralSTT, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishMistralCapture()
            return
        }
        if isUsingGrokSTT, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishGrokCapture()
            return
        }
        if isUsingNariSTT, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishNariCapture()
            return
        }
        if isUsingAzureMAI, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            stop()
            return
        }
        if isUsingCohere, isRunning, pipelineLifecycle.acceptsSample(generation: generation) {
            finishCohereCapture()
            return
        }
        guard pipelineLifecycle.fail(generation: generation),
              isRunning || isStarting
        else {
            return
        }

        finishPipeline(statusOverride: nil)
    }

    private func handleCaptureStartFailure(
        _ error: Error,
        generation: UInt64,
        configuration: StartConfiguration
    ) async {
        if translationSessionWarmupGeneration == generation {
            cancelTranslationSessionWarmup()
        }
        if configuration.audioInputSource == .systemAudio,
           SystemAudioCapture.isUserStoppedError(error) {
            handleSystemAudioCaptureStoppedByUser(generation: generation)
            return
        }

        guard pipelineLifecycle.fail(generation: generation) else {
            // A capture/provider callback already ended this generation.
            return
        }
        isStarting = false
        isRunning = false
        stopCaptioners()
        await stopCapture()
        presentCaptureStartFailure(
            AppText.startFailed(error.localizedDescription),
            recoveryAction: .forFailure(error, audioInputSource: configuration.audioInputSource)
        )
    }

    func startReadinessAssessment() -> StartReadinessAssessment {
        engineReadiness(for: ProcessingEngine.current(for: self))
    }

    // 엔진을 실제로 전환하지 않고 선택 직후의 기본 출력 모드로 준비 상태를 평가한다.
    func engineReadiness(for engine: ProcessingEngine, usePreset: Bool = false) -> StartReadinessAssessment {
        if engine == .hyMT, !isHyMTModelInstalled || isHyMTModelChecking || isHyMTModelDownloading {
            return .init(issue: .hyMTModelMissing)
        }
        if engine == .cohere, !isCohereModelInstalled || isCohereModelChecking || isCohereModelDownloading {
            return .init(issue: .cohereModelMissing)
        }
        if engine == .qwen, !hasQwenConfiguration {
            return .init(issue: .qwenConfigurationMissing)
        }
        if engine == .soniox {
            if !hasSonioxAPIKey { return .init(issue: .sonioxAPIKeyMissing) }
            if !isSonioxSourceAutoDetectionEnabled, SonioxTranslationModel.languageCode(for: standardSourceLanguage) == nil {
                return .init(issue: .sonioxLanguageUnsupported)
            }
            if !isTranscribeOnlyMode, SonioxTranslationModel.languageCode(for: targetLanguage) == nil {
                return .init(issue: .sonioxLanguageUnsupported)
            }
        }
        if engine == .mistral {
            if !hasMistralAPIKey { return .init(issue: .mistralAPIKeyMissing) }
            if !isMistralSourceAutoDetectionEnabled, MistralTranscriptionModel.languageCode(for: standardSourceLanguage) == nil {
                return .init(issue: .mistralLanguageUnsupported)
            }
        }
        if engine == .grok {
            if !hasGrokAPIKey { return .init(issue: .grokAPIKeyMissing) }
            if !isGrokSourceAutoDetectionEnabled, GrokTranscriptionModel.languageCode(for: standardSourceLanguage) == nil {
                return .init(issue: .grokLanguageUnsupported)
            }
        }
        if engine == .nari {
            if nariTranscriptionModel.isLegacyFreeEndpoint {
                return StartReadinessAssessment(issue: .nariLegacyFreeModelSelected)
            }
            if !hasNariAPIKey {
                return StartReadinessAssessment(issue: .nariAPIKeyMissing)
            }
            if !isNariSourceAutoDetectionEnabled,
               NariTranscriptionModel.languageCode(for: standardSourceLanguage) == nil {
                return StartReadinessAssessment(issue: .nariLanguageUnsupported)
            }
        }
        if engine == .azure, !hasAzureSpeechAPIKey || !hasAzureConfiguration {
            return StartReadinessAssessment(issue: .azureConfigurationMissing)
        }
        let localModel: IntelligenceModel?
        if engine == ProcessingEngine.current(for: self), !usePreset {
            localModel = requiredLocalModelForStart
        } else {
            localModel = switch engine {
            case .apple: .appleSystem
            case .hyMT: .appleSpeechOnly
            case .cohere, .azure, .meta, .mistral: .appleOnDevice
            case .openAI, .gemini, .qwen, .soniox, .grok, .nari: nil
            }
        }
        return StartReadinessPolicy.assess(
            requiresOpenAIAPIKey: engine == .openAI,
            hasOpenAIAPIKey: hasOpenAIAPIKey,
            requiresGeminiAPIKey: engine == .gemini,
            hasGeminiAPIKey: hasGeminiAPIKey,
            requiresMetaAPIKey: engine == .meta,
            hasMetaAPIKey: hasMetaAPIKey,
            requiredLocalModelAvailability: localModel.map { model in
                if engine == ProcessingEngine.current(for: self), !usePreset {
                    return modelAvailability(for: model)
                }
                let pair = readinessPair(for: engine)
                if pair == activeReadinessPair { return modelAvailability(for: model) }
                return alternateAvailability[pair]?[model.id] ?? .checking(for: model)
            }
        )
    }

    struct ReadinessPair: Hashable {
        let source: LanguageOption
        let target: LanguageOption
        let quality: AppleTranslationQuality
    }

    private var alternateAvailability: [ReadinessPair: [String: ModelAvailability]] = [:]

    private var activeReadinessPair: ReadinessPair {
        ReadinessPair(source: sourceLanguage, target: targetLanguage, quality: appleTranslationOptions.effectiveQuality)
    }

    private func readinessPair(for engine: ProcessingEngine) -> ReadinessPair {
        let source = engine == .cohere ? storedCohereSourceLanguage ?? standardSourceLanguage : standardSourceLanguage
        var target = targetLanguage
        if engine == .cohere, !isCohereSourceAutoDetectionEnabled, source == target {
            target = fallbackTargetLanguage(excluding: source, preferred: .korean)
        }
        let quality = engine == .apple && appleFastCaptionsEnabled ? AppleTranslationQuality.realtime : appleTranslationQuality
        return ReadinessPair(source: source, target: target, quality: AppleTranslationOptions(quality: quality).effectiveQuality)
    }

    // Cohere의 개별 언어와 Apple 빠른 자막의 품질이 다를 때만 대기 화면에서 추가로 확인한다.
    var alternateReadinessPairs: Set<ReadinessPair> {
        guard !isRunning, !isStarting else { return [] }
        let pairs: Set<ReadinessPair> = [readinessPair(for: .apple), readinessPair(for: .cohere), readinessPair(for: .meta)]
        return pairs.subtracting([activeReadinessPair])
    }

    func refreshAlternateReadiness() async {
        let pairs = alternateReadinessPairs
        alternateAvailability = [:]
        for pair in pairs {
            guard !Task.isCancelled, !isRunning, !isStarting else { return }
            let result = await fetchModelAvailability(source: pair.source, target: pair.target, quality: pair.quality)
            guard !Task.isCancelled, alternateReadinessPairs == pairs else { return }
            alternateAvailability[pair] = result
        }
    }

    private var requiredLocalModelForStart: IntelligenceModel? {
        if isUsingHyMT { return .appleSpeechOnly }
        if isUsingCohere { return isTranscribeOnlyMode ? nil : .appleOnDevice }
        if isUsingQwenRealtimeTranslation || isUsingSoniox { return nil }
        if isUsingQwenASRStreaming { return isTranscribeOnlyMode ? nil : .appleOnDevice }
        if isUsingNariSTT || isUsingGrokSTT || isUsingMistralSTT {
            return isTranscribeOnlyMode ? nil : .appleOnDevice
        }
        if openAITranslationModel.usesRealtimeAudioTranslation {
            return nil
        }
        if openAITranscriptionModel.isEnabled {
            return isTranscribeOnlyMode ? nil : .appleOnDevice
        }
        if isUsingMetaScribe || isUsingAzureMAI {
            return .appleOnDevice
        }
        if isUsingGemini {
            return nil
        }
        return selectedModel
    }

    func statusMessage(for readiness: StartReadinessAssessment) -> String {
        switch readiness.issue {
        case nil:
            return AppText.ready
        case .openAIAPIKeyMissing:
            return AppText.openAIAPIKeyRequiredForGPTMode
        case .geminiAPIKeyMissing:
            return AppText.geminiAPIKeyMissing
        case .azureConfigurationMissing:
            return AzureMAICopy.configurationRequired
        case .metaAPIKeyMissing:
            return AppText.metaAPIKeyMissing
        case .qwenConfigurationMissing:
            return QwenCopy.configurationRequired(for: isUsingQwenTranslation ? qwenTranslationModel : preferredQwenModel)
        case .sonioxAPIKeyMissing:
            return SonioxCopy.configurationRequired
        case .sonioxLanguageUnsupported:
            return SonioxCopy.languageUnsupported
        case .mistralAPIKeyMissing:
            return MistralCopy.configurationRequired
        case .mistralLanguageUnsupported:
            return MistralCopy.languageUnsupported
        case .grokAPIKeyMissing:
            return GrokCopy.configurationRequired
        case .grokLanguageUnsupported:
            return GrokCopy.languageUnsupported
        case .nariAPIKeyMissing:
            return NariCopy.configurationRequired
        case .nariLanguageUnsupported:
            return NariCopy.languageUnsupported
        case .hyMTModelMissing:
            if isHyMTModelChecking { return HyMTCopy.checking }
            if isHyMTModelDownloading { return AppText.modelStatusDownloading }
            return HyMTCopy.required(for: selectedHyMTModel)
        case .cohereModelMissing:
            if isCohereModelChecking { return CohereCopy.checking }
            if isCohereModelDownloading { return CohereCopy.downloading }
            return CohereCopy.required
        case .nariLegacyFreeModelSelected:
            return NariCopy.legacyFreeModelEnded
        case .localAssetsChecking:
            return AppText.startBlockedLocalAssetsChecking
        case .localAssetsDownloadRequired:
            return AppText.startBlockedLocalAssetsDownloadRequired
        case .localAssetsUnavailable(let detail):
            return AppText.startBlockedLocalAssetsUnavailable(detail)
        }
    }

    private func recoveryAction(for readiness: StartReadinessAssessment) -> CaptureStartRecoveryAction? {
        CaptureStartRecoveryAction.forReadiness(readiness)
    }

    func dismissCaptureStartFailure() {
        captureStartFailureMessage = nil
        captureStartRecoveryAction = nil
    }

    private func presentCaptureStartFailure(
        _ message: String,
        recoveryAction: CaptureStartRecoveryAction?
    ) {
        statusMessage = message
        captureStartFailureMessage = message
        captureStartRecoveryAction = recoveryAction
    }

    func pause() {
        guard captureControlState.canPause else { return }
        captionTiming.pause()
        if coherePreviewPrefix != nil { discardCoherePreview() }

        if isUsingQwenTranslation {
            pauseQwenCapture()
            return
        }
        if isUsingSoniox {
            pauseSonioxCapture()
            return
        }
        if isUsingMistralSTT {
            pauseMistralCapture()
            return
        }
        if isUsingGrokSTT {
            pauseGrokCapture()
            return
        }
        if isUsingNariSTT {
            pauseNariCapture()
            return
        }

        flushOpenAIPendingTextIfNeeded()
        flushPendingRecognizedCaption()
        flushPendingCaptionPresentation()
        transcriptCleanupTask?.cancel()
        transcriptCleanupTask = nil
        commitCurrentPartial()
        organizeCurrentTranscript(sourceTextOverride: visibleTranscript())
        _ = checkpointPendingTranscriptSave(synchronously: true)
        setCaptionersPaused(true)
        stopSpeaking()
        isPaused = true
        statusMessage = AppText.paused
    }

    func resume() {
        guard captureControlState.canResume else { return }
        if isUsingQwenTranslation {
            resumeQwenCapture()
            return
        }
        if isUsingSoniox {
            resumeSonioxCapture()
            return
        }
        if isUsingMistralSTT {
            resumeMistralCapture()
            return
        }
        if isUsingGrokSTT {
            resumeGrokCapture()
            return
        }
        if isUsingNariSTT {
            resumeNariCapture()
            return
        }
        pendingAutoDetectionLanguageChange = nil
        flushOpenAIPendingTextIfNeeded()

        setCaptionersPaused(false)
        isPaused = false
        lastRecognitionAt = Date()
        statusMessage = AppText.listeningForSpeech(from: audioInputSource)
    }

    func confirmAutoDetectionLanguageChange() {
        guard let pendingAutoDetectionLanguageChange else { return }

        self.pendingAutoDetectionLanguageChange = nil
        let detectedLanguage = pendingAutoDetectionLanguageChange.detectedLanguage
        let bufferedSourceText = pendingAutoDetectionLanguageChange.sourceText
        let bufferedConfidence = pendingAutoDetectionLanguageChange.confidence
        let didSaveTranscript = flushPendingTranscriptSave()

        resetLiveSessionState(clearsVisibleLines: true)
        appleAutoDetectionPreferredLanguage = detectedLanguage
        setCaptionersPaused(false)
        isPaused = false
        lastRecognitionAt = Date()
        statusMessage = AppText.listeningForSpeech(from: audioInputSource)

        if didSaveTranscript {
            showToast(AppText.transcriptSavedToast)
        }

        Task { @MainActor in
            appendCaption(
                sourceText: bufferedSourceText,
                recognizedLanguage: detectedLanguage,
                confidence: bufferedConfidence,
                isFinal: false
            )
        }
    }

    func keepCurrentAutoDetectionLanguage() {
        guard pendingAutoDetectionLanguageChange != nil else { return }

        pendingAutoDetectionLanguageChange = nil
        setCaptionersPaused(false)
        isPaused = false
        lastRecognitionAt = Date()
        statusMessage = AppText.listeningForSpeech(from: audioInputSource)
    }

    func showAppleSourceAutoDetectionUnavailableNotice() {
        isAppleSourceAutoDetectionEnabled = false
        showToast(AppText.appleAutoLanguageModeUnavailableToast)
    }

    func finishApplicationTermination() async {
        isPreparingApplicationTermination = true
        let captureStart = (isUsingHyMT || isUsingCohere) ? captureStartTask : nil
        let hyMTTranslation = isUsingHyMT ? translationTask : nil
        let hyMTWarmup = isUsingHyMT ? translationSessionWarmupTask : nil
        prepareForTermination()
        // 이미 시작한 정지와 취소된 추론이 자원을 놓은 뒤 앱을 종료한다.
        await captureStopTask?.value
        if let hyMTTranslation { await hyMTTranslation.value }
        if let hyMTWarmup { await hyMTWarmup.value }
        await captureStart?.value
        await hyMTTranslator.shutdown()
        await CohereTranscribePipeline.shared.unload()
    }

    func prepareForTermination() {
        if (isUsingHyMT || isUsingCohere), isRunning || isStarting {
            if isUsingHyMT {
                freezeHyMTRecognition()
                flushPendingRecognizedCaption()
                flushPendingCaptionPresentation()
            }
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: AppText.translationCancelled)
        }
        hyMTModelTask?.cancel()
        cohereModelTask?.cancel()
        cohereFinishTask?.cancel()
        cohereTranscriber.stop()
        cancelModelAssetDownload()
        cancelTranslationSessionWarmup()
        transcriptCheckpointTask?.cancel()
        transcriptCheckpointTask = nil
        flushPendingRecognizedCaption()
        flushPendingCaptionPresentation()
        if isUsingHyMT || isUsingCohere {
            // 정지 시 저장한 자막을 다시 만들지 않고, 쓰기 실패로 남은 내용만 재시도한다.
            _ = persistStagedTranscriptSave(clearsStagedText: true, reloadsLibrary: true)
        } else {
            _ = flushPendingTranscriptSave()
        }
    }

    var capturePermissionSteps: [PrivacySettingsPane] {
        CapturePermissionSetup.steps(
            usesMicrophone: audioInputSource == .microphone,
            usesAppleSpeech: usesAppleSpeechTranscriber(for: currentStartConfiguration())
        )
    }

    func startCapturePermissionSetup() {
        let steps = capturePermissionSteps
        Task { @MainActor [weak self] in
            guard let self, self.canSetUpCapturePermissions(for: steps) else { return }
            let settingsPane = await self.capturePermissionSetup.run(
                steps: steps,
                isCurrent: { self.canSetUpCapturePermissions(for: steps) },
                request: self.requestCapturePermission
            )
            if let settingsPane { self.openPrivacySettings(settingsPane) }
        }
    }

    func resumeCapturePermissionSetupIfApproved() {
        let steps = capturePermissionSteps
        if capturePermissionSetup.canResume(steps: steps, isAllowed: { CapturePermissionStatus.read($0) == .allowed }) {
            startCapturePermissionSetup()
        }
    }

    private func canSetUpCapturePermissions(for steps: [PrivacySettingsPane]) -> Bool {
        !isRunning && !isStarting && capturePermissionSteps == steps
    }

    private func requestCapturePermission(_ pane: PrivacySettingsPane) async -> CapturePermissionSetup.RequestResult {
        if pane == .screenRecording {
            return switch systemAudioCapture.screenRecordingAccessOutcome() {
            case .allowed: .allowed
            case .requested: .approvalNeeded
            case .settingsRequired: .settingsRequired
            }
        }

        switch CapturePermissionStatus.read(pane) {
        case .allowed: return .allowed
        case .restricted: return .restricted
        case .notDetermined:
            let allowed = await (pane == .microphone
                ? MicrophoneAudioCapture.requestMicrophoneAccess()
                : LiveSpeechTranscriber.requestAuthorization())
            return allowed ? .allowed : .approvalNeeded
        case .notGranted, .denied, .unknown: return .settingsRequired
        }
    }

    func openPrivacySettings(_ pane: PrivacySettingsPane) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane.anchor)") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    var selectedMicrophoneDevice: MicrophoneInputDevice {
        microphoneInputDevices.first { $0.id == selectedMicrophoneInputDeviceID }
            ?? .systemDefault
    }

    func refreshMicrophoneInputDevices() {
        microphoneInputDevices = MicrophoneDeviceCatalog.availableInputDevices()
        if !microphoneInputDevices.contains(where: { $0.id == selectedMicrophoneInputDeviceID }) {
            selectedMicrophoneInputDeviceID = MicrophoneInputDevice.systemDefaultID
        }
    }

    private var selectedSpeechOutputDeviceUID: String? {
        speechOutputDeviceID == SpeechOutputDevice.systemDefaultID ? nil : speechOutputDeviceID
    }

    /// Re-reads the connected speakers and re-applies the chosen one to every output.
    /// A disconnected choice stays selected; the outputs play on the system default
    /// until it reconnects.
    func refreshSpeechOutputDevices() {
        let devices = SpeechOutputDeviceCatalog.availableOutputDevices(
            selectedID: speechOutputDeviceID, selectedName: speechOutputDeviceName
        )
        if devices != speechOutputDevices { speechOutputDevices = devices }
        let uid = selectedSpeechOutputDeviceUID
        speechOutput.setOutputDevice(uid: uid)
        geminiSpeechOutput.setOutputDevice(uid: uid)
        qwenSpeechOutput.setOutputDevice(uid: uid)
        maiSpeechOutput.setOutputDevice(uid: uid)
        openAIRealtimeAudioOutput.setOutputDevice(uid: uid)
    }

    private func observeSpeechOutputDeviceChanges() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refreshSpeechOutputDevices() }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            .main,
            listener
        )
        if status == noErr {
            speechOutputDeviceListener = listener
        }
    }

    deinit {
        if let listener = speechOutputDeviceListener {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDevices,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                .main,
                listener
            )
        }
    }

    func saveOpenAIAPIKey(_ key: String) throws {
        try OpenAIAPIKeyStore.saveAPIKey(key)
        hasOpenAIAPIKey = true
        statusMessage = AppText.openAIAPIKeySaved
        refreshModelAvailability()
    }

    func removeOpenAIAPIKey() throws {
        try OpenAIAPIKeyStore.deleteAPIKey()
        hasOpenAIAPIKey = false
        statusMessage = AppText.openAIAPIKeyRemoved
        refreshModelAvailability()
    }

    func saveGeminiAPIKey(_ key: String) throws {
        try GeminiAPIKeyStore.saveAPIKey(key)
        hasGeminiAPIKey = true
        statusMessage = AppText.geminiAPIKeySaved
        refreshModelAvailability()
    }

    func removeGeminiAPIKey() throws {
        try GeminiAPIKeyStore.deleteAPIKey()
        hasGeminiAPIKey = false
        statusMessage = AppText.geminiAPIKeyRemoved
        refreshModelAvailability()
    }

    func saveMetaAPIKey(_ key: String) throws {
        try MetaAPIKeyStore.saveAPIKey(key)
        hasMetaAPIKey = true
        statusMessage = AppText.metaAPIKeySaved
        refreshModelAvailability()
    }

    func removeMetaAPIKey() throws {
        try MetaAPIKeyStore.deleteAPIKey()
        hasMetaAPIKey = false
        statusMessage = AppText.metaAPIKeyRemoved
        refreshModelAvailability()
    }

    func openTranscriptsFolder() {
        do {
            try ensureTranscriptDirectoryExists()
            NSWorkspace.shared.open(transcriptsDirectoryURL)
        } catch {
            statusMessage = AppText.saveLibraryFailed(error.localizedDescription)
            transcriptLibraryError = error.localizedDescription
        }
    }

    var languageSummary: String {
        if isUsingQwenRealtimeTranslation || (isUsingSoniox && isSonioxSourceAutoDetectionEnabled && !isTranscribeOnlyMode) {
            return AppText.openAILanguageSummary(target: targetLanguage.localizedTitle)
        }
        if isUsingGeminiTranscriptionMode
            || (isUsingNariSTT && isNariSourceAutoDetectionEnabled)
            || (isUsingGrokSTT && isGrokSourceAutoDetectionEnabled)
            || (isUsingMistralSTT && isMistralSourceAutoDetectionEnabled)
            || (isUsingSoniox && isSonioxSourceAutoDetectionEnabled && isTranscribeOnlyMode) {
            return AppText.localized(
                english: "Automatic language detection",
                korean: "입력 언어 자동 감지",
                japanese: "入力言語を自動検出",
                chineseSimplified: "自动检测输入语言"
            )
        }
        if isTranscribeOnlyMode {
            return AppText.transcribeLanguageSummary(source: sourceLanguage.localizedTitle)
        }
        if isUsingOpenAIRealtimeTranslation {
            return AppText.openAILanguageSummary(target: targetLanguage.localizedTitle)
        }
        if isUsingAppleSourceAutoDetection {
            return AppText.openAILanguageSummary(target: targetLanguage.localizedTitle)
        }
        return AppText.languageSummary(source: sourceLanguage.localizedTitle, target: targetLanguage.localizedTitle)
    }

    var isUsingAppleSourceAutoDetection: Bool {
        isAppleSourceAutoDetectionAvailable
            && isAppleSourceAutoDetectionEnabled
            && !openAITranscriptionModel.isEnabled
            && !openAITranslationModel.isEnabled
            && !isUsingGeminiTranslation
            && !isUsingQwenTranslation
            && !isUsingSoniox
            && !isUsingMistralSTT
            && !isUsingCohere
    }

    var isAppleSourceAutoDetectionAvailable: Bool {
        !Self.isAppleSourceAutoDetectionTemporarilyDisabled
    }

    func usePreferredLanguageForOpenAIOutput() {
        let preferredLanguage = LanguageOption.preferredSystemLanguage(fallback: targetLanguage)
        if targetLanguage != preferredLanguage {
            targetLanguage = preferredLanguage
        }
    }

    func useQuickSourceLanguage(_ language: LanguageOption) {
        guard !isRunning else { return }
        guard !isTranscribeOnlyMode else {
            sourceLanguage = language
            return
        }

        let previousSourceLanguage = sourceLanguage
        let nextTargetLanguage = language == targetLanguage
            ? fallbackTargetLanguage(excluding: language, preferred: previousSourceLanguage)
            : targetLanguage
        updateLanguagePair(source: language, target: nextTargetLanguage)
    }

    func useCohereInputLanguage(_ language: LanguageOption?) {
        guard isUsingCohere, !isRunning, !isStarting else { return }
        if let language { useQuickSourceLanguage(language) }
        isCohereSourceAutoDetectionEnabled = language == nil
    }

    func useQuickTargetLanguage(_ language: LanguageOption) {
        guard !isRunning else { return }
        guard !isTranscribeOnlyMode else { return }
        guard isUsingQwenRealtimeTranslation || (isUsingSoniox && isSonioxSourceAutoDetectionEnabled)
                || (isUsingCohere && isCohereSourceAutoDetectionEnabled)
                || language != sourceLanguage else {
            showToast(AppText.sameLanguageTranslationUnavailable)
            return
        }

        updateLanguagePair(source: sourceLanguage, target: language)
    }

    func swapQuickLanguagePair() {
        guard !isRunning, !isTranscribeOnlyMode, canSwapQuickLanguagePair else { return }

        updateLanguagePair(
            source: targetLanguage,
            target: fallbackTargetLanguage(excluding: targetLanguage, preferred: sourceLanguage)
        )
    }

    var canSwapQuickLanguagePair: Bool {
        !isUsingCohere || (!isCohereSourceAutoDetectionEnabled && LanguageOption.supported.contains(sourceLanguage))
    }

    func requestAPIKeySettings(provider: CredentialProvider? = nil) {
        requestedAPIKeyProvider = provider
        requestedSettingsCategoryID = "apiKeys"
    }

    func requestGeneralSettings() {
        requestedAPIKeyProvider = nil
        requestedSettingsCategoryID = "general"
    }

    func requestPermissionSettings() {
        requestedAPIKeyProvider = nil
        requestedSettingsCategoryID = "permissions"
    }

    @ObservationIgnored private var settingsBatchDepth = 0
    @ObservationIgnored private var batchNeedsPersistSettings = false
    @ObservationIgnored private var batchNeedsResetTranslationCache = false
    @ObservationIgnored private var batchNeedsResetDubbingProgress = false
    @ObservationIgnored private var batchNeedsRefreshModelAvailability = false
#if DEBUG
    @ObservationIgnored var settingsPersistCountForTesting = 0
    @ObservationIgnored var modelAvailabilityRefreshCountForTesting = 0
#endif

    private enum ProviderSlot {
        case hyMT
        case cohere
        case qwen
        case soniox
        case mistral
        case grok
        case nari
        case azureMAI
        case openAITranscription
        case openAITranslation
        case gemini
        case meta
    }

    private func performBatchedSettingsUpdate(_ body: () -> Void) {
        settingsBatchDepth += 1
        defer {
            settingsBatchDepth -= 1
            if settingsBatchDepth == 0 {
                flushBatchedSettingsUpdate()
            }
        }
        body()
    }

    private func flushBatchedSettingsUpdate() {
        let shouldPersist = batchNeedsPersistSettings
        let shouldResetCache = batchNeedsResetTranslationCache
        let shouldResetDubbing = batchNeedsResetDubbingProgress
        let shouldRefreshAvailability = batchNeedsRefreshModelAvailability
        batchNeedsPersistSettings = false
        batchNeedsResetTranslationCache = false
        batchNeedsResetDubbingProgress = false
        batchNeedsRefreshModelAvailability = false

        if shouldPersist { persistSelectedSettings() }
        if shouldResetCache { resetTranslationCache() }
        if shouldResetDubbing { resetDubbingProgress() }
        if shouldRefreshAvailability { refreshModelAvailability() }
    }

    private func deactivateOtherProviders(keeping active: ProviderSlot?) {
        performBatchedSettingsUpdate {
            if active != .hyMT, isUsingHyMT { isUsingHyMT = false }
            if active != .cohere, isUsingCohere { isUsingCohere = false }
            if active != .qwen, qwenTranslationModel != .off { qwenTranslationModel = .off }
            if active != .soniox, sonioxTranslationModel != .off { sonioxTranslationModel = .off }
            if active != .mistral, mistralTranscriptionModel != .off { mistralTranscriptionModel = .off }
            if active != .grok, grokTranscriptionModel != .off { grokTranscriptionModel = .off }
            if active != .nari, nariTranscriptionModel != .off { nariTranscriptionModel = .off }
            if active != .azureMAI, isUsingAzureMAI { isUsingAzureMAI = false }
            if active != .openAITranscription, openAITranscriptionModel != .off { openAITranscriptionModel = .off }
            if active != .openAITranslation, openAITranslationModel != .off { openAITranslationModel = .off }
            if active != .gemini, geminiTranslationModel != .off { geminiTranslationModel = .off }
            if active != .meta, metaTranscriptionModel != .off { metaTranscriptionModel = .off }
            if active != nil, isTranscriptLintEnabled { isTranscriptLintEnabled = false }
        }
    }

    func useAppleDefaultMode() {
        performBatchedSettingsUpdate {
            deactivateOtherProviders(keeping: nil)
            clearTranscribeOnlyNotice(resetActivation: true)
            if selectedModel != .appleSystem { selectedModel = .appleSystem }
            applyAppleVoiceOutputDefault()
            restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
        }
    }

    // 제공자는 OpenAI로 유지하고 출력 목적에 맞는 기존 음성 모델을 선택한다.
    func useOpenAIMode(_ mode: LiveOutputMode? = nil) {
        guard !isRunning, !isStarting else { return }
        let mode = mode ?? openAIOutputMode
        let wasUsingOpenAI = isUsingOpenAIRealtime
        performBatchedSettingsUpdate {
            if preferredOpenAIOutputMode != mode {
                preferredOpenAIOutputMode = mode
            }
            guard !wasUsingOpenAI || liveOutputMode != mode else { return }
            switch mode {
            case .translation:
                useGPTRealtimeMode(model: .gptRealtimeTranslate, preservePreferences: wasUsingOpenAI)
            case .transcription:
                useGPTTranscriptionMode()
            }
        }
    }

    func useGPTRealtimeMode() {
        useGPTRealtimeMode(model: openAITranslationModel.isEnabled ? openAITranslationModel : .gptRealtimeTranslate)
    }

    func useGPTRealtimeMode(model: OpenAIRealtimeTranslationModel, preservePreferences: Bool = false) {
        performBatchedSettingsUpdate {
            preferredOpenAIOutputMode = .translation
            let selectedOpenAIModel = model.isSupportedLiveTranslationModel ? model : .gptRealtimeTranslate
            clearTranscribeOnlyNotice(resetActivation: true)
            if selectedModel != .appleSystem { selectedModel = .appleSystem }
            deactivateOtherProviders(keeping: .openAITranslation)
            if openAITranslationModel != selectedOpenAIModel {
                openAITranslationModel = selectedOpenAIModel
            }
            if preservePreferences {
                applyRestoredVoiceOutputPreference()
            } else {
                applyProviderVoiceOutputDefault()
            }
            restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
            if !preservePreferences { usePreferredLanguageForOpenAIOutput() }
        }
    }

    func useGPTTranscriptionMode(model: OpenAIRealtimeTranscriptionModel? = nil) {
        performBatchedSettingsUpdate {
            preferredOpenAIOutputMode = .transcription
            let resolvedModel: OpenAIRealtimeTranscriptionModel
            if let model, model.isSelectable {
                resolvedModel = model
            } else {
                resolvedModel = preferredOpenAITranscriptionModel.isSelectable
                    ? preferredOpenAITranscriptionModel
                    : .gptLiveTranscribe
            }
            preferredOpenAITranscriptionModel = resolvedModel
            if floatingCaptionDisplayModeBeforeTranscribeOnly == nil {
                floatingCaptionDisplayModeBeforeTranscribeOnly = floatingCaptionDisplayMode
            }
            if selectedModel != .appleSpeechOnly { selectedModel = .appleSpeechOnly }
            deactivateOtherProviders(keeping: .openAITranscription)
            if openAITranscriptionModel != resolvedModel {
                openAITranscriptionModel = resolvedModel
            }
            floatingCaptionDisplayMode = .original
            isDubbingEnabled = false
            clearTranscribeOnlyNotice(resetActivation: true)
        }
    }

    func useGeminiTranslationMode() {
        useGeminiMode(.gemini4LiveTranslate)
    }

    func usePreferredGeminiMode() {
        useGeminiMode(preferredGeminiModel)
    }

    func useGeminiMode(_ model: GeminiTranslationModel) {
        guard !isRunning, !isStarting else { return }
        guard model.isEnabled else { return }
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            if selectedModel != .appleSystem { selectedModel = .appleSystem }
            deactivateOtherProviders(keeping: .gemini)
            if model.isTranscription {
                prepareTranscribeOnlyPresentation()
            }
            if geminiTranslationModel != model {
                geminiTranslationModel = model
            } else if model.isTranslation {
                restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
            }
            if model.isTranslation {
                applyProviderVoiceOutputDefault()
            } else {
                applyVoiceOutputDefault(false)
            }
        }
    }

    func useAzureMAIMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            isUsingAzureMAI = true
            applyAppleVoiceOutputDefault()
            restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
        }
    }

    func useNariSTTMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            if selectedModel != .appleSpeechOnly { selectedModel = .appleSpeechOnly }
            if !isUsingNariSTT {
                nariTranscriptionModel = .qwen3ASRFast
            }
            prepareTranscribeOnlyPresentation()
            clearTranscribeOnlyNotice(resetActivation: true)
        }
    }

    func saveNariAPIKey(_ key: String) throws {
        guard !isRunning, !isStarting else { return }
        try NariAPIKeyStore.saveAPIKey(key)
        hasNariAPIKey = true
    }

    func removeNariAPIKey() throws {
        guard !isRunning, !isStarting else { return }
        try NariAPIKeyStore.deleteAPIKey()
        hasNariAPIKey = false
    }

    func useQwenTranslationMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            if !qwenTranslationModel.isEnabled {
                qwenTranslationModel = preferredQwenModel
            }
            clearTranscribeOnlyNotice(resetActivation: true)
            applyVoiceOutputDefault(qwenVoiceOutputEnabled)
        }
    }

    func saveQwenAPIKey(_ key: String) throws {
        guard !isRunning, !isStarting else { return }
        try QwenAPIKeyStore.saveAPIKey(key)
        hasQwenAPIKey = true
    }

    func removeQwenAPIKey() throws {
        guard !isRunning, !isStarting else { return }
        qwenSpeechOutput.stop()
        try QwenAPIKeyStore.deleteAPIKey()
        hasQwenAPIKey = false
    }

    func useSonioxMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            if !sonioxTranslationModel.isEnabled {
                sonioxTranslationModel = .sttRTV6
            }
            clearTranscribeOnlyNotice(resetActivation: true)
            if !isTranscribeOnlyMode {
                restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
                applyAppleVoiceOutputDefault()
            }
        }
    }

    func saveSonioxAPIKey(_ key: String) throws {
        guard !isRunning, !isStarting else { return }
        try SonioxAPIKeyStore.saveAPIKey(key)
        hasSonioxAPIKey = true
    }

    func removeSonioxAPIKey() throws {
        guard !isRunning, !isStarting else { return }
        try SonioxAPIKeyStore.deleteAPIKey()
        hasSonioxAPIKey = false
    }

    func useMistralMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            if selectedModel != .appleSpeechOnly { selectedModel = .appleSpeechOnly }
            if !isUsingMistralSTT {
                mistralTranscriptionModel = .voxtralMiniRealtime31
            }
            prepareTranscribeOnlyPresentation()
            clearTranscribeOnlyNotice(resetActivation: true)
        }
    }

    func saveMistralAPIKey(_ key: String) throws {
        guard !isRunning, !isStarting else { return }
        try MistralAPIKeyStore.saveAPIKey(key)
        hasMistralAPIKey = true
    }

    func removeMistralAPIKey() throws {
        guard !isRunning, !isStarting else { return }
        try MistralAPIKeyStore.deleteAPIKey()
        hasMistralAPIKey = false
    }

    func useGrokSTTMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            if selectedModel != .appleSpeechOnly { selectedModel = .appleSpeechOnly }
            if !isUsingGrokSTT {
                grokTranscriptionModel = .voiceTranscribe2
            }
            prepareTranscribeOnlyPresentation()
            clearTranscribeOnlyNotice(resetActivation: true)
        }
    }

    func saveGrokAPIKey(_ key: String) throws {
        guard !isRunning, !isStarting else { return }
        try GrokAPIKeyStore.saveAPIKey(key)
        hasGrokAPIKey = true
    }

    func removeGrokAPIKey() throws {
        guard !isRunning, !isStarting else { return }
        try GrokAPIKeyStore.deleteAPIKey()
        hasGrokAPIKey = false
    }

    func saveJevAPIKey(_ key: String) throws {
        guard !isRunning && !isStarting else { return }
        try JevAPIKeyStore.saveAPIKey(key)
        hasJevAPIKey = true
        jevSelectionStatus = JevCopy.ready
    }

    func removeJevAPIKey() throws {
        guard !isRunning && !isStarting else { return }
        try JevAPIKeyStore.deleteAPIKey()
        hasJevAPIKey = false
        jevSelectionStatus = JevCopy.keyRequired
    }

    func saveOpenRouterAPIKey(_ key: String) throws {
        try OpenRouterAPIKeyStore.saveAPIKey(key)
        hasOpenRouterAPIKey = true
        statusMessage = AzureMAICopy.keySaved
    }

    func removeOpenRouterAPIKey() throws {
        maiSpeechOutput.stop()
        try OpenRouterAPIKeyStore.deleteAPIKey()
        hasOpenRouterAPIKey = false
        statusMessage = MAIVoiceCopy.keyRequired
    }

    func saveAzureSpeechAPIKey(_ key: String) throws {
        try AzureSpeechAPIKeyStore.saveAPIKey(key)
        hasAzureSpeechAPIKey = true
    }

    func removeAzureSpeechAPIKey() throws {
        try AzureSpeechAPIKeyStore.deleteAPIKey()
        hasAzureSpeechAPIKey = false
    }

    func useMetaScribeMode() {
        guard !isRunning, !isStarting else { return }
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            if selectedModel != .appleSystem { selectedModel = .appleSystem }
            deactivateOtherProviders(keeping: .meta)
            if metaTranscriptionModel != .museVoiceTranscribe {
                metaTranscriptionModel = .museVoiceTranscribe
            }
            applyAppleVoiceOutputDefault()
            restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
        }
    }

    func useLiveOutputMode(_ mode: LiveOutputMode) {
        guard !isRunning, !isStarting else { return }
        if isUsingOpenAIRealtime {
            useOpenAIMode(mode)
            return
        }
        switch mode {
        case .translation:
            useTranslationMode()
        case .transcription:
            useTranscribeOnlyMode()
        }
    }

    func useTranslationMode() {
        performBatchedSettingsUpdate {
            clearTranscribeOnlyNotice(resetActivation: true)
            if isTranscribeOnlyMode, selectedModel != .appleSystem {
                selectedModel = .appleSystem
            }
            if (isUsingNariSTT || isUsingGrokSTT || isUsingMistralSTT || isUsingQwenASRStreaming || (isUsingSoniox && !isSonioxSourceAutoDetectionEnabled) || (isUsingCohere && !isCohereSourceAutoDetectionEnabled)), sourceLanguage == targetLanguage {
                updateLanguagePair(source: sourceLanguage, target: fallbackTargetLanguage(excluding: sourceLanguage, preferred: .korean))
            }
            if openAITranscriptionModel.isEnabled || openAITranslationModel.isEnabled {
                if openAITranscriptionModel != .off { openAITranscriptionModel = .off }
                if !openAITranslationModel.isEnabled {
                    openAITranslationModel = .gptRealtimeTranslate
                }
                applyProviderVoiceOutputDefault()
            }
            restoreFloatingCaptionDisplayModeAfterTranscribeOnly()
        }
    }

    func useTranscribeOnlyMode() {
        performBatchedSettingsUpdate {
            if isUsingHyMT { isUsingHyMT = false }
            if isUsingQwenRealtimeTranslation { qwenTranslationModel = .off }
            if isUsingAzureMAI { isUsingAzureMAI = false }
            if floatingCaptionDisplayModeBeforeTranscribeOnly == nil {
                floatingCaptionDisplayModeBeforeTranscribeOnly = floatingCaptionDisplayMode
            }
            floatingCaptionDisplayMode = .original
            if openAITranslationModel.isEnabled {
                openAITranslationModel = .off
            }
            if openAITranscriptionModel.isEnabled {
                openAITranscriptionModel = .off
            }
            if geminiTranslationModel.isEnabled {
                geminiTranslationModel = .off
            }
            if metaTranscriptionModel.isEnabled {
                metaTranscriptionModel = .off
            }
            isDubbingEnabled = false
            if selectedModel != .appleSpeechOnly { selectedModel = .appleSpeechOnly }
            clearTranscribeOnlyNotice(resetActivation: true)
        }
    }

    private func syncLiveOutputModeWithLanguagePair() {
        guard !isRestoringSelectedSettings, !isUpdatingLanguagePair, !isRunning else { return }

        // OpenAI 전사는 번역 대상 언어를 숨길 뿐, 다음 번역에 쓸 선택을 지우지 않는다.
        guard !isUsingGPTTranscriptionMode else { return }

        if selectedModel == .appleSpeechOnly {
            if !isUsingCohere, targetLanguage != sourceLanguage {
                targetLanguage = sourceLanguage
            }
            return
        }

        guard !isUsingProviderRealtimeTranslation, !(isUsingCohere && isCohereSourceAutoDetectionEnabled) else { return }

        if sourceLanguage == targetLanguage {
            useTranscribeOnlyMode()
            return
        }
    }

    private func updateLanguagePair(source: LanguageOption, target: LanguageOption) {
        isUpdatingLanguagePair = true
        sourceLanguage = source
        targetLanguage = target
        isUpdatingLanguagePair = false
        syncLiveOutputModeWithLanguagePair()
    }

    private func fallbackTargetLanguage(excluding excludedLanguage: LanguageOption, preferred: LanguageOption) -> LanguageOption {
        if preferred != excludedLanguage, LanguageOption.supported.contains(preferred) {
            return preferred
        }
        return LanguageOption.supported.first { $0 != excludedLanguage } ?? preferred
    }

    private func applyAppleVoiceOutputDefault() {
        appleVoiceOutputEnabled = false
        applyVoiceOutputDefault(false)
    }

    private func applyProviderVoiceOutputDefault() {
        providerVoiceOutputEnabled = true
        applyVoiceOutputDefault(true)
    }

    private func applyRestoredVoiceOutputPreference() {
        applyVoiceOutputDefault(isUsingQwenRealtimeTranslation ? qwenVoiceOutputEnabled : (isUsingProviderRealtimeTranslation ? providerVoiceOutputEnabled : appleVoiceOutputEnabled))
    }

    private func applyVoiceOutputDefault(_ isEnabled: Bool) {
        isApplyingVoiceOutputDefault = true
        isDubbingEnabled = isEnabled
        isApplyingVoiceOutputDefault = false
    }

    private func rememberVoiceOutputPreference(_ isEnabled: Bool) {
        if isUsingQwenRealtimeTranslation {
            qwenVoiceOutputEnabled = isEnabled
            return
        }
        if isUsingProviderRealtimeTranslation {
            providerVoiceOutputEnabled = isEnabled
        } else if !isTranscribeOnlyMode {
            appleVoiceOutputEnabled = isEnabled
        }
    }

    private func restoreFloatingCaptionDisplayModeAfterTranscribeOnly() {
        guard let previousMode = floatingCaptionDisplayModeBeforeTranscribeOnly else { return }

        floatingCaptionDisplayModeBeforeTranscribeOnly = nil
        floatingCaptionDisplayMode = previousMode
    }

    private func prepareTranscribeOnlyPresentation() {
        if floatingCaptionDisplayModeBeforeTranscribeOnly == nil {
            floatingCaptionDisplayModeBeforeTranscribeOnly = floatingCaptionDisplayMode
        }
        floatingCaptionDisplayMode = .original
        isDubbingEnabled = false
    }

    private func showTranscribeOnlyNoticeForCurrentActivation() {
        guard isTranscribeOnlyMode,
              !hasShownTranscribeOnlyNoticeForCurrentActivation
        else {
            return
        }

        hasShownTranscribeOnlyNoticeForCurrentActivation = true
        floatingNoticeText = AppText.translationDisabledForSpeechOnly
        statusMessage = AppText.translationDisabledForSpeechOnly
        transcribeOnlyNoticeDismissTask?.cancel()

        transcribeOnlyNoticeDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(Self.transcribeOnlyNoticeDisplayDuration * 1_000)))
            guard !Task.isCancelled else { return }

            if floatingNoticeText == AppText.translationDisabledForSpeechOnly {
                floatingNoticeText = nil
            }
            if statusMessage == AppText.translationDisabledForSpeechOnly {
                statusMessage = isRunning ? AppText.listeningForSpeech(from: audioInputSource) : AppText.ready
            }
            transcribeOnlyNoticeDismissTask = nil
        }
    }

    private func clearTranscribeOnlyNotice(resetActivation: Bool) {
        transcribeOnlyNoticeDismissTask?.cancel()
        transcribeOnlyNoticeDismissTask = nil
        if floatingNoticeText == AppText.translationDisabledForSpeechOnly {
            floatingNoticeText = nil
        }
        if resetActivation {
            hasShownTranscribeOnlyNoticeForCurrentActivation = false
        }
    }

    func modelAvailability(for model: IntelligenceModel) -> ModelAvailability {
        modelAvailabilityByModelID[model.id] ?? ModelAvailability.checking(for: model)
    }

    func downloadModelAssets(for model: IntelligenceModel) {
        beginModelAssetDownload(model, startsAfterDownload: false)
    }

    private func downloadRequiredModelAssetsThenStart(_ model: IntelligenceModel) {
        beginModelAssetDownload(model, startsAfterDownload: true)
    }

    private func beginModelAssetDownload(_ model: IntelligenceModel, startsAfterDownload: Bool) {
        guard modelAssetDownloadRequest == nil,
              modelAvailability(for: model).state.canDownload else { return }

        let request = ModelAssetDownloadRequest(
            model: model, configuration: currentStartConfiguration(), startsAfterDownload: startsAfterDownload
        )
        modelAvailabilityTask?.cancel()
        modelAssetDownloadRequest = request
        markModelAssetsDownloading(request)
        if startsAfterDownload {
            isPaused = false
            setCaptionersPaused(false)
            isStarting = true
            statusMessage = "\(AppText.modelStatusDownloading): \(model.title)"
        }

        modelAssetDownloadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try Task.checkCancellation()
                let source = request.configuration.sourceLanguage
                let target = request.configuration.targetLanguage
                if let modelAssetDownloader {
                    try await modelAssetDownloader(model, source, target)
                } else {
                    try await ModelAvailabilityChecker.downloadAssets(
                        for: model, source: source, target: target,
                        translationDownloader: { [translationAssetDownloader] source, target in
                            try await translationAssetDownloader.download(
                                source: source, target: target,
                                quality: request.configuration.appleTranslationOptions.effectiveQuality
                            )
                        }
                    )
                }
                try Task.checkCancellation()
                let availability = await fetchModelAvailability(
                    source: source, target: target,
                    quality: request.configuration.appleTranslationOptions.effectiveQuality
                )
                try Task.checkCancellation()
                guard isCurrentModelAssetDownload(request) else { return }
                modelAvailabilityTask?.cancel()
                modelAssetDownloadRequest = nil
                modelAssetDownloadTask = nil
                modelAvailabilityByModelID = availability
                guard startsAfterDownload else { return }
                isStarting = false
                let readiness = startReadinessAssessment()
                guard readiness.canStart else {
                    presentCaptureStartFailure(statusMessage(for: readiness), recoveryAction: recoveryAction(for: readiness))
                    return
                }
                start()
            } catch {
                guard isCurrentModelAssetDownload(request) else { return }
                if error is CancellationError || Task.isCancelled {
                    modelAssetDownloadRequest = nil
                    modelAssetDownloadTask = nil
                    if startsAfterDownload { isStarting = false }
                    if startsAfterDownload { statusMessage = AppText.ready }
                    refreshModelAvailability()
                } else {
                    // 다른 자산 행도 다운로드 중 표시에서 벗어나도록 현재 상태를 다시 읽는다.
                    let availability = await fetchModelAvailability(
                        source: request.configuration.sourceLanguage, target: request.configuration.targetLanguage,
                        quality: request.configuration.appleTranslationOptions.effectiveQuality
                    )
                    guard !Task.isCancelled, isCurrentModelAssetDownload(request) else { return }
                    modelAvailabilityTask?.cancel()
                    modelAssetDownloadRequest = nil
                    modelAssetDownloadTask = nil
                    if startsAfterDownload { isStarting = false }
                    modelAvailabilityByModelID = availability
                    modelAvailabilityByModelID[model.id] = ModelAvailability(
                        state: .failed, detail: error.localizedDescription
                    )
                    if startsAfterDownload {
                        presentCaptureStartFailure(AppText.startFailed(error.localizedDescription), recoveryAction: .retry)
                    }
                }
            }
        }
    }

    private func isCurrentModelAssetDownload(_ request: ModelAssetDownloadRequest) -> Bool {
        guard modelAssetDownloadRequest?.id == request.id else { return false }
        guard request.configuration == currentStartConfiguration() else {
            cancelModelAssetDownload()
            refreshModelAvailability()
            return false
        }
        return true
    }

    private func markModelAssetsDownloading(_ request: ModelAssetDownloadRequest) {
        for model in request.affectedModels {
            modelAvailabilityByModelID[model.id] = ModelAvailability(state: .downloading, detail: model.detail)
        }
    }

    @discardableResult
    private func cancelModelAssetDownload() -> Bool {
        guard let request = modelAssetDownloadRequest else { return false }
        modelAssetDownloadRequest = nil
        modelAssetDownloadTask?.cancel()
        modelAssetDownloadTask = nil
        translationAssetDownloader.cancel()
        if request.startsAfterDownload {
            isStarting = false
            statusMessage = AppText.ready
        }
        return true
    }

    func setFloatingCaptionPresentationActive(_ active: Bool) {
        guard active != isFloatingCaptionPresentationActive else { return }
        isFloatingCaptionPresentationActive = active
        floatingCaptionLayoutCache.removeAll()
        resetFloatingCaptionHistory(seedsCurrent: false)
        floatingRecognitionIdentity = nil
        floatingPresentedSourceIdentity = nil
        floatingQueuedSourceIdentity = nil
        floatingDisplayTranslationIdentity = nil
        floatingPresentationTask?.cancel()
        floatingPresentationTask = nil
        floatingTranslationHoldTask?.cancel()
        floatingTranslationHoldTask = nil
        floatingCommittedSourceText = ""
        floatingCurrentPartialText = ""
        pendingFloatingParagraphBreakBeforePartial = false
        floatingPresentedSourceText = ""
        floatingQueuedSourceText = ""
        floatingPresentedAt = .distantPast
        floatingPresentedUnreadLength = 0
        floatingDisplayTranslationText = ""
        floatingDisplayTranslationSourceText = ""
        clearQueuedFloatingTranslation()
        floatingTranslationPresentedAt = .distantPast
        floatingTranslationUnreadLength = 0
        if active {
            rehydrateFloatingCaptionDisplayFromCurrentLine()
        }
        PipelineDiagnostics.record("floating.activity", values: ["active": active ? 1 : 0])
    }

    var floatingSourceText: String {
        guard isFloatingCaptionPresentationActive else { return "" }
        let displayText = floatingPresentedSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !displayText.isEmpty {
            return floatingCaptionText(from: displayText, usesPrimaryFont: floatingSourceUsesPrimaryFont)
        }

        let liveDisplayText = floatingVisibleSourceTranscript()
        if !liveDisplayText.isEmpty {
            return floatingCaptionText(from: liveDisplayText, usesPrimaryFont: floatingSourceUsesPrimaryFont)
        }

        return floatingCaptionText(from: lines.last?.sourceText, usesPrimaryFont: floatingSourceUsesPrimaryFont)
    }

    var floatingTranslationText: String {
        guard isFloatingCaptionPresentationActive else { return "" }
        // 임시 번역은 플로팅 자막의 확정 이력과 유지 시간에 영향을 주지 않는다.
        if isUsingCohere, let line = lines.last, line.isTranslationPreview {
            return floatingCaptionText(from: line.translatedText)
        }
        let displaySourceText = floatingPresentedSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !displaySourceText.isEmpty {
            let translatedText = floatingDisplayTranslationText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !translatedText.isEmpty, translatedText != AppText.translating else {
                return ""
            }

            // A translation whose source has already been replaced stays on
            // screen until its replacement arrives (or the hold times out) so the
            // translation line never blinks empty between sentences.
            return floatingCaptionText(from: translatedText)
        }

        guard let lineTranslatedText = lines.last?.translatedText.trimmingCharacters(in: .whitespacesAndNewlines),
              lineTranslatedText != AppText.translating
        else {
            return ""
        }

        return floatingCaptionText(from: lineTranslatedText)
    }

    var hasFloatingCaptionContent: Bool {
        !floatingSourceText.isEmpty || !floatingTranslationText.isEmpty
    }

    var hasTranscriptContent: Bool {
        !lines.isEmpty
    }

    var shouldShowTranscript: Bool {
        isRunning || !lines.isEmpty
    }

    var waitingForTranscriptMessage: String {
        guard audioInputSource == .systemAudio, captureControlState.phase == .running else {
            return AppText.waitingForTranscript
        }
        return audioStatusMessage(sampleCount: audioSampleCount, level: latestAudioLevel)
    }

    var shouldShowTranslationPane: Bool {
        !isTranscribeOnlyMode
    }

    var availableFloatingCaptionDisplayModes: [FloatingCaptionDisplayMode] {
        isTranscribeOnlyMode ? [.original] : FloatingCaptionDisplayMode.allCases
    }

    var floatingCaptionPrimaryPointSize: CGFloat {
        floatingCaptionCustomPointSize > 0
            ? floatingCaptionCustomPointSize
            : floatingCaptionTextSize.primaryPointSize
    }

    var floatingCaptionSecondaryPointSize: CGFloat {
        floatingCaptionCustomPointSize > 0
            ? FloatingCaptionAppearance.secondaryPointSize(for: floatingCaptionCustomPointSize)
            : floatingCaptionTextSize.secondaryPointSize
    }

    var floatingCaptionPrimaryFont: Font {
        .system(size: floatingCaptionPrimaryPointSize, weight: floatingCaptionStyle.fontWeight.primary, design: floatingCaptionStyle.fontFamily.design)
    }

    var floatingCaptionSecondaryFont: Font {
        .system(size: floatingCaptionSecondaryPointSize, weight: floatingCaptionStyle.fontWeight.secondary, design: floatingCaptionStyle.fontFamily.design)
    }

    var floatingCaptionPrimaryLineHeight: CGFloat {
        floatingCaptionPrimaryPointSize * floatingCaptionStyle.fontFamily.lineHeightScale
    }

    var floatingCaptionSecondaryLineHeight: CGFloat {
        floatingCaptionSecondaryPointSize * max(1.28, floatingCaptionStyle.fontFamily.lineHeightScale)
    }

    var floatingCaptionEffectiveLineCount: Int {
        floatingCaptionHistoryLayout.currentLines
    }

    var floatingCaptionHistoryLayout: FloatingCaptionHistoryLayout {
        FloatingCaptionHistoryLayout(
            configuredLines: floatingCaptionLineCount.rawValue,
            primaryLineHeight: floatingCaptionPrimaryLineHeight,
            secondaryLineHeight: floatingCaptionSecondaryLineHeight,
            lineSpacing: floatingCaptionStyle.lineSpacing.points,
            usesTwoPanes: floatingCaptionDisplayMode == .originalAndTranslation,
            availableHeight: floatingCaptionMeasuredContentHeight
        )
    }

    var floatingCaptionMinimumWindowHeight: CGFloat {
        let textHeight = FloatingCaptionHistoryLayout.height(
            current: 1, history: 1, primary: floatingCaptionPrimaryLineHeight,
            secondary: floatingCaptionSecondaryLineHeight, spacing: floatingCaptionStyle.lineSpacing.points,
            twoPanes: floatingCaptionDisplayMode == .originalAndTranslation
        )
        return max(90, textHeight + FloatingCaptionAppearance.windowVerticalPadding)
    }

    var floatingCaptionPreferredWindowHeight: CGFloat {
        // 측정된 창 높이를 희망 높이에 다시 넣지 않아 자동 확장의 순환을 막는다.
        let layout = FloatingCaptionHistoryLayout(
            configuredLines: floatingCaptionLineCount.rawValue,
            primaryLineHeight: floatingCaptionPrimaryLineHeight,
            secondaryLineHeight: floatingCaptionSecondaryLineHeight,
            lineSpacing: floatingCaptionStyle.lineSpacing.points,
            usesTwoPanes: floatingCaptionDisplayMode == .originalAndTranslation,
            availableHeight: 720 - FloatingCaptionAppearance.windowVerticalPadding
        )
        return min(720, max(90, layout.contentHeight + FloatingCaptionAppearance.windowVerticalPadding))
    }

    var floatingCaptionMinimumWindowSize: NSSize {
        NSSize(width: 420, height: floatingCaptionMinimumWindowHeight)
    }

    var floatingCaptionTextColor: Color {
        FloatingCaptionAppearance.color(
            hex: floatingCaptionTextColorHex,
            fallback: FloatingCaptionAppearance.defaultTextColorHex
        )
    }

    var floatingCaptionBackgroundColor: Color {
        FloatingCaptionAppearance.color(
            hex: floatingCaptionBackgroundColorHex,
            fallback: FloatingCaptionAppearance.defaultBackgroundColorHex
        )
    }

    func resetFloatingCaptionAppearance() {
        floatingCaptionStyle = .standard
        floatingCaptionTextSize = .medium
        floatingCaptionLineCount = .three
        floatingCaptionStability = .balanced
        floatingCaptionTextAlignment = .center
        floatingCaptionCustomPointSize = FloatingCaptionAppearance.defaultCustomPointSize
        floatingCaptionTextColorHex = FloatingCaptionAppearance.defaultTextColorHex
        floatingCaptionBackgroundColorHex = FloatingCaptionAppearance.defaultBackgroundColorHex
        floatingCaptionBackgroundOpacity = FloatingCaptionAppearance.defaultBackgroundOpacity
    }

    func selectFloatingCaptionTextSizePreset(_ size: FloatingCaptionTextSize) {
        floatingCaptionTextSize = size
        floatingCaptionCustomPointSize = FloatingCaptionAppearance.defaultCustomPointSize
    }

    var selectedFloatingCaptionPreset: FloatingCaptionPreset? {
        FloatingCaptionPreset.allCases.first {
            floatingCaptionStyle.captionTextMatches($0.style) && floatingCaptionTextSize == $0.textSize
                && floatingCaptionCustomPointSize == 0 && floatingCaptionLineCount == $0.lineCount
                && floatingCaptionTextAlignment == $0.alignment
                && floatingCaptionTextColorHex.uppercased() == $0.textColorHex
        }
    }

    func applyFloatingCaptionPreset(_ preset: FloatingCaptionPreset) {
        let wasRestoring = isRestoringSelectedSettings
        isRestoringSelectedSettings = true
        defer {
            isRestoringSelectedSettings = wasRestoring
            persistSelectedSettings()
        }
        let retainedBackgroundShape = floatingCaptionStyle.backgroundShape
        let retainedBackdrop = floatingCaptionStyle.backdrop
        floatingCaptionStyle = preset.style
        floatingCaptionStyle.backgroundShape = retainedBackgroundShape
        floatingCaptionStyle.backdrop = retainedBackdrop
        selectFloatingCaptionTextSizePreset(preset.textSize)
        floatingCaptionLineCount = preset.lineCount
        floatingCaptionTextAlignment = preset.alignment
        floatingCaptionTextColorHex = preset.textColorHex
    }

    func requestFloatingCaptionSettings() {
        requestedSettingsCategoryID = "floatingCaptions"
    }

    var effectiveSavedTranscriptContentMode: SavedTranscriptContentMode {
        isTranscribeOnlyMode ? .original : savedTranscriptContentMode
    }

    var availableSavedTranscriptContentModes: [SavedTranscriptContentMode] {
        isTranscribeOnlyMode ? [.original] : SavedTranscriptContentMode.allCases
    }

    func searchTranscriptContents(_ query: String) async throws -> TranscriptSearch.Results {
        try await TranscriptSearch.scan(savedTranscripts, in: transcriptsDirectoryURL, query: query)
    }

    var selectedSavedTranscript: SavedTranscript? {
        guard let selectedSavedTranscriptID else { return nil }
        return savedTranscripts.first { $0.id == selectedSavedTranscriptID }
    }

    func setTranscriptLibraryPresented(_ presented: Bool) {
        isTranscriptLibraryPresented = presented
        guard presented else { return }
        loadSavedTranscripts()
        if selectedSavedTranscript == nil { clearSavedTranscriptSelection() }
    }

    func selectSavedTranscript(_ id: String) {
        guard let transcript = savedTranscripts.first(where: { $0.id == id }) else { return }

        do {
            let source = try readTranscriptFile(transcript.sourceFileName)
            var digests = [transcript.sourceFileName: source.digest]
            var translation = ""
            if let name = transcript.translationFileName {
                let file = try readTranscriptFile(name)
                translation = file.text
                digests[name] = file.digest
            }
            openedTranscriptDigests = digests
            selectedSavedTranscriptID = id
            savedDraftSourceText = source.text
            savedDraftTranslationText = translation
        } catch {
            transcriptLibraryError = error.localizedDescription
        }
    }

    func saveSelectedTranscriptEdits() {
        guard let selectedTranscript = selectedSavedTranscript else { return }

        let sourceText = savedDraftSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return }

        let sourceURL = transcriptURL(fileName: selectedTranscript.sourceFileName)
        do {
            let previousSource = try unchangedTranscriptBytes(selectedTranscript.sourceFileName)
            if let translationFileName = selectedTranscript.translationFileName {
                _ = try unchangedTranscriptBytes(translationFileName)
                // 짝 파일 저장 중 실패하면 먼저 쓴 원문의 바이트와 편집 중인 초안을 보존한다.
                try sourceText.write(to: sourceURL, atomically: true, encoding: .utf8)
                do {
                    let translation = savedDraftTranslationText.trimmingCharacters(in: .whitespacesAndNewlines)
                    try translation.write(to: transcriptURL(fileName: translationFileName), atomically: true, encoding: .utf8)
                } catch {
                    try previousSource.write(to: sourceURL, options: .atomic)
                    throw error
                }
            } else {
                try sourceText.write(to: sourceURL, atomically: true, encoding: .utf8)
            }
        } catch {
            statusMessage = AppText.saveLibraryFailed(error.localizedDescription)
            transcriptLibraryError = statusMessage
            return
        }

        let selectedID = selectedTranscript.id
        loadSavedTranscripts()
        selectSavedTranscript(selectedID)
    }

    func polishSelectedTranscriptDraftWithFoundationModel() {
        guard !isFoundationTranscriptCleanupRunning,
              let selectedTranscript = selectedSavedTranscript
        else {
            return
        }

        let selectedID = selectedTranscript.id
        let sourceText = savedDraftSourceText
        let translationText = savedDraftTranslationText
        let shouldPolishTranslation = selectedTranscript.isOriginalAndTranslation
            && translationText.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil
        guard sourceText.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil
            || shouldPolishTranslation
        else {
            return
        }

        isFoundationTranscriptCleanupRunning = true
        statusMessage = AppText.foundationModelCleanupRunning

        Task { @MainActor in
            do {
                let cleanedSource = try await foundationTranscriptPolisher.polishTranscript(sourceText)
                let cleanedTranslation = shouldPolishTranslation
                    ? try await foundationTranscriptPolisher.polishTranscript(translationText)
                    : ""

                if selectedSavedTranscriptID == selectedID,
                   savedDraftSourceText == sourceText, savedDraftTranslationText == translationText {
                    if !cleanedSource.isEmpty {
                        savedDraftSourceText = cleanedSource
                    }
                    if shouldPolishTranslation {
                        savedDraftTranslationText = cleanedTranslation
                    }
                    statusMessage = AppText.foundationModelCleanupComplete
                } else if selectedSavedTranscriptID == selectedID {
                    statusMessage = AppText.localized(english: "Kept your newer edits.", korean: "정리 중에 수정한 내용을 유지했습니다.", japanese: "整理中の編集内容を保持しました。", chineseSimplified: "已保留整理期间的编辑。")
                }
            } catch {
                statusMessage = AppText.foundationModelCleanupFailed(error.localizedDescription)
            }

            isFoundationTranscriptCleanupRunning = false
        }
    }

    func deleteSelectedTranscript() {
        guard let selectedTranscript = selectedSavedTranscript else { return }

        do {
            try removeTranscriptFile(at: transcriptURL(fileName: selectedTranscript.sourceFileName))
            if let translationFileName = selectedTranscript.translationFileName {
                try removeTranscriptFile(at: transcriptURL(fileName: translationFileName))
            }
            savedTranscripts.removeAll { $0.id == selectedTranscript.id }
            clearSavedTranscriptSelection()
        } catch {
            refreshAfterDeletionFailure(error)
        }
    }

    func deleteAllSavedTranscripts() {
        do {
            for fileURL in try transcriptFileURLs() {
                try removeTranscriptFile(at: fileURL)
            }
            savedTranscripts.removeAll()
            clearSavedTranscriptSelection()
            activeAutosaveSourceText = ""
            activeAutosaveTranslatedText = ""
            activeAutosaveBaseFileName = nil
            lastAutosaveSignature = nil
        } catch {
            refreshAfterDeletionFailure(error)
        }
    }

    private func clearSavedTranscriptSelection() {
        openedTranscriptDigests.removeAll()
        selectedSavedTranscriptID = nil
        savedDraftSourceText = ""
        savedDraftTranslationText = ""
    }

    private func refreshAfterDeletionFailure(_ error: Error) {
        loadSavedTranscripts()
        if selectedSavedTranscript == nil { clearSavedTranscriptSelection() }
        transcriptLibraryError = error.localizedDescription
    }

    private func removeTranscriptFile(at url: URL) throws {
        // 목록을 읽은 뒤 같은 이름의 폴더로 교체되어도 하위 항목은 삭제하지 않는다.
        try url.withUnsafeFileSystemRepresentation { path in
            guard let path else { throw CocoaError(.fileWriteInvalidFileName) }
            if unlink(path) != 0, errno != ENOENT {
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
            }
        }
    }

    private func startCaptioners(
        configuration: StartConfiguration,
        generation: UInt64
    ) async throws {
        if usesAppleSpeechTranscriber(for: configuration) {
            try await startAppleSpeechTranscriber(
                configuration: configuration,
                generation: generation
            )
            return
        }

        stopCaptioners()
        transcriber = LiveSpeechTranscriber()
        transcriber.delegate = self
        openAITranscriber = OpenAIRealtimeTranscriber()
        openAITranscriber.delegate = self
        configureOpenAITerminalTranscriptDelivery(for: openAITranscriber)
        openAIReconnectAttempt = 0
        lastOpenAIBackpressureToastCount = 0
        configureOpenAIAudioCallbacks(for: openAITranscriber, generation: generation)
        geminiLiveTranslator = GeminiLiveTranslationService()
        geminiLiveTranslator.delegate = self
        geminiLiveTranslator.onAudioTransportDegraded = { [weak self, weak geminiLiveTranslator] degradation in
            Task { @MainActor in
                guard let self,
                      let geminiLiveTranslator,
                      geminiLiveTranslator === self.geminiLiveTranslator
                else {
                    return
                }
                self.handleFatalPipelineError(
                    RealtimeAudioTransportError(degradation: degradation),
                    generation: generation
                )
            }
        }
        geminiLiveTranslator.onSessionReconnectRecommended = {
            [weak self, weak geminiLiveTranslator] resumptionHandle in
            Task { @MainActor in
                guard let self,
                      let geminiLiveTranslator,
                      geminiLiveTranslator === self.geminiLiveTranslator,
                      self.pipelineLifecycle.acceptsSample(generation: generation),
                      self.currentStartConfiguration() == configuration
                else {
                    return
                }
                self.scheduleGeminiSessionReconnect(
                    service: geminiLiveTranslator,
                    configuration: configuration,
                    generation: generation,
                    resumptionHandle: resumptionHandle
                )
            }
        }
        metaVoiceTranscriber = MetaVoiceTranscribeService()
        metaVoiceTranscriber.delegate = self
        metaVoiceTranscriber.onAudioTransportDegraded = { [weak self, weak metaVoiceTranscriber] degradation in
            Task { @MainActor in
                guard let self,
                      let metaVoiceTranscriber,
                      metaVoiceTranscriber === self.metaVoiceTranscriber
                else {
                    return
                }
                self.handleFatalPipelineError(
                    RealtimeAudioTransportError(degradation: degradation),
                    generation: generation
                )
            }
        }
        metaVoiceTranscriber.onSessionClosed = { [weak self, weak metaVoiceTranscriber] code, reason in
            Task { @MainActor in
                guard let self,
                      let metaVoiceTranscriber,
                      metaVoiceTranscriber === self.metaVoiceTranscriber,
                      self.pipelineLifecycle.acceptsSample(generation: generation),
                      self.currentStartConfiguration() == configuration
                else {
                    return
                }
                if code == 1011 || code == 1013 {
                    self.scheduleMetaSessionReconnect(
                        service: metaVoiceTranscriber,
                        configuration: configuration,
                        generation: generation,
                        delay: code == 1013 ? 5 : 2
                    )
                } else if code == 1008 {
                    self.handleFatalPipelineError(
                        MetaVoiceTranscribeError.invalidRequest,
                        generation: generation
                    )
                } else if code != 1000 {
                    self.handleFatalPipelineError(
                        MetaVoiceTranscribeError.connectionFailed,
                        generation: generation
                    )
                }
                _ = reason
            }
        }
        activeCaptionerGeneration = generation

        if configuration.openAITranslationModel.usesRealtimeAudioTranslation {
            try await openAITranscriber.startRealtimeTranslationOnly(
                language: configuration.targetLanguage,
                model: configuration.openAITranslationModel,
                options: configuration.openAIRealtimeOptions,
                inputSource: configuration.audioInputSource
            )
        } else if configuration.openAITranscriptionModel.isEnabled {
            try await openAITranscriber.start(
                language: configuration.sourceLanguage,
                model: configuration.openAITranscriptionModel,
                options: configuration.openAIRealtimeOptions,
                inputSource: configuration.audioInputSource
            )
        } else if configuration.geminiTranslationModel.isEnabled {
            try await geminiLiveTranslator.start(
                targetLanguage: configuration.targetLanguage,
                model: configuration.geminiTranslationModel,
                voiceName: configuration.geminiLiveVoiceName
            )
            scheduleGeminiSessionRefresh(
                service: geminiLiveTranslator,
                configuration: configuration,
                generation: generation
            )
        } else if configuration.qwenTranslationModel.isEnabled {
            qwenTranslator = QwenRealtimeTranslationService()
            configureQwenCallbacks(service: qwenTranslator, generation: generation)
            try await qwenTranslator.start(workspaceID: configuration.qwenWorkspaceID,
                targetLanguage: configuration.targetLanguage, audioOutputEnabled: configuration.qwenAudioOutputEnabled,
                model: configuration.qwenTranslationModel, sourceLanguage: configuration.sourceLanguage)
        } else if configuration.sonioxTranslationModel.isEnabled {
            sonioxService = SonioxRealtimeTranslationService()
            configureSonioxCallbacks(service: sonioxService, generation: generation)
            try await sonioxService.start(
                model: configuration.sonioxTranslationModel,
                sourceLanguage: configuration.usesSonioxSourceAutoDetection ? nil : configuration.sourceLanguage,
                targetLanguage: configuration.isTranscribeOnlyMode ? nil : configuration.targetLanguage,
                autoDetectLanguage: configuration.usesSonioxSourceAutoDetection
            )
        } else if configuration.mistralTranscriptionModel.isEnabled {
            mistralTranscriber = MistralRealtimeTranscriber()
            configureMistralCallbacks(service: mistralTranscriber, generation: generation)
            try await mistralTranscriber.start(
                model: configuration.mistralTranscriptionModel,
                sourceLanguage: configuration.sourceLanguage,
                autoDetectLanguage: configuration.usesMistralSourceAutoDetection
            )
        } else if configuration.nariTranscriptionModel.isEnabled {
            nariTranscriber = NariRealtimeTranscriber()
            configureNariCallbacks(service: nariTranscriber, generation: generation)
            try await nariTranscriber.start(
                model: configuration.nariTranscriptionModel,
                sourceLanguage: configuration.sourceLanguage,
                autoDetectLanguage: configuration.usesNariSourceAutoDetection
            )
        } else if configuration.grokTranscriptionModel.isEnabled {
            grokTranscriber = GrokRealtimeTranscriber()
            configureGrokCallbacks(service: grokTranscriber, generation: generation)
            try await grokTranscriber.start(
                model: configuration.grokTranscriptionModel,
                sourceLanguage: configuration.sourceLanguage,
                autoDetectLanguage: configuration.usesGrokSourceAutoDetection
            )
        } else if configuration.azureMAIEnabled {
            azureMAITranscriber = AzureMAITranscriber()
            let service = azureMAITranscriber
            let key = try AzureSpeechAPIKeyStore.readAPIKey() ?? ""
            let language = configuration.sourceLanguage.id.split(separator: "-").first.map(String.init)
            let handler: @Sendable (Result<String, AzureMAIError>) async -> Void = { [weak self, weak service] result in
                await self?.receiveAzureMAI(result, service: service, generation: generation)
            }
            if configuration.azureTranscriptionModel.isStreaming {
                try await service.startStreaming(
                    endpoint: configuration.maiStreamingEndpoint, key: key,
                    deployment: configuration.maiStreamingDeployment, language: language,
                    handler: handler
                ) { [weak self, weak service] text in
                    await self?.receiveAzureMAIPartial(text, service: service, generation: generation)
                }
            } else {
                try service.start(endpoint: configuration.azureSpeechEndpoint, key: key,
                                  language: language, model: configuration.azureTranscriptionModel, handler: handler)
            }
        } else if configuration.cohereEnabled {
            statusMessage = CohereCopy.loadingModel
            let directory: URL
#if DEBUG
            if cohereTranscribeChunkForTesting != nil {
                directory = CohereTranscribeModelStore.defaultDirectory(for: configuration.cohereTranscribeModel)
            } else {
                let store = await CohereTranscribeModelStore.shared(for: configuration.cohereTranscribeModel)
                guard let installed = try await store.installedDirectory() else {
                    throw CohereLiveError.modelUnavailable
                }
                directory = installed
            }
            let testingChunk = cohereTranscribeChunkForTesting
#else
            let store = await CohereTranscribeModelStore.shared(for: configuration.cohereTranscribeModel)
            guard let installed = try await store.installedDirectory() else {
                throw CohereLiveError.modelUnavailable
            }
            directory = installed
            let testingChunk: CohereLiveTranscriber.ChunkTranscriber? = nil
#endif
            cohereTranscriber = CohereLiveTranscriber()
            let service = cohereTranscriber
            let language = configuration.usesCohereSourceAutoDetection
                ? nil
                : CohereLanguage(languageOption: configuration.sourceLanguage)
            let previewHandler: (@Sendable (String) async -> Void)?
            if configuration.cohereCaptionPacing.showsPreviews(for: configuration.cohereTranscribeModel) {
                previewHandler = { [weak self, weak service] text in
                    await self?.receiveCohere(.success(text), isFinal: false, service: service, generation: generation)
                }
            } else {
                previewHandler = nil
            }
            try await service.start(
                model: configuration.cohereTranscribeModel,
                directory: directory,
                language: language,
                transcriptMode: configuration.cohereTranscriptMode,
                transcribeChunk: testingChunk,
                previewHandler: previewHandler
            ) { [weak self, weak service] result in
                await self?.receiveCohere(result, service: service, generation: generation)
            }
        } else if configuration.metaTranscriptionModel.isEnabled {
            try await metaVoiceTranscriber.start(
                model: configuration.metaTranscriptionModel,
                sourceLanguage: configuration.sourceLanguage,
                usesSpeakerLabels: configuration.usesMetaSpeakerLabels,
                languageBias: configuration.usesAppleSourceAutoDetection
                    ? nil
                    : configuration.sourceLanguage.metaLanguageBiasName.map { [$0] },
                keywords: []
            )
            scheduleMetaSessionRefresh(
                service: metaVoiceTranscriber,
                configuration: configuration,
                generation: generation
            )
        }
    }

    private func usesAppleSpeechTranscriber(for configuration: StartConfiguration) -> Bool {
        !configuration.openAITranscriptionModel.isEnabled
            && !configuration.geminiTranslationModel.isEnabled
            && !configuration.metaTranscriptionModel.isEnabled
            && !configuration.nariTranscriptionModel.isEnabled
            && !configuration.qwenTranslationModel.isEnabled
            && !configuration.sonioxTranslationModel.isEnabled
            && !configuration.mistralTranscriptionModel.isEnabled
            && !configuration.grokTranscriptionModel.isEnabled
            && !configuration.azureMAIEnabled
            && !configuration.cohereEnabled
            && !configuration.openAITranslationModel.usesRealtimeAudioTranslation
    }

    private func startAppleSpeechTranscriber(
        configuration: StartConfiguration,
        generation: UInt64
    ) async throws {
        // Keep this candidate entirely local until all cancellation and
        // generation checks pass. A non-cooperative speech-permission callback
        // from an older start must never replace or stop a newer pipeline.
        let candidate = LiveSpeechTranscriber()
        candidate.delegate = self
        do {
            // stopCaptioners() intentionally returns synchronously so Stop
            // never blocks MainActor. Before a replacement can reserve Speech
            // assets, suspend until the old analyzer has cancelled and all of
            // its locales have been released.
            await transcriber.stopAndWaitForCleanup()
            try Task.checkCancellation()
            try validatePipelineStart(generation: generation, configuration: configuration)

            let languages = await appleSpeechLanguages(for: configuration)
            try Task.checkCancellation()
            try await candidate.start(
                languages: languages,
                includesAlternatives: configuration.usesJevSelection && !configuration.isTranscribeOnlyMode,
                prefersFastResults: configuration.usesAppleFastCaptions
            )
            try validatePipelineStart(generation: generation, configuration: configuration)

            stopCaptioners()
            transcriber = candidate
            transcriber.delegate = self
            activeCaptionerGeneration = generation
        } catch {
            candidate.delegate = nil
            candidate.stop()
            throw error
        }
    }

    private func appleSpeechLanguages(for configuration: StartConfiguration) async -> [LanguageOption] {
        guard configuration.usesAppleSourceAutoDetection else {
            return [configuration.sourceLanguage]
        }

        let candidates = LanguageOption.prioritizedAutoDetectionCandidates(
            sourceLanguage: configuration.sourceLanguage,
            targetLanguage: configuration.targetLanguage
        )
        let installedCandidates = await LiveSpeechTranscriber.installedSupportedLanguages(from: candidates)
        let selectedCandidates = installedCandidates.isEmpty
            ? [candidates.first ?? configuration.sourceLanguage]
            : installedCandidates
        appleAutoDetectionPreferredLanguage = selectedCandidates.first
        return selectedCandidates
    }

    func prioritizedAutoDetectionLanguages() -> [LanguageOption] {
        LanguageOption.prioritizedAutoDetectionCandidates(
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage
        )
    }

    private func stopCaptioners(openAITranscriberAlreadyStopped: Bool = false) {
        qwenTransitionTask?.cancel()
        qwenTransitionTask = nil
        qwenTranslator.onSourceTranscript = nil
        qwenTranslator.onTranslation = nil
        qwenTranslator.onAudio = nil
        qwenTranslator.onError = nil
        qwenTranslator.stop()
        grokTransitionTask?.cancel()
        grokTransitionTask = nil
        sonioxTransitionTask?.cancel()
        sonioxTransitionTask = nil
        mistralTransitionTask?.cancel()
        mistralTransitionTask = nil
        nariTransitionTask?.cancel()
        nariTransitionTask = nil
        openAIReconnectTask?.cancel()
        openAIReconnectTask = nil
        geminiSessionRefreshTask?.cancel()
        geminiSessionRefreshTask = nil
        metaSessionRefreshTask?.cancel()
        metaSessionRefreshTask = nil
        audioSamplePipelineRegistry.clear()
        activeCaptionerGeneration = nil
        openAITranscriber.onAudioTransportDegraded = nil
        openAITranscriber.onAudioBackpressureDrop = nil
        geminiLiveTranslator.onAudioTransportDegraded = nil
        geminiLiveTranslator.onSessionReconnectRecommended = nil
        metaVoiceTranscriber.onAudioTransportDegraded = nil
        metaVoiceTranscriber.onSessionClosed = nil
        transcriber.delegate = nil
        openAITranscriber.delegate = nil
        geminiLiveTranslator.delegate = nil
        metaVoiceTranscriber.delegate = nil
        transcriber.stop()
        if !openAITranscriberAlreadyStopped {
            openAITranscriber.stop()
        }
        geminiLiveTranslator.stop()
        metaVoiceTranscriber.stop()
        azureMAITranscriber.stop()
        grokTranscriber.onTranscript = nil
        grokTranscriber.onError = nil
        grokTranscriber.stop()
        sonioxService.onSourceTranscript = nil
        sonioxService.onTranslation = nil
        sonioxService.onError = nil
        sonioxService.stop()
        mistralTranscriber.onTranscript = nil
        mistralTranscriber.onError = nil
        mistralTranscriber.stop()
        nariTranscriber.onTranscript = nil
        nariTranscriber.onError = nil
        nariTranscriber.stop()
        cohereTranscriber.stop()
    }

    private func scheduleGeminiSessionRefresh(
        service: GeminiLiveTranslationService,
        configuration: StartConfiguration,
        generation: UInt64
    ) {
        geminiSessionRefreshTask?.cancel()
        geminiSessionRefreshTask = Task { @MainActor [weak self, weak service] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.geminiSessionRefreshInterval))
                guard !Task.isCancelled,
                      let self,
                      let service,
                      service === self.geminiLiveTranslator,
                      self.pipelineLifecycle.acceptsSample(generation: generation),
                      self.currentStartConfiguration() == configuration
                else {
                    return
                }

                do {
                    let resumptionHandle = service.latestSessionResumptionHandle
                    try await service.start(
                        targetLanguage: configuration.targetLanguage,
                        model: configuration.geminiTranslationModel,
                        voiceName: configuration.geminiLiveVoiceName,
                        resumptionHandle: resumptionHandle
                    )
                    service.setPaused(self.isPaused)
                } catch is CancellationError {
                    return
                } catch {
                    self.handleFatalPipelineError(error, generation: generation)
                    return
                }
            }
        }
    }

    private func scheduleGeminiSessionReconnect(
        service: GeminiLiveTranslationService,
        configuration: StartConfiguration,
        generation: UInt64,
        resumptionHandle: String?
    ) {
        geminiSessionRefreshTask?.cancel()
        geminiSessionRefreshTask = Task { @MainActor [weak self, weak service] in
            guard !Task.isCancelled,
                  let self,
                  let service,
                  service === self.geminiLiveTranslator,
                  self.pipelineLifecycle.acceptsSample(generation: generation),
                  self.currentStartConfiguration() == configuration
            else {
                return
            }

            do {
                try await service.start(
                    targetLanguage: configuration.targetLanguage,
                    model: configuration.geminiTranslationModel,
                    voiceName: configuration.geminiLiveVoiceName,
                    resumptionHandle: resumptionHandle
                )
                service.setPaused(self.isPaused)
                self.scheduleGeminiSessionRefresh(
                    service: service,
                    configuration: configuration,
                    generation: generation
                )
            } catch is CancellationError {
                return
            } catch {
                self.handleFatalPipelineError(error, generation: generation)
            }
        }
    }

    private func scheduleMetaSessionRefresh(
        service: MetaVoiceTranscribeService,
        configuration: StartConfiguration,
        generation: UInt64
    ) {
        metaSessionRefreshTask?.cancel()
        metaSessionRefreshTask = Task { @MainActor [weak self, weak service] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.metaSessionRefreshInterval))
                guard !Task.isCancelled,
                      let self,
                      let service,
                      service === self.metaVoiceTranscriber,
                      self.pipelineLifecycle.acceptsSample(generation: generation),
                      self.currentStartConfiguration() == configuration
                else {
                    return
                }
                do {
                    try await self.restartMetaSession(
                        service,
                        configuration: configuration
                    )
                    service.setPaused(self.isPaused)
                } catch is CancellationError {
                    return
                } catch {
                    self.handleFatalPipelineError(error, generation: generation)
                    return
                }
            }
        }
    }

    private func scheduleMetaSessionReconnect(
        service: MetaVoiceTranscribeService,
        configuration: StartConfiguration,
        generation: UInt64,
        delay: TimeInterval
    ) {
        metaSessionRefreshTask?.cancel()
        metaSessionRefreshTask = Task { @MainActor [weak self, weak service] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled,
                  let self,
                  let service,
                  service === self.metaVoiceTranscriber,
                  self.pipelineLifecycle.acceptsSample(generation: generation),
                  self.currentStartConfiguration() == configuration
            else {
                return
            }
            do {
                try await self.restartMetaSession(service, configuration: configuration)
                service.setPaused(self.isPaused)
                self.scheduleMetaSessionRefresh(
                    service: service,
                    configuration: configuration,
                    generation: generation
                )
            } catch is CancellationError {
                return
            } catch {
                self.handleFatalPipelineError(error, generation: generation)
            }
        }
    }

    private func restartMetaSession(
        _ service: MetaVoiceTranscribeService,
        configuration: StartConfiguration
    ) async throws {
        try await service.start(
            model: configuration.metaTranscriptionModel,
            sourceLanguage: configuration.sourceLanguage,
            usesSpeakerLabels: configuration.usesMetaSpeakerLabels,
            languageBias: configuration.usesAppleSourceAutoDetection
                ? nil
                : configuration.sourceLanguage.metaLanguageBiasName.map { [$0] },
            keywords: []
        )
    }

    private func finishOpenAICapture() {
        guard !isFinishingOpenAI else { return }
        isFinishingOpenAI = true
        openAIReconnectTask?.cancel()
        openAIReconnectTask = nil
        isReconnectingOpenAI = false
        audioSamplePipelineRegistry.clear()
        let service = openAITranscriber
        let generation = pipelineLifecycle.generation
        openAIFinishTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            await service.finishAndDrain(timeout: .seconds(2))
            guard !Task.isCancelled,
                  service === openAITranscriber,
                  pipelineLifecycle.acceptsSample(generation: generation)
            else {
                return
            }
            flushOpenAITerminalTranscriptMailbox()
            flushOpenAIPendingTextIfNeeded()
            isFinishingOpenAI = false
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            openAIFinishTask = nil
        }
    }

    private func flushOpenAIPendingTextIfNeeded() {
        guard isUsingOpenAIRealtimeTranslation else { return }
        let flushed = openAITranscriber.flushPendingTranslationText()
        if let input = flushed.input,
           !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            updateRealtimeTranslationSourceTranscript(input)
        }
        if let output = flushed.output,
           !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            appendRealtimeTranslationOnly(output)
        }
    }

    private func configureOpenAIAudioCallbacks(
        for transcriber: OpenAIRealtimeTranscriber,
        generation: UInt64
    ) {
        transcriber.onAudioBackpressureDrop = { [weak self, weak transcriber] droppedCount in
            Task { @MainActor in
                guard let self,
                      let transcriber,
                      transcriber === self.openAITranscriber,
                      self.pipelineLifecycle.acceptsSample(generation: generation)
                else {
                    return
                }
                self.handleOpenAIBackpressureDrop(droppedCount)
            }
        }
        transcriber.onAudioTransportDegraded = { [weak self, weak transcriber] degradation in
            Task { @MainActor in
                guard let self,
                      let transcriber,
                      transcriber === self.openAITranscriber
                else {
                    return
                }
                guard degradation.droppedChunkCount >= Self.openAIMaxNonFatalDroppedChunks else {
                    self.handleOpenAIBackpressureDrop(degradation.droppedChunkCount)
                    return
                }
                self.handleFatalPipelineError(
                    RealtimeAudioTransportError(degradation: degradation),
                    generation: generation
                )
            }
        }
    }

    private func handleOpenAIBackpressureDrop(_ droppedCount: Int) {
        guard droppedCount > 0 else { return }
        if lastOpenAIBackpressureToastCount == 0
            || droppedCount - lastOpenAIBackpressureToastCount >= 16 {
            lastOpenAIBackpressureToastCount = droppedCount
            showToast(OpenAICopy.backpressureDropNotice)
        }
    }

    private func scheduleOpenAIReconnect(
        service: OpenAIRealtimeTranscriber,
        configuration: StartConfiguration,
        generation: UInt64
    ) -> Bool {
        guard !isFinishingOpenAI,
              openAIReconnectAttempt < Self.openAIMaxReconnectAttempts
        else {
            return false
        }
        openAIReconnectAttempt += 1
        isReconnectingOpenAI = true
        let delay = TimeInterval(1 << (openAIReconnectAttempt - 1))
        statusMessage = AppText.localized(
            english: "Reconnecting to OpenAI…",
            korean: "OpenAI에 다시 연결하는 중…",
            japanese: "OpenAIに再接続しています…",
            chineseSimplified: "正在重新连接 OpenAI…"
        )
        openAIReconnectTask?.cancel()
        openAIReconnectTask = Task { @MainActor [weak self, weak service] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled,
                  let self,
                  let service
            else {
                return
            }
            guard service === self.openAITranscriber else { return }
            guard !self.isFinishingOpenAI,
                  self.pipelineLifecycle.acceptsSample(generation: generation),
                  self.currentStartConfiguration() == configuration
            else {
                self.isReconnectingOpenAI = false
                return
            }
            do {
                if configuration.openAITranslationModel.usesRealtimeAudioTranslation {
                    try await service.startRealtimeTranslationOnly(
                        language: configuration.targetLanguage,
                        model: configuration.openAITranslationModel,
                        options: configuration.openAIRealtimeOptions,
                        inputSource: configuration.audioInputSource
                    )
                } else if configuration.openAITranscriptionModel.isEnabled {
                    try await service.start(
                        language: configuration.sourceLanguage,
                        model: configuration.openAITranscriptionModel,
                        options: configuration.openAIRealtimeOptions,
                        inputSource: configuration.audioInputSource
                    )
                }
                service.setPaused(self.isPaused)
                self.isReconnectingOpenAI = false
                self.openAIReconnectAttempt = 0
                if !self.isPaused {
                    self.statusMessage = AppText.listeningForSpeech(from: self.audioInputSource)
                }
            } catch is CancellationError {
                return
            } catch {
                self.isReconnectingOpenAI = false
                self.handleFatalPipelineError(error, generation: generation)
            }
        }
        return true
    }

    private func flushOpenAITerminalTranscriptMailbox() {
        openAITerminalTranscriptMailbox.drain().forEach { transcript in
            guard transcript.transcriber === openAITranscriber,
                  isRunning || isStarting
            else {
                return
            }
            enqueueRecognizedCaption(
                sourceText: transcript.text,
                recognizedLanguage: transcript.language,
                confidence: transcript.confidence
            )
        }
    }

    private func configureOpenAITerminalTranscriptDelivery(
        for transcriber: OpenAIRealtimeTranscriber
    ) {
        let terminalTranscriptMailbox = openAITerminalTranscriptMailbox
        transcriber.onTerminalTranscriptReady = { [weak self, weak transcriber] text, language, confidence in
            guard let transcriber else { return }
            terminalTranscriptMailbox.append(
                OpenAITerminalTranscript(
                    text: text,
                    language: language,
                    confidence: confidence,
                    transcriber: transcriber
                )
            )
            Task { @MainActor [weak self] in
                self?.flushOpenAITerminalTranscriptMailbox()
            }
        }
    }

    private func setCaptionersPaused(_ isPaused: Bool) {
        transcriber.setPaused(isPaused)
        openAITranscriber.setPaused(isPaused)
        geminiLiveTranslator.setPaused(isPaused)
        metaVoiceTranscriber.setPaused(isPaused)
        azureMAITranscriber.setPaused(isPaused)
        grokTranscriber.setPaused(isPaused)
        sonioxService.setPaused(isPaused)
        mistralTranscriber.setPaused(isPaused)
        nariTranscriber.setPaused(isPaused)
        qwenTranslator.setPaused(isPaused)
        cohereTranscriber.setPaused(isPaused)
    }

    private func configureNariCallbacks(service: NariRealtimeTranscriber, generation: UInt64) {
        service.onTranscript = { [weak self, weak service] update in
            await self?.receiveNariTranscript(update, service: service, generation: generation)
        }
        service.onError = { [weak self, weak service] error in
            await self?.receiveNariError(error, service: service, generation: generation)
        }
    }

    private func receiveNariError(_ error: Error, service: NariRealtimeTranscriber?, generation: UInt64) {
        guard let service, service === nariTranscriber else { return }
        // 시작 오류는 start()의 throw 경로가 복구 버튼과 함께 표시한다.
        guard !isStarting else { return }
        handleFatalPipelineError(error, generation: generation)
    }

    private func pauseNariCapture() {
        audioSamplePipelineRegistry.clear()
        nariTranscriber.setPaused(true)
        isPaused = true
        stopSpeaking()
        statusMessage = AppText.paused
        let service = nariTranscriber
        let generation = pipelineLifecycle.generation
        nariTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === nariTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                _ = checkpointPendingTranscriptSave()
            } catch is CancellationError {
            } catch {
                receiveNariError(error, service: service, generation: generation)
            }
        }
    }

    private func resumeNariCapture() {
        isReconnectingNariSTT = true
        statusMessage = NariCopy.reconnecting
        let previousTransition = nariTransitionTask
        let service = nariTranscriber
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.generation
        nariTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === nariTranscriber, isPaused,
                  pipelineLifecycle.acceptsSample(generation: generation),
                  configuration == currentStartConfiguration() else { return }
            do {
                try await service.start(
                    model: configuration.nariTranscriptionModel,
                    sourceLanguage: configuration.sourceLanguage,
                    autoDetectLanguage: configuration.usesNariSourceAutoDetection
                )
                guard !Task.isCancelled, service === nariTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation),
                      configuration == currentStartConfiguration() else { return }
                audioSamplePipelineRegistry.publish(
                    generation: generation, transcriber: transcriber,
                    openAITranscriber: openAITranscriber, geminiLiveTranslator: geminiLiveTranslator,
                    metaVoiceTranscriber: metaVoiceTranscriber, azureMAITranscriber: azureMAITranscriber,
                    grokTranscriber: grokTranscriber,
                    sonioxService: sonioxService,
                    mistralTranscriber: mistralTranscriber,
                    nariTranscriber: service,
                    qwenTranslator: qwenTranslator,
                    cohereTranscriber: cohereTranscriber
                )
                isReconnectingNariSTT = false
                isPaused = false
                statusMessage = AppText.listeningForSpeech(from: audioInputSource)
            } catch is CancellationError {
            } catch {
                receiveNariError(error, service: service, generation: generation)
            }
        }
    }

    private func finishNariCapture() {
        guard !isFinishingNariSTT else { return }
        if isReconnectingNariSTT {
            nariTransitionTask?.cancel()
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            return
        }
        isFinishingNariSTT = true
        statusMessage = NariCopy.finishing
        audioSamplePipelineRegistry.clear()
        nariTranscriber.setPaused(true)
        let previousTransition = nariTransitionTask
        let service = nariTranscriber
        let generation = pipelineLifecycle.generation
        nariTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === nariTranscriber,
                  pipelineLifecycle.acceptsSample(generation: generation) else { return }
            do {
                try await service.finish()
                try await drainNariTranslations()
                guard !Task.isCancelled, service === nariTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: nil)
            } catch is CancellationError {
            } catch {
                receiveNariError(error, service: service, generation: generation)
            }
        }
    }

    private func drainNariTranslations() async throws {
        guard !isTranscribeOnlyMode else { return }
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while translationTask != nil, ContinuousClock.now < deadline {
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    private func configureGrokCallbacks(service: GrokRealtimeTranscriber, generation: UInt64) {
        service.onTranscript = { [weak self, weak service] update in
            await self?.receiveGrokTranscript(update, service: service, generation: generation)
        }
        service.onError = { [weak self, weak service] error in
            await self?.receiveGrokError(error, service: service, generation: generation)
        }
    }

    private func configureQwenCallbacks(service: QwenRealtimeTranslationService, generation: UInt64) {
        service.onSourceTranscript = { [weak self, weak service] text, isFinal in
            await self?.receiveQwenText(text, isFinal: isFinal, isTranslation: false, service: service, generation: generation)
        }
        service.onTranslation = { [weak self, weak service] text, isFinal in
            await self?.receiveQwenText(text, isFinal: isFinal, isTranslation: true, service: service, generation: generation)
        }
        service.onAudio = { [weak self, weak service] audio in
            await self?.receiveQwenAudio(audio, service: service, generation: generation)
        }
        service.onError = { [weak self, weak service] error in
            await self?.receiveQwenError(error, service: service, generation: generation)
        }
    }

    private func receiveQwenText(_ text: String, isFinal: Bool, isTranslation: Bool,
                                 service: QwenRealtimeTranslationService?, generation: UInt64) {
        guard let service, service === qwenTranslator, isUsingQwenTranslation, isRunning,
              pipelineLifecycle.acceptsSample(generation: generation) else { return }
        if isUsingQwenASRStreaming {
            guard !isTranslation else { return }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                if isFinal, let currentLineID {
                    removeLine(withID: currentLineID)
                    self.currentLineID = nil
                }
                return
            }
            captionTiming.markSource()
            lastRecognizedText = trimmed
            lastRecognizedWasFinal = isFinal
            lastRecognitionAt = Date()
            transcriptCleanupTask?.cancel()
            let line: CaptionLine
            if let currentLineID, let index = lineIndex(for: currentLineID) {
                let existing = lines[index]
                line = CaptionLine(
                    id: existing.id,
                    sourceText: trimmed,
                    translatedText: isTranscribeOnlyMode ? "" : AppText.translating,
                    createdAt: existing.createdAt,
                    isFinal: isFinal,
                    revision: existing.revision + 1,
                    usesLongSessionDisplay: usesLongSessionMode
                )
                lines[index] = line
            } else {
                line = CaptionLine(
                    sourceText: trimmed,
                    translatedText: isTranscribeOnlyMode ? "" : AppText.translating,
                    createdAt: Date(),
                    isFinal: isFinal,
                    revision: 1,
                    usesLongSessionDisplay: usesLongSessionMode
                )
                currentLineID = line.id
                appendLine(line)
            }
            presentFloatingSourceText(trimmed, identity: floatingIdentity(for: line.id), lineID: line.id)
            if isFinal {
                qwenASRStreamingSavedTranscriptText = qwenASRStreamingSavedTranscriptText.isEmpty
                    ? trimmed
                    : qwenASRStreamingSavedTranscriptText + "\n" + trimmed
                stageTranscriptForSave(qwenASRStreamingSavedTranscriptText)
                if !isTranscribeOnlyMode {
                    requestTranslation(for: line, source: sourceLanguage, target: targetLanguage, preservesOrdering: true)
                }
                currentLineID = nil
            }
            return
        }
        // pause/stop 직전에 보낸 오디오의 마지막 응답도 보존한다.
        if isTranslation { qwenTranslationTranscript.receive(text, isFinal: isFinal) }
        else { qwenSourceTranscript.receive(text, isFinal: isFinal) }
        refreshQwenCaptionLine()
    }

    private func receiveQwenAudio(_ audio: Data, service: QwenRealtimeTranslationService?, generation: UInt64) {
        guard let service, service === qwenTranslator, isUsingQwenTranslation,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, !isPaused, isDubbingEnabled,
              replayLineID == nil else { return }
        openAIRealtimeAudioOutput.playPCM16Base64(audio.base64EncodedString(), sampleRate: 24_000)
    }

    private func refreshQwenCaptionLine() {
        let source = qwenSourceTranscript.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let translated = qwenTranslationTranscript.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !source.isEmpty { captionTiming.markSource() }
        if !translated.isEmpty { captionTiming.markTranslation() }
        // 빈 final이 이전 부분 결과를 철회하면 화면과 저장 대기도 갱신한다.
        if isFloatingCaptionPresentationActive {
            if source.isEmpty {
                floatingPresentedSourceText = ""
                floatingQueuedSourceText = ""
                floatingPresentedSourceIdentity = nil
                floatingQueuedSourceIdentity = nil
                recordFloatingSourceHistory()
            } else { presentFloatingSourceText(source, identity: floatingIdentity(for: currentLineID)) }
            if translated.isEmpty || source.isEmpty {
                setFloatingDisplayTranslation("", sourceText: "", resetsDwell: true)
            } else { updateFloatingTranslationPresentation(translated, sourceText: source, identity: floatingIdentity(for: currentLineID)) }
        }
        // 임시 인식은 철회될 수 있으므로 기록 파일에는 확정 결과만 반영한다.
        if isTranscriptPersistenceEnabled {
            activeAutosaveSourceText = qwenSourceTranscript.completed
            activeAutosaveTranslatedText = qwenTranslationTranscript.completed
            scheduleTranscriptCheckpointIfNeeded()
        }
        if source.isEmpty && translated.isEmpty {
            if let currentLineID { removeLine(withID: currentLineID) }
            currentLineID = nil
            return
        }
        lastRecognizedText = source.isEmpty ? translated : source
        lastRecognitionAt = Date()
        transcriptCleanupTask?.cancel()
        let final = qwenSourceTranscript.isFinal && qwenTranslationTranscript.isFinal
        if let currentLineID, let index = lineIndex(for: currentLineID) {
            let line = lines[index]
            lines[index] = CaptionLine(id: line.id, sourceText: source, translatedText: translated,
                translatedSourceText: source, createdAt: line.createdAt, isFinal: final,
                revision: line.revision + 1, usesLongSessionDisplay: usesLongSessionMode,
                reusingDisplayFrom: line)
        } else {
            let line = CaptionLine(sourceText: source, translatedText: translated,
                translatedSourceText: source, createdAt: Date(), isFinal: final, revision: 1,
                usesLongSessionDisplay: usesLongSessionMode)
            currentLineID = line.id
            appendLine(line)
        }
    }

    private func receiveQwenError(_ error: Error, service: QwenRealtimeTranslationService?, generation: UInt64) {
        guard let service, service === qwenTranslator else { return }
        // 시작 오류는 start()의 throw 경로가 복구 버튼과 함께 표시한다.
        guard !isStarting else { return }
        handleFatalPipelineError(error, generation: generation)
    }

    private func pauseQwenCapture() {
        audioSamplePipelineRegistry.clear()
        qwenTranslator.setPaused(true)
        isPaused = true
        stopSpeaking()
        statusMessage = AppText.paused
        let service = qwenTranslator
        let generation = pipelineLifecycle.generation
        qwenTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === qwenTranslator,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                _ = checkpointPendingTranscriptSave()
            } catch is CancellationError {
            } catch {
                receiveQwenError(error, service: service, generation: generation)
            }
        }
    }

    private func resumeQwenCapture() {
        isReconnectingQwenTranslation = true
        statusMessage = QwenCopy.reconnecting
        let previousTransition = qwenTransitionTask
        let service = qwenTranslator
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.generation
        qwenTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === qwenTranslator, isPaused,
                  pipelineLifecycle.acceptsSample(generation: generation),
                  configuration == currentStartConfiguration() else { return }
            do {
                try await service.start(
                    workspaceID: configuration.qwenWorkspaceID,
                    targetLanguage: configuration.targetLanguage,
                    audioOutputEnabled: configuration.qwenAudioOutputEnabled,
                    model: configuration.qwenTranslationModel,
                    sourceLanguage: configuration.sourceLanguage
                )
                guard !Task.isCancelled, service === qwenTranslator,
                      pipelineLifecycle.acceptsSample(generation: generation),
                      configuration == currentStartConfiguration() else { return }
                audioSamplePipelineRegistry.publish(
                    generation: generation, transcriber: transcriber,
                    openAITranscriber: openAITranscriber, geminiLiveTranslator: geminiLiveTranslator,
                    metaVoiceTranscriber: metaVoiceTranscriber, azureMAITranscriber: azureMAITranscriber,
                    grokTranscriber: grokTranscriber,
                    sonioxService: sonioxService,
                    mistralTranscriber: mistralTranscriber,
                    nariTranscriber: nariTranscriber,
                    qwenTranslator: service,
                    cohereTranscriber: cohereTranscriber
                )
                isReconnectingQwenTranslation = false
                isPaused = false
                statusMessage = AppText.listeningForSpeech(from: audioInputSource)
            } catch is CancellationError {
            } catch {
                receiveQwenError(error, service: service, generation: generation)
            }
        }
    }

    private func finishQwenCapture() {
        guard !isFinishingQwenTranslation else { return }
        if isReconnectingQwenTranslation {
            qwenTransitionTask?.cancel()
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            return
        }
        isFinishingQwenTranslation = true
        statusMessage = QwenCopy.finishing
        audioSamplePipelineRegistry.clear()
        qwenTranslator.setPaused(true)
        let previousTransition = qwenTransitionTask
        let service = qwenTranslator
        let generation = pipelineLifecycle.generation
        qwenTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === qwenTranslator,
                  pipelineLifecycle.acceptsSample(generation: generation) else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === qwenTranslator,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: nil)
            } catch is CancellationError {
            } catch {
                receiveQwenError(error, service: service, generation: generation)
            }
        }
    }

    private func receiveGrokError(_ error: Error, service: GrokRealtimeTranscriber?, generation: UInt64) {
        guard let service, service === grokTranscriber else { return }
        // 시작 오류는 start()의 throw 경로가 복구 버튼과 함께 표시한다.
        guard !isStarting else { return }
        handleFatalPipelineError(error, generation: generation)
    }

    private func pauseGrokCapture() {
        audioSamplePipelineRegistry.clear()
        grokTranscriber.setPaused(true)
        isPaused = true
        stopSpeaking()
        statusMessage = AppText.paused
        let service = grokTranscriber
        let generation = pipelineLifecycle.generation
        grokTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === grokTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                _ = checkpointPendingTranscriptSave()
            } catch is CancellationError {
            } catch {
                receiveGrokError(error, service: service, generation: generation)
            }
        }
    }

    private func resumeGrokCapture() {
        isReconnectingGrokSTT = true
        statusMessage = GrokCopy.reconnecting
        let previousTransition = grokTransitionTask
        let service = grokTranscriber
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.generation
        grokTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === grokTranscriber, isPaused,
                  pipelineLifecycle.acceptsSample(generation: generation),
                  configuration == currentStartConfiguration() else { return }
            do {
                try await service.start(
                    model: configuration.grokTranscriptionModel,
                    sourceLanguage: configuration.sourceLanguage,
                    autoDetectLanguage: configuration.usesGrokSourceAutoDetection
                )
                guard !Task.isCancelled, service === grokTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation),
                      configuration == currentStartConfiguration() else { return }
                audioSamplePipelineRegistry.publish(
                    generation: generation, transcriber: transcriber,
                    openAITranscriber: openAITranscriber, geminiLiveTranslator: geminiLiveTranslator,
                    metaVoiceTranscriber: metaVoiceTranscriber, azureMAITranscriber: azureMAITranscriber,
                    grokTranscriber: service,
                    sonioxService: sonioxService,
                    mistralTranscriber: mistralTranscriber,
                    nariTranscriber: nariTranscriber,
                    qwenTranslator: qwenTranslator,
                    cohereTranscriber: cohereTranscriber
                )
                isReconnectingGrokSTT = false
                isPaused = false
                statusMessage = AppText.listeningForSpeech(from: audioInputSource)
            } catch is CancellationError {
            } catch {
                receiveGrokError(error, service: service, generation: generation)
            }
        }
    }

    private func finishGrokCapture() {
        guard !isFinishingGrokSTT else { return }
        if isReconnectingGrokSTT {
            grokTransitionTask?.cancel()
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            return
        }
        isFinishingGrokSTT = true
        statusMessage = GrokCopy.finishing
        audioSamplePipelineRegistry.clear()
        grokTranscriber.setPaused(true)
        let previousTransition = grokTransitionTask
        let service = grokTranscriber
        let generation = pipelineLifecycle.generation
        grokTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === grokTranscriber,
                  pipelineLifecycle.acceptsSample(generation: generation) else { return }
            do {
                try await service.finish()
                try await drainGrokTranslations()
                guard !Task.isCancelled, service === grokTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: nil)
            } catch is CancellationError {
            } catch {
                receiveGrokError(error, service: service, generation: generation)
            }
        }
    }

    private func configureSonioxCallbacks(service: SonioxRealtimeTranslationService, generation: UInt64) {
        service.onSourceTranscript = { [weak self, weak service] update in
            await self?.receiveSonioxTranscript(update, service: service, generation: generation)
        }
        service.onTranslation = { [weak self, weak service] update in
            await self?.receiveSonioxTranscript(update, service: service, generation: generation)
        }
        service.onError = { [weak self, weak service] error in
            await self?.receiveSonioxError(error, service: service, generation: generation)
        }
    }

    private func receiveSonioxError(_ error: Error, service: SonioxRealtimeTranslationService?, generation: UInt64) {
        guard let service, service === sonioxService else { return }
        guard !isStarting else { return }
        handleFatalPipelineError(error, generation: generation)
    }

    private func pauseSonioxCapture() {
        audioSamplePipelineRegistry.clear()
        sonioxService.setPaused(true)
        isPaused = true
        stopSpeaking()
        statusMessage = AppText.paused
        let service = sonioxService
        let generation = pipelineLifecycle.generation
        sonioxTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === sonioxService,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                _ = checkpointPendingTranscriptSave()
            } catch is CancellationError {
            } catch {
                receiveSonioxError(error, service: service, generation: generation)
            }
        }
    }

    private func resumeSonioxCapture() {
        isReconnectingSoniox = true
        statusMessage = SonioxCopy.connecting
        let previousTransition = sonioxTransitionTask
        let service = sonioxService
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.generation
        sonioxTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === sonioxService, isPaused,
                  pipelineLifecycle.acceptsSample(generation: generation),
                  configuration == currentStartConfiguration() else { return }
            do {
                try await service.start(
                    model: configuration.sonioxTranslationModel,
                    sourceLanguage: configuration.usesSonioxSourceAutoDetection ? nil : configuration.sourceLanguage,
                    targetLanguage: configuration.isTranscribeOnlyMode ? nil : configuration.targetLanguage,
                    autoDetectLanguage: configuration.usesSonioxSourceAutoDetection
                )
                guard !Task.isCancelled, service === sonioxService,
                      pipelineLifecycle.acceptsSample(generation: generation),
                      configuration == currentStartConfiguration() else { return }
                audioSamplePipelineRegistry.publish(
                    generation: generation, transcriber: transcriber,
                    openAITranscriber: openAITranscriber, geminiLiveTranslator: geminiLiveTranslator,
                    metaVoiceTranscriber: metaVoiceTranscriber, azureMAITranscriber: azureMAITranscriber,
                    grokTranscriber: grokTranscriber,
                    sonioxService: service,
                    mistralTranscriber: mistralTranscriber,
                    nariTranscriber: nariTranscriber,
                    qwenTranslator: qwenTranslator,
                    cohereTranscriber: cohereTranscriber
                )
                isReconnectingSoniox = false
                isPaused = false
                statusMessage = AppText.listeningForSpeech(from: audioInputSource)
            } catch is CancellationError {
            } catch {
                receiveSonioxError(error, service: service, generation: generation)
            }
        }
    }

    private func finishSonioxCapture() {
        guard !isFinishingSoniox else { return }
        if isReconnectingSoniox {
            sonioxTransitionTask?.cancel()
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            return
        }
        isFinishingSoniox = true
        statusMessage = SonioxCopy.finishing
        audioSamplePipelineRegistry.clear()
        sonioxService.setPaused(true)
        let previousTransition = sonioxTransitionTask
        let service = sonioxService
        let generation = pipelineLifecycle.generation
        sonioxTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === sonioxService,
                  pipelineLifecycle.acceptsSample(generation: generation) else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === sonioxService,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: nil)
            } catch is CancellationError {
            } catch {
                receiveSonioxError(error, service: service, generation: generation)
            }
        }
    }

    private func configureMistralCallbacks(service: MistralRealtimeTranscriber, generation: UInt64) {
        service.onTranscript = { [weak self, weak service] update in
            await self?.receiveMistralTranscript(update, service: service, generation: generation)
        }
        service.onError = { [weak self, weak service] error in
            await self?.receiveMistralError(error, service: service, generation: generation)
        }
    }

    private func receiveMistralError(_ error: Error, service: MistralRealtimeTranscriber?, generation: UInt64) {
        guard let service, service === mistralTranscriber else { return }
        guard !isStarting else { return }
        handleFatalPipelineError(error, generation: generation)
    }

    private func pauseMistralCapture() {
        audioSamplePipelineRegistry.clear()
        mistralTranscriber.setPaused(true)
        isPaused = true
        stopSpeaking()
        statusMessage = AppText.paused
        let service = mistralTranscriber
        let generation = pipelineLifecycle.generation
        mistralTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await service.finish()
                guard !Task.isCancelled, service === mistralTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                _ = checkpointPendingTranscriptSave()
            } catch is CancellationError {
            } catch {
                receiveMistralError(error, service: service, generation: generation)
            }
        }
    }

    private func resumeMistralCapture() {
        isReconnectingMistralSTT = true
        statusMessage = MistralCopy.reconnecting
        let previousTransition = mistralTransitionTask
        let service = mistralTranscriber
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.generation
        mistralTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === mistralTranscriber, isPaused,
                  pipelineLifecycle.acceptsSample(generation: generation),
                  configuration == currentStartConfiguration() else { return }
            do {
                try await service.start(
                    model: configuration.mistralTranscriptionModel,
                    sourceLanguage: configuration.sourceLanguage,
                    autoDetectLanguage: configuration.usesMistralSourceAutoDetection
                )
                guard !Task.isCancelled, service === mistralTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation),
                      configuration == currentStartConfiguration() else { return }
                audioSamplePipelineRegistry.publish(
                    generation: generation, transcriber: transcriber,
                    openAITranscriber: openAITranscriber, geminiLiveTranslator: geminiLiveTranslator,
                    metaVoiceTranscriber: metaVoiceTranscriber, azureMAITranscriber: azureMAITranscriber,
                    grokTranscriber: grokTranscriber,
                    sonioxService: sonioxService,
                    mistralTranscriber: service,
                    nariTranscriber: nariTranscriber,
                    qwenTranslator: qwenTranslator,
                    cohereTranscriber: cohereTranscriber
                )
                isReconnectingMistralSTT = false
                isPaused = false
                statusMessage = AppText.listeningForSpeech(from: audioInputSource)
            } catch is CancellationError {
            } catch {
                receiveMistralError(error, service: service, generation: generation)
            }
        }
    }

    private func finishMistralCapture() {
        guard !isFinishingMistralSTT else { return }
        if isReconnectingMistralSTT {
            mistralTransitionTask?.cancel()
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: nil)
            return
        }
        isFinishingMistralSTT = true
        statusMessage = MistralCopy.finishing
        audioSamplePipelineRegistry.clear()
        mistralTranscriber.setPaused(true)
        let previousTransition = mistralTransitionTask
        let service = mistralTranscriber
        let generation = pipelineLifecycle.generation
        mistralTransitionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await stopCapture()
            if let previousTransition { await previousTransition.value }
            guard !Task.isCancelled, service === mistralTranscriber,
                  pipelineLifecycle.acceptsSample(generation: generation) else { return }
            do {
                try await service.finish()
                try await drainMistralTranslations()
                guard !Task.isCancelled, service === mistralTranscriber,
                      pipelineLifecycle.acceptsSample(generation: generation) else { return }
                pipelineLifecycle.stop()
                finishPipeline(statusOverride: nil)
            } catch is CancellationError {
            } catch {
                receiveMistralError(error, service: service, generation: generation)
            }
        }
    }

    private func drainMistralTranslations() async throws {
        guard !isTranscribeOnlyMode else { return }
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while translationTask != nil, ContinuousClock.now < deadline {
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(20))
        }
        if translationTask != nil { throw MistralTranscriptionError.finishTimeout }
    }

    private func drainGrokTranslations() async throws {
        guard !isTranscribeOnlyMode else { return }
        let deadline = ContinuousClock.now.advanced(by: .seconds(15))
        while translationTask != nil, ContinuousClock.now < deadline {
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(20))
        }
        if translationTask != nil { throw GrokTranscriptionError.finishTimeout }
    }

    private func resetLiveSessionState(clearsVisibleLines: Bool) {
        completedHyMTTranslations.removeAll()
        hyMTTranslationFailureMessage = nil
        resetFloatingCaptionHistory(seedsCurrent: false)
        floatingRecognitionIdentity = nil
        floatingPresentedSourceIdentity = nil
        floatingQueuedSourceIdentity = nil
        floatingDisplayTranslationIdentity = nil
        floatingQueuedTranslationIdentity = nil
        cancelTranslationRequests()
        grokTurnLineIDs.removeAll()
        grokFinalizedItemIDs.removeAll()
        grokItemOrder.removeAll()
        if clearsVisibleLines { grokSavedTranscriptText = "" }
        sonioxTurnLineIDs.removeAll()
        sonioxFinalizedSourceItemIDs.removeAll()
        sonioxFinalizedTranslationItemIDs.removeAll()
        sonioxItemOrder.removeAll()
        if clearsVisibleLines {
            sonioxSavedSourceText = ""
            sonioxSavedTranslationText = ""
        }
        mistralTurnLineIDs.removeAll()
        mistralFinalizedItemIDs.removeAll()
        mistralItemOrder.removeAll()
        if clearsVisibleLines { mistralSavedTranscriptText = "" }
        nariTurnLineIDs.removeAll()
        nariFinalizedItemIDs.removeAll()
        nariItemOrder.removeAll()
        if clearsVisibleLines { nariSavedTranscriptText = "" }
        if clearsVisibleLines { azureSavedTranscriptText = "" }
        if clearsVisibleLines {
            cancelCoherePreviewTranslation()
            cohereSavedTranscriptText = ""
            coherePreviewLineID = nil
        }
        if clearsVisibleLines {
            cancelReplay()
            diagnosticsSessionID = UUID()
            captionTiming.reset()
        }
        azurePartialLineID = nil
        audioSampleCount = 0
        latestAudioLevel = nil
        lastAudioLevelUpdateUptime = 0
        unavailableTranslationLineIDs.removeAll()
        lastRecognizedText = ""
        lastRecognizedWasFinal = false
        currentLineID = nil
        lastCaptionPresentationUpdateAt = Date.distantPast
        pendingCaptionPresentation = nil
        captionPresentationTask?.cancel()
        captionPresentationTask = nil
        pendingRecognizedCaption = nil
        recognizedCaptionDeliveryTask?.cancel()
        recognizedCaptionDeliveryTask = nil
        lastRecognizedCaptionDeliveryAt = Date.distantPast
        isLargeTranscriptRecognitionCoalescingActive = false
        appleRecognitionTranslationState = AppleRecognitionTranslationPolicy.State()
        appleSpeechSegmentIDByLineID.removeAll()
        unfinishedAppleLineBySegment.removeAll()
        appleSpeechRevisionByLineID.removeAll()
        cancelSpeechDeadlines()
        appleDubbingProgressByLineID.removeAll()
        recoveredAppleTranslationKeys.removeAll()
        appleDubbingLineOrder.removeAll()
        cancelAppleSmallPartialFlushTasks()
        committedSourceText = ""
        currentPartialText = ""
        currentPartialLanguage = nil
        appleRolloverReplayGuard = nil
        appleAutoDetectionPreferredLanguage = nil
        pendingAutoDetectionLanguageChange = nil
        pendingParagraphBreakBeforePartial = false
        floatingPresentationTask?.cancel()
        floatingPresentationTask = nil
        floatingTranslationHoldTask?.cancel()
        floatingTranslationHoldTask = nil
        floatingQueuedSourceLineID = nil
        floatingQueuedTranslationLineID = nil
        if clearsVisibleLines {
            sourceLanguageByLineID.removeAll()
            floatingCommittedSourceText = ""
            floatingCurrentPartialText = ""
            pendingFloatingParagraphBreakBeforePartial = false
            floatingPresentedSourceText = ""
            floatingQueuedSourceText = ""
            floatingPresentedAt = Date.distantPast
            floatingPresentedUnreadLength = 0
            floatingDisplayTranslationText = ""
            floatingDisplayTranslationSourceText = ""
            floatingQueuedTranslationText = ""
            floatingQueuedTranslationSourceText = ""
            floatingTranslationPresentedAt = Date.distantPast
            floatingTranslationUnreadLength = 0
        } else {
            rehydrateFloatingCaptionDisplayFromCurrentLine()
        }
        pendingTranslationSourceText = ""
        translationBurstStartedAt = Date.distantPast
        lastUnfinalizedPartialAt = Date.distantPast
        if !clearsVisibleLines {
            clearPendingTranslationPlaceholders(message: AppText.translationCancelled)
        }
        qwenSourceTranscript = QwenCaptionTranscript()
        qwenTranslationTranscript = QwenCaptionTranscript()
        qwenASRStreamingSavedTranscriptText = ""
        realtimeTranslationSourceText = ""
        realtimeTranslationOnlyText = ""
        geminiLiveInputTranscriptText = ""
        geminiLiveOutputTranscriptText = ""
        metaActiveTurnID = nil
        metaTurnLineIDs = [:]
        metaTurnSpeakerLabels = [:]
        metaSavedTranscriptText = ""
        activeAutosaveSourceText = ""
        activeAutosaveTranslatedText = ""
        activeAutosaveBaseFileName = nil
        lastAutosaveSignature = nil
        transcriptCheckpointTask?.cancel()
        transcriptCheckpointTask = nil
        stopSpeaking()
        dubbingSpeechProgress.reset()
        transcriptCleanupTask?.cancel()
        transcriptCleanupTask = nil
        clearTranscribeOnlyNotice(resetActivation: clearsVisibleLines)

        if clearsVisibleLines {
            removeAllLines()
        }
    }

    private func clearPendingTranslationPlaceholders(message: String) {
        for index in lines.indices where lines[index].translatedText == AppText.translating {
            let line = lines[index]
            lines[index] = CaptionLine(
                id: line.id,
                sourceText: line.sourceText,
                translatedText: message,
                translatedSourceText: line.sourceText,
                createdAt: line.createdAt,
                isFinal: line.isFinal,
                revision: line.revision + 1,
                speakerLabel: line.speakerLabel,
                usesLongSessionDisplay: usesLongSessionMode
            )
        }

        if floatingDisplayTranslationText == AppText.translating {
            floatingDisplayTranslationText = message
        }
        if floatingQueuedTranslationText == AppText.translating {
            floatingQueuedTranslationText = message
        }
    }

    private func warmTranslationSession() {
        cancelTranslationSessionWarmup()
        guard !isUsingQwenRealtimeTranslation, !isUsingSoniox, !openAITranslationModel.isEnabled, !geminiTranslationModel.isEnabled else { return }
        if isUsingHyMT {
            guard !isTranscribeOnlyMode, sourceLanguage != targetLanguage else { return }
#if DEBUG
            guard hyMTTranslationForTesting == nil else { return }
#endif
        }

        let warmSourceLanguage = sourceLanguage
        let warmTargetLanguage = targetLanguage
        let warmSelectedModel = selectedModel
        let warmGeneration = pipelineLifecycle.generation
        let warmConfiguration = currentStartConfiguration()

        translationSessionWarmupGeneration = warmGeneration
        translationSessionWarmupTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                if warmConfiguration.hyMTEnabled {
                    try await hyMTTranslator.prepare(model: warmConfiguration.hyMTModel)
                } else if let translationSessionPreparer {
                    try await translationSessionPreparer(
                        warmSourceLanguage,
                        warmTargetLanguage,
                        warmSelectedModel
                    )
                } else {
                    try await translator.prepare(
                        source: warmSourceLanguage,
                        target: warmTargetLanguage,
                        model: warmSelectedModel,
                        options: warmConfiguration.appleTranslationOptions,
                        activatesRealtimeSession: warmConfiguration.usesAppleFastCaptions
                    )
                    let fellBack = await translator.usesRealtimeFallback(source: warmSourceLanguage, target: warmTargetLanguage)
                    if !Task.isCancelled, currentStartConfiguration() == warmConfiguration {
                        isUsingAppleRealtimeFallback = fellBack
                    }
                }
            } catch {
                guard !Task.isCancelled,
                      translationSessionWarmupGeneration == warmGeneration,
                      pipelineLifecycle.acceptsSample(generation: warmGeneration),
                      currentStartConfiguration() == warmConfiguration
                else {
                    return
                }
                statusMessage = error.localizedDescription
            }

            if translationSessionWarmupGeneration == warmGeneration {
                translationSessionWarmupTask = nil
                translationSessionWarmupGeneration = nil
            }
        }
    }

    private func cancelTranslationSessionWarmup() {
        translationSessionWarmupTask?.cancel()
        translationSessionWarmupTask = nil
        translationSessionWarmupGeneration = nil
    }

    private func fetchModelAvailability(
        source: LanguageOption, target: LanguageOption, quality: AppleTranslationQuality
    ) async -> [String: ModelAvailability] {
        if let modelAvailabilityProvider { return await modelAvailabilityProvider(source, target) }
        return await ModelAvailabilityChecker.availability(source: source, target: target, quality: quality)
    }

    func refreshModelAvailability() {
        guard !isRestoringSelectedSettings else { return }
        if settingsBatchDepth > 0 {
            batchNeedsRefreshModelAvailability = true
            return
        }
#if DEBUG
        modelAvailabilityRefreshCountForTesting += 1
#endif
        if let request = modelAssetDownloadRequest,
           request.configuration != currentStartConfiguration() {
            cancelModelAssetDownload()
        }
        let sourceLanguage = sourceLanguage
        let targetLanguage = targetLanguage

        modelAvailabilityTask?.cancel()
        modelAvailabilityByModelID = Dictionary(
            uniqueKeysWithValues: IntelligenceModel.allCases.map {
                ($0.id, ModelAvailability.checking(for: $0))
            }
        )
        if let request = modelAssetDownloadRequest { markModelAssetsDownloading(request) }

        let quality = appleTranslationOptions.effectiveQuality
        modelAvailabilityTask = Task { @MainActor [weak self, sourceLanguage, targetLanguage] in
            let availabilityByModelID = await self?.fetchModelAvailability(
                source: sourceLanguage, target: targetLanguage, quality: quality
            ) ?? [:]
            guard !Task.isCancelled, let self,
                  sourceLanguage == self.sourceLanguage, targetLanguage == self.targetLanguage,
                  quality == self.appleTranslationOptions.effectiveQuality else { return }
            self.modelAvailabilityByModelID = availabilityByModelID
            if let request = self.modelAssetDownloadRequest { self.markModelAssetsDownloading(request) }
        }
    }

    private func restoreSelectedSettings() {
        isRestoringSelectedSettings = true
        defer { isRestoringSelectedSettings = false }

        let defaults = settingsDefaults
        if let size = defaults.object(forKey: SettingsKey.captionHistorySize) as? Int {
            captionHistorySize = CaptionHistorySize(rawValue: size) ?? .recent
        }
        storedHyMTTerminologyText = String((defaults.string(forKey: "hyMTTerminologyText") ?? "").prefix(4_000))
        if let sourceLanguageID = defaults.string(forKey: SettingsKey.sourceLanguageID),
           let language = LanguageOption.supported.first(where: { $0.id == sourceLanguageID }) {
            sourceLanguage = language
        }
        if let targetLanguageID = defaults.string(forKey: SettingsKey.targetLanguageID),
           let language = LanguageOption.supported.first(where: { $0.id == targetLanguageID }) {
            targetLanguage = language
        }
        if let modelID = defaults.string(forKey: SettingsKey.selectedModelID),
           let model = IntelligenceModel(rawValue: modelID) {
            selectedModel = model == .appleOnDevice ? .appleSystem : model
        }
        if let modelID = defaults.string(forKey: SettingsKey.openAITranscriptionModelID),
           let model = OpenAIRealtimeTranscriptionModel(rawValue: modelID) {
            openAITranscriptionModel = model == .gptRealtimeWhisper ? .gptLiveTranscribe : model
        }
        if let preferredID = defaults.string(forKey: SettingsKey.preferredOpenAITranscriptionModelID),
           let preferredModel = OpenAIRealtimeTranscriptionModel(rawValue: preferredID),
           preferredModel.isSelectable {
            preferredOpenAITranscriptionModel = preferredModel
        } else if openAITranscriptionModel.isSelectable {
            preferredOpenAITranscriptionModel = openAITranscriptionModel
        }
        openAIRealtimeOptions = OpenAIRealtimeSessionOptions(
            noiseReductionMode: defaults.string(forKey: SettingsKey.openAINoiseReductionMode)
                .flatMap(OpenAINoiseReductionMode.init(rawValue:)) ?? .auto,
            noiseReductionStrength: defaults.object(forKey: SettingsKey.openAINoiseReductionStrength) != nil
                ? defaults.double(forKey: SettingsKey.openAINoiseReductionStrength)
                : 1.0,
            transcriptionDelay: defaults.string(forKey: SettingsKey.openAITranscriptionDelay)
                .flatMap(OpenAITranscriptionDelay.init(rawValue:)) ?? .low,
            turnDetectionMode: defaults.string(forKey: SettingsKey.openAITurnDetectionMode)
                .flatMap(OpenAITurnDetectionMode.init(rawValue:)) ?? .semanticVAD,
            semanticVADEagerness: defaults.string(forKey: SettingsKey.openAISemanticVADEagerness)
                .flatMap(OpenAISemanticVADEagerness.init(rawValue:)) ?? .auto,
            prompt: defaults.string(forKey: SettingsKey.openAIPrompt) ?? "",
            keywords: defaults.stringArray(forKey: SettingsKey.openAIKeywords) ?? [],
            autoDetectLanguages: defaults.bool(forKey: SettingsKey.openAIAutoDetectLanguages),
            includeTranslationInputTranscript: defaults.object(forKey: SettingsKey.openAIIncludeTranslationInputTranscript) != nil
                ? defaults.bool(forKey: SettingsKey.openAIIncludeTranslationInputTranscript)
                : true
        )
        if defaults.string(forKey: SettingsKey.openAITranslationModelID) == "gpt-realtime-translate-only" {
            openAITranslationModel = .gptRealtimeTranslate
        } else if let modelID = defaults.string(forKey: SettingsKey.openAITranslationModelID),
                  let model = OpenAIRealtimeTranslationModel(rawValue: modelID) {
            openAITranslationModel = (model.isEnabled && !model.isSupportedLiveTranslationModel)
                ? .gptRealtimeTranslate
                : model
        }
        if let modelID = defaults.string(forKey: SettingsKey.geminiTranslationModelID),
           let model = GeminiTranslationModel.fromPersistedRawValue(modelID) {
            geminiTranslationModel = model
        }
        if let modelID = defaults.string(forKey: SettingsKey.preferredGeminiModelID),
           let model = GeminiTranslationModel.fromPersistedRawValue(modelID),
           model.isEnabled {
            preferredGeminiModel = model
        } else if geminiTranslationModel.isEnabled {
            preferredGeminiModel = geminiTranslationModel
        }
        geminiLiveVoiceName = defaults.string(forKey: SettingsKey.geminiLiveVoiceName) ?? ""
        if let modelID = defaults.string(forKey: SettingsKey.metaTranscriptionModelID),
           let model = MetaTranscriptionModel(rawValue: modelID) {
            metaTranscriptionModel = model
        }
        if defaults.object(forKey: SettingsKey.metaSpeakerLabelsEnabled) != nil {
            isMetaSpeakerLabelsEnabled = defaults.bool(forKey: SettingsKey.metaSpeakerLabelsEnabled)
        }
        if defaults.object(forKey: SettingsKey.appleVoiceOutputEnabled) != nil {
            appleVoiceOutputEnabled = defaults.bool(forKey: SettingsKey.appleVoiceOutputEnabled)
        }
        if defaults.object(forKey: SettingsKey.providerVoiceOutputEnabled) != nil {
            providerVoiceOutputEnabled = defaults.bool(forKey: SettingsKey.providerVoiceOutputEnabled)
        } else if defaults.object(forKey: SettingsKey.isDubbingEnabled) != nil {
            providerVoiceOutputEnabled = defaults.bool(forKey: SettingsKey.isDubbingEnabled)
        }
        if let modelID = defaults.string(forKey: SettingsKey.speechSynthesisModelID),
           let model = SpeechSynthesisModel(rawValue: modelID) {
            speechSynthesisModel = model
        }
        if defaults.object(forKey: SettingsKey.translatedVoiceVolume) != nil {
            translatedVoiceVolume = Self.clampedVolume(defaults.double(forKey: SettingsKey.translatedVoiceVolume))
        }
        appleTranslationQuality = defaults.string(forKey: SettingsKey.appleTranslationQuality)
            .flatMap(AppleTranslationQuality.init(rawValue:)) ?? .realtime
        appleFastCaptionsEnabled = defaults.bool(forKey: SettingsKey.appleFastCaptionsEnabled)
        appleProtectedTermsText = String((defaults.string(forKey: SettingsKey.appleProtectedTermsText) ?? "").prefix(8_000))
        isJevSelectionEnabled = defaults.bool(forKey: SettingsKey.isJevSelectionEnabled)
        if defaults.object(forKey: SettingsKey.isTranscriptLintEnabled) != nil {
            isTranscriptLintEnabled = defaults.bool(forKey: SettingsKey.isTranscriptLintEnabled)
        }
        if defaults.object(forKey: SettingsKey.isTranscriptPersistenceEnabled) != nil {
            isTranscriptPersistenceEnabled = defaults.bool(forKey: SettingsKey.isTranscriptPersistenceEnabled)
        }
        if let modeID = defaults.string(forKey: SettingsKey.floatingCaptionDisplayMode),
           let mode = FloatingCaptionDisplayMode(rawValue: modeID) {
            if isTranscribeOnlyMode {
                floatingCaptionDisplayModeBeforeTranscribeOnly = mode
                floatingCaptionDisplayMode = .original
            } else {
                floatingCaptionDisplayMode = mode
            }
        }
        if let sizeID = defaults.string(forKey: SettingsKey.floatingCaptionTextSize),
           let size = FloatingCaptionTextSize(rawValue: sizeID) {
            floatingCaptionTextSize = size
        }
        if let lineCountID = defaults.string(forKey: SettingsKey.floatingCaptionLineCount),
           let rawValue = Int(lineCountID),
           let lineCount = FloatingCaptionLineCount(rawValue: rawValue) {
            floatingCaptionLineCount = lineCount
        }
        if defaults.object(forKey: SettingsKey.keepsFloatingCaptionAboveOtherWindows) != nil {
            keepsFloatingCaptionAboveOtherWindows = defaults.bool(forKey: SettingsKey.keepsFloatingCaptionAboveOtherWindows)
        }
        if defaults.object(forKey: SettingsKey.alwaysShowFloatingCaptionControls) != nil {
            alwaysShowFloatingCaptionControls = defaults.bool(forKey: SettingsKey.alwaysShowFloatingCaptionControls)
        }
        if let stabilityID = defaults.string(forKey: SettingsKey.floatingCaptionStability),
           let stability = FloatingCaptionStability(rawValue: stabilityID) {
            floatingCaptionStability = stability
        }
        if let alignmentID = defaults.string(forKey: SettingsKey.floatingCaptionTextAlignment),
           let alignment = FloatingCaptionTextAlignment(rawValue: alignmentID) {
            floatingCaptionTextAlignment = alignment
        }
        if let data = defaults.data(forKey: SettingsKey.floatingCaptionStyle),
           let style = try? JSONDecoder().decode(FloatingCaptionStyle.self, from: data) {
            floatingCaptionStyle = style
        }
        if defaults.object(forKey: SettingsKey.floatingCaptionCustomPointSize) != nil {
            floatingCaptionCustomPointSize = CGFloat(defaults.double(forKey: SettingsKey.floatingCaptionCustomPointSize))
        }
        if let textColorHex = defaults.string(forKey: SettingsKey.floatingCaptionTextColorHex) {
            floatingCaptionTextColorHex = FloatingCaptionAppearance.normalizedHex(
                textColorHex,
                fallback: FloatingCaptionAppearance.defaultTextColorHex
            )
        }
        if let backgroundColorHex = defaults.string(forKey: SettingsKey.floatingCaptionBackgroundColorHex) {
            floatingCaptionBackgroundColorHex = FloatingCaptionAppearance.normalizedHex(
                backgroundColorHex,
                fallback: FloatingCaptionAppearance.defaultBackgroundColorHex
            )
        }
        if defaults.object(forKey: SettingsKey.floatingCaptionBackgroundOpacity) != nil {
            floatingCaptionBackgroundOpacity = FloatingCaptionAppearance.clampedOpacity(
                defaults.double(forKey: SettingsKey.floatingCaptionBackgroundOpacity)
            )
        }
        if defaults.object(forKey: SettingsKey.paragraphBreakSilenceInterval) != nil {
            paragraphBreakSilenceInterval = min(
                max(defaults.double(forKey: SettingsKey.paragraphBreakSilenceInterval), 1),
                15
            )
        }
        if let contentModeID = defaults.string(forKey: SettingsKey.savedTranscriptContentMode),
           let contentMode = SavedTranscriptContentMode(rawValue: contentModeID) {
            savedTranscriptContentMode = contentMode
        }
        if let durationModeID = defaults.string(forKey: SettingsKey.sessionDurationMode),
           let durationMode = SessionDurationMode(rawValue: durationModeID) {
            sessionDurationMode = durationMode
        }
        if let audioInputSourceID = defaults.string(forKey: SettingsKey.audioInputSource),
           let source = AudioInputSource(rawValue: audioInputSourceID) {
            audioInputSource = source
        }
        isSystemWideAudioTapEnabled = defaults.bool(forKey: SettingsKey.systemWideAudioTapEnabled)
        if let deviceID = defaults.string(forKey: SettingsKey.selectedMicrophoneInputDeviceID) {
            selectedMicrophoneInputDeviceID = deviceID
        }
        isAppleSourceAutoDetectionEnabled = isAppleSourceAutoDetectionAvailable
            && defaults.bool(forKey: SettingsKey.isAppleSourceAutoDetectionEnabled)
        refreshMicrophoneInputDevices()
        if let deviceID = defaults.string(forKey: SettingsKey.speechOutputDeviceID) {
            speechOutputDeviceName = defaults.string(forKey: SettingsKey.speechOutputDeviceName) ?? ""
            speechOutputDeviceID = deviceID
        }
        azureSpeechEndpoint = defaults.string(forKey: "azureSpeechEndpoint") ?? ""
        azureTranscriptionModel = defaults.string(forKey: "azureTranscriptionModel").flatMap(AzureTranscriptionModel.init(rawValue:)) ?? .transcribe2
        maiStreamingEndpoint = defaults.string(forKey: "maiStreamingEndpoint") ?? ""
        maiStreamingDeployment = defaults.string(forKey: "maiStreamingDeployment") ?? ""
        maiVoiceName = defaults.string(forKey: "maiVoiceName") ?? ""
        let restoredHyMTMode = defaults.bool(forKey: "hyMTEnabled")
        if let rawHyMTModelID = defaults.string(forKey: SettingsKey.hyMTModelID),
           let model = HyMTLocalModel(rawValue: rawHyMTModelID) {
            storedHyMTModel = model
        } else {
            storedHyMTModel = .hyMT2_1_8B
        }
        let restoredCohereMode = defaults.bool(forKey: SettingsKey.cohereEnabled)
        cohereTranscribeModel = defaults.string(forKey: SettingsKey.cohereTranscribeModel)
            .flatMap(CohereTranscribeModel.init(rawValue:)) ?? .transcribe2Nano
        cohereTranscriptMode = defaults.string(forKey: SettingsKey.cohereTranscriptMode)
            .flatMap(CohereTranscriptMode.init(rawValue:)) ?? .clean
        storedCoherePreviewTranslationEnabled = defaults.bool(forKey: SettingsKey.coherePreviewTranslationEnabled)
        storedCohereCaptionPacing = defaults.string(forKey: SettingsKey.cohereCaptionPacing)
            .flatMap(CohereCaptionPacing.init(rawValue:)) ?? .modelDefault
        if let languageID = defaults.string(forKey: SettingsKey.cohereSourceLanguageID) {
            storedCohereSourceLanguage = CohereLanguage.languageOptions.first { $0.id == languageID }
        }
        isCohereSourceAutoDetectionEnabled = defaults.bool(forKey: SettingsKey.cohereSourceAutoDetectionEnabled)
        let restoredAzureMode = defaults.bool(forKey: "azureMAIEnabled")
        let rawOpenAITranscriptionModel = defaults.string(forKey: SettingsKey.openAITranscriptionModelID)
            .flatMap(OpenAIRealtimeTranscriptionModel.init(rawValue:))
        let migratedOpenAITranscriptionModel: OpenAIRealtimeTranscriptionModel =
            rawOpenAITranscriptionModel == .gptRealtimeWhisper
                ? .gptLiveTranscribe
                : (rawOpenAITranscriptionModel ?? .off)
        let restoredGPTTranscriptionMode = migratedOpenAITranscriptionModel.isSelectable
        let restoredGeminiTranscriptionMode = geminiTranslationModel.isTranscription
        let restoredMetaTranscriptionMode = metaTranscriptionModel.isEnabled
        let restoredNariModel = defaults.string(forKey: SettingsKey.nariTranscriptionModelID)
            .flatMap(NariTranscriptionModel.init(rawValue:)) ?? .off
        isNariSourceAutoDetectionEnabled = defaults.bool(forKey: SettingsKey.nariSourceAutoDetectionEnabled)
        let restoredGrokModel = defaults.string(forKey: SettingsKey.grokTranscriptionModelID)
            .flatMap(GrokTranscriptionModel.init(rawValue:)) ?? .off
        isGrokSourceAutoDetectionEnabled = defaults.object(forKey: SettingsKey.grokSourceAutoDetectionEnabled) as? Bool ?? true
        let restoredSonioxModel = defaults.string(forKey: SettingsKey.sonioxTranslationModelID)
            .flatMap(SonioxTranslationModel.init(rawValue:)) ?? .off
        isSonioxSourceAutoDetectionEnabled = defaults.object(forKey: SettingsKey.sonioxSourceAutoDetectionEnabled) as? Bool ?? true
        let restoredMistralModel = defaults.string(forKey: SettingsKey.mistralTranscriptionModelID)
            .flatMap(MistralTranscriptionModel.init(rawValue:)) ?? .off
        isMistralSourceAutoDetectionEnabled = defaults.object(forKey: SettingsKey.mistralSourceAutoDetectionEnabled) as? Bool ?? true
        qwenWorkspaceID = defaults.string(forKey: "qwenWorkspaceID") ?? ""
        qwenTTSVoiceName = defaults.string(forKey: SettingsKey.qwenTTSVoiceName) ?? SpeechSynthesisModel.defaultQwenTTSVoiceID
        qwenVoiceOutputEnabled = defaults.bool(forKey: "qwenVoiceOutputEnabled")
        let restoredQwenModel = defaults.string(forKey: "qwenTranslationModelID")
            .flatMap(QwenTranslationModel.init(rawValue:)) ?? .off
        let restoredPreferredQwenModel = defaults.string(forKey: "preferredQwenTranslationModelID")
            .flatMap(QwenTranslationModel.init(rawValue:))
        if let restoredPreferredQwenModel, restoredPreferredQwenModel.isEnabled {
            preferredQwenModel = restoredPreferredQwenModel
        } else if restoredQwenModel.isEnabled {
            preferredQwenModel = restoredQwenModel
        }
        if restoredHyMTMode {
            isUsingHyMT = true
        } else if restoredCohereMode {
            isUsingCohere = true
            if selectedModel == .appleSpeechOnly { prepareTranscribeOnlyPresentation() }
        } else if restoredQwenModel.isEnabled {
            qwenTranslationModel = restoredQwenModel
        } else if restoredSonioxModel.isEnabled {
            sonioxTranslationModel = restoredSonioxModel
            if selectedModel == .appleSpeechOnly { prepareTranscribeOnlyPresentation() }
        } else if restoredMistralModel.isEnabled {
            mistralTranscriptionModel = restoredMistralModel
            if selectedModel == .appleSpeechOnly { prepareTranscribeOnlyPresentation() }
        } else if restoredGrokModel.isEnabled {
            grokTranscriptionModel = restoredGrokModel
            if selectedModel == .appleSpeechOnly { prepareTranscribeOnlyPresentation() }
        } else if restoredNariModel.isEnabled {
            nariTranscriptionModel = restoredNariModel
            if selectedModel == .appleSpeechOnly { prepareTranscribeOnlyPresentation() }
        } else if restoredAzureMode {
            isUsingAzureMAI = true
        } else if restoredGPTTranscriptionMode {
            if floatingCaptionDisplayModeBeforeTranscribeOnly == nil {
                floatingCaptionDisplayModeBeforeTranscribeOnly = floatingCaptionDisplayMode
            }
            selectedModel = .appleSpeechOnly
            openAITranslationModel = .off
            geminiTranslationModel = .off
            metaTranscriptionModel = .off
            openAITranscriptionModel = migratedOpenAITranscriptionModel
            preferredOpenAITranscriptionModel = migratedOpenAITranscriptionModel
            floatingCaptionDisplayMode = .original
            isDubbingEnabled = false
        } else if restoredGeminiTranscriptionMode {
            if floatingCaptionDisplayModeBeforeTranscribeOnly == nil {
                floatingCaptionDisplayModeBeforeTranscribeOnly = floatingCaptionDisplayMode
            }
            selectedModel = .appleSystem
            openAITranscriptionModel = .off
            openAITranslationModel = .off
            metaTranscriptionModel = .off
            floatingCaptionDisplayMode = .original
            isDubbingEnabled = false
        } else if restoredMetaTranscriptionMode {
            selectedModel = .appleSystem
            openAITranscriptionModel = .off
            openAITranslationModel = .off
            geminiTranslationModel = .off
        } else if openAITranslationModel.isEnabled {
            openAITranscriptionModel = .off
        }
        if isUsingOpenAIRealtime {
            preferredOpenAIOutputMode = liveOutputMode
        } else {
            preferredOpenAIOutputMode = defaults.string(forKey: SettingsKey.preferredOpenAIOutputMode)
                .flatMap(LiveOutputMode.init(rawValue:))
                ?? (restoredGPTTranscriptionMode ? .transcription : .translation)
        }
        if isUsingQwenTranslation {
            applyVoiceOutputDefault(qwenVoiceOutputEnabled)
        } else if ((restoredNariModel.isEnabled || restoredGrokModel.isEnabled || restoredMistralModel.isEnabled || restoredSonioxModel.isEnabled || restoredCohereMode) && isTranscribeOnlyMode) || restoredGPTTranscriptionMode || restoredGeminiTranscriptionMode {
            applyVoiceOutputDefault(false)
        } else {
            applyRestoredVoiceOutputPreference()
        }
    }

    private func persistSingleSetting(_ write: (UserDefaults) -> Void) {
        guard !isRestoringSelectedSettings, !screenshotDemoEnabled else { return }
        write(settingsDefaults)
    }

    func persistSelectedSettingsCoalesced() {
        guard !isRestoringSelectedSettings, !screenshotDemoEnabled else { return }
        pendingCoalescedSettingsPersistTask?.cancel()
        pendingCoalescedSettingsPersistTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let self else { return }
            self.pendingCoalescedSettingsPersistTask = nil
            self.persistSelectedSettings()
        }
    }

    func flushPendingSettingsPersist() {
        guard pendingCoalescedSettingsPersistTask != nil else { return }
        pendingCoalescedSettingsPersistTask?.cancel()
        pendingCoalescedSettingsPersistTask = nil
        persistSelectedSettings()
    }

    private func persistSelectedSettings() {
        guard !isRestoringSelectedSettings else { return }
        pendingCoalescedSettingsPersistTask?.cancel()
        pendingCoalescedSettingsPersistTask = nil
        if settingsBatchDepth > 0 {
            batchNeedsPersistSettings = true
            return
        }
#if DEBUG
        settingsPersistCountForTesting += 1
#endif

        if let request = modelAssetDownloadRequest,
           request.configuration != currentStartConfiguration() {
            cancelModelAssetDownload()
            refreshModelAvailability()
        }

        // 데모에서 시험한 설정은 사용자가 쓰던 기본값에 반영하지 않는다.
        guard !screenshotDemoEnabled else { return }
        let defaults = settingsDefaults
        defaults.set(standardSourceLanguage.id, forKey: SettingsKey.sourceLanguageID)
        defaults.set(targetLanguage.id, forKey: SettingsKey.targetLanguageID)
        defaults.set(selectedModel.id, forKey: SettingsKey.selectedModelID)
        defaults.set(openAITranscriptionModel.id, forKey: SettingsKey.openAITranscriptionModelID)
        defaults.set(openAITranslationModel.id, forKey: SettingsKey.openAITranslationModelID)
        defaults.set(preferredOpenAITranscriptionModel.id, forKey: SettingsKey.preferredOpenAITranscriptionModelID)
        defaults.set(openAIRealtimeOptions.noiseReductionMode.rawValue, forKey: SettingsKey.openAINoiseReductionMode)
        defaults.set(openAIRealtimeOptions.clampedNoiseReductionStrength, forKey: SettingsKey.openAINoiseReductionStrength)
        defaults.set(openAIRealtimeOptions.transcriptionDelay.rawValue, forKey: SettingsKey.openAITranscriptionDelay)
        defaults.set(openAIRealtimeOptions.turnDetectionMode.rawValue, forKey: SettingsKey.openAITurnDetectionMode)
        defaults.set(openAIRealtimeOptions.semanticVADEagerness.rawValue, forKey: SettingsKey.openAISemanticVADEagerness)
        defaults.set(openAIRealtimeOptions.normalizedPrompt, forKey: SettingsKey.openAIPrompt)
        defaults.set(openAIRealtimeOptions.normalizedKeywords, forKey: SettingsKey.openAIKeywords)
        defaults.set(openAIRealtimeOptions.autoDetectLanguages, forKey: SettingsKey.openAIAutoDetectLanguages)
        defaults.set(openAIRealtimeOptions.includeTranslationInputTranscript, forKey: SettingsKey.openAIIncludeTranslationInputTranscript)
        defaults.set(geminiTranslationModel.id, forKey: SettingsKey.geminiTranslationModelID)
        defaults.set(preferredOpenAIOutputMode.rawValue, forKey: SettingsKey.preferredOpenAIOutputMode)
        defaults.set(preferredGeminiModel.id, forKey: SettingsKey.preferredGeminiModelID)
        defaults.set(geminiLiveVoiceName, forKey: SettingsKey.geminiLiveVoiceName)
        defaults.set(isUsingHyMT, forKey: "hyMTEnabled")
        defaults.set(storedHyMTModel.rawValue, forKey: SettingsKey.hyMTModelID)
        defaults.set(hyMTTerminologyText, forKey: "hyMTTerminologyText")
        defaults.set(isUsingCohere, forKey: SettingsKey.cohereEnabled)
        defaults.set(cohereTranscribeModel.rawValue, forKey: SettingsKey.cohereTranscribeModel)
        defaults.set(cohereTranscriptMode.rawValue, forKey: SettingsKey.cohereTranscriptMode)
        defaults.set(cohereCaptionPacing.rawValue, forKey: SettingsKey.cohereCaptionPacing)
        defaults.set(coherePreviewTranslationEnabled, forKey: SettingsKey.coherePreviewTranslationEnabled)
        defaults.set(storedCohereSourceLanguage?.id, forKey: SettingsKey.cohereSourceLanguageID)
        defaults.set(isCohereSourceAutoDetectionEnabled, forKey: SettingsKey.cohereSourceAutoDetectionEnabled)
        defaults.set(isUsingAzureMAI, forKey: "azureMAIEnabled")
        defaults.set(azureSpeechEndpoint, forKey: "azureSpeechEndpoint")
        defaults.set(azureTranscriptionModel.rawValue, forKey: "azureTranscriptionModel")
        defaults.set(maiStreamingEndpoint, forKey: "maiStreamingEndpoint")
        defaults.set(maiStreamingDeployment, forKey: "maiStreamingDeployment")
        defaults.set(maiVoiceName, forKey: "maiVoiceName")
        defaults.set(metaTranscriptionModel.id, forKey: SettingsKey.metaTranscriptionModelID)
        defaults.set(qwenTranslationModel.rawValue, forKey: "qwenTranslationModelID")
        defaults.set((qwenTranslationModel.isEnabled ? qwenTranslationModel : preferredQwenModel).rawValue,
                     forKey: "preferredQwenTranslationModelID")
        defaults.set(qwenWorkspaceID, forKey: "qwenWorkspaceID")
        defaults.set(qwenTTSVoiceName, forKey: SettingsKey.qwenTTSVoiceName)
        defaults.set(qwenVoiceOutputEnabled, forKey: "qwenVoiceOutputEnabled")
        defaults.set(grokTranscriptionModel.rawValue, forKey: SettingsKey.grokTranscriptionModelID)
        defaults.set(isGrokSourceAutoDetectionEnabled, forKey: SettingsKey.grokSourceAutoDetectionEnabled)
        defaults.set(sonioxTranslationModel.rawValue, forKey: SettingsKey.sonioxTranslationModelID)
        defaults.set(isSonioxSourceAutoDetectionEnabled, forKey: SettingsKey.sonioxSourceAutoDetectionEnabled)
        defaults.set(mistralTranscriptionModel.rawValue, forKey: SettingsKey.mistralTranscriptionModelID)
        defaults.set(isMistralSourceAutoDetectionEnabled, forKey: SettingsKey.mistralSourceAutoDetectionEnabled)
        defaults.set(nariTranscriptionModel.rawValue, forKey: SettingsKey.nariTranscriptionModelID)
        defaults.set(isNariSourceAutoDetectionEnabled, forKey: SettingsKey.nariSourceAutoDetectionEnabled)
        defaults.set(isMetaSpeakerLabelsEnabled, forKey: SettingsKey.metaSpeakerLabelsEnabled)
        defaults.set(isDubbingEnabled, forKey: SettingsKey.isDubbingEnabled)
        defaults.set(appleVoiceOutputEnabled, forKey: SettingsKey.appleVoiceOutputEnabled)
        defaults.set(providerVoiceOutputEnabled, forKey: SettingsKey.providerVoiceOutputEnabled)
        defaults.set(speechSynthesisModel.rawValue, forKey: SettingsKey.speechSynthesisModelID)
        defaults.set(translatedVoiceVolume, forKey: SettingsKey.translatedVoiceVolume)
        defaults.set(appleTranslationQuality.rawValue, forKey: SettingsKey.appleTranslationQuality)
        defaults.set(appleFastCaptionsEnabled, forKey: SettingsKey.appleFastCaptionsEnabled)
        defaults.set(appleProtectedTermsText, forKey: SettingsKey.appleProtectedTermsText)
        defaults.set(isJevSelectionEnabled, forKey: SettingsKey.isJevSelectionEnabled)
        defaults.set(isTranscriptLintEnabled, forKey: SettingsKey.isTranscriptLintEnabled)
        defaults.set(isTranscriptPersistenceEnabled, forKey: SettingsKey.isTranscriptPersistenceEnabled)
        defaults.set(
            (floatingCaptionDisplayModeBeforeTranscribeOnly ?? floatingCaptionDisplayMode).id,
            forKey: SettingsKey.floatingCaptionDisplayMode
        )
        defaults.set(floatingCaptionTextSize.id, forKey: SettingsKey.floatingCaptionTextSize)
        defaults.set(floatingCaptionLineCount.id, forKey: SettingsKey.floatingCaptionLineCount)
        defaults.set(keepsFloatingCaptionAboveOtherWindows, forKey: SettingsKey.keepsFloatingCaptionAboveOtherWindows)
        defaults.set(alwaysShowFloatingCaptionControls, forKey: SettingsKey.alwaysShowFloatingCaptionControls)
        defaults.set(floatingCaptionStability.id, forKey: SettingsKey.floatingCaptionStability)
        defaults.set(floatingCaptionTextAlignment.id, forKey: SettingsKey.floatingCaptionTextAlignment)
        if let data = try? JSONEncoder().encode(floatingCaptionStyle) {
            defaults.set(data, forKey: SettingsKey.floatingCaptionStyle)
        }
        defaults.set(Double(floatingCaptionCustomPointSize), forKey: SettingsKey.floatingCaptionCustomPointSize)
        defaults.set(floatingCaptionTextColorHex, forKey: SettingsKey.floatingCaptionTextColorHex)
        defaults.set(floatingCaptionBackgroundColorHex, forKey: SettingsKey.floatingCaptionBackgroundColorHex)
        defaults.set(floatingCaptionBackgroundOpacity, forKey: SettingsKey.floatingCaptionBackgroundOpacity)
        defaults.set(paragraphBreakSilenceInterval, forKey: SettingsKey.paragraphBreakSilenceInterval)
        defaults.set(savedTranscriptContentMode.id, forKey: SettingsKey.savedTranscriptContentMode)
        defaults.set(sessionDurationMode.id, forKey: SettingsKey.sessionDurationMode)
        defaults.set(audioInputSource.id, forKey: SettingsKey.audioInputSource)
        defaults.set(isSystemWideAudioTapEnabled, forKey: SettingsKey.systemWideAudioTapEnabled)
        defaults.set(selectedMicrophoneInputDeviceID, forKey: SettingsKey.selectedMicrophoneInputDeviceID)
        defaults.set(speechOutputDeviceID, forKey: SettingsKey.speechOutputDeviceID)
        defaults.set(speechOutputDeviceName, forKey: SettingsKey.speechOutputDeviceName)
        defaults.set(isAppleSourceAutoDetectionEnabled, forKey: SettingsKey.isAppleSourceAutoDetectionEnabled)
    }

    private func stopCapture() async {
#if DEBUG
        if isUsingHyMT, let hyMTCaptureStopForTesting {
            await hyMTCaptureStopForTesting()
            return
        }
#endif
        await systemAudioCapture.stop()
        await microphoneAudioCapture.stop()
    }

    func floatingCaptionText(from text: String?, usesPrimaryFont: Bool = true) -> String {
        guard let text else { return "" }
        let started = PipelineDiagnostics.isEnabled ? ProcessInfo.processInfo.systemUptime : 0
        let pointSize = usesPrimaryFont ? floatingCaptionPrimaryPointSize : floatingCaptionSecondaryPointSize
        let result = floatingCaptionLayoutCache.text(
            text,
            maxLines: floatingCaptionEffectiveLineCount,
            availableWidth: floatingCaptionMeasuredTextWidth,
            font: floatingCaptionStyle.nativeFont(size: pointSize, primary: usesPrimaryFont),
            fallbackWidthUnits: floatingCaptionMeasuredTextWidth > 0
                ? 0 : floatingCaptionLineWidthUnits(usesPrimaryFont: usesPrimaryFont)
        )
        if PipelineDiagnostics.isEnabled {
            PipelineDiagnostics.record("floating.layout", values: [
                "elapsed_ms": (ProcessInfo.processInfo.systemUptime - started) * 1_000,
                "reused": floatingCaptionLayoutCache.didReuseLastResult ? 1 : 0,
                "characters": Double(text.count)
            ])
        }
        return result
    }

    func floatingCaptionLineWidthUnits(usesPrimaryFont: Bool) -> Double {
        let textSize = floatingCaptionTextSize
        let pointSize = usesPrimaryFont ? floatingCaptionPrimaryPointSize : floatingCaptionSecondaryPointSize
        let measuredUnits = FloatingCaptionTextSize.lineWidthUnits(
            forAvailableWidth: floatingCaptionMeasuredTextWidth,
            pointSize: pointSize * floatingCaptionStyle.fontFamily.widthScale
        )
        guard measuredUnits > 0 else {
            let fallback = textSize.floatingLineWidthUnits
            return usesPrimaryFont
                ? fallback
                : fallback * Double(floatingCaptionPrimaryPointSize / floatingCaptionSecondaryPointSize)
        }
        return measuredUnits
    }

    private var floatingSourceUsesPrimaryFont: Bool {
        floatingCaptionDisplayMode != .originalAndTranslation
    }

    private func ensureTranscriptDirectoryExists() throws {
        try FileManager.default.createDirectory(at: transcriptsDirectoryURL, withIntermediateDirectories: true)
    }

    private func transcriptFileURLs() throws -> [URL] {
        try ensureTranscriptDirectoryExists()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey]
        let urls = try FileManager.default.contentsOfDirectory(
            at: transcriptsDirectoryURL, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]
        )
        return try urls.filter { url in
            guard url.pathExtension == "txt" else { return false }
            let values = try url.resourceValues(forKeys: keys)
            return values.isRegularFile == true && values.isSymbolicLink == false
        }
    }

    private func loadSavedTranscripts() {
        transcriptAutosaveQueue.sync {}
        do {
            let fileURLs = try transcriptFileURLs()
            let (transcripts, nextCache) = Self.readSavedTranscriptFiles(
                fileURLs: fileURLs,
                existingCache: cachedTranscriptPreviews
            )
            cachedTranscriptPreviews = nextCache
            savedTranscripts = Self.groupedSavedTranscripts(from: transcripts).sorted { $0.updatedAt > $1.updatedAt }
        } catch {
            transcriptLibraryError = error.localizedDescription
        }
    }

    func refreshSavedTranscriptsAsync() async {
        savedTranscriptLoadGeneration &+= 1
        let generation = savedTranscriptLoadGeneration
        let directory = transcriptsDirectoryURL
        let existingCache = cachedTranscriptPreviews
        let autosaveQueue = transcriptAutosaveQueue
        let result = await Task.detached(priority: .userInitiated) { () -> Result<([SavedTranscript], [String: (date: Date, size: Int64, preview: String)]), Error> in
            autosaveQueue.sync {}
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey, .fileSizeKey]
                let urls = try FileManager.default.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: Array(keys),
                    options: [.skipsHiddenFiles]
                )
                let filtered = try urls.filter { url in
                    guard url.pathExtension == "txt" else { return false }
                    let values = try url.resourceValues(forKeys: keys)
                    return values.isRegularFile == true && values.isSymbolicLink == false
                }
                let (files, nextCache) = Self.readSavedTranscriptFiles(fileURLs: filtered, existingCache: existingCache)
                let grouped = Self.groupedSavedTranscripts(from: files).sorted { $0.updatedAt > $1.updatedAt }
                return .success((grouped, nextCache))
            } catch {
                return .failure(error)
            }
        }.value
        guard savedTranscriptLoadGeneration == generation else { return }
        switch result {
        case let .success((grouped, nextCache)):
            cachedTranscriptPreviews = nextCache
            savedTranscripts = grouped
        case let .failure(error):
            transcriptLibraryError = error.localizedDescription
        }
    }

    nonisolated private static func readSavedTranscriptFiles(
        fileURLs: [URL],
        existingCache: [String: (date: Date, size: Int64, preview: String)]
    ) -> ([SavedTranscriptFile], [String: (date: Date, size: Int64, preview: String)]) {
        var nextCache: [String: (date: Date, size: Int64, preview: String)] = [:]
        let files: [SavedTranscriptFile] = fileURLs.map { fileURL in
            let name = fileURL.lastPathComponent
            let values = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let updatedAt = values?.contentModificationDate ?? Date.distantPast
            let fileSize = Int64(values?.fileSize ?? -1)
            let preview: String
            if let cached = existingCache[name], cached.date == updatedAt, cached.size == fileSize {
                preview = cached.preview
            } else {
                preview = transcriptPreview(fileURL: fileURL)
            }
            nextCache[name] = (date: updatedAt, size: fileSize, preview: preview)
            return SavedTranscriptFile(
                fileName: name,
                previewText: preview,
                updatedAt: updatedAt
            )
        }
        return (files, nextCache)
    }

    nonisolated private static func transcriptPreview(fileURL: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return "" }
        defer { try? handle.close() }

        let data = (try? handle.read(upToCount: 4_096)) ?? Data()
        return String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func readTranscriptFile(_ name: String) throws -> (text: String, digest: SHA256.Digest) {
        let bytes = try Data(contentsOf: transcriptURL(fileName: name))
        guard let text = String(data: bytes, encoding: .utf8) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        return (text.trimmingCharacters(in: .whitespacesAndNewlines), SHA256.hash(data: bytes))
    }

    private func unchangedTranscriptBytes(_ name: String) throws -> Data {
        let bytes = try Data(contentsOf: transcriptURL(fileName: name))
        guard openedTranscriptDigests[name] == SHA256.hash(data: bytes) else {
            let message = AppText.localized(
                english: "This file changed after you opened it. Copy your edits, then reselect the record to load the latest version.",
                korean: "기록을 연 뒤 파일이 변경되었습니다. 편집 내용을 복사한 다음 기록을 다시 선택해 최신 내용을 불러오세요.",
                japanese: "開いた後にファイルが変更されました。編集内容をコピーしてから、記録を選び直して最新版を読み込んでください。",
                chineseSimplified: "文件在打开后已更改。请复制编辑内容，然后重新选择记录以加载最新版本。"
            )
            throw CocoaError(.fileWriteFileExists, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return bytes
    }

    nonisolated private static func groupedSavedTranscripts(from files: [SavedTranscriptFile]) -> [SavedTranscript] {
        var standaloneTranscripts: [SavedTranscript] = []
        var partialTranscripts: [String: PartialSavedTranscript] = [:]

        for file in files {
            if let variant = transcriptVariantInfo(file.fileName) {
                var partial = partialTranscripts[variant.baseFileName] ?? PartialSavedTranscript()
                switch variant.part {
                case .original:
                    partial.original = file
                case .translation:
                    partial.translation = file
                }
                partialTranscripts[variant.baseFileName] = partial
            } else {
                standaloneTranscripts.append(
                    SavedTranscript(
                        fileName: file.fileName,
                        sourceText: file.previewText,
                        updatedAt: file.updatedAt
                    )
                )
            }
        }

        for (baseFileName, partial) in partialTranscripts {
            if let original = partial.original, let translation = partial.translation {
                standaloneTranscripts.append(
                    SavedTranscript(
                        id: baseFileName,
                        sourceFileName: original.fileName,
                        translationFileName: translation.fileName,
                        sourceText: original.previewText,
                        translatedText: translation.previewText,
                        updatedAt: max(original.updatedAt, translation.updatedAt)
                    )
                )
            } else if let original = partial.original {
                standaloneTranscripts.append(
                    SavedTranscript(
                        fileName: original.fileName,
                        sourceText: original.previewText,
                        updatedAt: original.updatedAt
                    )
                )
            } else if let translation = partial.translation {
                standaloneTranscripts.append(
                    SavedTranscript(
                        fileName: translation.fileName,
                        sourceText: translation.previewText,
                        updatedAt: translation.updatedAt
                    )
                )
            }
        }

        return standaloneTranscripts
    }

    private func stageTranscriptForSave(_ sourceText: String, translatedText: String? = nil) {
        guard isTranscriptPersistenceEnabled else { return }

        // 전체 이력 조합은 체크포인트에서만 수행해 매 부분 결과의 비용을 제한한다.
        let sourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return }

        activeAutosaveSourceText = sourceText
        if let translatedText {
            let translatedText = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !translatedText.isEmpty, translatedText != AppText.translating {
                activeAutosaveTranslatedText = translatedText
            }
        }
        scheduleTranscriptCheckpointIfNeeded()
    }

    private func scheduleTranscriptCheckpointIfNeeded() {
        guard isTranscriptPersistenceEnabled, isRunning, transcriptCheckpointTask == nil else { return }

        let intervalMilliseconds = max(Int(transcriptCheckpointInterval * 1_000), 1)
        transcriptCheckpointTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.isRunning {
                try? await Task.sleep(for: .milliseconds(intervalMilliseconds))
                guard !Task.isCancelled, self.isRunning else { break }
                if !self.isPaused {
                    _ = self.checkpointPendingTranscriptSave()
                }
            }
        }
    }

    @discardableResult
    private func checkpointPendingTranscriptSave(synchronously: Bool = false) -> Bool {
        guard isTranscriptPersistenceEnabled else { return false }
        return persistPendingTranscriptSave(
            clearsStagedText: false,
            reloadsLibrary: false,
            synchronously: synchronously
        )
    }

    @discardableResult
    private func flushPendingTranscriptSave() -> Bool {
        guard isTranscriptPersistenceEnabled else { return false }
        return persistPendingTranscriptSave(clearsStagedText: true, reloadsLibrary: true, synchronously: true)
    }

    @discardableResult
    private func persistPendingTranscriptSave(
        clearsStagedText: Bool,
        reloadsLibrary: Bool,
        synchronously: Bool = false
    ) -> Bool {
        guard isTranscriptPersistenceEnabled else { return false }

        let savesFromCaptionLines = hasGeminiLiveCaptionStream || (usesAppleCaptionRollover && lines.count > 1)
        let currentSourceText = savesFromCaptionLines
            ? savedSourceTranscriptFromLines
            : visibleTranscript().trimmingCharacters(in: .whitespacesAndNewlines)
        if !currentSourceText.isEmpty || hasGeminiLiveCaptionStream {
            activeAutosaveSourceText = currentSourceText
        }
        if savesFromCaptionLines {
            let translatedText = savedTranslationTranscriptFromLines
            if !translatedText.isEmpty || hasGeminiLiveCaptionStream {
                activeAutosaveTranslatedText = translatedText
            }
        }
        if isUsingGrokSTT || isUsingMistralSTT || isUsingNariSTT || isUsingAzureMAI || isUsingCohere {
            activeAutosaveSourceText = isUsingGrokSTT ? grokSavedTranscriptText
                : (isUsingMistralSTT ? mistralSavedTranscriptText
                : (isUsingNariSTT ? nariSavedTranscriptText : (isUsingAzureMAI ? azureSavedTranscriptText : cohereSavedTranscriptText)))
            activeAutosaveTranslatedText = lines.filter {
                $0.isFinal && $0.translatedSourceText == $0.sourceText
                    && !$0.translatedText.isEmpty && $0.translatedText != AppText.translating
                    && $0.translatedText != AppText.translationCancelled
            }.map(\.translatedText).joined(separator: "\n")
        }

        if isUsingSoniox {
            activeAutosaveSourceText = sonioxSavedSourceText
            activeAutosaveTranslatedText = isTranscribeOnlyMode ? "" : sonioxSavedTranslationText
        }

        if isUsingHyMT {
            activeAutosaveSourceText = lines.map(\.sourceText).filter { !$0.isEmpty }.joined(separator: "\n\n")
            // progress가 translatedSourceText를 채워도 완료된 번역만 파일에 확정한다.
            activeAutosaveTranslatedText = lines.compactMap { line in
                guard line.isFinal, let completed = completedHyMTTranslations[line.id],
                      completed.sourceText == line.sourceText else { return nil }
                return completed.translatedText
            }.joined(separator: "\n\n")
        }

        if isUsingQwenTranslation {
            // 어떤 저장 진입점에서도 아직 철회 가능한 delta를 파일에 확정하지 않는다.
            activeAutosaveSourceText = qwenSourceTranscript.completed
            activeAutosaveTranslatedText = qwenTranslationTranscript.completed
        }

        return persistStagedTranscriptSave(
            clearsStagedText: clearsStagedText,
            reloadsLibrary: reloadsLibrary,
            synchronously: synchronously
        )
    }

    private func persistStagedTranscriptSave(
        clearsStagedText: Bool,
        reloadsLibrary: Bool,
        synchronously: Bool = false
    ) -> Bool {
        guard isTranscriptPersistenceEnabled else { return false }
        let sourceText = activeAutosaveSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return false }

        let updatedAt = Date()
        let baseFileName = activeAutosaveBaseFileName
            ?? makeTranscriptFileName(for: sourceText, date: updatedAt)
        activeAutosaveBaseFileName = baseFileName
        let signature = (baseFileName: baseFileName, source: sourceText, translation: activeAutosaveTranslatedText)
        if !clearsStagedText,
           let previous = lastAutosaveSignature,
           previous.baseFileName == signature.baseFileName,
           previous.source == signature.source,
           previous.translation == signature.translation {
            return true
        }

        let savedFiles = savedTranscriptFiles(
            sourceText: sourceText,
            translatedText: activeAutosaveTranslatedText,
            baseFileName: baseFileName
        )

        if !clearsStagedText && !synchronously {
            let directory = transcriptsDirectoryURL
            let writes = savedFiles.map { (url: transcriptURL(fileName: $0.fileName), text: $0.text) }
            lastAutosaveSignature = signature
            transcriptAutosaveQueue.async { [weak self] in
                do {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    for write in writes {
                        try write.text.write(to: write.url, atomically: true, encoding: .utf8)
                    }
                    if reloadsLibrary {
                        Task { @MainActor [weak self] in
                            guard let self, self.isTranscriptLibraryPresented else { return }
                            await self.refreshSavedTranscriptsAsync()
                        }
                    }
                } catch {
                    let message = error.localizedDescription
                    Task { @MainActor [weak self] in
                        self?.statusMessage = AppText.saveLibraryFailed(message)
                    }
                }
            }
            return true
        }

        transcriptAutosaveQueue.sync {}
        for savedFile in savedFiles {
            guard writeTranscriptText(savedFile.text, fileName: savedFile.fileName) else {
                return false
            }
        }
        if clearsStagedText {
            activeAutosaveSourceText = ""
            activeAutosaveTranslatedText = ""
            activeAutosaveBaseFileName = nil
            lastAutosaveSignature = nil
        } else {
            lastAutosaveSignature = signature
        }
        if reloadsLibrary && isTranscriptLibraryPresented {
            loadSavedTranscripts()
        }
        return true
    }

    private var savedSourceTranscriptFromLines: String {
        if hasGeminiLiveCaptionStream {
            return lines.lazy.map(\.sourceText)
                .filter { $0 != AppText.geminiLiveTranslationSource }
                .joined()
        }
        return lines
            .map { $0.sourceText.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    private var savedTranslationTranscriptFromLines: String {
        if hasGeminiLiveCaptionStream {
            return lines.lazy.map(\.translatedText)
                .filter { $0 != AppText.translating && $0 != AppText.translationCancelled }
                .joined()
        }
        return lines
            .map { $0.translatedText.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0 != AppText.translating && $0 != AppText.translationCancelled }
            .joined(separator: "\n\n")
    }

    /// Whether the captions on screen can be saved now (not while capture is running, which
    /// saves through its own autosave).
    var canSaveVisibleTranscript: Bool {
        !lines.isEmpty && !isRunning && !isStarting
    }

    /// Whether the captions on screen can be cleared now (not during capture).
    var canClearVisibleTranscript: Bool {
        canSaveVisibleTranscript
    }

    /// Clears the captions on screen so the next session starts empty. Saved transcripts stay.
    func clearVisibleTranscript() {
        guard canClearVisibleTranscript else { return }
        resetLiveSessionState(clearsVisibleLines: true)
    }

    /// Saves the captions on screen to the transcript library: the original and, when there
    /// is one, the translation as a second file, whatever the saved-content setting is.
    @discardableResult
    func saveVisibleTranscript() -> Bool {
        let sourceText = savedSourceTranscriptFromLines.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return false }
        let translatedText = savedTranslationTranscriptFromLines.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseFileName = makeTranscriptFileName(for: sourceText, date: Date())
        var files = [(fileName: String, text: String)]()
        if translatedText.isEmpty {
            files.append((baseFileName, sourceText))
        } else {
            files.append((transcriptVariantFileName(baseFileName, suffix: "original"), sourceText))
            files.append((transcriptVariantFileName(baseFileName, suffix: "translation"), translatedText))
        }
        guard writeTranscriptFiles(files) else { return false }
        loadSavedTranscripts()
        showToast(AppText.transcriptSavedToast)
        return true
    }

    @discardableResult
    func writeTranscriptFiles(_ files: [(fileName: String, text: String)]) -> Bool {
        var writtenURLs: [URL] = []
        for file in files {
            guard writeTranscriptText(file.text, fileName: file.fileName) else {
                for writtenURL in writtenURLs {
                    try? FileManager.default.removeItem(at: writtenURL)
                }
                return false
            }
            writtenURLs.append(transcriptURL(fileName: file.fileName))
        }
        return true
    }

    private func savedTranscriptFiles(
        sourceText: String,
        translatedText: String,
        baseFileName: String
    ) -> [(fileName: String, text: String)] {
        let sourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let translatedText = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch effectiveSavedTranscriptContentMode {
        case .original:
            return [(baseFileName, sourceText)]
        case .translation:
            return [(baseFileName, translatedText.isEmpty ? sourceText : translatedText)]
        case .originalAndTranslation:
            var files = [
                (transcriptVariantFileName(baseFileName, suffix: "original"), sourceText)
            ]
            if !translatedText.isEmpty {
                files.append(
                    (transcriptVariantFileName(baseFileName, suffix: "translation"), translatedText)
                )
            }
            return files
        }
    }

    @discardableResult
    private func writeTranscriptText(_ text: String, fileName: String) -> Bool {
        do {
            try ensureTranscriptDirectoryExists()
            try text.write(
                to: transcriptURL(fileName: fileName),
                atomically: true,
                encoding: .utf8
            )
            return true
        } catch {
            statusMessage = AppText.saveLibraryFailed(error.localizedDescription)
            return false
        }
    }

    private func showToast(_ message: String) {
        toastDismissTask?.cancel()
        toastMessage = message
        toastSequence += 1

        let sequence = toastSequence
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard toastSequence == sequence else { return }
            toastMessage = nil
        }
    }

    private func sortSavedTranscripts() {
        savedTranscripts.sort { $0.updatedAt > $1.updatedAt }
    }

    private var transcriptsDirectoryURL: URL {
        if let transcriptsDirectoryOverride {
            return transcriptsDirectoryOverride
        }

        let supportDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        return supportDirectory
            .appendingPathComponent("AirTranslate", isDirectory: true)
            .appendingPathComponent("Transcripts", isDirectory: true)
    }

    private func transcriptURL(fileName: String) -> URL {
        transcriptsDirectoryURL.appendingPathComponent(fileName)
    }

    private func transcriptVariantFileName(_ fileName: String, suffix: String) -> String {
        let stem = fileName.hasSuffix(".txt") ? String(fileName.dropLast(4)) : fileName
        return "\(stem)_\(suffix).txt"
    }

    private func legacyTranscriptVariantFileName(_ fileName: String, suffix: String) -> String {
        let stem = fileName.hasSuffix(".txt") ? String(fileName.dropLast(4)) : fileName
        return "\(stem)-\(suffix).txt"
    }

    nonisolated private static func transcriptVariantInfo(_ fileName: String) -> (baseFileName: String, part: SavedTranscriptPart)? {
        let variants: [(suffix: String, part: SavedTranscriptPart)] = [
            ("_original.txt", .original),
            ("_translation.txt", .translation),
            ("-original.txt", .original),
            ("-translation.txt", .translation)
        ]

        for variant in variants where fileName.hasSuffix(variant.suffix) {
            let stem = String(fileName.dropLast(variant.suffix.count))
            return ("\(stem).txt", variant.part)
        }

        return nil
    }

    private func makeTranscriptFileName(for sourceText: String, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm"
        let timestamp = formatter.string(from: date)
        let baseName = "\(timestamp)_\(shortFileTitle(from: sourceText))"
        var fileName = "\(baseName).txt"
        var suffix = 2

        while transcriptFileExists(fileName) {
            fileName = "\(baseName)_\(suffix).txt"
            suffix += 1
        }

        return fileName
    }

    private func transcriptFileExists(_ fileName: String) -> Bool {
        let fileNames = [
            fileName,
            transcriptVariantFileName(fileName, suffix: "original"),
            transcriptVariantFileName(fileName, suffix: "translation"),
            legacyTranscriptVariantFileName(fileName, suffix: "original"),
            legacyTranscriptVariantFileName(fileName, suffix: "translation")
        ]
        return fileNames.contains { FileManager.default.fileExists(atPath: transcriptURL(fileName: $0).path) }
    }

    private func shortFileTitle(from sourceText: String) -> String {
        let firstLine = sourceText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .first
            .map(String.init) ?? AppText.untitledTranscript
        let allowedCharacters = CharacterSet.letters
            .union(.decimalDigits)
            .union(.whitespacesAndNewlines)
            .union(CharacterSet(charactersIn: "-_"))
        let readableText = String(firstLine.unicodeScalars.map { scalar in
            allowedCharacters.contains(scalar) ? Character(scalar) : " "
        })
        let sanitized = readableText
            .replacingOccurrences(of: #"\s+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: ".-_ "))

        guard !sanitized.isEmpty else {
            return AppText.untitledTranscript.replacingOccurrences(of: " ", with: "-")
        }

        return String(sanitized.prefix(32))
    }

    private func appendCaption(
        sourceText: String,
        recognizedLanguage: LanguageOption,
        confidence: Double,
        isFinal: Bool,
        metadata: AppleSpeechRecognitionMetadata? = nil
    ) {
        guard isRunning, !isPaused else { return }
        guard sourceText != lastRecognizedText || isFinal != lastRecognizedWasFinal || metadata != nil else { return }
        guard appleRecognitionTranslationPolicy.acceptsRecognition(
            metadata,
            state: appleRecognitionTranslationState
        ) else {
            return
        }

        let now = Date()
        let hadLongSilence = now.timeIntervalSince(lastRecognitionAt) > paragraphBreakSilenceInterval
        if shouldRequestAutoDetectionLanguageChange(
            recognizedLanguage: recognizedLanguage,
            confidence: confidence,
            hadLongSilence: hadLongSilence
        ) {
            pauseForAutoDetectionLanguageChange(
                detectedLanguage: recognizedLanguage,
                sourceText: sourceText,
                confidence: confidence
            )
            return
        }
        guard shouldAcceptRecognizedLanguage(
            recognizedLanguage: recognizedLanguage,
            confidence: confidence,
            hadLongSilence: hadLongSilence
        ) else {
            return
        }
        let direction = translationDirection(recognizedLanguage: recognizedLanguage)
        let updatedSourceText: String
        if let metadata {
            updatedSourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !updatedSourceText.isEmpty else { return }
            // 이전 발화의 늦은 교정은 현재 받아쓰는 줄과 별개로 갱신한다.
            if let priorID = unfinishedAppleLineBySegment[metadata.segmentID], priorID != currentLineID,
               let priorLine = presentCaptionLineUpdate(
                   lineID: priorID, sourceText: updatedSourceText, isFinal: isFinal,
                   source: direction.source, target: direction.target, metadata: metadata
               ) {
                requestTranslationForAppleRecognition(
                    for: priorLine, source: direction.source, target: direction.target, metadata: metadata
                )
                return
            }
            prepareAppleSpeechSegmentForAuthoritativeUpdate(
                sourceText: updatedSourceText,
                language: direction.source,
                metadata: metadata
            )
        } else {
            updatedSourceText = accumulatedTranscript(
                incoming: sourceText,
                hadLongSilence: hadLongSilence,
                isFinal: isFinal,
                language: direction.source
            )
        }
        guard !updatedSourceText.isEmpty else { return }

        if isUsingHyMT, !isFinishingHyMT {
            statusMessage = AppText.listeningForSpeech(from: audioInputSource)
        }

        lastRecognizedText = sourceText
        lastRecognizedWasFinal = isFinal
        lastRecognitionAt = now
        transcriptCleanupTask?.cancel()

        if let currentLineID,
           let index = lineIndex(for: currentLineID) {
            let existingLine = lines[index]
            let sourceLanguageChanged = sourceLanguageByLineID[existingLine.id] != direction.source
            sourceLanguageByLineID[existingLine.id] = direction.source
            updateAppleSpeechIdentity(lineID: existingLine.id, metadata: metadata)
            guard updatedSourceText != existingLine.sourceText || sourceLanguageChanged || metadata != nil else { return }
            if sourceLanguageChanged, updatedSourceText == existingLine.sourceText {
                pendingTranslationSourceText = ""
                requestTranslationForAppleRecognition(
                    for: existingLine,
                    source: direction.source,
                    target: direction.target,
                    metadata: metadata
                )
                finalizeAppleSpeechSegmentIfNeeded(lineID: existingLine.id, metadata: metadata)
                return
            }

            if shouldPresentCaptionUpdate(sourceText: updatedSourceText, isFinal: isFinal) {
                clearPendingCaptionPresentation()
                let updatedLine = presentCaptionLineUpdate(
                    lineID: existingLine.id,
                    sourceText: updatedSourceText,
                    isFinal: isFinal,
                    source: direction.source,
                    target: direction.target,
                    metadata: metadata
                )
                if let updatedLine {
                    requestTranslationForAppleRecognition(
                        for: updatedLine,
                        source: direction.source,
                        target: direction.target,
                        metadata: metadata
                    )
                    finalizeAppleSpeechSegmentIfNeeded(lineID: updatedLine.id, metadata: metadata)
                }
            } else {
                scheduleCaptionPresentation(
                    lineID: existingLine.id,
                    sourceText: updatedSourceText,
                    isFinal: isFinal,
                    source: direction.source,
                    target: direction.target,
                    metadata: metadata
                )
            }
        } else {
            clearPendingCaptionPresentation()
            let line = CaptionLine(
                sourceText: updatedSourceText,
                translatedText: AppText.translating,
                createdAt: Date(),
                isFinal: isFinal,
                revision: 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            currentLineID = line.id
            sourceLanguageByLineID[line.id] = direction.source
            updateAppleSpeechIdentity(lineID: line.id, metadata: metadata)
            appendLine(line)
            if PipelineDiagnostics.isEnabled {
                PipelineDiagnostics.record(
                    "caption.present",
                    id: line.id.uuidString,
                    sessionID: diagnosticsSessionID,
                    lineID: line.id,
                    values: ["characters": Double(line.sourceText.count)]
                )
            }
            lastCaptionPresentationUpdateAt = Date()
            stageTranscriptForSave(line.sourceText)
            requestTranslationForAppleRecognition(
                for: line,
                source: direction.source,
                target: direction.target,
                metadata: metadata
            )
            finalizeAppleSpeechSegmentIfNeeded(lineID: line.id, metadata: metadata)
        }
    }

    private func enqueueRecognizedCaption(
        sourceText: String,
        recognizedLanguage: LanguageOption,
        confidence: Double,
        metadata: AppleSpeechRecognitionMetadata? = nil
    ) {
        guard !isFinishingHyMT else { return }
        let isFinal = metadata?.isFinal ?? false
        if isFinal {
            flushPendingRecognizedCaption()
        }

        if !isLargeTranscriptRecognitionCoalescingActive {
            let currentSourceLength = lines.last?.sourceText.utf16.count ?? 0
            isLargeTranscriptRecognitionCoalescingActive = usesLongSessionMode
                || currentSourceLength >= Self.largeTranscriptPresentationCharacterLimit
                || sourceText.utf16.count >= Self.largeTranscriptPresentationCharacterLimit
        }

        guard isLargeTranscriptRecognitionCoalescingActive, !isFinal else {
            lastRecognizedCaptionDeliveryAt = Date()
            appendCaption(
                sourceText: sourceText,
                recognizedLanguage: recognizedLanguage,
                confidence: confidence,
                isFinal: isFinal,
                metadata: metadata
            )
            return
        }

        pendingRecognizedCaption = PendingRecognizedCaption(
            sourceText: sourceText,
            recognizedLanguage: recognizedLanguage,
            confidence: confidence,
            metadata: metadata
        )
        guard recognizedCaptionDeliveryTask == nil else { return }

        let elapsed = Date().timeIntervalSince(lastRecognizedCaptionDeliveryAt)
        let delay = max(0, Self.largeTranscriptRecognitionDeliveryInterval - elapsed)
        guard delay > 0 else {
            flushPendingRecognizedCaption()
            return
        }

#if DEBUG
        if usesManualCaptionDeliveryForTesting { return }
#endif
        recognizedCaptionDeliveryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(Int((delay * 1_000).rounded(.up))))
            guard !Task.isCancelled else { return }
            self?.flushPendingRecognizedCaption()
        }
    }

    private func flushPendingRecognizedCaption() {
        recognizedCaptionDeliveryTask?.cancel()
        recognizedCaptionDeliveryTask = nil
        guard let pendingRecognizedCaption else { return }

        self.pendingRecognizedCaption = nil
        lastRecognizedCaptionDeliveryAt = Date()
        appendCaption(
            sourceText: pendingRecognizedCaption.sourceText,
            recognizedLanguage: pendingRecognizedCaption.recognizedLanguage,
            confidence: pendingRecognizedCaption.confidence,
            isFinal: pendingRecognizedCaption.metadata?.isFinal ?? false,
            metadata: pendingRecognizedCaption.metadata
        )
    }

    private var currentAutoDetectedSourceLanguage: LanguageOption? {
        if let currentPartialLanguage {
            return currentPartialLanguage
        }

        if let currentLineID,
           let lineLanguage = sourceLanguageByLineID[currentLineID] {
            return lineLanguage
        }

        return lines.last.flatMap { sourceLanguageByLineID[$0.id] }
    }

    private func shouldRequestAutoDetectionLanguageChange(
        recognizedLanguage: LanguageOption,
        confidence: Double,
        hadLongSilence: Bool
    ) -> Bool {
        AutoDetectionLanguageChangePolicy.shouldRequestConfirmation(
            isAutoDetectionEnabled: isUsingAppleSourceAutoDetection,
            activeLanguage: currentAutoDetectedSourceLanguage,
            detectedLanguage: recognizedLanguage,
            confidence: confidence,
            hadLongSilence: hadLongSilence,
            hasVisibleTranscript: !visibleTranscript().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            minimumSwitchConfidence: Self.appleAutoDetectionLanguageSwitchMinimumConfidence
        )
    }

    private func pauseForAutoDetectionLanguageChange(
        detectedLanguage: LanguageOption,
        sourceText: String,
        confidence: Double
    ) {
        guard pendingAutoDetectionLanguageChange == nil,
              let currentLanguage = currentAutoDetectedSourceLanguage
        else {
            return
        }

        flushPendingCaptionPresentation()
        transcriptCleanupTask?.cancel()
        transcriptCleanupTask = nil
        commitCurrentPartial()
        organizeCurrentTranscript(sourceTextOverride: visibleTranscript())
        pendingAutoDetectionLanguageChange = AutoDetectionLanguageChangeConfirmation(
            currentLanguage: currentLanguage,
            detectedLanguage: detectedLanguage,
            targetLanguage: targetLanguage,
            sourceText: sourceText,
            confidence: confidence
        )
        setCaptionersPaused(true)
        stopSpeaking()
        isPaused = true
        statusMessage = AppText.autoDetectionLanguageChangePaused(
            current: currentLanguage.localizedTitle,
            detected: detectedLanguage.localizedTitle
        )
    }

    private func shouldPresentCaptionUpdate(sourceText: String, isFinal: Bool) -> Bool {
        let sourceLength = sourceText.utf16.count
        guard sourceLength >= Self.largeTranscriptPresentationCharacterLimit else { return true }

        let elapsed = Date().timeIntervalSince(lastCaptionPresentationUpdateAt)
        let interval = isFinal
            ? Self.largeTranscriptPresentationInterval / 2
            : Self.largeTranscriptPresentationInterval
        return elapsed >= interval
    }

    private func shouldAcceptRecognizedLanguage(
        recognizedLanguage: LanguageOption,
        confidence: Double,
        hadLongSilence: Bool
    ) -> Bool {
        guard isUsingAppleSourceAutoDetection else { return true }
        guard confidence >= Self.appleAutoDetectionMinimumConfidence else { return false }
        if currentPartialLanguage == nil,
           let appleAutoDetectionPreferredLanguage,
           appleAutoDetectionPreferredLanguage != recognizedLanguage {
            return confidence >= Self.appleAutoDetectionLanguageSwitchMinimumConfidence
        }
        guard let currentPartialLanguage else { return true }
        guard currentPartialLanguage != recognizedLanguage else { return true }

        return false
    }

    private func scheduleCaptionPresentation(
        lineID: UUID,
        sourceText: String,
        isFinal: Bool,
        source: LanguageOption,
        target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata?
    ) {
        pendingCaptionPresentation = PendingCaptionPresentation(
            lineID: lineID,
            sourceText: sourceText,
            isFinal: isFinal,
            source: source,
            target: target,
            metadata: metadata
        )
        captionPresentationTask?.cancel()

        let elapsed = Date().timeIntervalSince(lastCaptionPresentationUpdateAt)
        let delay = max(0, Self.largeTranscriptPresentationInterval - elapsed)
#if DEBUG
        if usesManualCaptionDeliveryForTesting { return }
#endif
        captionPresentationTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int((delay * 1_000).rounded(.up))))
            guard !Task.isCancelled else { return }
            flushPendingCaptionPresentation()
        }
    }

    private func flushPendingCaptionPresentation() {
        guard let pendingCaptionPresentation else { return }

        self.pendingCaptionPresentation = nil
        captionPresentationTask?.cancel()
        captionPresentationTask = nil
        let line = presentCaptionLineUpdate(
            lineID: pendingCaptionPresentation.lineID,
            sourceText: pendingCaptionPresentation.sourceText,
            isFinal: pendingCaptionPresentation.isFinal,
            source: pendingCaptionPresentation.source,
            target: pendingCaptionPresentation.target,
            metadata: pendingCaptionPresentation.metadata
        )
        if let line {
            requestTranslationForAppleRecognition(
                for: line,
                source: pendingCaptionPresentation.source,
                target: pendingCaptionPresentation.target,
                metadata: pendingCaptionPresentation.metadata
            )
            finalizeAppleSpeechSegmentIfNeeded(
                lineID: line.id,
                metadata: pendingCaptionPresentation.metadata
            )
        }
    }

    private func clearPendingCaptionPresentation() {
        pendingCaptionPresentation = nil
        captionPresentationTask?.cancel()
        captionPresentationTask = nil
    }

    @discardableResult
    private func presentCaptionLineUpdate(
        lineID: UUID,
        sourceText: String,
        isFinal: Bool,
        source: LanguageOption,
        target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata? = nil
    ) -> CaptionLine? {
        if PipelineDiagnostics.isEnabled {
            PipelineDiagnostics.record(
                "caption.present",
                id: lineID.uuidString,
                sessionID: diagnosticsSessionID,
                lineID: lineID,
                values: ["characters": Double(sourceText.count)]
            )
        }
        guard let index = lineIndex(for: lineID) else { return nil }

        let existingLine = lines[index]
        guard sourceText != existingLine.sourceText || isFinal != existingLine.isFinal || metadata != nil else {
            updateAppleSpeechIdentity(lineID: existingLine.id, metadata: metadata)
            return existingLine
        }

        let line = CaptionLine(
            id: existingLine.id,
            sourceText: sourceText,
            translatedText: existingLine.translatedText,
            translatedSourceText: existingLine.translatedSourceText,
            createdAt: existingLine.createdAt,
            isFinal: isFinal,
            revision: existingLine.revision + 1,
            usesLongSessionDisplay: usesLongSessionMode
        )
        lines[index] = line
        updateAppleSpeechIdentity(lineID: line.id, metadata: metadata)
        lastCaptionPresentationUpdateAt = Date()
        stageTranscriptForSave(line.sourceText)
        return line
    }

    private func accumulatedTranscript(
        incoming: String,
        hadLongSilence: Bool,
        isFinal: Bool,
        language: LanguageOption
    ) -> String {
        let trimmedIncoming = incoming.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIncoming.isEmpty else { return visibleTranscript() }

        if hadLongSilence, !currentPartialText.isEmpty {
            commitCurrentPartial(rolloverContext: .longSilence)
            pendingParagraphBreakBeforePartial = !committedSourceText.isEmpty
            pendingFloatingParagraphBreakBeforePartial = !floatingCommittedSourceText.isEmpty
        }

        let incomingPartial = uncommittedIncomingText(
            from: trimmedIncoming,
            allowsCommittedRevision: !hadLongSilence,
            allowsCommittedReplay: !hadLongSilence,
            language: language
        )
        guard !incomingPartial.isEmpty else { return visibleTranscript() }

        if currentPartialText.isEmpty {
            currentPartialText = incomingPartial
            currentPartialLanguage = language
            setFloatingCurrentPartialText(incomingPartial)
            return visibleTranscript()
        }

        if currentPartialLanguage != language {
            commitCurrentPartial(rolloverContext: .sentenceBoundary)
            pendingParagraphBreakBeforePartial = hadLongSilence && !committedSourceText.isEmpty
            pendingFloatingParagraphBreakBeforePartial = hadLongSilence && !floatingCommittedSourceText.isEmpty
            currentPartialText = incomingPartial
            currentPartialLanguage = language
            setFloatingCurrentPartialText(currentPartialText)
            return visibleTranscript()
        }

        if isRevisionOfCurrentPartial(incomingPartial) {
            currentPartialText = preferredPartialText(current: currentPartialText, incoming: incomingPartial)
            setFloatingCurrentPartialText(currentPartialText)
            return visibleTranscript()
        }

        if !hadLongSilence,
           !isFinal,
           isVolatileFragmentSuperseded(by: incomingPartial) {
            currentPartialText = incomingPartial
            setFloatingCurrentPartialText(currentPartialText)
            return visibleTranscript()
        }

        commitCurrentPartial(rolloverContext: .sentenceBoundary)
        pendingParagraphBreakBeforePartial = hadLongSilence && !committedSourceText.isEmpty
        pendingFloatingParagraphBreakBeforePartial = hadLongSilence && !floatingCommittedSourceText.isEmpty
        currentPartialText = uncommittedIncomingText(
            from: trimmedIncoming,
            allowsCommittedRevision: true,
            allowsCommittedReplay: true,
            language: language
        )
        currentPartialLanguage = language
        setFloatingCurrentPartialText(currentPartialText)
        return visibleTranscript()
    }

    private func uncommittedIncomingText(
        from incoming: String,
        allowsCommittedRevision: Bool,
        allowsCommittedReplay: Bool,
        language: LanguageOption
    ) -> String {
        if allowsCommittedReplay,
           let replayTail = incomingTailAfterRecentCommittedReplay(incoming, language: language) {
            syncFloatingCommittedSourceTextToCommittedSourceText()
            return replayTail
        }

        if allowsCommittedReplay,
           TranscriptTextProcessor.committedTranscriptAlreadyMatches(
               incoming,
               in: replayComparisonCommittedText()
           ) {
            return ""
        }

        if allowsCommittedRevision,
           replaceCommittedUnitsIfRevision(with: incoming, language: language, allowsBackfill: true) {
            syncFloatingCommittedSourceTextToCommittedSourceText()
            return ""
        }

        if let tail = incomingTailAfterCommittedText(
            incoming,
            allowsCommittedReplay: allowsCommittedReplay
        ) {
            return tail
        }

        return incoming
    }

    private func incomingTailAfterRecentCommittedReplay(_ incoming: String, language: LanguageOption) -> String? {
        guard let replay = TranscriptTextProcessor.incomingTailAfterRecentCommittedReplay(
            incoming,
            committedText: replayComparisonCommittedText(),
            languageID: language.id
        ) else {
            return nil
        }

        applyReplayComparisonCommittedText(replay.committedText, language: language)
        return replay.tailText
    }

    private func incomingTailAfterCommittedText(
        _ incoming: String,
        allowsCommittedReplay: Bool
    ) -> String? {
        TranscriptTextProcessor.incomingTailAfterCommittedText(
            incoming,
            committedText: replayComparisonCommittedText(),
            allowsCommittedReplay: allowsCommittedReplay
        )
    }

    private func isRevisionOfCurrentPartial(_ incomingPartial: String) -> Bool {
        TranscriptTextProcessor.isRevisionOfCurrentPartial(
            current: currentPartialText,
            incoming: incomingPartial
        )
    }

    private func preferredPartialText(current: String, incoming: String) -> String {
        TranscriptTextProcessor.preferredPartialText(current: current, incoming: incoming)
    }

    private func isVolatileFragmentSuperseded(by incomingPartial: String) -> Bool {
        TranscriptTextProcessor.isVolatileFragmentSuperseded(
            current: currentPartialText,
            incoming: incomingPartial
        )
    }

    private func isWholeTextPrefix(_ prefix: String, of text: String) -> Bool {
        TranscriptTextProcessor.isWholeTextPrefix(prefix, of: text)
    }

    private func commitCurrentPartial(rolloverContext: CaptionRolloverContext? = nil) {
        let language = currentPartialLanguage ?? sourceLanguage
        let partial = isUsingOpenAIRealtime
            ? currentPartialText.trimmingCharacters(in: .whitespacesAndNewlines)
            : organizeTranscript(currentPartialText, language: language)
        guard !partial.isEmpty else { return }

        var didAppendCommittedPartial = false
        var didReplaceCommittedPartial = false
        if committedSourceText.isEmpty {
            committedSourceText = partial
            didAppendCommittedPartial = true
        } else if replaceCommittedUnitsIfRevision(with: partial, language: language, allowsBackfill: false) {
            // The speech recognizer can resend the last phrase with better wording after
            // cleanup. Treat that as a replacement, not a new line.
            didReplaceCommittedPartial = true
        } else if shouldAppendCommittedPartial(partial) {
            let separator = pendingParagraphBreakBeforePartial ? "\n\n" : "\n"
            committedSourceText += separator + partial
            didAppendCommittedPartial = true
        }
        pendingParagraphBreakBeforePartial = false
        currentPartialText = ""
        currentPartialLanguage = nil

        if didAppendCommittedPartial {
            commitFloatingCurrentPartial()
        } else if didReplaceCommittedPartial {
            syncFloatingCommittedSourceTextToCommittedSourceText(keepsCurrentPartial: false)
        } else {
            discardFloatingCurrentPartial()
        }

        dropAppleRolloverReplayGuardIfNeeded()
        guard let rolloverContext, usesAppleCaptionRollover else { return }
        let units = transcriptUnits(from: committedSourceText)
        let characterLimit = rolloverContext == .longSilence
            ? Self.appleCaptionRolloverSilenceCharacterLimit
            : Self.appleCaptionRolloverCharacterLimit
        guard units.count >= Self.appleCaptionRolloverMinimumUnits,
              committedSourceText.utf16.count >= characterLimit
        else {
            return
        }
        rolloverAppleCaptionLine()
    }

    private func rolloverAppleCaptionLine() {
        appleRolloverReplayGuard = nil
        defer {
            committedSourceText = ""
            pendingParagraphBreakBeforePartial = false
            currentLineID = nil
            floatingCommittedSourceText = ""
            pendingFloatingParagraphBreakBeforePartial = false
        }

        guard let currentLineID,
              let index = lineIndex(for: currentLineID)
        else {
            return
        }

        let existingLine = lines[index]
        let language = sourceLanguageByLineID[currentLineID] ?? sourceLanguage
        let finalizedSourceText = organizeTranscript(
            committedSourceText,
            language: language,
            appliesLint: isTranscriptLintEnabled
        )
        let finalizedLine = CaptionLine(
            id: existingLine.id,
            sourceText: finalizedSourceText,
            translatedText: existingLine.translatedText,
            translatedSourceText: existingLine.translatedSourceText,
            createdAt: existingLine.createdAt,
            isFinal: true,
            revision: existingLine.revision + 1,
            speakerLabel: existingLine.speakerLabel,
            usesLongSessionDisplay: usesLongSessionMode
        )
        lines[index] = finalizedLine
        stageTranscriptForSave(finalizedSourceText)

        if finalizedLine.translatedSourceText != finalizedLine.sourceText {
            pendingTranslationSourceText = ""
            requestTranslation(
                for: finalizedLine,
                source: language,
                target: targetLanguage,
                preservesOrdering: true
            )
        }

        appleRolloverReplayGuard = (
            lineID: finalizedLine.id,
            units: normalizedReplayGuardUnits(
                Array(transcriptUnits(from: finalizedSourceText).suffix(Self.appleRolloverReplayGuardUnitCount))
            )
        )
    }

    private func floatingIdentity(for lineID: UUID?) -> FloatingCaptionIdentity? {
        guard let lineID else { return nil }
        return appleSpeechSegmentIDByLineID[lineID].map(FloatingCaptionIdentity.appleSegment) ?? .line(lineID)
    }

    private func resetFloatingCaptionHistory(seedsCurrent: Bool = true) {
        floatingHistoryExpiryTask?.cancel()
        floatingHistoryExpiryTask = nil
        floatingHistoryScheduledExpiry = nil
        floatingCaptionHistory = FloatingCaptionHistory()
        floatingAppleCaptionOrder = FloatingAppleCaptionOrder()
        guard seedsCurrent, isFloatingCaptionPresentationActive, !isPreviewingFloatingCaptions else { return }
        let now = Date()
        floatingCaptionHistory.presentSource(floatingPresentedSourceText, identity: floatingPresentedSourceIdentity, keepsHistory: false, now: now)
        floatingCaptionHistory.presentTranslation(floatingDisplayTranslationText, identity: floatingDisplayTranslationIdentity, keepsHistory: false, now: now)
    }

    private func recordFloatingSourceHistory() {
        guard isFloatingCaptionPresentationActive, !isPreviewingFloatingCaptions else { return }
        floatingCaptionHistory.presentSource(
            floatingPresentedSourceText, identity: floatingPresentedSourceIdentity,
            keepsHistory: floatingCaptionDisplayMode != .translation, now: Date()
        )
        scheduleFloatingHistoryExpiryIfNeeded()
    }

    private func recordFloatingTranslationHistory(earlierAppleFinal: Bool = false) {
        guard isFloatingCaptionPresentationActive, !isPreviewingFloatingCaptions else { return }
        floatingAppleCaptionOrder.didDisplay(floatingDisplayTranslationIdentity, latest: floatingRecognitionIdentity)
        let now = Date()
        let fitsOneLine = earlierAppleFinal && floatingCaptionHistoryLayout.historyLines >= 2
            && !floatingDisplayTranslationText.contains("\n")
            && floatingCaptionText(from: floatingDisplayTranslationText) == floatingDisplayTranslationText
        floatingCaptionHistory.presentTranslation(
            floatingDisplayTranslationText, identity: floatingDisplayTranslationIdentity,
            keepsHistory: floatingCaptionDisplayMode != .original, now: now,
            keepLineUntil: fitsOneLine ? now.addingTimeInterval(floatingStabilityProfile.minimumDwell) : nil
        )
        scheduleFloatingHistoryExpiryIfNeeded()
    }

    private func scheduleFloatingHistoryExpiryIfNeeded() {
        let deadline = floatingCaptionHistory.nextExpiry
        guard deadline != floatingHistoryScheduledExpiry else { return }
        floatingHistoryExpiryTask?.cancel()
        floatingHistoryExpiryTask = nil
        floatingHistoryScheduledExpiry = deadline
        guard isFloatingCaptionPresentationActive, !isPreviewingFloatingCaptions, let deadline else { return }
#if DEBUG
        floatingHistoryExpirySchedulesForTesting += 1
#endif
        // 발화 교체로 만료 시점이 바뀔 때만 예약한다. partial 갱신은 이 작업을 재생성하지 않는다.
        floatingHistoryExpiryTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) }
            catch { return }
            self?.completeFloatingHistoryExpiry(scheduledFor: deadline, now: Date())
        }
    }

    private func completeFloatingHistoryExpiry(scheduledFor deadline: Date, now: Date) {
        // sleep 성공 뒤 MainActor 실행을 기다리는 동안 취소되거나 다른 예약으로 바뀔 수 있다.
        guard !Task.isCancelled, isFloatingCaptionPresentationActive, !isPreviewingFloatingCaptions,
              floatingHistoryScheduledExpiry == deadline else { return }
        floatingHistoryExpiryTask = nil
        floatingHistoryScheduledExpiry = nil
        floatingCaptionHistory.expire(at: now)
        scheduleFloatingHistoryExpiryIfNeeded()
    }

    private func commitFloatingCurrentPartial() {
        guard isFloatingCaptionPresentationActive else { return }
        let partial = floatingCurrentPartialText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !partial.isEmpty else { return }

        if floatingCommittedSourceText.isEmpty {
            floatingCommittedSourceText = partial
        } else if shouldAppendCommittedPartial(
            partial,
            to: floatingCommittedSourceText,
            pendingParagraphBreak: pendingFloatingParagraphBreakBeforePartial
        ) {
            let separator = pendingFloatingParagraphBreakBeforePartial ? "\n\n" : "\n"
            floatingCommittedSourceText += separator + partial
        }
        pendingFloatingParagraphBreakBeforePartial = false
        floatingCurrentPartialText = ""
        refreshFloatingCaptionPresentation()
    }

    private func setFloatingCurrentPartialText(_ text: String) {
        guard isFloatingCaptionPresentationActive else { return }
        floatingCurrentPartialText = text
        refreshFloatingCaptionPresentation()
    }

    private func syncFloatingCommittedSourceTextToCommittedSourceText(keepsCurrentPartial: Bool = true) {
        guard isFloatingCaptionPresentationActive else { return }
        floatingCommittedSourceText = committedSourceText
        if !keepsCurrentPartial {
            floatingCurrentPartialText = ""
            pendingFloatingParagraphBreakBeforePartial = false
        }
        refreshFloatingCaptionPresentation()
    }

    private func discardFloatingCurrentPartial() {
        guard isFloatingCaptionPresentationActive else { return }
        floatingCurrentPartialText = ""
        pendingFloatingParagraphBreakBeforePartial = false
        refreshFloatingCaptionPresentation()
    }

    private func rehydrateFloatingCaptionDisplayFromCurrentLine() {
        guard isFloatingCaptionPresentationActive else { return }
        defer { resetFloatingCaptionHistory() }
#if DEBUG
        floatingPresentationWorkCountForTesting += 1
#endif
        guard let line = lines.last else {
            floatingPresentedSourceIdentity = nil
            floatingDisplayTranslationIdentity = nil
            floatingCommittedSourceText = ""
            floatingCurrentPartialText = ""
            pendingFloatingParagraphBreakBeforePartial = false
            floatingPresentedSourceText = ""
            floatingQueuedSourceText = ""
            floatingPresentedAt = Date.distantPast
            floatingPresentedUnreadLength = 0
            floatingDisplayTranslationText = ""
            floatingDisplayTranslationSourceText = ""
            floatingQueuedTranslationText = ""
            floatingQueuedTranslationSourceText = ""
            floatingTranslationPresentedAt = Date.distantPast
            floatingTranslationUnreadLength = 0
            return
        }

        // 진행 중인 원문은 정본의 committed/partial 경계를 복원해 재오픈 뒤 같은 문장을 겹쳐 붙이지 않는다.
        floatingCommittedSourceText = currentLineID == line.id ? committedSourceText : ""
        floatingCurrentPartialText = currentLineID == line.id ? currentPartialText : ""
        pendingFloatingParagraphBreakBeforePartial = currentLineID == line.id && pendingParagraphBreakBeforePartial
        floatingPresentedSourceText = isUsingOpenAIRealtime
            ? realtimeFloatingCaptionText(from: line.sourceText)
            : line.sourceText
        floatingPresentedSourceIdentity = floatingIdentity(for: line.id)
        floatingQueuedSourceText = ""
        floatingPresentedAt = Date()
        floatingPresentedUnreadLength = normalizedTranscriptForComparison(floatingPresentedSourceText).count

        let translatedText = line.translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        // 재오픈은 현재 정본 원문의 번역만 복원한다. 교정 전 번역에 새 hold 수명을 주지 않는다.
        if translatedText.isEmpty || translatedText == AppText.translating
            || line.translatedSourceText != line.sourceText {
            floatingDisplayTranslationText = ""
            floatingDisplayTranslationSourceText = ""
            floatingDisplayTranslationIdentity = nil
        } else {
            floatingDisplayTranslationText = isUsingOpenAIRealtime
                ? realtimeFloatingCaptionText(from: translatedText)
                : translatedText
            floatingDisplayTranslationSourceText = isUsingOpenAIRealtime
                ? realtimeFloatingCaptionText(from: line.translatedSourceText)
                : line.translatedSourceText
            floatingDisplayTranslationIdentity = floatingIdentity(for: line.id)
        }
        floatingQueuedTranslationText = ""
        floatingQueuedTranslationSourceText = ""
        floatingQueuedSourceIdentity = nil
        floatingQueuedTranslationIdentity = nil
        floatingTranslationPresentedAt = Date()
        floatingTranslationUnreadLength = normalizedTranscriptForComparison(floatingDisplayTranslationText).count
        if isFloatingTranslationDisplayStale {
            scheduleFloatingTranslationHoldExpiry()
        }
    }

    private func refreshFloatingCaptionPresentation() {
        guard isFloatingCaptionPresentationActive else { return }
#if DEBUG
        floatingPresentationWorkCountForTesting += 1
#endif
        let candidate = floatingVisibleSourceTranscript()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else { return }
        let identity = floatingRecognitionIdentity ?? floatingIdentity(for: currentLineID)

        if floatingPresentedSourceText.isEmpty {
            presentFloatingSourceText(candidate, identity: identity, lineID: currentLineID)
            return
        }

        let normalizedCandidate = normalizedTranscriptForComparison(candidate)
        let normalizedPresented = normalizedTranscriptForComparison(floatingPresentedSourceText)
        if normalizedCandidate == normalizedPresented, identity == floatingPresentedSourceIdentity {
            // 잠깐 들어온 교정이 철회되면 대기 중이던 문장이 나중에 다시 나타나지 않게 한다.
            guard !floatingQueuedSourceText.isEmpty || candidate != floatingPresentedSourceText else { return }
            presentFloatingSourceText(candidate, resetsDwell: false, identity: identity, lineID: currentLineID)
            return
        }

        if isWholeTextPrefix(normalizedPresented, of: normalizedCandidate) {
            // Extensions keep the already-read text in place, so they can render
            // immediately. Keeping the dwell clock running prevents a stream of
            // extensions from postponing queued replacements forever.
            presentFloatingSourceText(candidate, resetsDwell: false, identity: identity, lineID: currentLineID)
            return
        }

        let now = Date()
        if canUpdateFloatingPresentationImmediately(now: now)
            || canAdvanceFloatingPresentation(now: now) {
            presentFloatingSourceText(candidate, identity: identity, lineID: currentLineID)
            return
        }

        floatingQueuedSourceText = candidate
        floatingQueuedSourceIdentity = identity
        floatingQueuedSourceLineID = currentLineID
        scheduleFloatingPresentationAdvance()
    }

    private var floatingStabilityProfile: FloatingCaptionStabilityProfile {
        floatingCaptionStability.profile
    }

    private func canUpdateFloatingPresentationImmediately(now: Date) -> Bool {
        now.timeIntervalSince(floatingPresentedAt) <= floatingStabilityProfile.earlyRevisionWindow
    }

    private func canAdvanceFloatingPresentation(now: Date = Date()) -> Bool {
        guard !floatingPresentedSourceText.isEmpty else { return true }
        return now.timeIntervalSince(floatingPresentedAt) >= floatingCaptionDwellDuration()
    }

    private func floatingCaptionDwellDuration() -> TimeInterval {
        floatingStabilityProfile.dwell(forUnreadLength: floatingPresentedUnreadLength)
    }

    private func canAdvanceFloatingTranslation(now: Date = Date()) -> Bool {
        guard !floatingDisplayTranslationText.isEmpty else { return true }
        return now.timeIntervalSince(floatingTranslationPresentedAt) >= floatingTranslationDwellDuration()
    }

    private func floatingTranslationDwellDuration() -> TimeInterval {
        floatingStabilityProfile.dwell(forUnreadLength: floatingTranslationUnreadLength)
    }

    /// The displayed translation belongs to a source that has since been replaced.
    private var isFloatingTranslationDisplayStale: Bool {
        guard !floatingDisplayTranslationText.isEmpty,
              !floatingDisplayTranslationSourceText.isEmpty
        else {
            return false
        }
        if let translated = floatingDisplayTranslationIdentity, let source = floatingPresentedSourceIdentity,
           translated != source { return true }
        return !translationSource(floatingDisplayTranslationSourceText, matches: floatingPresentedSourceText)
    }

    func presentFloatingSourceText(
        _ text: String,
        resetsDwell: Bool = true,
        identity: FloatingCaptionIdentity? = nil,
        lineID: UUID? = nil
    ) {
        guard isFloatingCaptionPresentationActive else { return }
#if DEBUG
        floatingPresentationWorkCountForTesting += 1
#endif
        if PipelineDiagnostics.isEnabled {
            PipelineDiagnostics.record(
                "floating.source",
                sessionID: diagnosticsSessionID,
                lineID: lineID ?? currentLineID,
                values: ["characters": Double(text.count)]
            )
        }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let normalizedText = normalizedTranscriptForComparison(text)
        let normalizedPresented = normalizedTranscriptForComparison(floatingPresentedSourceText)
        let unreadLength = max(0, normalizedText.count - commonPrefixLength(normalizedPresented, normalizedText))
        if identity != floatingPresentedSourceIdentity, !isPreviewingFloatingCaptions, floatingCaptionDisplayMode != .original {
            finishQueuedAppleTranslation(before: identity)
        }
        floatingPresentedSourceText = text
        floatingPresentedSourceIdentity = identity
        floatingQueuedSourceText = ""
        floatingQueuedSourceIdentity = nil
        floatingQueuedSourceLineID = nil
        recordFloatingSourceHistory()
        if resetsDwell {
            floatingPresentedAt = Date()
            floatingPresentedUnreadLength = unreadLength
        } else {
            floatingPresentedUnreadLength += unreadLength
        }
        promoteQueuedFloatingTranslationIfPossible()
        if isFloatingTranslationDisplayStale {
            scheduleFloatingTranslationHoldExpiry()
        } else if floatingTranslationHoldTask != nil {
            floatingTranslationHoldTask?.cancel()
            floatingTranslationHoldTask = nil
        }
    }

    // 아직 읽고 있는 대사의 교정과 다음 대사의 번역은 전환 시점이 다르다.
    private var translationWaitsForNextSource: Bool {
        guard !floatingQueuedSourceText.isEmpty, !floatingQueuedTranslationText.isEmpty else { return false }
        return shouldUpdateQueuedFloatingTranslationDisplay(
            for: floatingQueuedTranslationSourceText, identity: floatingQueuedTranslationIdentity
        ) && !shouldUpdateFloatingTranslationDisplay(
            for: floatingQueuedTranslationSourceText, identity: floatingQueuedTranslationIdentity
        )
    }

    private func scheduleFloatingPresentationAdvance() {
        guard isFloatingCaptionPresentationActive else { return }
        floatingPresentationTask?.cancel()

        let now = Date()
        var remaining = TimeInterval.greatestFiniteMagnitude
        if !floatingQueuedSourceText.isEmpty {
            remaining = min(remaining, floatingCaptionDwellDuration() - now.timeIntervalSince(floatingPresentedAt))
        }
        if !floatingQueuedTranslationText.isEmpty, !translationWaitsForNextSource {
            remaining = min(
                remaining,
                floatingTranslationDwellDuration() - now.timeIntervalSince(floatingTranslationPresentedAt)
            )
        }
        if remaining == .greatestFiniteMagnitude {
            remaining = 0.05
        }
        let deadline = ContinuousClock.now.advanced(by: .seconds(max(0.05, remaining)))
        floatingPresentationTask = Task { @MainActor in
            try? await Task.sleep(until: deadline, clock: .continuous)
            guard !Task.isCancelled, isFloatingCaptionPresentationActive else { return }
            promoteQueuedFloatingPresentationIfReady()
        }
    }

    private func promoteQueuedFloatingPresentationIfReady() {
        guard isFloatingCaptionPresentationActive else { return }
        if !floatingQueuedSourceText.isEmpty, canAdvanceFloatingPresentation() {
            presentFloatingSourceText(
                floatingQueuedSourceText,
                identity: floatingQueuedSourceIdentity,
                lineID: floatingQueuedSourceLineID
            )
        }
        if !floatingQueuedTranslationText.isEmpty {
            promoteQueuedFloatingTranslationIfPossible()
        }

        if !floatingQueuedSourceText.isEmpty || !floatingQueuedTranslationText.isEmpty {
            scheduleFloatingPresentationAdvance()
        } else {
            floatingPresentationTask = nil
        }
    }

    private func scheduleFloatingTranslationHoldExpiry() {
        guard isFloatingCaptionPresentationActive, floatingTranslationHoldTask == nil else { return }

        let timeout = floatingStabilityProfile.translationHoldTimeout
        // MainActor 작업 시작 지연이 자막 유지 시간을 늘리지 않도록 요청 시점에 고정한다.
        let deadline = ContinuousClock.now.advanced(by: .seconds(timeout))
        floatingTranslationHoldTask = Task { @MainActor in
            try? await Task.sleep(until: deadline, clock: .continuous)
            guard !Task.isCancelled, isFloatingCaptionPresentationActive else { return }
            floatingTranslationHoldTask = nil
            guard isFloatingTranslationDisplayStale else { return }
            floatingDisplayTranslationText = ""
            floatingDisplayTranslationSourceText = ""
            floatingDisplayTranslationIdentity = nil
            recordFloatingTranslationHistory()
        }
    }

    private func replaceCommittedUnitsIfRevision(
        with text: String,
        language: LanguageOption,
        allowsBackfill: Bool
    ) -> Bool {
        guard let updatedText = TranscriptTextProcessor.committedTextByReplacingRevision(
            with: text,
            committedText: replayComparisonCommittedText(),
            languageID: language.id,
            allowsBackfill: allowsBackfill
        ) else {
            return false
        }

        applyReplayComparisonCommittedText(updatedText, language: language)
        return true
    }

    private func replayComparisonCommittedText() -> String {
        guard let appleRolloverReplayGuard else {
            return committedSourceText
        }

        return transcriptText(
            from: appleRolloverReplayGuard.units + transcriptUnits(from: committedSourceText)
        )
    }

    private func applyReplayComparisonCommittedText(_ text: String, language: LanguageOption) {
        guard let replayGuard = appleRolloverReplayGuard else {
            committedSourceText = text
            return
        }

        let units = transcriptUnits(from: text)
        let guardUnitCount = min(replayGuard.units.count, units.count)
        let updatedGuardUnits = normalizedReplayGuardUnits(Array(units.prefix(guardUnitCount)))
        let remainingUnits = Array(units.dropFirst(guardUnitCount))
        committedSourceText = transcriptText(from: remainingUnits)

        if updatedGuardUnits != replayGuard.units,
           let index = lineIndex(for: replayGuard.lineID) {
            let line = lines[index]
            var lineUnits = transcriptUnits(from: line.sourceText)
            let replacedUnitCount = min(replayGuard.units.count, lineUnits.count)
            let suffixStartIndex = lineUnits.count - replacedUnitCount
            let originalSeparator = lineUnits[suffixStartIndex].separatorBefore
            lineUnits.removeLast(replacedUnitCount)

            var replacementUnits = updatedGuardUnits
            if !replacementUnits.isEmpty {
                replacementUnits[0].separatorBefore = lineUnits.isEmpty ? "" : originalSeparator
            }
            lineUnits.append(contentsOf: replacementUnits)
            let updatedSourceText = transcriptText(from: lineUnits)

            if updatedSourceText != line.sourceText {
                let updatedLine = CaptionLine(
                    id: line.id,
                    sourceText: updatedSourceText,
                    translatedText: line.translatedText,
                    translatedSourceText: line.translatedSourceText,
                    createdAt: line.createdAt,
                    isFinal: true,
                    revision: line.revision + 1,
                    speakerLabel: line.speakerLabel,
                    usesLongSessionDisplay: usesLongSessionMode
                )
                lines[index] = updatedLine
                stageTranscriptForSave(updatedSourceText)
                pendingTranslationSourceText = ""
                requestTranslation(
                    for: updatedLine,
                    source: sourceLanguageByLineID[line.id] ?? language,
                    target: targetLanguage,
                    preservesOrdering: true
                )
            }
        }

        appleRolloverReplayGuard = (
            lineID: replayGuard.lineID,
            units: updatedGuardUnits
        )
        dropAppleRolloverReplayGuardIfNeeded()
    }

    private func normalizedReplayGuardUnits(_ units: [TranscriptUnit]) -> [TranscriptUnit] {
        guard !units.isEmpty else { return units }

        var normalizedUnits = units
        normalizedUnits[0].separatorBefore = ""
        return normalizedUnits
    }

    private func dropAppleRolloverReplayGuardIfNeeded() {
        guard transcriptUnits(from: committedSourceText).count >= 4 else { return }
        appleRolloverReplayGuard = nil
    }

    private func shouldAppendCommittedPartial(_ partial: String) -> Bool {
        shouldAppendCommittedPartial(
            partial,
            to: committedSourceText,
            pendingParagraphBreak: pendingParagraphBreakBeforePartial
        )
    }

    private func shouldAppendCommittedPartial(
        _ partial: String,
        to committedText: String,
        pendingParagraphBreak: Bool
    ) -> Bool {
        TranscriptTextProcessor.shouldAppendCommittedPartial(
            partial,
            to: committedText,
            pendingParagraphBreak: pendingParagraphBreak
        )
    }

    private func transcriptUnits(from text: String) -> [TranscriptUnit] {
        TranscriptTextProcessor.transcriptUnits(from: text)
    }

    private func transcriptText(from units: [TranscriptUnit]) -> String {
        TranscriptTextProcessor.transcriptText(from: units)
    }

    private func realtimeFloatingCaptionText(from text: String) -> String {
        let units = transcriptUnits(from: text)
        guard let latestUnit = units.last else {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return latestUnit.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalizedTranscriptForComparison(_ text: String) -> String {
        TranscriptTextProcessor.normalizedForComparison(text)
    }

    private func visibleTranscript() -> String {
        let committed = committedSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let partial = currentPartialText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !committed.isEmpty else {
            return partial
        }
        guard !partial.isEmpty else {
            return committed
        }

        let separator = pendingParagraphBreakBeforePartial ? "\n\n" : "\n"
        return committed + separator + partial
    }

    private func floatingVisibleSourceTranscript() -> String {
        let committed = floatingCommittedSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let partial = floatingCurrentPartialText.trimmingCharacters(in: .whitespacesAndNewlines)

        if isUsingOpenAIRealtime {
            if !partial.isEmpty {
                return realtimeFloatingCaptionText(from: partial)
            }
            return realtimeFloatingCaptionText(from: committed)
        }

        guard !committed.isEmpty else {
            return partial
        }
        guard !partial.isEmpty else {
            return committed
        }

        let separator = pendingFloatingParagraphBreakBeforePartial ? "\n\n" : "\n"
        return committed + separator + partial
    }

    private func scheduleTranscriptCleanup() {
        guard isRunning, !isFinishingHyMT, currentLineID != nil else { return }
        guard !isUsingOpenAIRealtime else { return }
        guard Date().timeIntervalSince(lastRecognitionAt) > 1.5 else { return }

        if let pendingCleanup = transcriptCleanupTask, !pendingCleanup.isCancelled {
            return
        }
        transcriptCleanupTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            transcriptCleanupTask = nil
            organizeCurrentTranscript()
        }
    }

    private func organizeCurrentTranscript(sourceTextOverride: String? = nil) {
        guard !isUsingQwenTranslation, !isUsingSoniox, !isUsingOpenAIRealtime else { return }

        if sourceTextOverride == nil {
            flushPendingCaptionPresentation()
        }

        guard isRunning,
              let currentLineID,
              let index = lineIndex(for: currentLineID)
        else {
            return
        }

        let line = lines[index]
        let sourceText = sourceTextOverride ?? line.sourceText
        let sourceLanguage = sourceLanguageByLineID[line.id] ?? self.sourceLanguage
        let keepsProtectedSource = isUsingAppleTextTranslation
            && !appleTranslationOptions.protectedRanges(in: sourceText).isEmpty
        let organizedSourceText = keepsProtectedSource ? sourceText : organizeTranscript(
            sourceText,
            language: sourceLanguage,
            appliesLint: isTranscriptLintEnabled
        )
        let organizedTranslatedText = organizeTranslatedText(line.translatedText)
        let sourceChanged = organizedSourceText != line.sourceText
        let translationChanged = organizedTranslatedText != line.translatedText
        let needsTranslationRefresh = line.translatedSourceText != organizedSourceText

        if !sourceChanged,
           !translationChanged,
           needsTranslationRefresh,
           pendingTranslationSourceText == organizedSourceText {
            return
        }

        guard sourceChanged || translationChanged || needsTranslationRefresh else {
            return
        }

        committedSourceText = organizedSourceText
        currentPartialText = ""
        lines[index] = CaptionLine(
            id: line.id,
            sourceText: organizedSourceText,
            translatedText: organizedTranslatedText,
            translatedSourceText: line.translatedSourceText,
            createdAt: line.createdAt,
            isFinal: line.isFinal,
            revision: line.revision + 1,
            usesLongSessionDisplay: usesLongSessionMode
        )

        // Keep floating captions stable while cleanup rewrites the saved transcript.
        let updatedLine = lines[index]
        sourceLanguageByLineID[updatedLine.id] = sourceLanguage
        stageTranscriptForSave(updatedLine.sourceText)
        if updatedLine.translatedSourceText != updatedLine.sourceText {
            requestTranslation(for: updatedLine, source: sourceLanguage, target: targetLanguage)
        }
    }

    private func organizeTranslatedText(_ text: String) -> String {
        guard text != AppText.translating else { return text }
        return Self.organizedTranslationSegment(
            text,
            language: targetLanguage,
            options: isUsingAppleTextTranslation ? appleTranslationOptions : .init()
        )
    }

    private func organizeTranscript(_ text: String, language: LanguageOption) -> String {
        organizeTranscript(text, language: language, appliesLint: false)
    }

    private func organizeTranscript(
        _ text: String,
        language: LanguageOption,
        appliesLint: Bool
    ) -> String {
        if !appliesLint {
            return TranscriptTextProcessor.organizeTranscript(text, languageID: language.id)
        }

        return paragraphParts(from: text)
            .map {
                let organized = organizeParagraph($0, language: language)
                return lintParagraph(organized, language: language)
            }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    private func organizeParagraph(_ text: String, language: LanguageOption) -> String {
        TranscriptTextProcessor.organizeParagraph(text, languageID: language.id)
    }

    private func lintParagraph(_ text: String, language: LanguageOption) -> String {
        text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { lintLine(String($0), language: language) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private func lintLine(_ text: String, language: LanguageOption) -> String {
        var linted = Self.leadingCommaRegex.stringByReplacingMatches(
            in: text,
            range: NSRange(text.startIndex..., in: text),
            withTemplate: " "
        )
        linted = Self.spaceBeforePunctuationRegex.stringByReplacingMatches(
            in: linted,
            range: NSRange(linted.startIndex..., in: linted),
            withTemplate: "$1"
        )
        linted = Self.spaceAfterPunctuationRegex.stringByReplacingMatches(
            in: linted,
            range: NSRange(linted.startIndex..., in: linted),
            withTemplate: "$1 "
        )
        linted = TranscriptTextProcessor.normalizedForComparison(linted)

        linted = correctUnknownWords(in: linted, language: language)

        if language.id == "en-US" {
            linted = capitalizeSentenceStarts(linted)
        }

        return linted.trimmingCharacters(in: CharacterSet(charactersIn: " ,，"))
    }

    private func correctUnknownWords(in text: String, language: LanguageOption) -> String {
        guard let spellLanguage = spellCheckerLanguage(for: language) else { return text }

        var corrected = text
        var searchLocation = 0

        while searchLocation < (corrected as NSString).length {
            var wordCount = 0
            let misspelledRange = spellChecker.checkSpelling(
                of: corrected,
                startingAt: searchLocation,
                language: spellLanguage,
                wrap: false,
                inSpellDocumentWithTag: spellDocumentTag,
                wordCount: &wordCount
            )
            guard misspelledRange.location != NSNotFound, misspelledRange.length > 0 else { break }

            let textValue = corrected as NSString
            let word = textValue.substring(with: misspelledRange)
            if let replacement = safeSpellingReplacement(
                for: word,
                in: corrected,
                range: misspelledRange,
                language: spellLanguage
            ) {
                corrected = textValue.replacingCharacters(in: misspelledRange, with: replacement)
                searchLocation = misspelledRange.location + (replacement as NSString).length
            } else {
                searchLocation = misspelledRange.location + misspelledRange.length
            }
        }

        return corrected
    }

    private func spellCheckerLanguage(for language: LanguageOption) -> String? {
        let availableLanguages = spellChecker.availableLanguages
        let normalizedID = language.id.replacingOccurrences(of: "-", with: "_")
        if availableLanguages.contains(language.id) {
            return language.id
        }
        if availableLanguages.contains(normalizedID) {
            return normalizedID
        }
        if let baseID = language.id.split(separator: "-").first.map(String.init),
           availableLanguages.contains(baseID) {
            return baseID
        }
        return nil
    }

    private func safeSpellingReplacement(
        for word: String,
        in text: String,
        range: NSRange,
        language: String
    ) -> String? {
        guard shouldCorrectSpelledWord(word, language: language),
              let guesses = spellChecker.guesses(
                  forWordRange: range,
                  in: text,
                  language: language,
                  inSpellDocumentWithTag: spellDocumentTag
              ),
              let replacement = guesses.first?.trimmingCharacters(in: .whitespacesAndNewlines),
              isConservativeReplacement(original: word, replacement: replacement)
        else {
            return nil
        }

        return replacement
    }

    private func shouldCorrectSpelledWord(_ word: String, language: String) -> Bool {
        let trimmed = word.trimmingCharacters(in: .punctuationCharacters)
        guard trimmed.count > 1 else { return false }
        guard trimmed.rangeOfCharacter(from: .decimalDigits) == nil else { return false }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        guard Self.nonSpellableWordCharacterRegex.firstMatch(in: trimmed, range: range) == nil else { return false }

        if language.hasPrefix("en"),
           let first = trimmed.first,
           first.isUppercase {
            return false
        }

        return true
    }

    private func isConservativeReplacement(original: String, replacement: String) -> Bool {
        guard !replacement.isEmpty, !replacement.contains("\n") else { return false }
        let originalLength = max((original as NSString).length, 1)
        let replacementLength = (replacement as NSString).length
        guard replacementLength <= originalLength + 4 else { return false }
        guard replacementLength * 3 >= originalLength else { return false }
        return true
    }

    private func capitalizeSentenceStarts(_ text: String) -> String {
        var result = ""
        var shouldCapitalize = true

        for character in text {
            if shouldCapitalize, character.isLetter {
                result.append(String(character).uppercased())
                shouldCapitalize = false
                continue
            }

            result.append(character)
            if ".!?".contains(character) {
                shouldCapitalize = true
            } else if !character.isWhitespace {
                shouldCapitalize = false
            }
        }

        return result
    }

    private func paragraphParts(from text: String) -> [String] {
        TranscriptTextProcessor.paragraphParts(from: text)
    }

    private func translateTranscript(
        _ text: String,
        source: LanguageOption,
        target: LanguageOption,
        precomputedParagraphSegments: [[String]]? = nil,
        progress: @escaping @MainActor @Sendable (String) -> Void = { _ in }
    ) async throws -> String {
#if DEBUG
        if let translationForTesting {
            return try await translationForTesting(TranslationInvocationForTesting(text: text, progress: progress))
        }
        if isUsingAzureMAI, let azureTranslationForTesting {
            return try await azureTranslationForTesting(text)
        }
        if isUsingGrokSTT, let grokTranslationForTesting {
            return try await grokTranslationForTesting(text)
        }
        if isUsingMistralSTT, let mistralTranslationForTesting {
            return try await mistralTranslationForTesting(text)
        }
        if isUsingNariSTT, let nariTranslationForTesting {
            return try await nariTranslationForTesting(text)
        }
        if isUsingCohere, let cohereTranslationForTesting {
            return try await cohereTranslationForTesting(text)
        }
#endif
        let translationOptions = appleTranslationOptions
        let hyMTOptions = hyMTTranslationOptions(source: source, target: target, currentText: text)
        let segmentationOptions = isUsingAppleTextTranslation ? translationOptions : AppleTranslationOptions()
        let paragraphSegments: [[String]]
        if let precomputedParagraphSegments {
            paragraphSegments = precomputedParagraphSegments
        } else if text.utf16.count < 2_000 {
            try Task.checkCancellation()
            paragraphSegments = Self.translationSegmentGroups(from: text, options: segmentationOptions)
        } else {
            paragraphSegments = try await Task.detached(priority: .userInitiated) {
                try Task.checkCancellation()
                return Self.translationSegmentGroups(from: text, options: segmentationOptions)
            }.value
        }

        guard !paragraphSegments.isEmpty else { return "" }

        let cacheKeyPrefix = translationCacheKeyPrefix(
            source: source,
            target: target,
            options: translationOptions,
            hyMTOptions: hyMTOptions
        )
        let isStreamingOpenAIText = openAITranslationModel.isEnabled && !openAITranslationModel.usesRealtimeAudioTranslation
        let usesBoundedConcurrency = !isUsingHyMT && !isStreamingOpenAIText
        let maxConcurrentSegments = 4
        var translatedParagraphs: [String] = []
        var consecutiveCacheHitCount = 0
        for segments in paragraphSegments {
            var resolvedSegments = Array<String?>(repeating: nil, count: segments.count)
            var uncachedIndices: [Int] = []

            for (index, segment) in segments.enumerated() {
                try Task.checkCancellation()
                let cacheKey = cacheKeyPrefix + segment
                if !isUsingHyMT, let cachedSegment = translationSegmentCache.value(forKey: cacheKey) {
                    consecutiveCacheHitCount += 1
                    if consecutiveCacheHitCount.isMultiple(of: Self.translationCacheHitYieldInterval) {
                        await Task.yield()
                        try Task.checkCancellation()
                    }
                    resolvedSegments[index] = cachedSegment
                } else {
                    consecutiveCacheHitCount = 0
                    uncachedIndices.append(index)
                }
            }

            if usesBoundedConcurrency && uncachedIndices.count > 1 {
                let translatorService = translator
                let model = selectedModel
                let completedParagraphs = translatedParagraphs
                var nextPublishIndex = 0
                var sawFallback = false
                var sawKeptOriginal = false

                try await withThrowingTaskGroup(of: (Int, String, Bool, Bool).self) { group in
                    var nextOffset = 0
                    func enqueueNext() {
                        guard nextOffset < uncachedIndices.count else { return }
                        let segmentIndex = uncachedIndices[nextOffset]
                        let segment = segments[segmentIndex]
                        nextOffset += 1
                        group.addTask {
                            try Task.checkCancellation()
                            let translated = try await translatorService.translate(
                                segment,
                                source: source,
                                target: target,
                                model: model,
                                options: translationOptions
                            )
                            let fellBack = await translatorService.usesRealtimeFallback(source: source, target: target)
                            let keptOriginal = await translatorService.didKeepOriginalForProtectedTerms
                            return (segmentIndex, translated, fellBack, keptOriginal)
                        }
                    }

                    let initialBatch = min(maxConcurrentSegments, uncachedIndices.count)
                    for _ in 0..<initialBatch {
                        enqueueNext()
                    }

                    while let (segmentIndex, translatedSegment, fellBack, keptOriginal) = try await group.next() {
                        try Task.checkCancellation()
                        sawFallback = sawFallback || fellBack
                        if keptOriginal {
                            sawKeptOriginal = true
                            if !Task.isCancelled, source == sourceLanguage, target == targetLanguage,
                               translationOptions == appleTranslationOptions {
                                isUsingAppleRealtimeFallback = sawFallback
                                didKeepOriginalForAppleProtectedTerms = true
                                statusMessage = AppleTranslationCopy.termsFallback
                            }
                            group.cancelAll()
                            throw TranslationServiceError.protectedTermsNotPreserved
                        }
                        let organizedSegment = Self.organizedTranslationSegment(
                            translatedSegment, language: target, options: segmentationOptions
                        )
                        cacheTranslatedSegment(organizedSegment, forKey: cacheKeyPrefix + segments[segmentIndex])
                        resolvedSegments[segmentIndex] = organizedSegment

                        while nextPublishIndex < resolvedSegments.count, resolvedSegments[nextPublishIndex] != nil {
                            nextPublishIndex += 1
                        }
                        if nextPublishIndex > 0 {
                            let prefix = resolvedSegments[..<nextPublishIndex].compactMap { $0 }
                            let partialText = (completedParagraphs + [prefix.joined(separator: "\n")])
                                .joined(separator: "\n\n")
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            if !partialText.isEmpty {
                                progress(partialText)
                            }
                        }
                        enqueueNext()
                    }
                }

                if !Task.isCancelled, source == sourceLanguage, target == targetLanguage,
                   translationOptions == appleTranslationOptions {
                    isUsingAppleRealtimeFallback = sawFallback
                    if sawKeptOriginal {
                        didKeepOriginalForAppleProtectedTerms = true
                        statusMessage = AppleTranslationCopy.termsFallback
                    }
                }
                translatedParagraphs.append(resolvedSegments.compactMap { $0 }.joined(separator: "\n"))
                continue
            }

            var translatedSegments: [String] = []
            for (index, segment) in segments.enumerated() {
                if let cachedSegment = resolvedSegments[index] {
                    translatedSegments.append(cachedSegment)
                    continue
                }
                try Task.checkCancellation()
                let cacheKey = cacheKeyPrefix + segment

                let translatedSegment: String
                if isUsingHyMT {
                    let completedParagraphs = translatedParagraphs
                    let completedSegments = translatedSegments
                    let publishPartial: @MainActor @Sendable (String) -> Void = { partial in
                        let text = (completedParagraphs + [(completedSegments + [partial]).joined(separator: "\n")])
                            .joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { progress(text) }
                    }
#if DEBUG
                    if let hyMTTranslationForTesting {
                        translatedSegment = try await hyMTTranslationForTesting(segment)
                    } else {
                        translatedSegment = try await hyMTTranslator.translate(segment, source: source, target: target, options: hyMTOptions, model: selectedHyMTModel, progress: publishPartial)
                    }
#else
                    translatedSegment = try await hyMTTranslator.translate(segment, source: source, target: target, options: hyMTOptions, model: selectedHyMTModel, progress: publishPartial)
#endif
                } else if isStreamingOpenAIText {
                    let completedParagraphs = translatedParagraphs
                    let completedSegments = translatedSegments
                    translatedSegment = try await openAITranslator.translate(
                        segment,
                        source: source,
                        target: target,
                        model: openAITranslationModel,
                        progress: { partialSegment in
                            let partialText = (completedParagraphs + [(completedSegments + [partialSegment]).joined(separator: "\n")])
                                .joined(separator: "\n\n")
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !partialText.isEmpty else { return }
                            progress(partialText)
                        }
                    )
                } else {
                    translatedSegment = try await translator.translate(
                        segment,
                        source: source,
                        target: target,
                        model: selectedModel,
                        options: translationOptions
                    )
                    let fellBack = await translator.usesRealtimeFallback(source: source, target: target)
                    let keptOriginal = await translator.didKeepOriginalForProtectedTerms
                    if !Task.isCancelled, source == sourceLanguage, target == targetLanguage,
                       translationOptions == appleTranslationOptions {
                        isUsingAppleRealtimeFallback = fellBack
                        if keptOriginal {
                            didKeepOriginalForAppleProtectedTerms = true
                            statusMessage = AppleTranslationCopy.termsFallback
                        }
                    }
                    // 원문 복귀를 번역 완료·캐시·음성 출력으로 취급하지 않는다.
                    if keptOriginal { throw TranslationServiceError.protectedTermsNotPreserved }
                }
                try Task.checkCancellation()
                let organizedSegment = Self.organizedTranslationSegment(
                    translatedSegment, language: target, options: segmentationOptions
                )
                cacheTranslatedSegment(organizedSegment, forKey: cacheKey)
                translatedSegments.append(organizedSegment)

                let partialText = (translatedParagraphs + [translatedSegments.joined(separator: "\n")])
                    .joined(separator: "\n\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !partialText.isEmpty {
                    progress(partialText)
                }
            }

            translatedParagraphs.append(translatedSegments.joined(separator: "\n"))
        }

        return translatedParagraphs.joined(separator: "\n\n")
    }

    private func hyMTTranslationOptions(source: LanguageOption, target: LanguageOption, currentText: String) -> HyMTTranslationOptions {
        guard isUsingHyMT else { return HyMTTranslationOptions() }
        let terminology = HyMTTranslationOptions.parseTerminology(hyMTTerminologyText)
        guard !completedHyMTTranslations.isEmpty else { return HyMTTranslationOptions(terminology: terminology) }

        // 최근에 완료된 두 문장만 찾고, 모델에는 원래 발화 순서로 전달한다.
        let currentLineID = activeTranslationRequest?.request.line.id
        var recent: [String] = []
        for line in lines.reversed() {
            guard line.id != currentLineID, line.isFinal, line.sourceText != currentText,
                  let completed = completedHyMTTranslations[line.id],
                  completed.sourceText == line.sourceText,
                  completed.sourceLanguageID == source.id, completed.targetLanguageID == target.id else { continue }
            recent.append(completed.sourceText)
            if recent.count == 2 { break }
        }
        let context = recent.reversed().joined(separator: "\n")
        return HyMTTranslationOptions(terminology: terminology, context: String(context.suffix(800)))
    }

    nonisolated static func translationSegmentGroups(from text: String, options: AppleTranslationOptions = .init()) -> [[String]] {
        TranscriptTextProcessor.paragraphParts(from: text)
            .map { translationSegments(from: $0, options: options) }
            .filter { !$0.isEmpty }
    }

    nonisolated static func organizedTranslationSegment(_ text: String, language: LanguageOption, options: AppleTranslationOptions) -> String {
        guard options.protectedRanges(in: text).isEmpty else { return text }
        return TranscriptTextProcessor.organizeTranscript(text, languageID: language.id)
    }

    nonisolated private static func translationSegments(from paragraph: String, options: AppleTranslationOptions) -> [String] {
        paragraph
            .split(separator: "\n", omittingEmptySubsequences: true)
            .flatMap { splitTranslationSegment(String($0), options: options) }
    }

    nonisolated private static func splitTranslationSegment(_ text: String, options: AppleTranslationOptions) -> [String] {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return [] }
        guard trimmedText.utf16.count > 240 else { return [trimmedText] }

        var segments: [String] = []
        var current = ""
        let protectedRanges = options.protectedRanges(in: trimmedText)

        for index in trimmedText.indices {
            let character = trimmedText[index]
            current.append(character)
            let shouldBreakAtSentence = ".!?。！？".contains(character)
                && current.utf16.count >= 80
            let shouldBreakAtWhitespace = character.isWhitespace
                && current.utf16.count >= 240

            let boundary = trimmedText.index(after: index)
            let splitsProtectedTerm = protectedRanges.contains { $0.lowerBound < boundary && boundary < $0.upperBound }
            if (shouldBreakAtSentence || shouldBreakAtWhitespace) && !splitsProtectedTerm {
                let segment = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !segment.isEmpty {
                    segments.append(segment)
                }
                current = ""
            }
        }

        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty {
            segments.append(tail)
        }
        return segments
    }

    private func translationCacheKeyPrefix(
        source: LanguageOption,
        target: LanguageOption,
        options: AppleTranslationOptions,
        hyMTOptions: HyMTTranslationOptions
    ) -> String {
        // 구분 문자가 포함된 용어도 서로 다른 설정과 같은 캐시 키가 되지 않게 한다.
        let policy = isUsingAppleTextTranslation ? ([options.effectiveQuality.rawValue] + options.normalizedProtectedTerms)
            .map { "\($0.utf8.count):\($0)" }.joined() : ""
        let engineID = translationEngineCacheID(hyMTOptions: hyMTOptions)
        return "\(source.id)\t\(target.id)\t\(engineID)\t\(policy)\t"
    }

    private func translationEngineCacheID(hyMTOptions: HyMTTranslationOptions) -> String {
        if isUsingHyMT { return "hymt2:\(HyMTModelStore.revision):\(hyMTOptions.cacheID)" }
        if openAITranslationModel.isEnabled {
            return "openai:\(openAITranslationModel.id)"
        }
        return "apple:\(selectedModel.id)"
    }

    private func cacheTranslatedSegment(_ segment: String, forKey key: String) {
        guard !isUsingHyMT else { return }
        translationSegmentCache.insert(segment, forKey: key)
    }

    private func resetTranslationCache() {
        if settingsBatchDepth > 0 {
            batchNeedsResetTranslationCache = true
            return
        }
        translationSegmentCache.removeAll()
    }

    private func updateRealtimeTranslationSourceTranscript(_ text: String) {
        guard isRunning, !isPaused else { return }
        guard isUsingOpenAIRealtimeTranslation else { return }

        guard !realtimeTranslationSourceText.isEmpty
            || text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return }

        realtimeTranslationSourceText = accumulatedRealtimeText(
            current: realtimeTranslationSourceText,
            next: text
        )
        refreshOpenAIRealtimeTranslationLine()
    }

    private func appendRealtimeTranslationOnly(_ text: String) {
        guard isRunning, !isPaused else { return }
        guard isUsingOpenAIRealtimeTranslation else { return }

        guard !realtimeTranslationOnlyText.isEmpty
            || text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return }

        realtimeTranslationOnlyText = accumulatedRealtimeText(
            current: realtimeTranslationOnlyText,
            next: text
        )
        refreshOpenAIRealtimeTranslationLine()
    }

    private func refreshOpenAIRealtimeTranslationLine() {
        let inputText = realtimeTranslationSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let translatedText = realtimeTranslationOnlyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !inputText.isEmpty || !translatedText.isEmpty else { return }
        if !inputText.isEmpty { captionTiming.markSource() }
        if !translatedText.isEmpty { captionTiming.markTranslation() }

        lastRecognizedText = inputText.isEmpty ? translatedText : inputText
        lastRecognitionAt = Date()
        transcriptCleanupTask?.cancel()

        let isFinal = max(inputText.utf8.count, translatedText.utf8.count) >= Self.openAIRealtimeCaptionRolloverByteCount
        let sourceText = inputText.isEmpty ? AppText.openAIRealtimeTranslationOnlySource : inputText
        let visibleTranslatedText = translatedText.isEmpty ? AppText.translating : translatedText

        if let currentLineID,
           let index = lineIndex(for: currentLineID) {
            let existingLine = lines[index]
            lines[index] = CaptionLine(
                id: existingLine.id,
                sourceText: sourceText,
                translatedText: visibleTranslatedText,
                translatedSourceText: sourceText,
                createdAt: existingLine.createdAt,
                isFinal: isFinal,
                revision: existingLine.revision + 1,
                usesLongSessionDisplay: usesLongSessionMode,
                reusingDisplayFrom: existingLine
            )
        } else {
            let line = CaptionLine(
                sourceText: sourceText,
                translatedText: visibleTranslatedText,
                translatedSourceText: sourceText,
                createdAt: Date(),
                isFinal: isFinal,
                revision: 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            currentLineID = line.id
            appendLine(line)
        }

        if !inputText.isEmpty {
            presentFloatingSourceText(inputText, identity: floatingIdentity(for: currentLineID), lineID: currentLineID)
        }
        if !translatedText.isEmpty {
            stageTranscriptForSave(sourceText, translatedText: translatedText)
            updateFloatingTranslationPresentation(
                translatedText,
                sourceText: sourceText,
                identity: floatingIdentity(for: currentLineID),
                lineID: currentLineID
            )
            speakTranslatedDeltaIfNeeded(translatedText)
        }
        if isFinal {
            currentLineID = nil
            if !inputText.isEmpty { realtimeTranslationSourceText = "" }
            if !translatedText.isEmpty { realtimeTranslationOnlyText = "" }
        }
    }

    private func updateGeminiLiveInputTranscript(_ text: String) {
        guard isRunning, !isPaused else { return }
        guard isUsingGeminiTranslation, !text.isEmpty else { return }
        guard !geminiLiveInputTranscriptText.isEmpty
            || text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return }

        geminiLiveInputTranscriptText = accumulatedRealtimeText(
            current: geminiLiveInputTranscriptText,
            next: text
        )
        refreshGeminiLiveCaptionLine()
    }

    private func updateGeminiLiveOutputTranscript(_ text: String) {
        guard isRunning, !isPaused else { return }
        guard isUsingGeminiTranslation, !text.isEmpty else { return }
        guard !geminiLiveOutputTranscriptText.isEmpty
            || text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return }

        geminiLiveOutputTranscriptText = accumulatedRealtimeText(
            current: geminiLiveOutputTranscriptText,
            next: text
        )
        refreshGeminiLiveCaptionLine()
    }

    func updateGeminiLiveTranscription(_ text: String, isFinal: Bool) {
        guard isRunning, !isPaused, isUsingGeminiTranscriptionMode else { return }

        let sourceText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return }

        lastRecognizedText = sourceText
        lastRecognizedWasFinal = isFinal
        lastRecognitionAt = Date()
        transcriptCleanupTask?.cancel()

        if let currentLineID,
           let index = lineIndex(for: currentLineID) {
            let existingLine = lines[index]
            lines[index] = CaptionLine(
                id: existingLine.id,
                sourceText: sourceText,
                translatedText: "",
                createdAt: existingLine.createdAt,
                isFinal: isFinal,
                revision: existingLine.revision + 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            sourceLanguageByLineID[existingLine.id] = sourceLanguage
        } else {
            let line = CaptionLine(
                sourceText: sourceText,
                translatedText: "",
                createdAt: Date(),
                isFinal: isFinal,
                revision: 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            currentLineID = line.id
            sourceLanguageByLineID[line.id] = sourceLanguage
            appendLine(line)
        }

        stageTranscriptForSave(sourceText)
        presentFloatingSourceText(sourceText, identity: floatingIdentity(for: currentLineID), lineID: currentLineID)

        if isFinal {
            currentLineID = nil
            geminiLiveInputTranscriptText = ""
        }
    }

    private func startMetaTurn(_ turnId: Int32) {
        guard isRunning, !isPaused, isUsingMetaScribe else { return }
        metaActiveTurnID = turnId
    }

    private func updateMetaPartialTranscript(_ text: String) {
        guard isRunning, !isPaused, isUsingMetaScribe, let turnId = metaActiveTurnID else { return }
        let sourceText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return }

        lastRecognizedText = sourceText
        lastRecognizedWasFinal = false
        lastRecognitionAt = Date()
        transcriptCleanupTask?.cancel()
        let speakerLabel = metaTurnSpeakerLabels[turnId]

        let resolvedLineID: UUID
        if let lineID = metaTurnLineIDs[turnId],
           let index = lineIndex(for: lineID) {
            let existingLine = lines[index]
            resolvedLineID = existingLine.id
            lines[index] = CaptionLine(
                id: existingLine.id,
                sourceText: sourceText,
                translatedText: existingLine.translatedText,
                translatedSourceText: existingLine.translatedSourceText,
                createdAt: existingLine.createdAt,
                isFinal: false,
                revision: existingLine.revision + 1,
                speakerLabel: speakerLabel,
                usesLongSessionDisplay: usesLongSessionMode
            )
        } else {
            let line = CaptionLine(
                sourceText: sourceText,
                translatedText: AppText.translating,
                createdAt: Date(),
                isFinal: false,
                revision: 1,
                speakerLabel: speakerLabel,
                usesLongSessionDisplay: usesLongSessionMode
            )
            resolvedLineID = line.id
            metaTurnLineIDs[turnId] = line.id
            sourceLanguageByLineID[line.id] = sourceLanguage
            appendLine(line)
        }
        presentFloatingSourceText(sourceText, identity: floatingIdentity(for: resolvedLineID), lineID: resolvedLineID)
    }

    private func labelMetaSpeaker(_ label: String) {
        guard isRunning, !isPaused, isUsingMetaScribe, let turnId = metaActiveTurnID else { return }
        metaTurnSpeakerLabels[turnId] = label
        guard let lineID = metaTurnLineIDs[turnId],
              let index = lineIndex(for: lineID)
        else {
            return
        }
        let line = lines[index]
        lines[index] = CaptionLine(
            id: line.id,
            sourceText: line.sourceText,
            translatedText: line.translatedText,
            translatedSourceText: line.translatedSourceText,
            createdAt: line.createdAt,
            isFinal: line.isFinal,
            revision: line.revision + 1,
            speakerLabel: label,
            usesLongSessionDisplay: usesLongSessionMode
        )
    }

    private func receiveNariTranscript(_ update: NariTranscriptUpdate, service: NariRealtimeTranscriber?, generation: UInt64) {
        guard let service, service === nariTranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingNariSTT,
              !nariFinalizedItemIDs.contains(update.itemID) else { return }
        let text = update.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let detectedLanguage = update.languageCode.flatMap { code in
            LanguageOption.supported.first { NariTranscriptionModel.languageCode(for: $0) == code }
        }
        let language = detectedLanguage ?? sourceLanguage
        let unknownDetectedLanguage = isNariSourceAutoDetectionEnabled && update.isFinal && detectedLanguage == nil
        let existingIndex = nariTurnLineIDs[update.itemID].flatMap { lineIndex(for: $0) }
        if nariTurnLineIDs[update.itemID] == nil && !nariItemOrder.contains(update.itemID) {
            nariItemOrder.append(update.itemID)
        }
        if update.isFinal { nariFinalizedItemIDs.insert(update.itemID) }

        // 오래된 완료 ID만 비워 늦은 중복과 현재 진행 중 발화를 구분한다.
        while nariItemOrder.count > 256,
              let oldest = nariItemOrder.first, nariFinalizedItemIDs.contains(oldest) {
            nariItemOrder.removeFirst()
            nariFinalizedItemIDs.remove(oldest)
            nariTurnLineIDs.removeValue(forKey: oldest)
        }
        if text.isEmpty {
            if let index = existingIndex {
                let removed = lines[index]
                removeLine(withID: removed.id)
                sourceLanguageByLineID.removeValue(forKey: removed.id)
                nariTurnLineIDs.removeValue(forKey: update.itemID)
                rehydrateFloatingCaptionDisplayFromCurrentLine()
            }
            return
        }
        let previous = existingIndex.map { lines[$0] }
        let line = CaptionLine(
            id: previous?.id ?? UUID(), sourceText: text,
            translatedText: isTranscribeOnlyMode ? "" : (unknownDetectedLanguage ? NariCopy.translationLanguageUnavailable : AppText.translating),
            createdAt: previous?.createdAt ?? Date(), isFinal: update.isFinal,
            revision: (previous?.revision ?? 0) + 1, usesLongSessionDisplay: usesLongSessionMode
        )
        if let index = existingIndex { lines[index] = line } else { appendLine(line) }
        nariTurnLineIDs[update.itemID] = line.id
        sourceLanguageByLineID[line.id] = language
        lastRecognizedText = text
        lastRecognizedWasFinal = update.isFinal
        lastRecognitionAt = Date()
        presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
        if update.isFinal {
            nariSavedTranscriptText = nariSavedTranscriptText.isEmpty ? text : nariSavedTranscriptText + "\n" + text
            stageTranscriptForSave(nariSavedTranscriptText)
            if !isTranscribeOnlyMode, !unknownDetectedLanguage {
                requestTranslation(for: line, source: language, target: targetLanguage, preservesOrdering: true)
            }
        }
    }

    private func receiveSonioxTranscript(_ update: SonioxTranscriptUpdate, service: SonioxRealtimeTranslationService?, generation: UInt64) {
        guard let service, service === sonioxService,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingSoniox else { return }
        switch update.stream {
        case .source:
            guard !sonioxFinalizedSourceItemIDs.contains(update.itemID) else { return }
            let text = update.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let detectedLanguage = update.languageCode.flatMap { code in
                LanguageOption.supported.first { SonioxTranslationModel.languageCode(for: $0) == code }
            }
            let existingIndex = sonioxTurnLineIDs[update.itemID].flatMap { lineIndex(for: $0) }
            if sonioxTurnLineIDs[update.itemID] == nil && !sonioxItemOrder.contains(update.itemID) {
                sonioxItemOrder.append(update.itemID)
            }
            if update.isFinal { sonioxFinalizedSourceItemIDs.insert(update.itemID) }
            while sonioxItemOrder.count > 256,
                  let oldest = sonioxItemOrder.first,
                  sonioxFinalizedSourceItemIDs.contains(oldest),
                  isTranscribeOnlyMode || sonioxFinalizedTranslationItemIDs.contains(oldest) {
                sonioxItemOrder.removeFirst()
                sonioxFinalizedSourceItemIDs.remove(oldest)
                sonioxFinalizedTranslationItemIDs.remove(oldest)
                sonioxTurnLineIDs.removeValue(forKey: oldest)
            }
            guard !text.isEmpty else { return }
            let previous = existingIndex.map { lines[$0] }
            let translatedText = previous?.translatedText ?? (isTranscribeOnlyMode ? "" : AppText.translating)
            let line = CaptionLine(
                id: previous?.id ?? UUID(),
                sourceText: text,
                translatedText: translatedText,
                translatedSourceText: previous?.translatedSourceText ?? "",
                createdAt: previous?.createdAt ?? Date(),
                isFinal: update.isFinal && (isTranscribeOnlyMode || sonioxFinalizedTranslationItemIDs.contains(update.itemID)),
                revision: (previous?.revision ?? 0) + 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            if let index = existingIndex { lines[index] = line } else { appendLine(line) }
            sonioxTurnLineIDs[update.itemID] = line.id
            sourceLanguageByLineID[line.id] = isSonioxSourceAutoDetectionEnabled ? detectedLanguage : sourceLanguage
            lastRecognizedText = text
            lastRecognizedWasFinal = update.isFinal
            lastRecognitionAt = Date()
            captionTiming.markSource()
            presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
            if update.isFinal {
                sonioxSavedSourceText = sonioxSavedSourceText.isEmpty ? text : sonioxSavedSourceText + "\n" + text
                stageTranscriptForSave(sonioxSavedSourceText, translatedText: isTranscribeOnlyMode ? nil : sonioxSavedTranslationText)
            }
        case .translation:
            guard !isTranscribeOnlyMode, !sonioxFinalizedTranslationItemIDs.contains(update.itemID) else { return }
            let text = update.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let existingIndex = sonioxTurnLineIDs[update.itemID].flatMap { lineIndex(for: $0) }
            if sonioxTurnLineIDs[update.itemID] == nil && !sonioxItemOrder.contains(update.itemID) {
                sonioxItemOrder.append(update.itemID)
            }
            if update.isFinal { sonioxFinalizedTranslationItemIDs.insert(update.itemID) }
            while sonioxItemOrder.count > 256,
                  let oldest = sonioxItemOrder.first,
                  sonioxFinalizedSourceItemIDs.contains(oldest),
                  sonioxFinalizedTranslationItemIDs.contains(oldest) {
                sonioxItemOrder.removeFirst()
                sonioxFinalizedSourceItemIDs.remove(oldest)
                sonioxFinalizedTranslationItemIDs.remove(oldest)
                sonioxTurnLineIDs.removeValue(forKey: oldest)
            }
            guard !text.isEmpty else { return }
            let previous = existingIndex.map { lines[$0] }
            let sourceText = previous?.sourceText ?? ""
            let line = CaptionLine(
                id: previous?.id ?? UUID(),
                sourceText: sourceText,
                translatedText: text,
                translatedSourceText: sourceText,
                createdAt: previous?.createdAt ?? Date(),
                isFinal: update.isFinal && sonioxFinalizedSourceItemIDs.contains(update.itemID),
                revision: (previous?.revision ?? 0) + 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            if let index = existingIndex { lines[index] = line } else { appendLine(line) }
            sonioxTurnLineIDs[update.itemID] = line.id
            lastRecognitionAt = Date()
            captionTiming.markTranslation()
            updateFloatingTranslationPresentation(text, sourceText: sourceText, identity: floatingIdentity(for: line.id))
            if update.isFinal {
                sonioxSavedTranslationText = sonioxSavedTranslationText.isEmpty ? text : sonioxSavedTranslationText + "\n" + text
                stageTranscriptForSave(sonioxSavedSourceText, translatedText: sonioxSavedTranslationText)
            }
        }
    }

    private func receiveMistralTranscript(_ update: MistralTranscriptUpdate, service: MistralRealtimeTranscriber?, generation: UInt64) {
        guard !Task.isCancelled, let service, service === mistralTranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingMistralSTT,
              !mistralFinalizedItemIDs.contains(update.itemID) else { return }
        let scalars = update.text.unicodeScalars
        let whitespace = CharacterSet.whitespacesAndNewlines
        let needsTrim = scalars.first.map(whitespace.contains) == true || scalars.last.map(whitespace.contains) == true
        let text = needsTrim ? update.text.trimmingCharacters(in: whitespace) : update.text
        let detectedLanguage = update.languageCode.flatMap { code in
            LanguageOption.supported.first { MistralTranscriptionModel.languageCode(for: $0) == code }
        }
        let language = detectedLanguage ?? sourceLanguage
        let unknownDetectedLanguage = isMistralSourceAutoDetectionEnabled && update.isFinal && detectedLanguage == nil
        let existingIndex = mistralTurnLineIDs[update.itemID].flatMap { lineIndex(for: $0) }
        if mistralTurnLineIDs[update.itemID] == nil && !mistralItemOrder.contains(update.itemID) {
            mistralItemOrder.append(update.itemID)
        }
        if update.isFinal { mistralFinalizedItemIDs.insert(update.itemID) }

        while mistralItemOrder.count > 256,
              let oldest = mistralItemOrder.first, mistralFinalizedItemIDs.contains(oldest) {
            mistralItemOrder.removeFirst()
            mistralFinalizedItemIDs.remove(oldest)
            mistralTurnLineIDs.removeValue(forKey: oldest)
        }
        if text.isEmpty {
            if let index = existingIndex {
                let removed = lines[index]
                removeLine(withID: removed.id)
                sourceLanguageByLineID.removeValue(forKey: removed.id)
                mistralTurnLineIDs.removeValue(forKey: update.itemID)
                rehydrateFloatingCaptionDisplayFromCurrentLine()
            }
            return
        }
        let previous = existingIndex.map { lines[$0] }
        let lineLanguage = isMistralSourceAutoDetectionEnabled ? detectedLanguage : language
        if !update.isFinal, let previous, previous.sourceText.utf8.count == text.utf8.count,
           previous.sourceText == text,
           sourceLanguageByLineID[previous.id] == lineLanguage {
            return
        }
        let line = CaptionLine(
            id: previous?.id ?? UUID(), sourceText: text,
            translatedText: isTranscribeOnlyMode ? "" : (unknownDetectedLanguage ? MistralCopy.translationLanguageUnavailable : AppText.translating),
            createdAt: previous?.createdAt ?? Date(), isFinal: update.isFinal,
            revision: (previous?.revision ?? 0) + 1, usesLongSessionDisplay: usesLongSessionMode
        )
        if let index = existingIndex { lines[index] = line } else { appendLine(line) }
        mistralTurnLineIDs[update.itemID] = line.id
        sourceLanguageByLineID[line.id] = lineLanguage
        lastRecognizedText = text
        lastRecognizedWasFinal = update.isFinal
        lastRecognitionAt = Date()
        presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
        if update.isFinal {
            mistralSavedTranscriptText = mistralSavedTranscriptText.isEmpty ? text : mistralSavedTranscriptText + "\n" + text
            stageTranscriptForSave(mistralSavedTranscriptText)
            if !isTranscribeOnlyMode, !unknownDetectedLanguage {
                requestTranslation(for: line, source: language, target: targetLanguage, preservesOrdering: true)
            }
        }
    }

    private func receiveGrokTranscript(_ update: GrokTranscriptUpdate, service: GrokRealtimeTranscriber?, generation: UInt64) {
        guard let service, service === grokTranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingGrokSTT,
              !grokFinalizedItemIDs.contains(update.itemID) else { return }
        let text = update.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let detectedLanguage = update.languageCode.flatMap { code in
            LanguageOption.supported.first { GrokTranscriptionModel.languageCode(for: $0) == code }
        }
        let language = detectedLanguage ?? sourceLanguage
        let unknownDetectedLanguage = isGrokSourceAutoDetectionEnabled && update.isFinal && detectedLanguage == nil
        let existingIndex = grokTurnLineIDs[update.itemID].flatMap { lineIndex(for: $0) }
        if grokTurnLineIDs[update.itemID] == nil && !grokItemOrder.contains(update.itemID) {
            grokItemOrder.append(update.itemID)
        }
        if update.isFinal { grokFinalizedItemIDs.insert(update.itemID) }

        // 오래된 완료 ID만 비워 늦은 중복과 현재 진행 중 발화를 구분한다.
        while grokItemOrder.count > 256,
              let oldest = grokItemOrder.first, grokFinalizedItemIDs.contains(oldest) {
            grokItemOrder.removeFirst()
            grokFinalizedItemIDs.remove(oldest)
            grokTurnLineIDs.removeValue(forKey: oldest)
        }
        if text.isEmpty {
            if let index = existingIndex {
                let removed = lines[index]
                removeLine(withID: removed.id)
                sourceLanguageByLineID.removeValue(forKey: removed.id)
                grokTurnLineIDs.removeValue(forKey: update.itemID)
                rehydrateFloatingCaptionDisplayFromCurrentLine()
            }
            return
        }
        let previous = existingIndex.map { lines[$0] }
        let line = CaptionLine(
            id: previous?.id ?? UUID(), sourceText: text,
            translatedText: isTranscribeOnlyMode ? "" : (unknownDetectedLanguage ? GrokCopy.translationLanguageUnavailable : AppText.translating),
            createdAt: previous?.createdAt ?? Date(), isFinal: update.isFinal,
            revision: (previous?.revision ?? 0) + 1, usesLongSessionDisplay: usesLongSessionMode
        )
        if let index = existingIndex { lines[index] = line } else { appendLine(line) }
        grokTurnLineIDs[update.itemID] = line.id
        sourceLanguageByLineID[line.id] = isGrokSourceAutoDetectionEnabled ? detectedLanguage : language
        lastRecognizedText = text
        lastRecognizedWasFinal = update.isFinal
        lastRecognitionAt = Date()
        presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
        if update.isFinal {
            grokSavedTranscriptText = grokSavedTranscriptText.isEmpty ? text : grokSavedTranscriptText + "\n" + text
            stageTranscriptForSave(grokSavedTranscriptText)
            if !isTranscribeOnlyMode, !unknownDetectedLanguage {
                requestTranslation(for: line, source: language, target: targetLanguage, preservesOrdering: true)
            }
        }
    }

    private func receiveAzureMAIPartial(_ text: String, service: AzureMAITranscriber?, generation: UInt64) {
        guard let service, service === azureMAITranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingAzureMAI else { return }
        let existingIndex = azurePartialLineID.flatMap { lineIndex(for: $0) }
        let previous = existingIndex.map { lines[$0] }
        let line = CaptionLine(id: previous?.id ?? UUID(), sourceText: text,
                               translatedText: AppText.translating, createdAt: previous?.createdAt ?? Date(),
                               isFinal: false, revision: (previous?.revision ?? 0) + 1,
                               usesLongSessionDisplay: usesLongSessionMode)
        if let index = existingIndex { lines[index] = line }
        else if !text.isEmpty { appendLine(line) }
        azurePartialLineID = line.id
        presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
    }

    private func receiveAzureMAI(_ result: Result<String, AzureMAIError>, service: AzureMAITranscriber?, generation: UInt64) {
        guard let service, service === azureMAITranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingAzureMAI else { return }
        switch result {
        case .failure(let error):
            azureFinishTask?.cancel()
            isFinishingAzureMAI = false
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: error.localizedDescription)
        case .success(let text):
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                if let id = azurePartialLineID {
                    removeLine(withID: id)
                    sourceLanguageByLineID.removeValue(forKey: id)
                }
                azurePartialLineID = nil
                rehydrateFloatingCaptionDisplayFromCurrentLine()
                return
            }
            let existingIndex = azurePartialLineID.flatMap { lineIndex(for: $0) }
            let previous = existingIndex.map { lines[$0] }
            let line = CaptionLine(id: previous?.id ?? UUID(), sourceText: text, translatedText: AppText.translating,
                                   createdAt: previous?.createdAt ?? Date(), isFinal: true, revision: (previous?.revision ?? 0) + 1,
                                   usesLongSessionDisplay: usesLongSessionMode)
            if let index = existingIndex { lines[index] = line }
            else { appendLine(line) }
            azurePartialLineID = nil
            sourceLanguageByLineID[line.id] = sourceLanguage
            lastRecognizedText = text
            lastRecognizedWasFinal = true
            lastRecognitionAt = Date()
            presentFloatingSourceText(text, identity: floatingIdentity(for: line.id), lineID: line.id)
            azureSavedTranscriptText = azureSavedTranscriptText.isEmpty ? text : azureSavedTranscriptText + "\n" + text
            stageTranscriptForSave(azureSavedTranscriptText)
            requestTranslation(for: line, source: sourceLanguage, target: targetLanguage)
        }
    }

    private func receiveCohere(
        _ result: Result<String, CohereLiveError>,
        isFinal: Bool = true,
        service: CohereLiveTranscriber?,
        generation: UInt64
    ) {
        guard let service, service === cohereTranscriber,
              pipelineLifecycle.acceptsSample(generation: generation), isRunning, isUsingCohere,
              isFinal || (!isPaused && !isFinishingCohere) else { return }
        switch result {
        case .failure(let error):
            cohereFinishTask?.cancel()
            isFinishingCohere = false
            pipelineLifecycle.stop()
            finishPipeline(statusOverride: error.localizedDescription)
        case .success(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                if isFinal { discardCoherePreview() }
                return
            }
            let existingIndex = coherePreviewLineID.flatMap { lineIndex(for: $0) }
            let previous = existingIndex.map { lines[$0] }
            if let prefix = coherePreviewPrefix,
               isFinal || !CohereTranslationPreview.matches(prefix, in: trimmed, language: sourceLanguage) {
                cancelCoherePreviewTranslation()
            }
            if !isFinal, let previous, trimmed == previous.sourceText {
                if coherePreviewTranslationEnabled {
                    requestCoherePreviewTranslation(for: previous, previous: trimmed, generation: generation)
                }
                return
            }
            let detectedLanguage = isFinal && isCohereSourceAutoDetectionEnabled
                ? Self.detectLanguageOption(for: trimmed, candidates: CohereLanguage.languageOptions)
                : nil
            let resolvedSource = isCohereSourceAutoDetectionEnabled ? detectedLanguage : sourceLanguage
            let translationText: String
            if !isFinal || isTranscribeOnlyMode {
                translationText = coherePreviewPrefix == nil ? "" : (previous?.translatedText ?? "")
            } else {
                translationText = resolvedSource == nil ? CohereCopy.translationLanguageUnavailable : AppText.translating
            }
            let line = CaptionLine(
                id: previous?.id ?? UUID(),
                sourceText: trimmed,
                translatedText: translationText,
                createdAt: previous?.createdAt ?? Date(),
                isFinal: isFinal,
                isTranslationPreview: !isFinal && !translationText.isEmpty,
                revision: (previous?.revision ?? 0) + 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            if let existingIndex { lines[existingIndex] = line }
            else { appendLine(line) }
            coherePreviewLineID = isFinal ? nil : line.id
            lastRecognizedText = trimmed
            lastRecognizedWasFinal = isFinal
            lastRecognitionAt = Date()
            presentFloatingSourceText(trimmed, identity: floatingIdentity(for: line.id), lineID: line.id)
            PipelineDiagnostics.record(
                isFinal ? "cohere.final.displayed" : "cohere.preview.displayed",
                sessionID: diagnosticsSessionID,
                lineID: line.id
            )
            guard isFinal else {
                if coherePreviewTranslationEnabled, let previous {
                    requestCoherePreviewTranslation(for: line, previous: previous.sourceText, generation: generation)
                }
                return
            }
            sourceLanguageByLineID[line.id] = resolvedSource
            cohereSavedTranscriptText = cohereSavedTranscriptText.isEmpty ? trimmed : cohereSavedTranscriptText + "\n" + trimmed
            stageTranscriptForSave(cohereSavedTranscriptText)
            if !isTranscribeOnlyMode, let resolvedSource {
                requestTranslation(for: line, source: resolvedSource, target: targetLanguage, preservesOrdering: true)
            }
        }
    }

    private func requestCoherePreviewTranslation(for line: CaptionLine, previous: String, generation: UInt64) {
        guard coherePreviewPrefix == nil, supportsCoherePreviewTranslation, isUsingAppleTextTranslation,
              sourceLanguage != targetLanguage, translationTask == nil,
              let prefix = CohereTranslationPreview.stablePrefix(
                  previous: previous, current: line.sourceText, language: sourceLanguage
              ) else { return }

        // 별도 번역 세션을 사용한다. 확정 요청은 임시 번역을 기다리거나 결과를 재사용하지 않는다.
        coherePreviewPrefix = prefix
        let source = sourceLanguage
        let target = targetLanguage
        let options = appleTranslationOptions
        let model = selectedModel
        let previewTranslator = coherePreviewTranslator
        let lineID = line.id
        coherePreviewTranslationTask = Task(priority: .utility) { @MainActor [weak self] in
            guard !Task.isCancelled else { return }
            let translated: String
            do {
#if DEBUG
                if let override = self?.cohereTranslationForTesting {
                    translated = try await override(prefix)
                } else {
                    translated = try await previewTranslator.translate(prefix, source: source, target: target, model: model, options: options)
                }
#else
                translated = try await previewTranslator.translate(prefix, source: source, target: target, model: model, options: options)
#endif
            } catch {
                // 임시 번역 실패가 확정 전사와 번역을 중단하지 않게 한다.
                return
            }
            guard !Task.isCancelled, !translated.isEmpty, translated != prefix,
                  let self, self.pipelineLifecycle.acceptsSample(generation: generation),
                  self.isRunning, !self.isPaused, !self.isFinishingCohere, self.isUsingCohere,
                  self.sourceLanguage == source, self.targetLanguage == target,
                  self.coherePreviewLineID == lineID, self.coherePreviewPrefix == prefix,
                  let index = self.lineIndex(for: lineID), !self.lines[index].isFinal else { return }
            let current = self.lines[index]
            self.lines[index] = CaptionLine(
                id: lineID, sourceText: current.sourceText, translatedText: translated,
                createdAt: current.createdAt, isFinal: false, isTranslationPreview: true,
                revision: current.revision + 1, usesLongSessionDisplay: self.usesLongSessionMode
            )
            self.captionTiming.markTranslation()
            PipelineDiagnostics.record("cohere.preview.translation", sessionID: self.diagnosticsSessionID, lineID: lineID)
        }
    }

    private func cancelCoherePreviewTranslation() {
        coherePreviewTranslationTask?.cancel()
        coherePreviewTranslationTask = nil
        coherePreviewPrefix = nil
    }

    private func discardCoherePreview() {
        cancelCoherePreviewTranslation()
        guard let lineID = coherePreviewLineID else { return }
        coherePreviewLineID = nil
        removeLine(withID: lineID)
        rehydrateFloatingCaptionDisplayFromCurrentLine()
    }

    nonisolated static func detectLanguageOption(
        for text: String,
        candidates: [LanguageOption] = LanguageOption.supported
    ) -> LanguageOption? {
        guard let language = NLLanguageRecognizer.dominantLanguage(for: text) else { return nil }
        let code = language.rawValue.lowercased().split(separator: "-").first.map(String.init) ?? language.rawValue.lowercased()
        return candidates.first { option in
            option.id.lowercased().split(separator: "-").first.map(String.init) == code
        }
    }

    private func completeMetaTurn(_ turnId: Int32, transcript: String) {
        guard isRunning, !isPaused, isUsingMetaScribe else { return }
        let sourceText = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else { return }
        let speakerLabel = metaTurnSpeakerLabels[turnId]
        let line: CaptionLine
        if let lineID = metaTurnLineIDs[turnId],
           let index = lineIndex(for: lineID) {
            let existingLine = lines[index]
            line = CaptionLine(
                id: existingLine.id,
                sourceText: sourceText,
                translatedText: AppText.translating,
                createdAt: existingLine.createdAt,
                isFinal: true,
                revision: existingLine.revision + 1,
                speakerLabel: speakerLabel,
                usesLongSessionDisplay: usesLongSessionMode
            )
            lines[index] = line
        } else {
            line = CaptionLine(
                sourceText: sourceText,
                translatedText: AppText.translating,
                createdAt: Date(),
                isFinal: true,
                revision: 1,
                speakerLabel: speakerLabel,
                usesLongSessionDisplay: usesLongSessionMode
            )
            metaTurnLineIDs[turnId] = line.id
            appendLine(line)
        }
        sourceLanguageByLineID[line.id] = sourceLanguage
        lastRecognizedText = sourceText
        lastRecognizedWasFinal = true
        lastRecognitionAt = Date()
        presentFloatingSourceText(sourceText, identity: floatingIdentity(for: line.id), lineID: line.id)

        let savedTurn = speakerLabel.map { "\($0): \(sourceText)" } ?? sourceText
        metaSavedTranscriptText = metaSavedTranscriptText.isEmpty
            ? savedTurn
            : metaSavedTranscriptText + "\n" + savedTurn
        stageTranscriptForSave(metaSavedTranscriptText)
        requestTranslation(for: line, source: sourceLanguage, target: targetLanguage)

        if metaActiveTurnID == turnId {
            metaActiveTurnID = nil
        }
    }

    private func accumulatedRealtimeText(current: String, next: String) -> String {
        if next.hasPrefix(current) {
            return next
        }
        if current.hasSuffix(next) {
            return current
        }
        return current + next
    }

    private func refreshGeminiLiveCaptionLine() {
        let inputText = geminiLiveInputTranscriptText.trimmingCharacters(in: .whitespacesAndNewlines)
        let outputText = geminiLiveOutputTranscriptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !inputText.isEmpty || !outputText.isEmpty else { return }
        if !inputText.isEmpty { captionTiming.markSource() }
        if !outputText.isEmpty { captionTiming.markTranslation() }

        hasGeminiLiveCaptionStream = true
        lastRecognizedText = inputText.isEmpty ? outputText : inputText
        lastRecognitionAt = Date()
        transcriptCleanupTask?.cancel()

        let isFinal = max(inputText.utf8.count, outputText.utf8.count) >= Self.geminiLiveCaptionRolloverByteCount
        let presentationSource = inputText.isEmpty ? AppText.geminiLiveTranslationSource : inputText
        let sourceText = inputText.isEmpty
            ? (isFinal ? "" : presentationSource)
            : geminiLiveInputTranscriptText
        let translatedText = outputText.isEmpty
            ? (isFinal ? "" : AppText.translating)
            : geminiLiveOutputTranscriptText

        if let currentLineID,
           let index = lineIndex(for: currentLineID) {
            let existingLine = lines[index]
            lines[index] = CaptionLine(
                id: existingLine.id,
                sourceText: sourceText,
                translatedText: translatedText,
                translatedSourceText: sourceText,
                createdAt: existingLine.createdAt,
                isFinal: isFinal,
                revision: existingLine.revision + 1,
                usesLongSessionDisplay: usesLongSessionMode,
                reusingDisplayFrom: existingLine
            )
            sourceLanguageByLineID[existingLine.id] = sourceLanguage
        } else {
            let line = CaptionLine(
                sourceText: sourceText,
                translatedText: translatedText,
                translatedSourceText: sourceText,
                createdAt: Date(),
                isFinal: isFinal,
                revision: 1,
                usesLongSessionDisplay: usesLongSessionMode
            )
            currentLineID = line.id
            sourceLanguageByLineID[line.id] = sourceLanguage
            appendLine(line)
        }

        if !inputText.isEmpty {
            stageTranscriptForSave(inputText, translatedText: outputText)
            presentFloatingSourceText(inputText, identity: floatingIdentity(for: currentLineID))
        }
        if !outputText.isEmpty {
            updateFloatingTranslationPresentation(outputText, sourceText: presentationSource, identity: floatingIdentity(for: currentLineID))
        }
        if isFinal {
            currentLineID = nil
            if !inputText.isEmpty { geminiLiveInputTranscriptText = "" }
            if !outputText.isEmpty { geminiLiveOutputTranscriptText = "" }
        }
    }

    // 이미 대기하는 번역이나 읽어주기, 확정 후 교정이 있는 경우 기존 순서를 유지한다.
    private var canStartShortAppleReply: Bool {
        !appleFastCaptionsEnabled && appleTranslationQuality == .realtime
            && !isDubbingEnabled && !isJevSelectionEnabled
            && activeTranslationRequest == nil && latestTranslationRequest == nil
            && orderedTranslationRequests.isEmpty && canUseAppleFastCaptions
    }

    private func requestTranslationForAppleRecognition(
        for line: CaptionLine,
        source: LanguageOption,
        target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata?
    ) {
        guard let metadata else {
            requestTranslation(for: line, source: source, target: target)
            return
        }

        let decision = appleRecognitionTranslationPolicy.receive(
            sourceText: line.sourceText,
            lineID: line.id,
            metadata: metadata,
            now: Date(),
            canStartShortReply: line.id == currentLineID && canStartShortAppleReply,
            state: &appleRecognitionTranslationState
        )
        handleAppleTranslationDecision(
            decision,
            line: line,
            source: source,
            target: target,
            metadata: metadata
        )
    }

    private func handleAppleTranslationDecision(
        _ decision: AppleRecognitionTranslationPolicy.Decision,
        line: CaptionLine,
        source: LanguageOption,
        target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata
    ) {
        switch decision {
        case .requestNow(let identity, let firstRequestAfterSilence):
            appleSmallPartialFlushTasksBySegmentID.removeValue(forKey: identity.segmentKey)?.cancel()
            requestTranslation(
                for: line,
                source: source,
                target: target,
                preservesOrdering: identity.isFinal || firstRequestAfterSilence ? true : nil,
                bypassesDebounce: true,
                force: identity.isFinal,
                appleIdentity: identity,
                jevInput: jevSelectionInput(for: line, source: source, target: target, metadata: metadata)
            )
        case .hold(let until):
            scheduleAppleRecognitionTranslationRetry(
                lineID: line.id,
                source: source,
                target: target,
                metadata: metadata,
                dueAt: until
            )
        case .ignoreStale, .unchanged:
            if metadata.isFinal {
                appleSmallPartialFlushTasksBySegmentID.removeValue(forKey: metadata.segmentID)?.cancel()
            }
        }
    }

    private func cancelAppleSmallPartialFlushTasks() {
        for task in appleSmallPartialFlushTasksBySegmentID.values {
            task.cancel()
        }
        appleSmallPartialFlushTasksBySegmentID.removeAll()
    }

    private func jevSelectionInput(
        for line: CaptionLine, source: LanguageOption, target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata
    ) -> JevTranscriptSelectionInput? {
        guard isUsingJevSelection, metadata.isFinal else { return nil }
        let input = JevTranscriptSelectionInput(
            original: line.sourceText,
            alternatives: metadata.matchesSourceText(line.sourceText) ? metadata.alternatives : [],
            previousContext: lines.reversed().lazy
                .filter { $0.id != line.id && $0.isFinal && self.sourceLanguageByLineID[$0.id] == source }
                .prefix(6).reversed().map(\.sourceText).joined(separator: " "),
            sourceLanguage: source.id, targetLanguage: target.id
        )
        guard JevTranscriptSelector.hasAlternativeCandidates(input) else {
            jevSelectionStatus = JevCopy.status(.noCandidates)
            return nil
        }
        var canSelect = hasJevAPIKey
#if DEBUG
        canSelect = canSelect || jevSelectionForTesting != nil || jevBatchSelectionForTesting != nil
#endif
        guard canSelect else {
            jevSelectionStatus = JevCopy.keyRequired
            return nil
        }
        return input
    }

    private func scheduleAppleRecognitionTranslationRetry(
        lineID: UUID,
        source: LanguageOption,
        target: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata,
        dueAt: Date
    ) {
        let segmentKey = metadata.segmentID
        appleSmallPartialFlushTasksBySegmentID[segmentKey]?.cancel()
        // 화면 갱신으로 작업이 늦게 시작돼도 이미 지난 무음 구간을 다시 기다리지 않는다.
        let deadline = ContinuousClock.now.advanced(by: .seconds(max(0, dueAt.timeIntervalSinceNow)))
        appleSmallPartialFlushTasksBySegmentID[segmentKey] = Task { @MainActor [weak self] in
            if ContinuousClock.now < deadline {
                try? await Task.sleep(until: deadline, tolerance: .milliseconds(1), clock: .continuous)
            }
            guard let self, !Task.isCancelled else { return }
            self.appleSmallPartialFlushTasksBySegmentID.removeValue(forKey: segmentKey)
            guard self.isRunning, !self.isPaused else { return }
            guard let index = self.lineIndex(for: lineID) else { return }
            guard self.appleSpeechSegmentIDByLineID[lineID] == metadata.segmentID,
                  !self.lines[index].isFinal || metadata.isFinal
            else {
                return
            }
            self.requestTranslationForAppleRecognition(
                for: self.lines[index],
                source: source,
                target: target,
                metadata: metadata
            )
        }
    }

    private func updateAppleSpeechIdentity(
        lineID: UUID,
        metadata: AppleSpeechRecognitionMetadata?
    ) {
        guard let metadata else { return }
        if metadata.isFinal {
            unfinishedAppleLineBySegment.removeValue(forKey: metadata.segmentID)
        } else if appleSpeechSegmentIDByLineID[lineID] != metadata.segmentID {
            unfinishedAppleLineBySegment[metadata.segmentID] = lineID
        }
        appleSpeechSegmentIDByLineID[lineID] = metadata.segmentID
        appleSpeechRevisionByLineID[lineID] = metadata.revision
    }

    private func prepareAppleSpeechSegmentForAuthoritativeUpdate(
        sourceText: String,
        language: LanguageOption,
        metadata: AppleSpeechRecognitionMetadata?
    ) {
        guard let metadata else {
            return
        }
        let trimmedSourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSourceText.isEmpty else { return }

        if isFloatingCaptionPresentationActive {
            let identity = FloatingCaptionIdentity.appleSegment(metadata.segmentID)
            // 원문 교체를 유예한 사이에 두 발화가 들어와도 인식 순서는 보존한다.
            if floatingRecognitionIdentity != identity, !isPreviewingFloatingCaptions,
               floatingCaptionDisplayMode != .original, activeAppleCaptionProfile == .realtime {
                floatingAppleCaptionOrder.advance(
                    from: floatingRecognitionIdentity ?? floatingPresentedSourceIdentity, to: identity,
                    window: floatingStabilityProfile.translationHoldTimeout
                )
            }
            floatingRecognitionIdentity = identity
        }

        if let currentLineID,
           let currentSegmentID = appleSpeechSegmentIDByLineID[currentLineID],
           currentSegmentID != metadata.segmentID {
            self.currentLineID = nil
            committedSourceText = ""
            currentPartialText = ""
            currentPartialLanguage = nil
            pendingParagraphBreakBeforePartial = false
            floatingCommittedSourceText = ""
            floatingCurrentPartialText = ""
            pendingFloatingParagraphBreakBeforePartial = false
        }

        currentPartialText = trimmedSourceText
        currentPartialLanguage = language
        setFloatingCurrentPartialText(trimmedSourceText)
    }

    private func finalizeAppleSpeechSegmentIfNeeded(
        lineID: UUID,
        metadata: AppleSpeechRecognitionMetadata?
    ) {
        guard metadata?.isFinal == true, currentLineID == lineID else { return }
        flushPendingCaptionPresentation()
        commitCurrentPartial()
        currentLineID = nil
        committedSourceText = ""
        currentPartialText = ""
        currentPartialLanguage = nil
        pendingParagraphBreakBeforePartial = false
        floatingCommittedSourceText = ""
        floatingCurrentPartialText = ""
        pendingFloatingParagraphBreakBeforePartial = false
    }

    private func requestTranslation(
        for line: CaptionLine,
        source: LanguageOption,
        target: LanguageOption,
        preservesOrdering: Bool? = nil,
        bypassesDebounce: Bool = false,
        force: Bool = false,
        appleIdentity: AppleTranslationRequestIdentity? = nil,
        jevInput: JevTranscriptSelectionInput? = nil
    ) {
        guard !openAITranslationModel.usesRealtimeAudioTranslation else { return }
        guard !isUsingQwenTranslation, !isUsingSoniox, !isUsingGeminiTranslation else { return }
        guard AppleRecognitionTranslationPolicy.hasTranslatableContent(line.sourceText) else { return }

        guard !isTranscribeOnlyMode else {
            showTranscribeOnlyNoticeForCurrentActivation()
            return
        }

        guard source.id != target.id else {
            markTranslationUnavailable(
                AppText.sameLanguageTranslationUnavailable,
                for: line,
                matching: line.sourceText
            )
            return
        }

        let sourceText = line.sourceText
        let queuedFallbackIndex = appleIdentity.flatMap { _ in
            orderedTranslationRequests.firstIndex { $0.isAppleSilenceFallback && $0.line.id == line.id }
        }
        let active = activeTranslationRequest?.request
        let replacesActiveFallback = appleIdentity != nil && active?.isAppleSilenceFallback == true && active?.line.id == line.id
        let replacementIndex = replacesActiveFallback ? 0 : queuedFallbackIndex
        let preservesOrdering = replacementIndex != nil
            || (preservesOrdering ?? (isUsingMetaScribe || isUsingAzureMAI || isUsingNariSTT || isUsingGrokSTT || isUsingMistralSTT || isUsingCohere))
        if let index = queuedFallbackIndex {
            let previous = orderedTranslationRequests.remove(at: index)
            recordTranslationEvent("translation.superseded", request: previous)
        }
        if !isUsingHyMT,
           line.isFinal || appleIdentity?.isFinal == true,
           jevInput == nil,
           line.translatedSourceText == sourceText,
           !line.translatedText.isEmpty,
           line.translatedText != AppText.translating,
           !unavailableTranslationLineIDs.contains(line.id) {
            if let index = lineIndex(for: line.id), !lines[index].isFinal {
                let existing = lines[index]
                lines[index] = CaptionLine(
                    id: existing.id,
                    sourceText: existing.sourceText,
                    translatedText: existing.translatedText,
                    translatedSourceText: existing.translatedSourceText,
                    createdAt: existing.createdAt,
                    isFinal: true,
                    revision: existing.revision + 1,
                    speakerLabel: existing.speakerLabel,
                    usesLongSessionDisplay: usesLongSessionMode
                )
            }
            if pendingTranslationSourceText == sourceText {
                pendingTranslationSourceText = ""
            }
            if isUsingHyMT {
                completedHyMTTranslations[line.id] = CompletedHyMTTranslation(
                    sourceText: sourceText,
                    translatedText: line.translatedText,
                    sourceLanguageID: (sourceLanguageByLineID[line.id] ?? source).id,
                    targetLanguageID: target.id
                )
            }
            speakTranslatedDeltaIfNeeded(line.translatedText, isFinal: true, appleLineID: appleIdentity != nil || isUsingNariSTT || appleSpeechSegmentIDByLineID[line.id] != nil ? line.id : nil, settledRevision: true)
            return
        }
        if appleIdentity?.isFinal == true, jevInput == nil,
           let active = activeTranslationRequest,
           active.request.line.id == line.id,
           active.request.sourceText == sourceText,
           active.request.source == source, active.request.target == target,
           active.request.appleIdentity?.segmentID == appleIdentity?.segmentID,
           acceptsTranslationUpdates(for: active.request) {
            // 확정 원문보다 짧은 대기 partial이 나중에 번역을 덮지 않도록 같은 구간에서 제거한다.
            if let pending = latestTranslationRequest,
               pending.line.id == line.id,
               pending.appleIdentity?.segmentID == appleIdentity?.segmentID {
                recordTranslationEvent("translation.superseded", request: pending)
                latestTranslationRequest = nil
                if pendingTranslationSourceText == pending.sourceText {
                    pendingTranslationSourceText = ""
                }
            }
            // 동일 원문의 확정은 진행 중 번역을 재사용한다. 확정 표시는 인식 경로가 이미 적용했다.
            activeTranslationRequest?.hasCoalescedFinal = true
            recordTranslationEvent("translation.coalesced_final", request: active.request, values: ["final": 1])
            return
        }
        if !preservesOrdering {
            guard force || pendingTranslationSourceText != sourceText else { return }
            pendingTranslationSourceText = sourceText
        }
        let now = Date()
        let isFinalOrOrdered = preservesOrdering || line.isFinal || appleIdentity?.isFinal == true
        if isFinalOrOrdered {
            translationBurstStartedAt = .distantPast
            lastUnfinalizedPartialAt = .distantPast
        } else {
            let queueWasBusy = activeTranslationRequest != nil
                || latestTranslationRequest != nil
                || !orderedTranslationRequests.isEmpty
            let hadRecentPartial = lastUnfinalizedPartialAt != .distantPast
                && now.timeIntervalSince(lastUnfinalizedPartialAt) < 0.45
            if queueWasBusy || hadRecentPartial {
                if translationBurstStartedAt == .distantPast {
                    translationBurstStartedAt = now
                }
            } else {
                translationBurstStartedAt = .distantPast
            }
            lastUnfinalizedPartialAt = now
        }
        let request = TranslationRequest(
            generation: translationTaskGeneration,
            pipelineGeneration: pipelineLifecycle.generation,
            line: line,
            sourceText: sourceText,
            translationSourceText: sourceText,
            source: source,
            target: target,
            preservesOrdering: preservesOrdering,
            bypassesDebounce: bypassesDebounce,
            appleIdentity: appleIdentity,
            jevInput: jevInput
        )
        recordTranslationEvent("translation.queued", request: request)
        if preservesOrdering {
            if appleIdentity?.isFinal == true, let pending = latestTranslationRequest,
               pending.line.id == line.id {
                recordTranslationEvent("translation.superseded", request: pending)
                latestTranslationRequest = nil
            }
            // 교정이 도착한 시각이 아니라 원래 발화의 대기 순서를 따른다.
            orderedTranslationRequests.insert(request, at: replacementIndex ?? orderedTranslationRequests.endIndex)
            supersedeActivePartialTranslation(with: request)
        } else {
            if let pending = latestTranslationRequest {
                recordTranslationEvent("translation.superseded", request: pending)
            }
            latestTranslationRequest = request
            supersedeActivePartialTranslation(with: request)
        }

        startTranslationDriverIfNeeded()
    }

    private func startTranslationDriverIfNeeded() {
        guard translationTask == nil, isRunning,
              latestTranslationRequest != nil || !orderedTranslationRequests.isEmpty else { return }
        let driverID = UUID()
        translationDriverID = driverID
        let generation = translationTaskGeneration
        translationTask = Task { @MainActor in
            await processPendingTranslationRequests(generation: generation, driverID: driverID)
        }
    }

    private func processPendingTranslationRequests(generation: Int, driverID: UUID) async {
        defer {
            if translationDriverID == driverID {
                translationOperationTask = nil
                activeTranslationRequest = nil
                translationTask = nil
                translationDriverID = nil
                requeueMissedAppleTranslationsIfIdle()
                startTranslationDriverIfNeeded()
            }
        }
        while !Task.isCancelled, generation == translationTaskGeneration,
              let request = nextTranslationRequest() {
            activeTranslationRequest = ActiveTranslationRequest(request: request)
            let operation = Task { @MainActor [self] in
                try Task.checkCancellation()
                guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }
                let delay = (request.bypassesDebounce || request.preservesOrdering || request.line.isFinal)
                    ? 0
                    : translationDebounceDelay(for: request.sourceText)
                if delay > 0 {
                    try await Task.sleep(for: .milliseconds(delay))
                }
                try Task.checkCancellation()
                guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }

                if !request.preservesOrdering, activeTranslationRequest?.hasCoalescedFinal != true,
                   latestTranslationRequest != nil {
                    finishActiveTranslationRequest("translation.superseded", request: request)
                    throw CancellationError()
                }

                translationBurstStartedAt = .distantPast
                let selectedSourceText = try await selectJevTranscriptIfNeeded(for: request)
                try Task.checkCancellation()
                guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }
                let payload = try await prepareTranslationPayload(
                    selectedSourceText,
                    language: request.source
                )
                try Task.checkCancellation()
                guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }
                if !request.preservesOrdering, activeTranslationRequest?.hasCoalescedFinal != true,
                   latestTranslationRequest != nil {
                    finishActiveTranslationRequest("translation.superseded", request: request)
                    throw CancellationError()
                }
                let startedAt = ProcessInfo.processInfo.systemUptime
                activeTranslationRequest?.startedAtUptime = startedAt
                captionTiming.markQueue(start: startedAt, enqueued: request.enqueuedAtUptime)
                recordTranslationEvent("translation.start", request: request, values: [
                    "queue_ms": max(0, (startedAt - request.enqueuedAtUptime) * 1_000)
                ])
                return try await translateTranscript(
                    payload.sourceText,
                    source: request.source,
                    target: request.target,
                    precomputedParagraphSegments: payload.paragraphSegments,
                    progress: { [weak self] partialText in
                        self?.updateTranslation(
                            partialText,
                            for: request.line,
                            matching: request.sourceText,
                            finalizesRequest: false,
                            appleIdentity: request.appleIdentity,
                            request: request
                        )
                    }
                )
            }
            translationOperationTask = operation
            do {
                // 취소를 무시하는 의존성도 반환할 때까지 슬롯을 유지해 다음 번역과 겹치지 않는다.
                let translatedText = try await operation.value
                let completedAt = ProcessInfo.processInfo.systemUptime
                if acceptsTranslationUpdates(for: request) {
                    updateTranslation(
                        translatedText,
                        for: request.line,
                        matching: request.sourceText,
                        appleIdentity: request.appleIdentity,
                        request: request
                    )
                    finishActiveTranslationRequest("translation.result", request: request, finishedAtUptime: completedAt)
                } else {
                    finishActiveTranslationRequest("translation.cancelled", request: request)
                }
            } catch {
                if error is CancellationError || !acceptsTranslationUpdates(for: request) {
                    finishActiveTranslationRequest("translation.cancelled", request: request)
                } else {
                    if isUsingHyMT { hyMTTranslationFailureMessage = error.localizedDescription }
                    if pendingTranslationSourceText == request.sourceText {
                        pendingTranslationSourceText = ""
                    }
                    markTranslationUnavailable(error.localizedDescription, for: request.line, matching: request.sourceText)
                    finishActiveTranslationRequest("translation.failed", request: request)
                }
            }
            translationOperationTask = nil
            activeTranslationRequest = nil
        }
    }

    /// 다음 구간의 요청에 밀려 취소·폐기된 이전 Apple 줄은 다시 번역 요청이 오지 않아
    /// "번역 중" 상태로 남고 읽어주기도 건너뛴다. 대기열이 비면 최근 줄을 한 번씩 다시 요청한다.
    private func requeueMissedAppleTranslationsIfIdle() {
        guard isRunning, !isPaused, !isTranscribeOnlyMode,
              activeTranslationRequest == nil, latestTranslationRequest == nil,
              orderedTranslationRequests.isEmpty else { return }
        for line in lines.suffix(8) {
            guard line.id != currentLineID,
                  let segmentID = appleSpeechSegmentIDByLineID[line.id],
                  line.translatedSourceText != line.sourceText,
                  !unavailableTranslationLineIDs.contains(line.id)
            else { continue }
            let key = "\(line.id.uuidString)|\(line.sourceText)"
            guard recoveredAppleTranslationKeys.insert(key).inserted else { continue }
            let identity = AppleTranslationRequestIdentity(
                lineID: line.id, sourceText: line.sourceText, segmentID: segmentID,
                revision: appleSpeechRevisionByLineID[line.id] ?? 0, isFinal: true
            )
            requestTranslation(
                for: line, source: sourceLanguageByLineID[line.id] ?? sourceLanguage,
                target: targetLanguage, preservesOrdering: true, bypassesDebounce: true,
                force: true, appleIdentity: identity
            )
        }
        if recoveredAppleTranslationKeys.count > 64 {
            let recent = Set(lines.suffix(8).map { "\($0.id.uuidString)|\($0.sourceText)" })
            recoveredAppleTranslationKeys.formIntersection(recent)
        }
    }

    private func acceptsTranslationUpdates(for request: TranslationRequest) -> Bool {
        !Task.isCancelled
            && request.generation == translationTaskGeneration
            && request.pipelineGeneration == pipelineLifecycle.generation
            && activeTranslationRequest?.request.requestID == request.requestID
            && activeTranslationRequest?.terminalStage == nil
            && translationOperationTask?.isCancelled != true
    }

    private func supersedeActivePartialTranslation(with request: TranslationRequest) {
        // 진행 중인 부분 번역에 같은 원문의 확정이 합쳐지면 요청 생성 당시의 상태만으로 취소할 수 없다.
        guard let active = activeTranslationRequest,
              !active.hasCoalescedFinal,
              !active.request.line.isFinal,
              active.request.appleIdentity?.isFinal != true,
              active.request.generation == request.generation
        else {
            return
        }

        let isFinalReplacement = request.preservesOrdering
            || request.line.isFinal
            || request.appleIdentity?.isFinal == true
        let isDifferentSegment: Bool = {
            if let activeSegmentID = active.request.appleIdentity?.segmentID,
               let requestSegmentID = request.appleIdentity?.segmentID {
                return activeSegmentID != requestSegmentID
            }
            return active.request.line.id != request.line.id
        }()

        if active.request.preservesOrdering {
            // 무음 대기를 마친 짧은 발화의 번역은 같은 발화에 대한 교정만 취소할 수 있다.
            guard active.request.isAppleSilenceFallback, !isDifferentSegment,
                  active.request.sourceText != request.sourceText || request.appleIdentity?.isFinal == true else { return }
        } else {
            let old = active.request.sourceText
            let new = request.sourceText
            let compatible = Self.isCompatibleLiveSource(current: old, requested: new)
                || Self.isCompatibleLiveSource(current: new, requested: old)
            guard isFinalReplacement || isDifferentSegment || !compatible else { return }
        }

        finishActiveTranslationRequest("translation.superseded", request: active.request)
        if pendingTranslationSourceText == active.request.sourceText,
           latestTranslationRequest?.sourceText != active.request.sourceText {
            pendingTranslationSourceText = ""
        }
        translationOperationTask?.cancel()
    }

    private func cancelTranslationRequests() {
        translationTaskGeneration &+= 1
        bufferedJevSelections.removeAll()
        if let pending = latestTranslationRequest {
            recordTranslationEvent("translation.cancelled", request: pending)
        }
        for pending in orderedTranslationRequests {
            recordTranslationEvent("translation.cancelled", request: pending)
        }
        latestTranslationRequest = nil
        orderedTranslationRequests.removeAll()
        if let active = activeTranslationRequest {
            finishActiveTranslationRequest("translation.cancelled", request: active.request)
        }
        translationOperationTask?.cancel()
        translationTask?.cancel()
        // 등록은 driver가 실제 종료될 때 해제한다. 재시작도 실행 중인 의존성 하나만 기다린다.
    }

    private func finishActiveTranslationRequest(_ stage: String, request: TranslationRequest, finishedAtUptime: TimeInterval? = nil) {
        guard let active = activeTranslationRequest,
              active.request.requestID == request.requestID,
              active.terminalStage == nil else { return }
        activeTranslationRequest?.terminalStage = stage
        let now = finishedAtUptime ?? ProcessInfo.processInfo.systemUptime
        var values = ["since_queued_ms": max(0, (now - request.enqueuedAtUptime) * 1_000)]
        if let startedAt = active.startedAtUptime {
            values["elapsed_ms"] = max(0, (now - startedAt) * 1_000)
        }
        recordTranslationEvent(stage, request: request, values: values)
    }

    private func recordTranslationEvent(
        _ stage: String,
        request: TranslationRequest,
        values: [String: Double] = [:]
    ) {
        var enabled = PipelineDiagnostics.isEnabled
#if DEBUG
        enabled = enabled || translationEventForTesting != nil
#endif
        guard enabled else { return }
        var values = values
        values["characters"] = Double(request.sourceText.count)
        if values["final"] == nil {
            let coalescedFinal = activeTranslationRequest?.request.requestID == request.requestID
                && activeTranslationRequest?.hasCoalescedFinal == true
            values["final"] = request.line.isFinal || coalescedFinal ? 1 : 0
        }
#if DEBUG
        translationEventForTesting?(stage, request.requestID, values)
#endif
        PipelineDiagnostics.record(
            stage,
            id: request.requestID.uuidString,
            sessionID: diagnosticsSessionID,
            lineID: request.line.id,
            values: values
        )
    }

    private func nextTranslationRequest() -> TranslationRequest? {
        if !orderedTranslationRequests.isEmpty {
            return orderedTranslationRequests.removeFirst()
        }
        defer { latestTranslationRequest = nil }
        return latestTranslationRequest
    }

#if DEBUG
    func verifyOrderedMetaTranslationLineIDsForTesting(_ lineIDs: [UUID]) -> [UUID] {
        let requests = lineIDs.map { lineID in
            let line = CaptionLine(
                id: lineID,
                sourceText: lineID.uuidString,
                translatedText: "",
                createdAt: Date(),
                isFinal: true
            )
            return TranslationRequest(
                generation: translationTaskGeneration,
                pipelineGeneration: pipelineLifecycle.generation,
                line: line,
                sourceText: line.sourceText,
                translationSourceText: line.sourceText,
                source: sourceLanguage,
                target: targetLanguage,
                preservesOrdering: true,
                bypassesDebounce: false,
                appleIdentity: nil
            )
        }
        orderedTranslationRequests.append(contentsOf: requests)
        var result: [UUID] = []
        while let request = nextTranslationRequest() {
            result.append(request.line.id)
        }
        return result
    }
#endif

    private func selectJevTranscriptIfNeeded(for request: TranslationRequest) async throws -> String {
        guard let input = request.jevInput else { return request.translationSourceText }
        let startedAt = ProcessInfo.processInfo.systemUptime
        let selection: JevTranscriptSelection
        var batchSize = 0
        let reused = bufferedJevSelections.removeValue(forKey: request.requestID)
        if let reused {
            selection = reused
        } else {
            // 전사를 더 모으려고 기다리지 않는다. 현재 요청과 이미 대기 중인 final만 함께 판단한다.
            let pending = bufferedJevSelections.isEmpty
                ? Array(orderedTranslationRequests.lazy.filter {
                    $0.jevInput != nil && $0.appleIdentity?.isFinal == true
                        && $0.generation == request.generation
                        && $0.pipelineGeneration == request.pipelineGeneration
                }.prefix(JevTranscriptSelector.maximumBatchSize - 1))
                : []
            let inputs = [input] + pending.compactMap(\.jevInput)
            batchSize = inputs.count
            let returned = try await performJevSelections(inputs)
            try Task.checkCancellation()
            guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }
            let results = returned.count == inputs.count ? returned : inputs.map {
                JevTranscriptSelection(text: $0.original, outcome: .invalidResponse, confidence: nil)
            }
            selection = results[0]
            for (index, queued) in pending.enumerated() where orderedTranslationRequests.contains(where: {
                $0.requestID == queued.requestID && $0.generation == request.generation
                    && $0.pipelineGeneration == request.pipelineGeneration
            }) {
                bufferedJevSelections[queued.requestID] = results[index + 1]
            }
        }
        try Task.checkCancellation()
        guard acceptsTranslationUpdates(for: request) else { throw CancellationError() }
        jevSelectionStatus = JevCopy.status(selection.outcome)
        recordTranslationEvent("jev.selection", request: request, values: [
            "duration_ms": max(0, (ProcessInfo.processInfo.systemUptime - startedAt) * 1_000),
            "selected": selection.outcome == .selected ? 1 : 0,
            "candidate_count": Double(input.alternatives.count),
            "confidence": selection.confidence ?? -1,
            "batch_size": Double(batchSize),
            "buffered": reused == nil ? 0 : 1
        ])
        return selection.text
    }

    private func performJevSelections(_ inputs: [JevTranscriptSelectionInput]) async throws -> [JevTranscriptSelection] {
#if DEBUG
        if let jevBatchSelectionForTesting {
            return try await jevBatchSelectionForTesting(inputs)
        }
        if let jevSelectionForTesting {
            var results: [JevTranscriptSelection] = []
            for input in inputs { results.append(try await jevSelectionForTesting(input)) }
            return results
        }
#endif
        guard hasJevAPIKey else {
            return inputs.map { JevTranscriptSelection(text: $0.original, outcome: .unavailable, confidence: nil) }
        }
        // 다른 앱의 자격증명은 재사용하지 않는다. 키 조회 실패도 전사 원문으로 복귀한다.
        let key = await Task.detached(priority: .userInitiated) {
            (try? JevAPIKeyStore.readAPIKey()) ?? ""
        }.value
        try Task.checkCancellation()
        return try await jevSelector.selectBatch(inputs, apiKey: key)
    }

    func preparedTranslationSourceText(
        _ sourceText: String,
        language: LanguageOption
    ) async throws -> String {
        guard usesLongSessionMode, !isUsingOpenAIRealtime else { return sourceText }
        if isUsingAppleTextTranslation, !appleTranslationOptions.protectedRanges(in: sourceText).isEmpty {
            return sourceText
        }

        let languageID = language.id
        let organizedSourceText: String
        if sourceText.utf16.count < 2_000 {
            try Task.checkCancellation()
            organizedSourceText = TranscriptTextProcessor.organizeTranscript(sourceText, languageID: languageID)
        } else {
            organizedSourceText = try await Task.detached(priority: .userInitiated) {
                try Task.checkCancellation()
                return TranscriptTextProcessor.organizeTranscript(sourceText, languageID: languageID)
            }.value
        }
        guard !organizedSourceText.isEmpty else { return sourceText }
        return organizedSourceText
    }

    private func prepareTranslationPayload(
        _ sourceText: String,
        language: LanguageOption
    ) async throws -> (sourceText: String, paragraphSegments: [[String]]?) {
#if DEBUG
        let hasTestingOverride = translationForTesting != nil
            || (isUsingAzureMAI && azureTranslationForTesting != nil)
            || (isUsingGrokSTT && grokTranslationForTesting != nil)
            || (isUsingMistralSTT && mistralTranslationForTesting != nil)
            || (isUsingNariSTT && nariTranslationForTesting != nil)
            || (isUsingCohere && cohereTranslationForTesting != nil)
        if hasTestingOverride {
            let prepared = try await preparedTranslationSourceText(sourceText, language: language)
            return (prepared, nil)
        }
#endif
        let translationOptions = appleTranslationOptions
        let shouldOrganize = usesLongSessionMode
            && !isUsingOpenAIRealtime
            && !(isUsingAppleTextTranslation && !translationOptions.protectedRanges(in: sourceText).isEmpty)
        let segmentationOptions = isUsingAppleTextTranslation ? translationOptions : AppleTranslationOptions()
        let languageID = language.id

        if sourceText.utf16.count < 2_000 {
            try Task.checkCancellation()
            let prepared: String
            if shouldOrganize {
                let organized = TranscriptTextProcessor.organizeTranscript(sourceText, languageID: languageID)
                prepared = organized.isEmpty ? sourceText : organized
            } else {
                prepared = sourceText
            }
            let segments = Self.translationSegmentGroups(from: prepared, options: segmentationOptions)
            return (prepared, segments)
        }

        return try await Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let prepared: String
            if shouldOrganize {
                let organized = TranscriptTextProcessor.organizeTranscript(sourceText, languageID: languageID)
                prepared = organized.isEmpty ? sourceText : organized
            } else {
                prepared = sourceText
            }
            try Task.checkCancellation()
            let segments = Self.translationSegmentGroups(from: prepared, options: segmentationOptions)
            return (prepared, segments)
        }.value
    }

    private func translationDebounceDelay(for sourceText: String) -> Int {
        if usesLongSessionMode {
            let sourceLength = sourceText.utf16.count
            if sourceLength >= Self.veryLargeTranscriptTranslationCharacterLimit {
                return 900
            }
            if sourceLength >= Self.largeTranscriptTranslationCharacterLimit {
                return 450
            }
        }

        guard translationBurstStartedAt != .distantPast else { return 0 }
        let burstAge = Date().timeIntervalSince(translationBurstStartedAt)
        return burstAge >= 0.45 ? 0 : 70
    }

    nonisolated static func isCompatibleLiveSource(current: String, requested: String) -> Bool {
        TranscriptTextProcessor.isCompatibleLiveSource(current: current, requested: requested)
    }

    private func updateTranslation(
        _ translatedText: String,
        for line: CaptionLine,
        matching sourceText: String,
        finalizesRequest: Bool = true,
        appleIdentity: AppleTranslationRequestIdentity? = nil,
        request: TranslationRequest? = nil
    ) {
        if let request, !acceptsTranslationUpdates(for: request) { return }
        guard let index = lineIndex(for: line.id) else { return }
        let currentSourceText = lines[index].sourceText
        if let appleIdentity {
            guard let currentIdentity = appleTranslationLineIdentity(for: line.id),
                  appleRecognitionTranslationPolicy.acceptsTranslationResult(
                      request: appleIdentity,
                      current: currentIdentity
                  )
            else {
                if let request {
                    recordTranslationEvent("translation.discard", request: request)
                }
                if finalizesRequest, pendingTranslationSourceText == sourceText {
                    pendingTranslationSourceText = ""
                }
                return
            }
        }
        guard Self.isCompatibleLiveSource(current: currentSourceText, requested: sourceText) else {
            if let request {
                recordTranslationEvent("translation.discard", request: request)
            }
            if finalizesRequest, pendingTranslationSourceText == sourceText {
                pendingTranslationSourceText = ""
            }
            return
        }
        let organizedTranslatedText = Self.organizedTranslationSegment(
            translatedText,
            language: targetLanguage,
            options: isUsingAppleTextTranslation ? appleTranslationOptions : .init()
        )
        unavailableTranslationLineIDs.remove(line.id)
        if isUsingHyMT, finalizesRequest {
            completedHyMTTranslations[line.id] = CompletedHyMTTranslation(
                sourceText: sourceText, translatedText: organizedTranslatedText,
                sourceLanguageID: (sourceLanguageByLineID[line.id] ?? sourceLanguage).id,
                targetLanguageID: targetLanguage.id
            )
        }
        if finalizesRequest, pendingTranslationSourceText == sourceText {
            pendingTranslationSourceText = ""
        }
        // 같은 문구가 진행 중 결과로 먼저 왔어도 확정 순간에는 지나간 발화를 한 번만 보완한다.
        let presentedEarlierFinal = isFloatingCaptionPresentationActive && finalizesRequest
            && lines[index].isFinal && currentSourceText == sourceText
            && presentEarlierAppleFinal(organizedTranslatedText, sourceText: sourceText, request: appleIdentity)
        let appleLine = appleIdentity != nil || appleSpeechSegmentIDByLineID[line.id] != nil
        let scopedID = appleLine || isUsingNariSTT ? line.id : nil
        let matchesSource = sourceText == currentSourceText
        let settled = finalizesRequest && matchesSource && lines[index].isFinal
        func deliverSpeech() {
            guard !appleLine || matchesSource else { return }
            speakTranslatedDeltaIfNeeded(
                organizedTranslatedText, isFinal: appleLine ? settled : finalizesRequest,
                appleLineID: scopedID, settledRevision: settled
            )
        }
        if lines[index].translatedText == organizedTranslatedText,
           lines[index].translatedSourceText == sourceText {
            // 같은 progress/result로 화면과 저장 예약을 다시 만들지 않고 음성의 마지막 조각만 확정한다.
            if finalizesRequest {
                deliverSpeech()
            }
            return
        }
        stageTranscriptForSave(
            isUsingGrokSTT ? grokSavedTranscriptText : (isUsingMistralSTT ? mistralSavedTranscriptText : (isUsingNariSTT ? nariSavedTranscriptText : (isUsingAzureMAI ? azureSavedTranscriptText : (isUsingCohere ? cohereSavedTranscriptText : (isUsingMetaScribe ? metaSavedTranscriptText : currentSourceText))))),
            translatedText: organizedTranslatedText
        )

        lines[index] = CaptionLine(
            id: line.id,
            sourceText: currentSourceText,
            translatedText: organizedTranslatedText,
            translatedSourceText: sourceText,
            createdAt: line.createdAt,
            isFinal: lines[index].isFinal,
            revision: lines[index].revision + 1,
            speakerLabel: lines[index].speakerLabel,
            usesLongSessionDisplay: usesLongSessionMode
        )

        if !organizedTranslatedText.isEmpty { captionTiming.markTranslation() }
        if let request {
            recordTranslationEvent("translation.apply", request: request)
            if activeTranslationRequest?.didApply == false {
                activeTranslationRequest?.didApply = true
                recordTranslationEvent("translation.first_apply", request: request, values: [
                    "since_queued_ms": max(0, (ProcessInfo.processInfo.systemUptime - request.enqueuedAtUptime) * 1_000)
                ])
            }
        }
        if isFloatingCaptionPresentationActive && !presentedEarlierFinal {
            updateFloatingTranslationPresentation(
                organizedTranslatedText,
                sourceText: sourceText,
                identity: floatingIdentity(for: line.id),
                lineID: line.id
            )
        }
        deliverSpeech()
    }

    private func presentEarlierAppleFinal(
        _ translation: String, sourceText: String, request: AppleTranslationRequestIdentity?
    ) -> Bool {
        guard let request, let segmentID = request.segmentID,
              !translation.isEmpty, translation != AppText.translating,
              !isPreviewingFloatingCaptions, floatingCaptionDisplayMode != .original,
              floatingRecognitionIdentity != .appleSegment(segmentID),
              activeAppleCaptionProfile == .realtime,
              floatingAppleCaptionOrder.takeFinal(for: .appleSegment(segmentID)) else { return false }

        setFloatingDisplayTranslation(
            translation, sourceText: sourceText, resetsDwell: true,
            identity: .appleSegment(segmentID), lineID: request.lineID, earlierAppleFinal: true
        )
        if isFloatingTranslationDisplayStale { scheduleFloatingTranslationHoldExpiry() }
        return true
    }

    private func appleTranslationLineIdentity(for lineID: UUID) -> AppleTranslationLineIdentity? {
        guard let index = lineIndex(for: lineID) else { return nil }
        let line = lines[index]
        return AppleTranslationLineIdentity(
            lineID: line.id,
            sourceText: line.sourceText,
            segmentID: appleSpeechSegmentIDByLineID[line.id],
            revision: appleSpeechRevisionByLineID[line.id] ?? 0,
            isFinal: line.isFinal
        )
    }

    private func markTranslationUnavailable(_ message: String, for line: CaptionLine, matching sourceText: String) {
        guard let index = lineIndex(for: line.id) else {
            statusMessage = message
            return
        }
        let currentSourceText = lines[index].sourceText
        guard Self.isCompatibleLiveSource(current: currentSourceText, requested: sourceText) else {
            if lines[index].translatedText == AppText.translating {
                let line = lines[index]
                unavailableTranslationLineIDs.insert(line.id)
                lines[index] = CaptionLine(
                    id: line.id,
                    sourceText: line.sourceText,
                    translatedText: message,
                    translatedSourceText: line.sourceText,
                    createdAt: line.createdAt,
                    isFinal: line.isFinal,
                    revision: line.revision + 1,
                    speakerLabel: line.speakerLabel,
                    usesLongSessionDisplay: usesLongSessionMode
                )
            }
            statusMessage = message
            return
        }

        let existingTranslation = lines[index].translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !existingTranslation.isEmpty, existingTranslation != AppText.translating {
            if pendingTranslationSourceText == sourceText {
                pendingTranslationSourceText = ""
            }
            statusMessage = message
            return
        }

        if pendingTranslationSourceText == sourceText {
            pendingTranslationSourceText = ""
        }

        unavailableTranslationLineIDs.insert(line.id)
        lines[index] = CaptionLine(
            id: line.id,
            sourceText: currentSourceText,
            translatedText: message,
            translatedSourceText: sourceText,
            createdAt: line.createdAt,
            isFinal: line.isFinal,
            revision: lines[index].revision + 1,
            speakerLabel: lines[index].speakerLabel,
            usesLongSessionDisplay: usesLongSessionMode
        )
        updateFloatingTranslationPresentation(
            message,
            sourceText: sourceText,
            identity: floatingIdentity(for: line.id),
            lineID: line.id
        )
        statusMessage = message
    }

    func updateFloatingTranslationPresentation(
        _ translatedText: String,
        sourceText: String,
        identity: FloatingCaptionIdentity? = nil,
        lineID: UUID? = nil
    ) {
        guard isFloatingCaptionPresentationActive else { return }
#if DEBUG
        floatingPresentationWorkCountForTesting += 1
#endif
        let displaySourceText = isUsingOpenAIRealtime
            ? realtimeFloatingCaptionText(from: sourceText)
            : sourceText
        let displayTranslatedText = isUsingOpenAIRealtime
            ? realtimeFloatingCaptionText(from: translatedText)
            : translatedText

        guard !displaySourceText.isEmpty,
              !displayTranslatedText.isEmpty,
              displayTranslatedText != AppText.translating
        else {
            return
        }

        if shouldUpdateFloatingTranslationDisplay(for: displaySourceText, identity: identity) {
            applyFloatingTranslationCandidate(
                displayTranslatedText,
                sourceText: displaySourceText,
                identity: identity,
                lineID: lineID
            )
            return
        }

        if shouldUpdateQueuedFloatingTranslationDisplay(for: displaySourceText, identity: identity) {
            finishQueuedAppleTranslation(before: identity)
            floatingQueuedTranslationText = displayTranslatedText
            floatingQueuedTranslationSourceText = displaySourceText
            floatingQueuedTranslationIdentity = identity
            floatingQueuedTranslationLineID = lineID
            scheduleFloatingPresentationAdvance()
        }
    }

    // 다음 대사가 자리를 넘겨받기 전에, 읽기 유예 중인 앞 대사의 완성본을 직전 자막에 남긴다.
    private func finishQueuedAppleTranslation(before next: FloatingCaptionIdentity?) {
        guard !floatingQueuedTranslationText.isEmpty, case .appleSegment = next,
              let queued = floatingQueuedTranslationIdentity, case .appleSegment = queued,
              queued != next, queued == floatingPresentedSourceIdentity,
              let lineID = floatingQueuedTranslationLineID, let index = lineIndex(for: lineID),
              lines[index].isFinal, lines[index].sourceText == floatingQueuedTranslationSourceText,
              lines[index].translatedText == floatingQueuedTranslationText,
              activeTranslationRequest?.request.line.id != lineID,
              !unavailableTranslationLineIDs.contains(lineID),
              !isPreviewingFloatingCaptions, floatingCaptionDisplayMode != .original,
              activeAppleCaptionProfile == .realtime else { return }

        setFloatingDisplayTranslation(
            floatingQueuedTranslationText, sourceText: floatingQueuedTranslationSourceText,
            resetsDwell: true, identity: queued, lineID: lineID, earlierAppleFinal: true
        )
    }

    /// Decides whether a translation for the currently presented source may
    /// replace the displayed one now or has to wait for the translation dwell.
    ///
    /// Extensions of the visible translation and translations that replace a
    /// stale (already-superseded) translation render immediately; every other
    /// rewrite is held so retranslations of a growing sentence do not flicker.
    private func applyFloatingTranslationCandidate(
        _ translatedText: String,
        sourceText: String,
        identity: FloatingCaptionIdentity?,
        lineID: UUID? = nil
    ) {
        guard isFloatingCaptionPresentationActive else { return }
        let normalizedDisplayed = normalizedTranscriptForComparison(floatingDisplayTranslationText)
        let normalizedCandidate = normalizedTranscriptForComparison(translatedText)

        if floatingDisplayTranslationText.isEmpty || isFloatingTranslationDisplayStale {
            setFloatingDisplayTranslation(
                translatedText,
                sourceText: sourceText,
                resetsDwell: true,
                identity: identity,
                lineID: lineID
            )
            return
        }

        if normalizedDisplayed == normalizedCandidate {
            floatingDisplayTranslationText = translatedText
            floatingDisplayTranslationSourceText = sourceText
            floatingDisplayTranslationIdentity = identity
            recordFloatingTranslationHistory()
            if !translationWaitsForNextSource { clearQueuedFloatingTranslation() }
            return
        }

        if isWholeTextPrefix(normalizedDisplayed, of: normalizedCandidate) {
            setFloatingDisplayTranslation(
                translatedText,
                sourceText: sourceText,
                resetsDwell: false,
                identity: identity,
                lineID: lineID
            )
            return
        }

        if canAdvanceFloatingTranslation() {
            setFloatingDisplayTranslation(
                translatedText,
                sourceText: sourceText,
                resetsDwell: true,
                identity: identity,
                lineID: lineID
            )
            return
        }

        // 대기 중인 다음 원문과 번역을 앞 대사의 늦은 재번역으로 덮어쓰지 않는다.
        guard !translationWaitsForNextSource else { return }
        floatingQueuedTranslationText = translatedText
        floatingQueuedTranslationSourceText = sourceText
        floatingQueuedTranslationIdentity = identity
        floatingQueuedTranslationLineID = lineID
        scheduleFloatingPresentationAdvance()
    }

    private func setFloatingDisplayTranslation(
        _ translatedText: String,
        sourceText: String,
        resetsDwell: Bool,
        identity: FloatingCaptionIdentity? = nil,
        lineID: UUID? = nil,
        earlierAppleFinal: Bool = false
    ) {
        guard isFloatingCaptionPresentationActive else { return }
        if PipelineDiagnostics.isEnabled {
            PipelineDiagnostics.record(
                "floating.translation",
                sessionID: diagnosticsSessionID,
                lineID: lineID ?? currentLineID,
                values: ["characters": Double(sourceText.count)]
            )
        }
        let normalizedDisplayed = normalizedTranscriptForComparison(floatingDisplayTranslationText)
        let normalizedCandidate = normalizedTranscriptForComparison(translatedText)
        let unreadLength = max(
            0,
            normalizedCandidate.count - commonPrefixLength(normalizedDisplayed, normalizedCandidate)
        )

        floatingDisplayTranslationText = translatedText
        floatingDisplayTranslationSourceText = sourceText
        floatingDisplayTranslationIdentity = identity
        recordFloatingTranslationHistory(earlierAppleFinal: earlierAppleFinal)
        if resetsDwell {
            floatingTranslationPresentedAt = Date()
            floatingTranslationUnreadLength = unreadLength
        } else {
            floatingTranslationUnreadLength += unreadLength
        }
        if !translationWaitsForNextSource { clearQueuedFloatingTranslation() }
        floatingTranslationHoldTask?.cancel()
        floatingTranslationHoldTask = nil
    }

    private func clearQueuedFloatingTranslation() {
        floatingQueuedTranslationText = ""
        floatingQueuedTranslationSourceText = ""
        floatingQueuedTranslationIdentity = nil
        floatingQueuedTranslationLineID = nil
    }

    private func promoteQueuedFloatingTranslationIfPossible() {
        guard isFloatingCaptionPresentationActive, !floatingQueuedTranslationText.isEmpty else { return }
        guard shouldUpdateFloatingTranslationDisplay(for: floatingQueuedTranslationSourceText, identity: floatingQueuedTranslationIdentity) else {
            if floatingQueuedSourceText.isEmpty {
                clearQueuedFloatingTranslation()
            }
            return
        }

        guard floatingDisplayTranslationText.isEmpty
            || isFloatingTranslationDisplayStale
            || canAdvanceFloatingTranslation()
        else {
            return
        }

        setFloatingDisplayTranslation(
            floatingQueuedTranslationText,
            sourceText: floatingQueuedTranslationSourceText,
            resetsDwell: true,
            identity: floatingQueuedTranslationIdentity,
            lineID: floatingQueuedTranslationLineID
        )
    }

    private func shouldUpdateFloatingTranslationDisplay(for sourceText: String, identity: FloatingCaptionIdentity?) -> Bool {
        if let identity, let presented = floatingPresentedSourceIdentity, identity != presented { return false }
        return translationSource(sourceText, matches: floatingPresentedSourceText)
    }

    private func shouldUpdateQueuedFloatingTranslationDisplay(for sourceText: String, identity: FloatingCaptionIdentity?) -> Bool {
        if let identity, let queued = floatingQueuedSourceIdentity, identity != queued { return false }
        return translationSource(sourceText, matches: floatingQueuedSourceText)
    }

    private func translationSource(_ sourceText: String, matches displaySourceText: String) -> Bool {
        guard !displaySourceText.isEmpty else { return false }

        if sourceText == displaySourceText || isWholeTextPrefix(sourceText, of: displaySourceText) {
            return true
        }

        let normalizedSourceText = normalizedTranscriptForComparison(sourceText)
        let normalizedDisplaySourceText = normalizedTranscriptForComparison(displaySourceText)
        if normalizedSourceText == normalizedDisplaySourceText
            || isWholeTextPrefix(normalizedSourceText, of: normalizedDisplaySourceText) {
            return true
        }

        let organizedDisplaySourceText = organizeTranscript(
            displaySourceText,
            language: sourceLanguage,
            appliesLint: false
        )
        let normalizedOrganizedDisplaySourceText = normalizedTranscriptForComparison(organizedDisplaySourceText)
        return normalizedSourceText == normalizedOrganizedDisplaySourceText
            || isWholeTextPrefix(normalizedSourceText, of: normalizedOrganizedDisplaySourceText)
    }

    private func translationDirection(recognizedLanguage: LanguageOption) -> (source: LanguageOption, target: LanguageOption) {
        (isUsingAppleSourceAutoDetection ? recognizedLanguage : sourceLanguage, targetLanguage)
    }

    // Keep transcription running during manual playback. Incoming live audio is
    // skipped so playback can resume at the current point instead of falling behind.
    private var hasPendingSpeech: Bool {
        speechOutput.hasPendingAudio
            || geminiSpeechOutput.hasPendingAudio
            || qwenSpeechOutput.hasPendingAudio
            || maiSpeechOutput.hasPendingAudio
            || openAIRealtimeAudioOutput.hasPendingAudio
    }

    private static let replayWaitTimeout: Duration = .seconds(120)
    private static let replayPollInterval: Duration = .milliseconds(80)

    func isReplayCurrent(generation: UInt64, lineID: UUID) -> Bool {
        replayGeneration == generation && replayLineID == lineID
    }

    func finishReplayIfCurrent(generation: UInt64, lineID: UUID) {
        guard isReplayCurrent(generation: generation, lineID: lineID) else { return }
        replayLineID = nil
        replayTask = nil
        isReplayQueued = false
    }

    func toggleReplay(_ line: CaptionLine) {
        let cancelling = replayLineID == line.id
        cancelReplay()
        guard !cancelling, let text = line.replayText(isRunning: isRunning) else { return }
        let language = targetLanguage
        replayGeneration &+= 1
        let generation = replayGeneration
        cancelSpeechDeadlines()
        replayLineID = line.id
        isReplayQueued = hasPendingSpeech
        replayTask = Task { @MainActor [weak self] in
            let clock = ContinuousClock()
            let pendingSpeechDeadline = clock.now.advanced(by: Self.replayWaitTimeout)
            while self?.isReplayCurrent(generation: generation, lineID: line.id) == true,
                  self?.hasPendingSpeech == true {
                if clock.now >= pendingSpeechDeadline {
                    self?.finishReplayIfCurrent(generation: generation, lineID: line.id)
                    return
                }
                do { try await Task.sleep(for: Self.replayPollInterval) } catch { return }
            }
            guard !Task.isCancelled, let self,
                  self.isReplayCurrent(generation: generation, lineID: line.id)
            else { return }
            guard self.lines.contains(where: { $0.id == line.id }) else {
                self.finishReplayIfCurrent(generation: generation, lineID: line.id)
                return
            }
            self.isReplayQueued = false
            self.speechOutput.speak(text, language: language)
            let playbackDeadline = clock.now.advanced(by: Self.replayWaitTimeout)
            while !Task.isCancelled,
                  self.isReplayCurrent(generation: generation, lineID: line.id),
                  self.speechOutput.hasPendingAudio,
                  clock.now < playbackDeadline {
                do { try await Task.sleep(for: Self.replayPollInterval) } catch { return }
            }
            guard !Task.isCancelled else { return }
            self.finishReplayIfCurrent(generation: generation, lineID: line.id)
        }
    }

    private func cancelReplay() {
        replayGeneration &+= 1
        guard replayLineID != nil else { return }
        replayTask?.cancel()
        replayTask = nil
        if !isReplayQueued {
            speechOutput.stop()
        }
        replayLineID = nil
        isReplayQueued = false
    }

    private func speak(_ text: String) {
        guard replayLineID == nil else { return }
        guard !text.isEmpty else { return }
        switch speechSynthesisModel {
        case .appleSystem:
            speechOutput.speak(text, language: targetLanguage)
        case .gemini38Flash, .gemini38FlashLite:
            geminiSpeechOutput.speak(text, model: speechSynthesisModel)
        case .qwenAudio4TTS:
            qwenSpeechOutput.speak(text, voice: qwenTTSVoiceName)
        case .maiVoice21, .maiVoice21Flash:
            maiSpeechOutput.speak(text, model: speechSynthesisModel, language: targetLanguage, voiceName: maiVoiceName)
        }
    }

    private func speakTranslatedDeltaIfNeeded(_ translatedText: String, isFinal: Bool = false, appleLineID: UUID? = nil, settledRevision: Bool = false) {
        guard isRunning, !isPaused, isDubbingEnabled else { return }
        guard !isUsingProviderRealtimeTranslation, !(isUsingCohere && isCohereSourceAutoDetectionEnabled) else { return }
        guard translatedText != AppText.translating else { return }

        if let id = appleLineID { speechDeadlines.removeValue(forKey: id)?.cancel() }
        if let text = unspokenTranslatedText(translatedText, isFinal: isFinal, appleLineID: appleLineID, settledRevision: settledRevision) {
            speak(text)
        }
        guard !isFinal, let id = appleLineID, let index = lineIndex(for: id),
              let delay = appleDubbingProgressByLineID[id]?.remainingDwell else { return }
        let revision = lines[index].revision
        let source = lines[index].sourceText
        let language = targetLanguage.id
        speechDeadlines[id] = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(max(delay, 0.01))) } catch { return }
            guard !Task.isCancelled, let self else { return }
            self.speechDeadlines[id] = nil
            guard let i = self.lineIndex(for: id), self.lines[i].revision == revision,
                  self.lines[i].sourceText == source, self.lines[i].translatedText == translatedText,
                  self.targetLanguage.id == language, self.replayLineID == nil else {
                self.appleDubbingProgressByLineID[id]?.cancelPending()
                return
            }
            self.speakTranslatedDeltaIfNeeded(translatedText, appleLineID: id)
        }
    }

    private func unspokenTranslatedText(_ translatedText: String, isFinal: Bool, appleLineID: UUID?, settledRevision: Bool = false) -> String? {
        let unspokenText: String?
        if let appleLineID {
            if appleDubbingProgressByLineID[appleLineID] == nil {
                appleDubbingProgressByLineID[appleLineID] = DubbingSpeechProgress()
                appleDubbingLineOrder.append(appleLineID)
                while appleDubbingLineOrder.count > 8 {
                    let expired = appleDubbingLineOrder.removeFirst()
                    speechDeadlines.removeValue(forKey: expired)?.cancel()
                    appleDubbingProgressByLineID[expired] = nil
                }
            }
            unspokenText = appleDubbingProgressByLineID[appleLineID]?.unspokenText(
                from: translatedText, languageID: targetLanguage.id, isFinal: isFinal, settledRevision: settledRevision
            )
        } else {
            unspokenText = dubbingSpeechProgress.unspokenText(
                from: translatedText, languageID: targetLanguage.id, isFinal: isFinal, settledRevision: settledRevision
            )
        }
        return unspokenText
    }

    private func commonPrefixLength(_ lhs: String, _ rhs: String) -> Int {
        var length = 0
        for (leftCharacter, rightCharacter) in zip(lhs, rhs) {
            guard leftCharacter == rightCharacter else { break }
            length += 1
        }
        return length
    }

    private func resetDubbingProgress() {
        if settingsBatchDepth > 0 {
            batchNeedsResetDubbingProgress = true
            return
        }
        dubbingSpeechProgress.reset()
        cancelSpeechDeadlines()
        appleDubbingProgressByLineID.removeAll()
        appleDubbingLineOrder.removeAll()
        stopSpeaking()
    }

    private func primeDubbingBaselineToCurrentTranslation() {
        dubbingSpeechProgress.prime(
            with: lines.last?.isTranslationPreview == true ? "" : (lines.last?.translatedText ?? ""),
            languageID: targetLanguage.id
        )
    }

    private func stopSpeaking() {
        cancelSpeechDeadlines()
        cancelReplay()
        speechOutput.stop()
        geminiSpeechOutput.stop()
        qwenSpeechOutput.stop()
        maiSpeechOutput.stop()
        openAIRealtimeAudioOutput.stop()
    }

    private func applyTranslatedVoiceVolume() {
        speechOutput.setVolume(translatedVoiceVolume)
        geminiSpeechOutput.setVolume(translatedVoiceVolume)
        qwenSpeechOutput.setVolume(translatedVoiceVolume)
        maiSpeechOutput.setVolume(translatedVoiceVolume)
        openAIRealtimeAudioOutput.setVolume(translatedVoiceVolume)
    }

    private static func clampedVolume(_ volume: Double, minimum: Double = 0) -> Double {
        min(max(volume, minimum), 1)
    }

    private func activeGeneration(
        for transcriber: LiveSpeechTranscriber,
        requiresRunning: Bool
    ) -> UInt64? {
        guard let generation = activeCaptionerGeneration else {
            // Presentation-policy tests and preview harnesses can intentionally
            // drive the delegate while manually owning `isRunning`. Production
            // starts always publish a captioner generation before setting it.
            guard requiresRunning,
                  isRunning,
                  pipelineLifecycle.phase == .stopped
            else {
                return nil
            }
            return pipelineLifecycle.generation
        }
        let isCurrentProducer = transcriber === self.transcriber
            || openAITranscriber.ownsDelegateProxy(transcriber)
        guard isCurrentProducer else { return nil }
        if requiresRunning {
            return pipelineLifecycle.acceptsSample(generation: generation) ? generation : nil
        }
        return pipelineLifecycle.isActive(generation: generation) ? generation : nil
    }

    private func activeGeneration(
        for service: GeminiLiveTranslationService,
        requiresRunning: Bool
    ) -> UInt64? {
        guard let generation = activeCaptionerGeneration else {
            guard requiresRunning,
                  isRunning,
                  pipelineLifecycle.phase == .stopped
            else {
                return nil
            }
            return pipelineLifecycle.generation
        }
        guard service === geminiLiveTranslator else {
            return nil
        }
        if requiresRunning {
            return pipelineLifecycle.acceptsSample(generation: generation) ? generation : nil
        }
        return pipelineLifecycle.isActive(generation: generation) ? generation : nil
    }

    private func activeGeneration(
        for service: MetaVoiceTranscribeService,
        requiresRunning: Bool
    ) -> UInt64? {
        guard let generation = activeCaptionerGeneration else {
            guard requiresRunning,
                  isRunning,
                  pipelineLifecycle.phase == .stopped
            else {
                return nil
            }
            return pipelineLifecycle.generation
        }
        guard service === metaVoiceTranscriber else { return nil }
        if requiresRunning {
            return pipelineLifecycle.acceptsSample(generation: generation) ? generation : nil
        }
        return pipelineLifecycle.isActive(generation: generation) ? generation : nil
    }

    private func lineIndex(for id: UUID) -> Int? {
        if let lastIndex = lines.indices.last, lines[lastIndex].id == id {
            lineIndexByID[id] = lastIndex
            return lastIndex
        }
        if let cachedIndex = lineIndexByID[id],
           lines.indices.contains(cachedIndex),
           lines[cachedIndex].id == id {
            return cachedIndex
        }
        guard let foundIndex = lines.firstIndex(where: { $0.id == id }) else {
            lineIndexByID.removeValue(forKey: id)
            return nil
        }
        lineIndexByID[id] = foundIndex
        return foundIndex
    }

    private func appendLine(_ line: CaptionLine) {
        lineIndexByID[line.id] = lines.count
        lines.append(line)
        if captionTiming.firstSource == nil, !line.sourceText.isEmpty, !isUsingProviderRealtimeTranslation {
            captionTiming.markSource()
        }
    }

    @discardableResult
    private func removeLine(withID id: UUID) -> CaptionLine? {
        guard let index = lineIndex(for: id) else { return nil }
        let removed = lines.remove(at: index)
        if let segmentID = appleSpeechSegmentIDByLineID.removeValue(forKey: id) {
            unfinishedAppleLineBySegment.removeValue(forKey: segmentID)
            appleSpeechRevisionByLineID.removeValue(forKey: id)
        }
        lineIndexByID.removeValue(forKey: id)
        for updatedIndex in index..<lines.count {
            lineIndexByID[lines[updatedIndex].id] = updatedIndex
        }
        return removed
    }

    private func removeAllLines() {
        cancelReplay()
        unfinishedAppleLineBySegment.removeAll()
        lines.removeAll()
        hasGeminiLiveCaptionStream = false
        lineIndexByID.removeAll()
    }

    private func rebuildLineIndex() {
        lineIndexByID.removeAll(keepingCapacity: true)
        for (index, line) in lines.enumerated() {
            lineIndexByID[line.id] = index
        }
    }

#if DEBUG
    func stopHyMTFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    @discardableResult
    func checkpointHyMTTranscriptForTesting() -> Bool {
        checkpointPendingTranscriptSave()
    }

    func hyMTOptionsForTesting(source: LanguageOption, target: LanguageOption, currentText: String) -> HyMTTranslationOptions {
        hyMTTranslationOptions(source: source, target: target, currentText: currentText)
    }

    func waitForHyMTCaptureStopForTesting() async {
        await captureStopTask?.value
    }

    func deliverAzureTranscriptForTesting(_ text: String, isFinal: Bool, generation: UInt64) {
        if isFinal { receiveAzureMAI(.success(text), service: azureMAITranscriber, generation: generation) }
        else { receiveAzureMAIPartial(text, service: azureMAITranscriber, generation: generation) }
    }

    func stopAzureFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    func finishAzurePipelineForTesting() {
        azureFinishTask?.cancel()
        azureFinishTask = nil
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func deliverCohereTranscriptForTesting(_ text: String, isFinal: Bool = true, generation: UInt64) {
        receiveCohere(.success(text), isFinal: isFinal, service: cohereTranscriber, generation: generation)
    }

    func finishCoherePipelineForTesting() {
        cohereFinishTask?.cancel()
        cohereFinishTask = nil
        isFinishingCohere = false
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func stopCohereFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    func deliverNariTranscriptForTesting(_ update: NariTranscriptUpdate, generation: UInt64) {
        receiveNariTranscript(update, service: nariTranscriber, generation: generation)
    }

    func finishNariPipelineForTesting() {
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func drainNariTranslationsForTesting() async throws {
        try await drainNariTranslations()
    }

    func stopNariFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    func beginPermissionSuspendedStartForTesting() -> UInt64? {
        guard !isRunning, !isStarting else { return nil }

        invalidateCaptureStartAttempt()
        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.beginStart(configuration: configuration)
        activeCaptureStartGeneration = generation
        isStarting = true
        statusMessage = AppText.checkingSpeechPermission
        captureStartTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.completeCaptureStartAttempt(generation: generation) }
            do {
                await withCheckedContinuation { continuation in
                    self.permissionSuspendedStartContinuations[generation] = continuation
                }
                self.permissionSuspendedStartContinuations[generation] = nil
                try self.validatePipelineStart(
                    generation: generation,
                    configuration: configuration
                )
            } catch let error as CancellationError {
                await self.handleCancelledCaptureStart(
                    generation: generation,
                    error: error
                )
            } catch {
                guard self.pipelineLifecycle.fail(generation: generation) else { return }
                self.isStarting = false
                self.isRunning = false
                self.stopCaptioners()
                await self.stopCapture()
                self.statusMessage = AppText.startFailed(error.localizedDescription)
            }
        }
        return generation
    }

    func resumePermissionSuspendedStartForTesting() {
        guard permissionSuspendedStartContinuations.count == 1,
              let generation = permissionSuspendedStartContinuations.keys.first
        else {
            return
        }
        resumePermissionSuspendedStartForTesting(generation: generation)
    }

    func resumePermissionSuspendedStartForTesting(generation: UInt64) {
        let continuation = permissionSuspendedStartContinuations.removeValue(forKey: generation)
        continuation?.resume()
    }

    var isPermissionSuspendedStartForTesting: Bool {
        !permissionSuspendedStartContinuations.isEmpty
    }

    func isPermissionSuspendedStartForTesting(generation: UInt64) -> Bool {
        permissionSuspendedStartContinuations[generation] != nil
    }

    func simulatePipelineStartConfigurationErrorForTesting(
        generation: UInt64
    ) async {
        await handlePipelineStartError(
            .configurationChanged,
            generation: generation
        )
    }

    func activateLiveCallbackPipelineForTesting() -> (
        generation: UInt64,
        transcriber: LiveSpeechTranscriber,
        openAITranscriber: OpenAIRealtimeTranscriber
    ) {
        pipelineLifecycle.stop()
        stopCaptioners()
        diagnosticsSessionID = UUID()

        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.beginStart(configuration: configuration)
        transcriber = LiveSpeechTranscriber()
        transcriber.delegate = self
        openAITranscriber = OpenAIRealtimeTranscriber()
        openAITranscriber.delegate = self
        configureOpenAITerminalTranscriptDelivery(for: openAITranscriber)
        configureOpenAIAudioCallbacks(for: openAITranscriber, generation: generation)
        activeCaptionerGeneration = generation
        _ = pipelineLifecycle.markRunning(
            generation: generation,
            currentConfiguration: configuration
        )
        isStarting = false
        isRunning = true
        return (generation, transcriber, openAITranscriber)
    }

    func warmTranslationSessionForTesting() {
        warmTranslationSession()
    }

    var systemAudioCaptureForTesting: SystemAudioCapture {
        systemAudioCapture
    }

    func startAudioCaptureForTesting(generation: UInt64) async throws {
        try await startAudioCapture(configuration: currentStartConfiguration(), generation: generation)
    }

    func simulateSystemAudioStartFailureForTesting(_ error: Error) async -> UInt64? {
        guard !isRunning, !isStarting, audioInputSource == .systemAudio else {
            return nil
        }

        let configuration = currentStartConfiguration()
        let generation = pipelineLifecycle.beginStart(configuration: configuration)
        activeCaptureStartGeneration = generation
        isStarting = true
        statusMessage = AppText.startingCapture(for: .systemAudio)
        await handleCaptureStartFailure(
            error,
            generation: generation,
            configuration: configuration
        )
        completeCaptureStartAttempt(generation: generation)
        return generation
    }

    func deliverQwenTextForTesting(_ text: String, isFinal: Bool, isTranslation: Bool, generation: UInt64) {
        receiveQwenText(text, isFinal: isFinal, isTranslation: isTranslation, service: qwenTranslator, generation: generation)
    }

    @discardableResult
    func checkpointQwenTranscriptForTesting() -> Bool {
        checkpointPendingTranscriptSave()
    }

    func stopQwenFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    func finishQwenPipelineForTesting() {
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func deliverGrokTranscriptForTesting(_ update: GrokTranscriptUpdate, generation: UInt64) {
        receiveGrokTranscript(update, service: grokTranscriber, generation: generation)
    }

    func finishGrokPipelineForTesting() {
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func drainGrokTranslationsForTesting() async throws {
        try await drainGrokTranslations()
    }

    func stopGrokFromSystemMenuForTesting(generation: UInt64) {
        handleSystemAudioCaptureStoppedByUser(generation: generation)
    }

    func deliverSonioxTranscriptForTesting(_ update: SonioxTranscriptUpdate, generation: UInt64) {
        receiveSonioxTranscript(update, service: sonioxService, generation: generation)
    }

    func finishSonioxPipelineForTesting() {
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func deliverMistralTranscriptForTesting(_ update: MistralTranscriptUpdate, generation: UInt64) {
        receiveMistralTranscript(update, service: mistralTranscriber, generation: generation)
    }

    func finishMistralPipelineForTesting() {
        pipelineLifecycle.stop()
        finishPipeline(statusOverride: nil)
    }

    func drainMistralTranslationsForTesting() async throws {
        try await drainMistralTranslations()
    }

#endif
}

extension TranslationSessionStore: SystemAudioCaptureDelegate {
    nonisolated func systemAudioCapture(
        _ capture: SystemAudioCapture,
        didOutput sampleBuffer: CMSampleBuffer,
        generation: UInt64
    ) {
        audioSamplePipelineRegistry.append(sampleBuffer, generation: generation)
    }

    nonisolated func systemAudioCapture(
        _ capture: SystemAudioCapture,
        didReceiveAudioSampleCount count: Int,
        level: Float?,
        generation: UInt64
    ) {
        Task { @MainActor in
            guard capture === systemAudioCapture,
                  pipelineLifecycle.acceptsSample(generation: generation), !isFinishingHyMT
            else {
                return
            }
            handleCapturedAudioLevel(count: count, level: level, isSystemAudio: true)
        }
    }

    private func handleCapturedAudioLevel(count: Int, level: Float?, isSystemAudio: Bool) {
        audioSampleCount = count
        if isRunning, !isPaused, captionTiming.firstAudio == nil {
            captionTiming.receive(level: level)
        }
        updateAudioLevelIfNeeded(level)
        if isSystemAudio, PipelineDiagnostics.isEnabled, let level, level >= -55 {
            PipelineDiagnostics.record(
                "capture.audible",
                sessionID: diagnosticsSessionID,
                values: ["level": Double(level)]
            )
        }
        guard !isPaused else {
            statusMessage = AppText.paused
            return
        }
        if isRunning, lines.isEmpty {
            statusMessage = audioStatusMessage(sampleCount: count, level: level)
        }
        if let level, level < -50 {
            scheduleTranscriptCleanup()
        }
    }

    private func updateAudioLevelIfNeeded(_ level: Float?) {
        let nowUptime = ProcessInfo.processInfo.systemUptime
        switch (latestAudioLevel, level) {
        case (nil, nil):
            return
        case (nil, .some(let newLevel)):
            latestAudioLevel = newLevel
            lastAudioLevelUpdateUptime = nowUptime
        case (.some, nil):
            latestAudioLevel = nil
            lastAudioLevelUpdateUptime = nowUptime
        case (.some(let oldLevel), .some(let newLevel)):
            let delta = abs(newLevel - oldLevel)
            guard delta >= 1.0 else { return }
            let elapsed = nowUptime - lastAudioLevelUpdateUptime
            let crossedThreshold = (oldLevel < -55) != (newLevel < -55)
            guard elapsed >= (1.0 / 15.0) || crossedThreshold || delta >= 6.0 else { return }
            latestAudioLevel = newLevel
            lastAudioLevelUpdateUptime = nowUptime
        }
    }

    nonisolated func systemAudioCapture(
        _ capture: SystemAudioCapture,
        didFail error: Error,
        generation: UInt64
    ) {
        Task { @MainActor in
            guard capture === systemAudioCapture else { return }
            handleFatalPipelineError(error, generation: generation)
        }
    }

    nonisolated func systemAudioCaptureDidStopByUser(
        _ capture: SystemAudioCapture,
        generation: UInt64
    ) {
        Task { @MainActor in
            guard capture === systemAudioCapture else { return }
            handleSystemAudioCaptureStoppedByUser(generation: generation)
        }
    }

    private func audioStatusMessage(sampleCount: Int, level: Float?) -> String {
        guard let level else {
            return AppText.receivingAudioWaiting(sampleCount: sampleCount, source: audioInputSource)
        }

        let roundedLevel = Int(level.rounded())
        if level < -55 {
            return AppText.receivingSilentAudio(
                sampleCount: sampleCount,
                level: roundedLevel,
                source: audioInputSource
            )
        }

        return AppText.receivingAudioTranscribing(
            sampleCount: sampleCount,
            level: roundedLevel,
            source: audioInputSource
        )
    }
}

extension TranslationSessionStore: MicrophoneAudioCaptureDelegate {
    nonisolated func microphoneAudioCapture(
        _ capture: MicrophoneAudioCapture,
        didOutput sampleBuffer: CMSampleBuffer,
        generation: UInt64
    ) {
        audioSamplePipelineRegistry.append(sampleBuffer, generation: generation)
    }

    nonisolated func microphoneAudioCapture(
        _ capture: MicrophoneAudioCapture,
        didReceiveAudioSampleCount count: Int,
        level: Float?,
        generation: UInt64
    ) {
        Task { @MainActor in
            guard capture === microphoneAudioCapture,
                  pipelineLifecycle.acceptsSample(generation: generation), !isFinishingHyMT
            else {
                return
            }
            handleCapturedAudioLevel(count: count, level: level, isSystemAudio: false)
        }
    }

    nonisolated func microphoneAudioCapture(
        _ capture: MicrophoneAudioCapture,
        didFail error: Error,
        generation: UInt64
    ) {
        Task { @MainActor in
            guard capture === microphoneAudioCapture else { return }
            handleFatalPipelineError(error, generation: generation)
        }
    }
}

extension TranslationSessionStore: LiveSpeechTranscriberDelegate {
    nonisolated func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognize text: String,
        language: LanguageOption,
        confidence: Double
    ) {
        Task { @MainActor in
            if PipelineDiagnostics.isEnabled {
                PipelineDiagnostics.record("speech.received", values: ["characters": Double(text.count)])
            }
            guard activeGeneration(for: transcriber, requiresRunning: true) != nil else {
                return
            }
            enqueueRecognizedCaption(
                sourceText: text,
                recognizedLanguage: language,
                confidence: confidence
            )
        }
    }

    nonisolated func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognize text: String,
        language: LanguageOption,
        confidence: Double,
        metadata: AppleSpeechRecognitionMetadata
    ) {
        Task { @MainActor in
            if PipelineDiagnostics.isEnabled {
                let nowUptime = ProcessInfo.processInfo.systemUptime
                PipelineDiagnostics.record("speech.received", values: [
                    "characters": Double(text.count),
                    "final": metadata.isFinal ? 1 : 0,
                    "audio_start": metadata.audioStartSeconds,
                    "audio_end": metadata.audioEndSeconds,
                    "dispatch_ms": max(0, (nowUptime - metadata.emittedAtUptime) * 1_000)
                ])
            }
            guard activeGeneration(for: transcriber, requiresRunning: true) != nil else {
                return
            }
            enqueueRecognizedCaption(
                sourceText: text,
                recognizedLanguage: language,
                confidence: confidence,
                metadata: metadata
            )
        }
    }

    nonisolated func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didTranslate text: String,
        language: LanguageOption,
        confidence: Double
    ) {
        Task { @MainActor in
            guard activeGeneration(for: transcriber, requiresRunning: true) != nil else {
                return
            }
            appendRealtimeTranslationOnly(text)
        }
    }

    nonisolated func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didRecognizeSourceTranscript text: String,
        confidence: Double
    ) {
        Task { @MainActor in
            guard activeGeneration(for: transcriber, requiresRunning: true) != nil else {
                return
            }
            updateRealtimeTranslationSourceTranscript(text)
        }
    }

    nonisolated func liveSpeechTranscriber(
        _ transcriber: LiveSpeechTranscriber,
        didOutputAudioPCM16Base64 audio: String,
        sampleRate: Double
    ) {
        Task { @MainActor in
            guard activeGeneration(for: transcriber, requiresRunning: true) != nil,
                  isRunning,
                  !isPaused,
                  isDubbingEnabled,
                  replayLineID == nil,
                  openAITranslationModel.usesRealtimeAudioTranslation
            else {
                return
            }

            openAIRealtimeAudioOutput.playPCM16Base64(audio, sampleRate: sampleRate)
        }
    }

    nonisolated func liveSpeechTranscriber(_ transcriber: LiveSpeechTranscriber, didFail error: Error) {
        Task { @MainActor in
            guard let generation = activeGeneration(
                for: transcriber,
                requiresRunning: false
            ) else {
                return
            }
            if isUsingOpenAIRealtime,
               isRunning,
               !isFinishingOpenAI,
               OpenAIRealtimeTranscriber.isTransientConnectionError(error),
               openAITranscriber.ownsDelegateProxy(transcriber),
               scheduleOpenAIReconnect(
                   service: openAITranscriber,
                   configuration: currentStartConfiguration(),
                   generation: generation
               ) {
                return
            }
            handleFatalPipelineError(error, generation: generation)
        }
    }
}

extension TranslationSessionStore: GeminiLiveTranslationServiceDelegate {
    nonisolated func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didReceiveInputTranscript text: String,
        languageCode _: String?,
        isFinal: Bool
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else {
                return
            }
            if isUsingGeminiTranscriptionMode {
                updateGeminiLiveTranscription(text, isFinal: isFinal)
            } else {
                updateGeminiLiveInputTranscript(text)
            }
        }
    }

    nonisolated func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didReceiveOutputTranscript text: String,
        languageCode _: String?
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else {
                return
            }
            updateGeminiLiveOutputTranscript(text)
        }
    }

    nonisolated func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didOutputAudioPCM16Base64 audio: String,
        sampleRate: Double
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil,
                  isRunning,
                  !isPaused,
                  isDubbingEnabled,
                  replayLineID == nil,
                  isUsingGeminiTranslation
            else {
                return
            }

            openAIRealtimeAudioOutput.playPCM16Base64(audio, sampleRate: sampleRate)
        }
    }

    nonisolated func geminiLiveTranslationServiceDidInterruptOutputAudio(
        _ service: GeminiLiveTranslationService
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else {
                return
            }
            openAIRealtimeAudioOutput.stop()
        }
    }

    nonisolated func geminiLiveTranslationService(
        _ service: GeminiLiveTranslationService,
        didFail error: Error
    ) {
        Task { @MainActor in
            guard let generation = activeGeneration(
                for: service,
                requiresRunning: false
            ) else {
                return
            }
            handleFatalPipelineError(error, generation: generation)
        }
    }
}

extension TranslationSessionStore: MetaVoiceTranscribeServiceDelegate {
    nonisolated func metaVoiceTranscribeService(
        _ service: MetaVoiceTranscribeService,
        didStartTurn turnId: Int32
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else { return }
            startMetaTurn(turnId)
        }
    }

    nonisolated func metaVoiceTranscribeService(
        _ service: MetaVoiceTranscribeService,
        didReceivePartialTranscript text: String
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else { return }
            updateMetaPartialTranscript(text)
        }
    }

    nonisolated func metaVoiceTranscribeService(
        _ service: MetaVoiceTranscribeService,
        didLabelSpeaker label: String
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else { return }
            labelMetaSpeaker(label)
        }
    }

    nonisolated func metaVoiceTranscribeService(
        _ service: MetaVoiceTranscribeService,
        didCompleteTurn turnId: Int32,
        transcript: String
    ) {
        Task { @MainActor in
            guard activeGeneration(for: service, requiresRunning: true) != nil else { return }
            completeMetaTurn(turnId, transcript: transcript)
        }
    }

    nonisolated func metaVoiceTranscribeService(
        _ service: MetaVoiceTranscribeService,
        didFail error: Error
    ) {
        Task { @MainActor in
            guard let generation = activeGeneration(for: service, requiresRunning: false) else {
                return
            }
            handleFatalPipelineError(error, generation: generation)
        }
    }
}
