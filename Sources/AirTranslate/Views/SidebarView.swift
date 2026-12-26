import SwiftUI

// Kept as a compatibility wrapper for call sites outside the main window.
struct SidebarView: View {
    @Bindable var session: TranslationSessionStore

    var body: some View {
        ConsoleBarView(session: session, isCompact: false)
    }
}

enum SidebarSessionConfigurationAccess {
    static func isLocked(isRunning: Bool, isStarting: Bool) -> Bool {
        isRunning || isStarting
    }

    static func segmentedControlPresentation(
        isRunning: Bool,
        isStarting: Bool
    ) -> SidebarSegmentedControlPresentation {
        isLocked(isRunning: isRunning, isStarting: isStarting) ? .lockedSummary : .picker
    }
}

enum SidebarSegmentedControlPresentation: Equatable {
    case picker
    case lockedSummary
}

enum ProcessingEngine: String, CaseIterable, Identifiable {
    case apple
    case hyMT
    case cohere
    case openAI
    case gemini
    case meta
    case azure
    case nari
    case grok
    case qwen
    case soniox
    case mistral

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hyMT: HyMTCopy.title
        case .cohere: CohereCopy.title
        case .apple: AppText.appleProcessingMode
        case .openAI: AppText.openAIAudio
        case .gemini: AppText.geminiModels
        case .azure: AzureMAICopy.title
        case .qwen: QwenCopy.title
        case .soniox: SonioxCopy.title
        case .mistral: MistralCopy.title
        case .grok: GrokCopy.title
        case .nari: NariCopy.title
        case .meta: AppText.metaScribe
        }
    }

    @MainActor
    static func current(for session: TranslationSessionStore) -> ProcessingEngine {
        if session.isUsingHyMT { return .hyMT }
        if session.isUsingCohere { return .cohere }
        if session.isUsingQwenTranslation { return .qwen }
        if session.isUsingSoniox { return .soniox }
        if session.isUsingMistralSTT { return .mistral }
        if session.isUsingGrokSTT { return .grok }
        if session.isUsingNariSTT { return .nari }
        if session.isUsingAzureMAI { return .azure }
        if session.isUsingMetaScribe { return .meta }
        if session.openAITranscriptionModel.isEnabled || session.openAITranslationModel.isEnabled {
            return .openAI
        }
        if session.isUsingGemini { return .gemini }
        return .apple
    }
}

struct StageHeaderView: View {
    @Bindable var session: TranslationSessionStore
    @Environment(\.openSettings) private var openSettings
    @State private var showsTiming = false

    var body: some View {
        HStack(spacing: AirTranslateDesign.Spacing.sm) {
            Button {
                showsTiming.toggle()
            } label: {
                SessionStatusPill(session: session)
            }
            .buttonStyle(.plain)
            .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
            .accessibilityIdentifier("sessionTiming")
            .accessibilityHint(DiagnosticsCopy.title)
            .help(session.statusMessage + " · " + DiagnosticsCopy.title)
            .popover(isPresented: $showsTiming) {
                SessionDiagnosticsView(timing: session.captionTiming)
            }

            Rectangle()
                .fill(AirTranslateDesign.Palette.hairline)
                .frame(width: 1, height: 20)

            headerLanguageControl

            Spacer(minLength: AirTranslateDesign.Spacing.sm)

            if session.canUseAppleFastCaptions {
                appleCaptionProfilePicker
            }

            if needsAPIKey {
                Button {
                    session.requestAPIKeySettings()
                    openSettings()
                } label: {
                    Image(systemName: "key.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AirTranslateDesign.Palette.warning)
                        .frame(width: 28, height: 28)
                        .background(AirTranslateDesign.Palette.pausedSoft, in: Circle())
                }
                .buttonStyle(AirTranslatePressButtonStyle())
                .airFocusRing(cornerRadius: 14)
                .help(missingAPIKeyTitle)
                .accessibilityLabel(AppText.translationSettings)
                .accessibilityValue("\(session.processingEngineTitle), \(missingAPIKeyTitle)")
            }

            if session.isUsingMetaScribe && session.isMetaSpeakerLabelsEnabled {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .frame(width: 26, height: 26)
                    .help(AppText.speakerLabelsOn)
                    .accessibilityLabel(AppText.speakerLabelsOn)
            }

            PermissionActionButton(session: session)
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.lg)
        .frame(height: 52)
        .background(AirTranslateDesign.Palette.canvas)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AirTranslateDesign.Palette.hairline)
                .frame(height: 1)
        }
    }

    private var isConfigurationAvailable: Bool {
        !SidebarSessionConfigurationAccess.isLocked(
            isRunning: session.isRunning,
            isStarting: session.isStarting
        )
    }

    private var appleCaptionProfilePicker: some View {
        let canSelectQuality = session.supportsAppleTranslationOptions
        let realtimeTitle = AppleTranslationCopy.title(for: .realtime)
        let qualityTitle = AppleTranslationCopy.title(for: .highQuality)
        let fastTitle = AppleTranslationCopy.fastCaptions
        let activeProfile = session.nextAppleCaptionProfile ?? session.activeAppleCaptionProfile
        let activeTitle = switch activeProfile {
        case .fast: fastTitle
        case .quality where canSelectQuality: qualityTitle
        default: realtimeTitle
        }
        return VStack(spacing: 2) {
            Picker(AppleTranslationCopy.captionProfile, selection: Binding<AppleCaptionProfile?>(
                get: { session.nextAppleCaptionProfile ?? session.activeAppleCaptionProfile },
                set: { if let profile = $0 { session.selectAppleCaptionProfile(profile) } }
            )) {
                Image(systemName: "waveform.path")
                    .accessibilityLabel(realtimeTitle)
                    .help(realtimeTitle)
                    .tag((canSelectQuality ? AppleCaptionProfile.realtime : .quality) as AppleCaptionProfile?)
                if canSelectQuality {
                    Image(systemName: "sparkles")
                        .accessibilityLabel(qualityTitle)
                        .help(qualityTitle)
                        .tag(AppleCaptionProfile.quality as AppleCaptionProfile?)
                }
                Image(systemName: "bolt.fill")
                    .accessibilityLabel(fastTitle)
                    .help(fastTitle)
                    .tag(AppleCaptionProfile.fast as AppleCaptionProfile?)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.small)
            .frame(width: canSelectQuality ? 106 : 72)
            .help(activeTitle)
            .accessibilityLabel(AppleTranslationCopy.captionProfile)
            .accessibilityValue(activeTitle)
            .accessibilityIdentifier("appleCaptionProfilePicker")

            if session.nextAppleCaptionProfile != nil {
                Text(AppleTranslationCopy.nextCapture)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var usesAutomaticSource: Bool {
        let isOpenAIAuto = ProcessingEngine.current(for: session) == .openAI
            && (session.isUsingOpenAIRealtimeTranslation
                || (session.isUsingGPTTranscriptionMode && session.openAIRealtimeOptions.autoDetectLanguages))
        if session.isUsingCohere { return session.isCohereSourceAutoDetectionEnabled }
        if session.isUsingQwenTranslation { return true }
        if session.isUsingSoniox { return session.isSonioxSourceAutoDetectionEnabled }
        if session.isUsingMistralSTT { return session.isMistralSourceAutoDetectionEnabled }
        if session.isUsingGrokSTT { return session.isGrokSourceAutoDetectionEnabled }
        if session.isUsingNariSTT { return session.isNariSourceAutoDetectionEnabled }
        return session.isAppleSourceAutoDetectionEnabled
            || isOpenAIAuto
            || session.isUsingGeminiTranscriptionMode
            || session.isUsingMetaScribe
    }

    @ViewBuilder
    private var headerLanguageControl: some View {
        if !isConfigurationAvailable {
            Label(session.languageSummary, systemImage: "lock.fill")
                .font(AirTranslateDesign.Typography.label)
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                .lineLimit(1)
                .help(AppText.lockedDuringSession)
                .accessibilityLabel(AppText.languagePair)
                .accessibilityValue("\(session.languageSummary), \(AppText.lockedDuringSession)")
        } else {
            HStack(spacing: AirTranslateDesign.Spacing.xxs) {
                Menu {
                    if !usesAutomaticSource {
                        Picker(AppText.from, selection: sourceLanguageBinding) {
                            ForEach(session.sourceLanguageChoices) { language in
                                Text(language.localizedTitle).tag(language)
                            }
                        }
                    } else {
                        Text(AppText.autoDetectInput)
                    }

                    if !session.isTranscribeOnlyMode {
                        Picker(AppText.to, selection: targetLanguageBinding) {
                            ForEach(LanguageOption.supported.filter { usesAutomaticSource || $0 != session.sourceLanguage }) { language in
                                Text(language.localizedTitle).tag(language)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "globe")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AirTranslateDesign.Palette.accent)
                        Text(session.languageSummary)
                            .font(AirTranslateDesign.Typography.label)
                            .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                    }
                    .padding(.horizontal, AirTranslateDesign.Spacing.sm)
                    .padding(.vertical, 5)
                    .background(AirTranslateDesign.Palette.raised, in: Capsule())
                    .overlay { Capsule().strokeBorder(AirTranslateDesign.Palette.hairline) }
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .airFocusRing(cornerRadius: 14)
                .accessibilityLabel(AppText.languagePair)
                .accessibilityValue(session.languageSummary)

                if !session.isTranscribeOnlyMode && !usesAutomaticSource {
                    Button {
                        session.swapQuickLanguagePair()
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                            .frame(width: 26, height: 26)
                            .background(AirTranslateDesign.Palette.raised, in: Circle())
                            .overlay { Circle().strokeBorder(AirTranslateDesign.Palette.hairline) }
                    }
                    .buttonStyle(AirTranslatePressButtonStyle())
                    .airFocusRing(cornerRadius: 13)
                    .help(AppText.swapLanguages)
                    .accessibilityLabel(AppText.swapLanguages)
                    .disabled(!session.canSwapQuickLanguagePair)
                }
            }
        }
    }

    private var sourceLanguageBinding: Binding<LanguageOption> {
        Binding(
            get: { session.sourceLanguage },
            set: { language in
                guard isConfigurationAvailable else { return }
                session.useQuickSourceLanguage(language)
            }
        )
    }

    private var targetLanguageBinding: Binding<LanguageOption> {
        Binding(
            get: { session.targetLanguage },
            set: { language in
                guard isConfigurationAvailable else { return }
                session.useQuickTargetLanguage(language)
            }
        )
    }

    private var needsAPIKey: Bool {
        switch ProcessingEngine.current(for: session) {
        case .hyMT, .cohere: false
        case .openAI: !session.hasOpenAIAPIKey
        case .gemini: !session.hasGeminiAPIKey
        case .azure: !session.hasAzureSpeechAPIKey || !session.hasAzureConfiguration
        case .qwen: !session.hasQwenConfiguration
        case .soniox: !session.hasSonioxAPIKey
        case .mistral: !session.hasMistralAPIKey
        case .grok: !session.hasGrokAPIKey
        case .nari: !session.hasNariAPIKey
        case .meta: !session.hasMetaAPIKey
        case .apple: session.isUsingJevSelection && !session.hasJevAPIKey
        }
    }

    private var missingAPIKeyTitle: String {
        switch ProcessingEngine.current(for: session) {
        case .hyMT: HyMTCopy.required(for: session.selectedHyMTModel)
        case .cohere: CohereCopy.required
        case .openAI: AppText.openAIAPIKeyNotConfigured
        case .gemini: AppText.geminiAPIKeyNotConfigured
        case .azure: AzureMAICopy.configurationRequired
        case .qwen: QwenCopy.configurationRequired(for: session.qwenTranslationModel.isEnabled ? session.qwenTranslationModel : session.preferredQwenModel)
        case .soniox: SonioxCopy.configurationRequired
        case .mistral: MistralCopy.configurationRequired
        case .grok: GrokCopy.configurationRequired
        case .nari: NariCopy.configurationRequired
        case .meta: AppText.metaAPIKeyNotConfigured
        case .apple: session.isUsingJevSelection ? JevCopy.keyRequired : AppText.configureTranslationSettings
        }
    }
}

struct ConsoleBarView: View {
    @Bindable var session: TranslationSessionStore
    let isCompact: Bool
    @Environment(\.openSettings) private var openSettings
    @State private var showsVolume = false

    var body: some View {
        HStack(spacing: AirTranslateDesign.Spacing.sm) {
            ConsoleCaptureControls(session: session)

            consoleDivider
            if !isConfigurationAvailable {
                lockGroupIndicator
            }
            audioSourceControl

            if session.audioInputSource == .microphone {
                microphoneControl
            }

            if isCompact {
                compactMenu
            } else {
                consoleDivider
                outputControl
                voiceControl
            }

            Spacer(minLength: 0)
            engineButton
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.sm)
        .padding(.vertical, AirTranslateDesign.Spacing.xs)
        .frame(maxWidth: 960)
        .airConsoleSurface()
        .onAppear {
            session.refreshModelAvailability()
            guard isConfigurationAvailable else { return }
            session.refreshMicrophoneInputDevices()
            if usesOpenAIAutoLanguageFlow {
                session.usePreferredLanguageForOpenAIOutput()
            }
        }
        .popover(isPresented: $showsVolume, arrowEdge: .bottom) {
            volumePopover
        }
    }

    @ViewBuilder
    private var audioSourceControl: some View {
        if segmentedControlPresentation == .lockedSummary {
            LockedConsoleSummary(
                title: AppText.audioInputSource,
                value: session.audioInputSource.title,
                systemImage: session.audioInputSource == .microphone ? "mic.fill" : "speaker.wave.2.fill"
            )
        } else {
            Picker(AppText.audioInputSource, selection: audioInputSourceBinding) {
                ForEach(AudioInputSource.allCases) { source in
                    Image(systemName: source == .microphone ? "mic.fill" : "speaker.wave.2.fill")
                        .accessibilityLabel(source.title)
                        .tag(source)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 82)
            .allowsHitTesting(isConfigurationAvailable)
            .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
            .help("\(AppText.audioInputSource): \(session.audioInputSource.title)")
            .accessibilityLabel(AppText.audioInputSource)
            .accessibilityValue(session.audioInputSource.title)
        }
    }

    @ViewBuilder
    private var microphoneControl: some View {
        if segmentedControlPresentation == .lockedSummary {
            LockedConsoleSummary(
                title: AppText.microphoneInputDevice,
                value: selectedMicrophoneName,
                systemImage: "mic.circle.fill"
            )
        } else {
            Menu {
                ForEach(session.microphoneInputDevices) { device in
                    Button(device.name) {
                        guard isConfigurationAvailable else { return }
                        session.selectedMicrophoneInputDeviceID = device.id
                    }
                }
            } label: {
                Label(selectedMicrophoneName, systemImage: "mic.circle.fill")
                    .font(AirTranslateDesign.Typography.label)
                    .lineLimit(1)
                    .frame(maxWidth: 128)
            }
            .menuIndicator(.hidden)
            .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
            .allowsHitTesting(isConfigurationAvailable)
            .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
            .accessibilityLabel(AppText.microphoneInputDevice)
            .accessibilityValue(selectedMicrophoneName)
        }
    }

    @ViewBuilder
    private var languageControl: some View {
        if segmentedControlPresentation == .lockedSummary {
            LockedConsoleSummary(
                title: AppText.languagePair,
                value: session.languageSummary,
                systemImage: "arrow.right"
            )
        } else {
            HStack(spacing: AirTranslateDesign.Spacing.xxs) {
                languageMenu
                if !session.isTranscribeOnlyMode {
                    Button {
                        guard isConfigurationAvailable else { return }
                        session.swapQuickLanguagePair()
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                    }
                    .buttonStyle(AirIconButton())
                    .airFocusRing(cornerRadius: 18)
                    .allowsHitTesting(isConfigurationAvailable && !usesAutomaticSource && session.canSwapQuickLanguagePair)
                    .accessibilityRespondsToUserInteraction(isConfigurationAvailable && !usesAutomaticSource && session.canSwapQuickLanguagePair)
                    .help(AppText.swapLanguages)
                    .accessibilityLabel(AppText.swapLanguages)
                }
            }
        }
    }

    private var languageMenu: some View {
        Menu {
            if !usesAutomaticSource {
                Picker(AppText.from, selection: sourceLanguageBinding) {
                    ForEach(session.sourceLanguageChoices) { language in
                        Text(language.localizedTitle).tag(language)
                    }
                }
            }

            if !session.isTranscribeOnlyMode {
                Picker(AppText.to, selection: targetLanguageBinding) {
                    ForEach(LanguageOption.supported.filter { usesAutomaticSource || $0 != session.sourceLanguage }) { language in
                        Text(language.localizedTitle).tag(language)
                    }
                }
            }
        } label: {
            AirChip(
                text: session.languageSummary,
                systemImage: "globe",
                tint: AirTranslateDesign.Palette.textPrimary
            )
        }
        .menuIndicator(.hidden)
        .airFocusRing(cornerRadius: 12)
        .allowsHitTesting(isConfigurationAvailable)
        .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
        .accessibilityLabel(AppText.languagePair)
        .accessibilityValue(session.languageSummary)
    }

    @ViewBuilder
    private var outputControl: some View {
        if session.isUsingOpenAIRealtime {
            OpenAIOutputPicker(session: session)
        } else if (session.isUsingNariSTT || session.isUsingGrokSTT || session.isUsingMistralSTT || session.isUsingSoniox) && segmentedControlPresentation != .lockedSummary {
            Menu {
                Picker(AppText.model, selection: nariWorkflowBinding) {
                    ForEach(IntelligenceModel.allCases) { model in
                        Text(model.title).tag(model)
                    }
                }
            } label: {
                AirChip(
                    text: session.isTranscribeOnlyMode ? NariCopy.sourceOnly : AppText.liveTranslation,
                    systemImage: "text.alignleft",
                    tint: AirTranslateDesign.Palette.textPrimary
                )
            }
            .menuIndicator(.hidden)
            .airFocusRing(cornerRadius: 12)
            .accessibilityLabel(AppText.outputMode)
            .accessibilityValue(session.selectedModel.title)
        } else if session.isTranscribeOnlyMode {
            AirChip(
                text: sourceOnlyOutputTitle,
                systemImage: "text.alignleft",
                tint: AirTranslateDesign.Palette.textSecondary
            )
        } else if segmentedControlPresentation == .lockedSummary {
            LockedConsoleSummary(
                title: AppText.outputMode,
                value: usesAPIModeOutputControl ? AppText.liveTranslation : session.liveOutputMode.title,
                systemImage: "waveform"
            )
        } else if usesAPIModeOutputControl {
            Button {
                guard isConfigurationAvailable else { return }
                session.useTranslationMode()
            } label: {
                AirChip(
                    text: AppText.liveTranslation,
                    systemImage: "waveform.badge.magnifyingglass",
                    tint: AirTranslateDesign.Palette.accent
                )
            }
            .buttonStyle(.plain)
            .airFocusRing(cornerRadius: 12)
            .allowsHitTesting(isConfigurationAvailable)
            .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
            .accessibilityLabel(AppText.liveTranslation)
        } else {
            Picker(AppText.outputMode, selection: liveOutputModeBinding) {
                ForEach(LiveOutputMode.allCases) { mode in
                    Image(systemName: mode.systemImage)
                        .accessibilityLabel(mode.title)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 82)
            .allowsHitTesting(isConfigurationAvailable)
            .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
            .help("\(AppText.outputMode): \(session.liveOutputMode.title)")
            .accessibilityLabel(AppText.outputMode)
            .accessibilityValue(session.liveOutputMode.title)
        }
    }

    @ViewBuilder
    private var voiceControl: some View {
        if !session.isTranscribeOnlyMode {
            if segmentedControlPresentation == .lockedSummary {
                LockedConsoleSummary(
                    title: AppText.voiceOutput,
                    value: AppText.voiceShort,
                    systemImage: session.isDubbingEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    spokenValue: session.isDubbingEnabled
                        ? AppText.floatingCaptionPowerOn
                        : AppText.floatingCaptionPowerOff
                )
            } else {
                HStack(spacing: AirTranslateDesign.Spacing.xxs) {
                    Button {
                        guard isConfigurationAvailable else { return }
                        session.isDubbingEnabled.toggle()
                    } label: {
                        Image(systemName: session.isDubbingEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    }
                    .buttonStyle(AirIconButton())
                    .airFocusRing(cornerRadius: 18)
                    .allowsHitTesting(isConfigurationAvailable)
                    .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
                    .accessibilityLabel(AppText.voiceOutput)
                    .accessibilityValue(session.isDubbingEnabled ? AppText.floatingCaptionPowerOn : AppText.floatingCaptionPowerOff)

                    if session.isDubbingEnabled {
                        Button {
                            showsVolume.toggle()
                        } label: {
                            Text(volumePercent)
                                .font(AirTranslateDesign.Typography.meta.monospacedDigit())
                                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
                        .allowsHitTesting(isConfigurationAvailable)
                        .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
                        .accessibilityLabel(AppText.volume)
                        .accessibilityValue(volumePercent)
                    }
                }
            }
        }
    }

    private var compactMenu: some View {
        Menu {
            Section(AppText.languages) {
                if segmentedControlPresentation == .lockedSummary {
                    Text(session.languageSummary)
                } else {
                    if !usesAutomaticSource {
                        Picker(AppText.from, selection: sourceLanguageBinding) {
                            ForEach(session.sourceLanguageChoices) { language in
                                Text(language.localizedTitle).tag(language)
                            }
                        }
                    } else {
                        Text(AppText.autoDetectInput)
                    }
                    if !session.isTranscribeOnlyMode {
                        Picker(AppText.to, selection: targetLanguageBinding) {
                            ForEach(LanguageOption.supported.filter { usesAutomaticSource || $0 != session.sourceLanguage }) { language in
                                Text(language.localizedTitle).tag(language)
                            }
                        }
                    }
                }
            }

            Section(AppText.output) {
                if session.isUsingOpenAIRealtime {
                    Picker(AppText.outputMode, selection: liveOutputModeBinding) {
                        ForEach(LiveOutputMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.systemImage).tag(mode)
                        }
                    }
                    .disabled(!isConfigurationAvailable)
                } else if (session.isUsingNariSTT || session.isUsingGrokSTT || session.isUsingMistralSTT || session.isUsingSoniox) && segmentedControlPresentation != .lockedSummary {
                    Picker(AppText.model, selection: nariWorkflowBinding) {
                        ForEach(IntelligenceModel.allCases) { model in
                            Text(model.title).tag(model)
                        }
                    }
                } else if session.isTranscribeOnlyMode {
                    Text(sourceOnlyOutputTitle)
                } else if segmentedControlPresentation == .lockedSummary {
                    Text(session.liveOutputMode.title)
                } else if usesAPIModeOutputControl {
                    Button(AppText.liveTranslation) {
                        guard isConfigurationAvailable else { return }
                        session.useTranslationMode()
                    }
                } else {
                    Picker(AppText.outputMode, selection: liveOutputModeBinding) {
                        ForEach(LiveOutputMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                }
            }

            if !session.isTranscribeOnlyMode {
                Section(AppText.voiceOutput) {
                    if segmentedControlPresentation == .lockedSummary {
                        Text(session.isDubbingEnabled ? AppText.floatingCaptionPowerOn : AppText.floatingCaptionPowerOff)
                    } else {
                        Button(session.isDubbingEnabled ? AppText.turnVoiceOutputOff : AppText.turnVoiceOutputOn) {
                            guard isConfigurationAvailable else { return }
                            session.isDubbingEnabled.toggle()
                        }
                        if session.isDubbingEnabled {
                            Button("\(AppText.volume) · \(volumePercent)") {
                                showsVolume = true
                            }
                        }
                    }
                }
            }
        } label: {
            Label(AppText.moreControls, systemImage: "ellipsis")
                .font(AirTranslateDesign.Typography.label)
                .frame(height: 36)
        }
        .menuIndicator(.hidden)
        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
        .help(AppText.moreControls)
        .accessibilityLabel(AppText.moreControls)
    }

    private var engineButton: some View {
        ProcessingModePicker(session: session)
    }

    private var volumePopover: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
            Label(AppText.voiceOutput, systemImage: "speaker.wave.2.fill")
                .font(AirTranslateDesign.Typography.label)
                .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
            HStack {
                Image(systemName: "speaker.fill")
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                Slider(value: translatedVoiceVolumeBinding, in: 0...1, step: 0.05)
                    .frame(width: 180)
                    .allowsHitTesting(isConfigurationAvailable)
                    .accessibilityRespondsToUserInteraction(isConfigurationAvailable)
                    .accessibilityLabel(AppText.volume)
                    .accessibilityValue(volumePercent)
                Text(volumePercent)
                    .font(AirTranslateDesign.Typography.meta.monospacedDigit())
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .frame(width: 38)
            }
        }
        .padding(AirTranslateDesign.Spacing.md)
        .background(AirTranslateDesign.Palette.raised)
    }

    private var consoleDivider: some View {
        Rectangle()
            .fill(AirTranslateDesign.Palette.hairline)
            .frame(width: 1, height: 28)
    }

    private var lockGroupIndicator: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
            .help(AppText.lockedDuringSession)
            .accessibilityLabel(AppText.lockedDuringSession)
    }

    private var isConfigurationAvailable: Bool {
        !SidebarSessionConfigurationAccess.isLocked(
            isRunning: session.isRunning,
            isStarting: session.isStarting
        )
    }

    private var segmentedControlPresentation: SidebarSegmentedControlPresentation {
        SidebarSessionConfigurationAccess.segmentedControlPresentation(
            isRunning: session.isRunning,
            isStarting: session.isStarting
        )
    }

    private var audioInputSourceBinding: Binding<AudioInputSource> {
        guardedBinding($session.audioInputSource)
    }

    private var liveOutputModeBinding: Binding<LiveOutputMode> {
        Binding(
            get: { session.liveOutputMode },
            set: { mode in
                guard isConfigurationAvailable else { return }
                session.useLiveOutputMode(mode)
            }
        )
    }

    private var sourceLanguageBinding: Binding<LanguageOption> {
        Binding(
            get: { session.sourceLanguage },
            set: { language in
                guard isConfigurationAvailable else { return }
                session.useQuickSourceLanguage(language)
            }
        )
    }

    private var targetLanguageBinding: Binding<LanguageOption> {
        Binding(
            get: { session.targetLanguage },
            set: { language in
                guard isConfigurationAvailable else { return }
                session.useQuickTargetLanguage(language)
            }
        )
    }

    private var translatedVoiceVolumeBinding: Binding<Double> {
        guardedBinding($session.translatedVoiceVolume)
    }

    private var nariWorkflowBinding: Binding<IntelligenceModel> {
        Binding(
            get: { session.isTranscribeOnlyMode ? .appleSpeechOnly : .appleSystem },
            set: { model in
                guard isConfigurationAvailable else { return }
                if model == .appleSpeechOnly {
                    session.useTranscribeOnlyMode()
                } else {
                    session.useTranslationMode()
                }
            }
        )
    }

    private func guardedBinding<Value>(_ binding: Binding<Value>) -> Binding<Value> {
        Binding(
            get: { binding.wrappedValue },
            set: { value in
                guard isConfigurationAvailable else { return }
                binding.wrappedValue = value
            }
        )
    }

    private var usesOpenAIAutoLanguageFlow: Bool {
        ProcessingEngine.current(for: session) == .openAI
            && (session.isUsingOpenAIRealtimeTranslation
                || (session.isUsingGPTTranscriptionMode && session.openAIRealtimeOptions.autoDetectLanguages))
    }

    private var usesAutomaticSource: Bool {
        if session.isUsingCohere { return session.isCohereSourceAutoDetectionEnabled }
        if session.isUsingQwenTranslation { return true }
        if session.isUsingSoniox { return session.isSonioxSourceAutoDetectionEnabled }
        if session.isUsingMistralSTT { return session.isMistralSourceAutoDetectionEnabled }
        if session.isUsingGrokSTT { return session.isGrokSourceAutoDetectionEnabled }
        if session.isUsingNariSTT { return session.isNariSourceAutoDetectionEnabled }
        return session.isAppleSourceAutoDetectionEnabled
            || usesOpenAIAutoLanguageFlow
            || session.isUsingGeminiTranscriptionMode
            || session.isUsingMetaScribe
    }

    private var usesAPIModeOutputControl: Bool {
        ![.apple, .hyMT, .cohere].contains(ProcessingEngine.current(for: session))
    }

    private var sourceOnlyOutputTitle: String {
        session.isUsingGeminiTranscriptionMode || session.isUsingNariSTT || session.isUsingGrokSTT || session.isUsingMistralSTT || session.isUsingSoniox || session.isUsingCohere ? AppText.originalOnly : AppText.gptTranscriptionSourceOnly
    }

    private var selectedMicrophoneName: String {
        session.microphoneInputDevices.first { $0.id == session.selectedMicrophoneInputDeviceID }?.name
            ?? MicrophoneInputDevice.systemDefault.name
    }

    private var volumePercent: String {
        "\(Int((session.translatedVoiceVolume * 100).rounded()))%"
    }
}

private struct SessionStatusPill: View {
    let session: TranslationSessionStore

    var body: some View {
        Group {
            if session.captureControlState.phase == .idle {
                Image(systemName: symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26, height: 26)
                    .background(AirTranslateDesign.Palette.raised, in: Circle())
                    .overlay {
                        Circle().strokeBorder(AirTranslateDesign.Palette.hairline)
                    }
            } else {
                AirChip(text: title, systemImage: symbolName, tint: tint)
            }
        }
        .help(session.statusMessage)
        .accessibilityLabel(title)
        .accessibilityValue(session.statusMessage)
    }

    private var title: String {
        session.captureControlState.statusTitle(statusMessage: session.statusMessage)
    }

    private var symbolName: String {
        switch session.captureControlState.phase {
        case .starting, .finishing: "hourglass.circle.fill"
        case .reconnecting: "arrow.triangle.2.circlepath"
        case .paused: "pause.circle.fill"
        case .running: "waveform.circle.fill"
        case .idle: session.statusMessage == AppText.ready ? "checkmark.circle.fill" : "circle.dotted"
        }
    }

    private var tint: Color {
        switch session.captureControlState.phase {
        case .starting, .finishing, .reconnecting, .paused:
            AirTranslateDesign.Palette.paused
        case .running:
            AirTranslateDesign.Palette.live
        case .idle:
            session.statusMessage == AppText.ready
                ? AirTranslateDesign.Palette.live : AirTranslateDesign.Palette.textSecondary
        }
    }
}

struct PermissionActionButton: View {
    let session: TranslationSessionStore
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if needsPermissionAction {
            Button {
                session.requestPermissionSettings()
                openSettings()
                session.startCapturePermissionSetup()
            } label: {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.warning)
                    .frame(width: 28, height: 28)
                    .background(AirTranslateDesign.Palette.pausedSoft, in: Circle())
            }
            .buttonStyle(AirTranslatePressButtonStyle())
            .airFocusRing(cornerRadius: 14)
            .disabled(session.capturePermissionSetup.isRequesting)
            .help(PermissionSetupCopy.start)
            .accessibilityLabel(PermissionSetupCopy.start)
        }
    }

    var needsPermissionAction: Bool {
        guard !session.isRunning, !session.isStarting,
              session.captureStartFailureMessage == nil else { return false }
        return session.statusMessage.localizedCaseInsensitiveContains("permission")
            || session.statusMessage.localizedCaseInsensitiveContains("권한")
            || session.statusMessage.localizedCaseInsensitiveContains("権限")
            || session.statusMessage.localizedCaseInsensitiveContains("权限")
    }
}

private struct ConsoleCaptureControls: View {
    let session: TranslationSessionStore
    @FocusState private var isCaptureFocused: Bool

    var body: some View {
        Button {
            if session.isRunning || session.isStarting {
                session.stop()
            } else {
                session.start()
            }
        } label: {
            HStack(spacing: AirTranslateDesign.Spacing.xs) {
                if session.captureControlState.phase.showsProgress {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: session.captureControlState.phase.actionSystemImage)
                }

                if session.captureControlState.phase == .running {
                    SessionAudioWaveform(session: session)
                }
            }
            .frame(minWidth: 16, minHeight: 16)
        }
        .buttonStyle(AirPillButtonStyle(
            kind: captureButtonKind,
            minWidth: session.captureControlState.phase == .running ? 84 : 58
        ))
        .disabled(!session.captureControlState.canToggleCapture)
        .airFocusRing(cornerRadius: 20, focus: $isCaptureFocused)
        .help(captureTitle)
        .accessibilityLabel(captureTitle)
        .accessibilityValue(captureStateDescription)

        Button {
            session.isPaused ? session.resume() : session.pause()
        } label: {
            Image(systemName: session.isPaused ? "play.fill" : "pause.fill")
        }
        .buttonStyle(AirIconButton())
        .airFocusRing(cornerRadius: 18)
        .disabled(!session.captureControlState.canTogglePause)
        .help(session.isPaused ? AppText.resume : AppText.pause)
        .accessibilityLabel(session.isPaused ? AppText.resume : AppText.pause)
    }

    private var captureTitle: String {
        session.captureControlState.phase.actionTitle
    }

    private var captureStateDescription: String {
        session.captureControlState.statusTitle(statusMessage: session.statusMessage)
    }

    private var captureButtonKind: AirPillButtonKind {
        if session.captureControlState.phase == .paused { return .paused }
        if session.isRunning || session.isStarting { return .stop }
        return .start
    }
}

private struct SessionAudioWaveform: View {
    let session: TranslationSessionStore

    var body: some View {
        AudioLevelWaveform(
            level: session.latestAudioLevel,
            date: Date(),
            barCount: 5,
            width: 34,
            height: 14,
            barWidth: 3,
            barSpacing: 2,
            tint: AirTranslateDesign.Palette.danger
        )
    }
}

private struct LockedConsoleSummary: View {
    let title: String
    let value: String
    let systemImage: String
    var spokenValue: String? = nil

    var body: some View {
        Label(value, systemImage: systemImage)
            .font(AirTranslateDesign.Typography.label)
            .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
            .lineLimit(1)
            .padding(.horizontal, AirTranslateDesign.Spacing.xs)
            .frame(height: 32)
            .background(AirTranslateDesign.Palette.raisedHover, in: Capsule())
            .opacity(0.7)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue("\(spokenValue ?? value), \(AppText.lockedDuringSession)")
    }
}
