import SwiftUI

struct OpenAISettingsView: View {
    static let keywordDeleteButtonMinimumTargetSize: CGFloat = 24
    static let keywordChipSpacing: CGFloat = 8

    @Bindable var session: TranslationSessionStore
    @Environment(\.openSettings) private var openSettings
    @State private var newKeywordInput = ""
    @State private var keywordFeedback: (message: String, isError: Bool)?

    private var isLocked: Bool {
        session.isRunning || session.isStarting
    }

    private var activeTranscriptionModel: OpenAIRealtimeTranscriptionModel {
        session.preferredOpenAITranscriptionModel.isSelectable
            ? session.preferredOpenAITranscriptionModel
            : .gptLiveTranscribe
    }

    private var showsStrengthSlider: Bool {
        switch session.openAIRealtimeOptions.noiseReductionMode {
        case .nearField, .farField:
            true
        case .auto, .off:
            false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.md) {
            headerCard

            if isLocked {
                sessionLockBanner
            }

            if !session.hasOpenAIAPIKey {
                SettingsNoticeActionRow(
                    text: AppText.openAIAPIKeyRequiredForGPTMode,
                    systemImage: "key",
                    actionTitle: SettingsCopy.enterOpenAIAPIKey
                ) {
                    session.requestAPIKeySettings(provider: .openAI)
                    openSettings()
                }
                .padding(.horizontal, AirTranslateDesign.Spacing.md)
                .padding(.vertical, AirTranslateDesign.Spacing.xxs)
                .airRaisedSurface()
            }

            coreConfigurationCard

            if session.openAIOutputMode == .translation {
                translateSection
            } else {
                transcribeSection
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("openAISettingsView")
    }

    // MARK: - Header

    private var headerCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: AirTranslateDesign.Spacing.sm) {
                headerIdentity
                Spacer(minLength: AirTranslateDesign.Spacing.sm)
                ratePills
            }
            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                headerIdentity
                ratePills
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AirTranslateDesign.Spacing.md)
        .airRaisedSurface()
    }

    private var headerIdentity: some View {
        HStack(spacing: AirTranslateDesign.Spacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AirTranslateDesign.Palette.accentSoft)
                    .frame(width: 40, height: 40)
                Image(systemName: "waveform.badge.mic")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("OpenAI")
                    .font(AirTranslateDesign.Typography.settingsTitle)
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                Text(OpenAIUICopy.headerSubtitle)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .lineLimit(2)
            }
        }
    }

    private var ratePills: some View {
        HStack(spacing: 6) {
            ratePill(
                id: "gpt-realtime-translate",
                tierName: "gpt-realtime-translate",
                price: "$0.034/min",
                isActive: session.openAIOutputMode == .translation
            )
            ratePill(
                id: OpenAIRealtimeTranscriptionModel.gptLiveTranscribe.rawValue,
                tierName: OpenAIRealtimeTranscriptionModel.gptLiveTranscribe.rawValue,
                price: OpenAIRealtimeTranscriptionModel.gptLiveTranscribe.ratePillText,
                isActive: session.openAIOutputMode == .transcription
                    && activeTranscriptionModel == .gptLiveTranscribe
            )
            ratePill(
                id: OpenAIRealtimeTranscriptionModel.gptTranscribe.rawValue,
                tierName: OpenAIRealtimeTranscriptionModel.gptTranscribe.rawValue,
                price: OpenAIRealtimeTranscriptionModel.gptTranscribe.ratePillText,
                isActive: session.openAIOutputMode == .transcription
                    && activeTranscriptionModel == .gptTranscribe
            )
        }
    }

    private func ratePill(id: String, tierName: String, price: String, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(price)
                .font(AirTranslateDesign.Typography.meta.monospacedDigit().weight(isActive ? .semibold : .regular))
        }
        .foregroundStyle(
            isActive
                ? AirTranslateDesign.Palette.accent
                : AirTranslateDesign.Palette.textSecondary
        )
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            isActive
                ? AirTranslateDesign.Palette.accentSoft
                : AirTranslateDesign.Palette.settledCard,
            in: Capsule()
        )
        .overlay {
            Capsule()
                .strokeBorder(
                    isActive
                        ? AirTranslateDesign.Palette.accent.opacity(0.75)
                        : AirTranslateDesign.Palette.hairline,
                    lineWidth: isActive ? 1.5 : 1
                )
        }
        .help("\(tierName) · \(price) · \(isActive ? OpenAIUICopy.activeTierStatus : OpenAIUICopy.inactiveTierStatus)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tierName), \(price)")
        .accessibilityValue(isActive ? OpenAIUICopy.activeTierStatus : OpenAIUICopy.inactiveTierStatus)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier("openAIRatePill.\(id)")
    }

    // MARK: - Lock Banner

    private var sessionLockBanner: some View {
        HStack(spacing: AirTranslateDesign.Spacing.sm) {
            Image(systemName: "lock.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AirTranslateDesign.Palette.paused)
            Text(OpenAIUICopy.sessionLockBanner)
                .font(AirTranslateDesign.Typography.meta)
                .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.md)
        .padding(.vertical, AirTranslateDesign.Spacing.sm)
        .background(
            AirTranslateDesign.Palette.pausedFill,
            in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                .strokeBorder(AirTranslateDesign.Palette.paused.opacity(0.35))
        }
        .accessibilityIdentifier("openAISessionLockBanner")
    }

    // MARK: - Core Configuration Card

    private var coreConfigurationCard: some View {
        SettingsGroup(title: OpenAIUICopy.coreSection) {
            SettingsControlRow(
                title: AppText.outputMode,
                detail: AppText.openAIAudioDescription,
                systemImage: "arrow.left.arrow.right"
            ) {
                OpenAIOutputPicker(session: session)
            }

            SettingsControlRow(
                title: OpenAICopy.noiseReductionTitle,
                detail: OpenAICopy.noiseReductionTooltip,
                systemImage: "waveform.path.ecg"
            ) {
                Picker(OpenAICopy.noiseReductionTitle, selection: noiseReductionModeBinding) {
                    ForEach(OpenAINoiseReductionMode.allCases) { mode in
                        Text(noiseReductionOptionLabel(for: mode)).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(minWidth: 200, maxWidth: 280)
                .disabled(isLocked)
                .accessibilityIdentifier("openAINoiseReductionPicker")
            }

            if showsStrengthSlider {
                SettingsControlRow(
                    title: OpenAICopy.noiseReductionStrengthTitle,
                    detail: OpenAIUICopy.strengthDetail,
                    systemImage: "slider.horizontal.3"
                ) {
                    HStack(spacing: 10) {
                        Slider(value: noiseReductionStrengthBinding, in: 0...1, step: 0.05)
                            .frame(width: 150)
                            .tint(AirTranslateDesign.Palette.accent)
                            .disabled(isLocked)
                            .accessibilityLabel(OpenAICopy.noiseReductionStrengthTitle)
                            .accessibilityValue(formattedStrength)
                            .accessibilityIdentifier("openAINoiseReductionStrengthSlider")
                        Text(formattedStrength)
                            .font(AirTranslateDesign.Typography.meta.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                            .frame(width: 38, alignment: .trailing)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    // MARK: - Translate Section

    private var translateSection: some View {
        SettingsGroup(title: OpenAIUICopy.translateSection) {
            SettingsToggleRow(
                title: OpenAICopy.includeTranslationInputTranscriptTitle,
                detail: OpenAICopy.includeTranslationInputTranscriptTooltip,
                systemImage: "text.bubble",
                detailLineLimit: nil,
                isOn: includeInputTranscriptBinding
            )
            .disabled(isLocked)
            .accessibilityIdentifier("openAIIncludeSourceTranscriptToggle")

            HStack(alignment: .top, spacing: AirTranslateDesign.Spacing.sm) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.paused)
                    .padding(.top, 1)
                Text(OpenAICopy.realtimeTranslatePricingNote)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(AirTranslateDesign.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                AirTranslateDesign.Palette.settledCard,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    .strokeBorder(AirTranslateDesign.Palette.hairline)
            }
            .padding(.vertical, AirTranslateDesign.Spacing.sm)
            .accessibilityIdentifier("openAITranslateBillingCallout")
        }
    }

    // MARK: - Transcribe Section

    private var transcribeSection: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.md) {
            SettingsGroup(title: OpenAIUICopy.transcribeSection) {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: AirTranslateDesign.Spacing.xs),
                        GridItem(.flexible(), spacing: AirTranslateDesign.Spacing.xs)
                    ],
                    spacing: AirTranslateDesign.Spacing.xs
                ) {
                    ForEach(OpenAIRealtimeTranscriptionModel.selectableCases) { model in
                        transcriptionModelCard(model)
                    }
                }
                .padding(.vertical, AirTranslateDesign.Spacing.sm)

                if activeTranscriptionModel == .gptLiveTranscribe {
                    SettingsControlRow(
                        title: OpenAICopy.delayTitle,
                        detail: OpenAICopy.delayTooltip,
                        systemImage: "gauge.with.dots.needle.33percent"
                    ) {
                        Picker(OpenAICopy.delayTitle, selection: delayBinding) {
                            ForEach(OpenAITranscriptionDelay.allCases) { delay in
                                Text(shortDelayTitle(for: delay)).tag(delay)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .tint(AirTranslateDesign.Palette.accent)
                        .frame(minWidth: 260, maxWidth: 360)
                        .allowsHitTesting(!isLocked)
                        .accessibilityRespondsToUserInteraction(!isLocked)
                        .opacity(isLocked ? 0.6 : 1)
                        .accessibilityIdentifier("openAITranscriptionDelayPicker")
                    }
                } else {
                    SettingsControlRow(
                        title: OpenAICopy.turnDetectionTitle,
                        detail: OpenAICopy.turnDetectionTooltip,
                        systemImage: "waveform.and.magnifyingglass"
                    ) {
                        Picker(OpenAICopy.turnDetectionTitle, selection: turnDetectionBinding) {
                            Text("Semantic VAD").tag(OpenAITurnDetectionMode.semanticVAD)
                            Text("Server VAD").tag(OpenAITurnDetectionMode.serverVAD)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .tint(AirTranslateDesign.Palette.accent)
                        .frame(minWidth: 220, maxWidth: 280)
                        .allowsHitTesting(!isLocked)
                        .accessibilityRespondsToUserInteraction(!isLocked)
                        .opacity(isLocked ? 0.6 : 1)
                        .accessibilityIdentifier("openAITurnDetectionPicker")
                    }

                    if session.openAIRealtimeOptions.turnDetectionMode == .semanticVAD {
                        SettingsControlRow(
                            title: OpenAICopy.eagernessTitle,
                            detail: OpenAIUICopy.eagernessDetail,
                            systemImage: "timer"
                        ) {
                            Picker(OpenAICopy.eagernessTitle, selection: eagernessBinding) {
                                ForEach(OpenAISemanticVADEagerness.allCases) { eagerness in
                                    Text(shortEagernessTitle(for: eagerness)).tag(eagerness)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .tint(AirTranslateDesign.Palette.accent)
                            .frame(minWidth: 220, maxWidth: 280)
                            .allowsHitTesting(!isLocked)
                            .accessibilityRespondsToUserInteraction(!isLocked)
                            .opacity(isLocked ? 0.6 : 1)
                            .accessibilityIdentifier("openAISemanticVADEagernessPicker")
                        }
                    }
                }
            }

            sharedContextCard
        }
    }

    private func transcriptionModelCard(_ model: OpenAIRealtimeTranscriptionModel) -> some View {
        let isSelected = activeTranscriptionModel == model
        return Button {
            guard !isLocked else { return }
            session.useGPTTranscriptionMode(model: model)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(model.rawValue)
                        .font(AirTranslateDesign.Typography.label.weight(.semibold))
                        .foregroundStyle(
                            isSelected
                                ? AirTranslateDesign.Palette.textPrimary
                                : AirTranslateDesign.Palette.textSecondary
                        )
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(model.ratePillText)
                        .font(AirTranslateDesign.Typography.meta.monospacedDigit().weight(.medium))
                        .foregroundStyle(
                            isSelected
                                ? AirTranslateDesign.Palette.accent
                                : AirTranslateDesign.Palette.textSecondary
                        )
                }
                Text(model.protocolBadge(turnDetectionMode: session.openAIRealtimeOptions.turnDetectionMode))
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            }
            .padding(AirTranslateDesign.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? AirTranslateDesign.Palette.accentSoft
                    : AirTranslateDesign.Palette.settledCard,
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? AirTranslateDesign.Palette.accent
                            : AirTranslateDesign.Palette.hairline,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
        .accessibilityLabel("\(model.rawValue) \(model.ratePillText)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("openAITranscriptionModelCard.\(model.rawValue)")
    }

    // MARK: - Shared Context Card

    private var sharedContextCard: some View {
        SettingsGroup(title: OpenAIUICopy.contextSection) {
            SettingsToggleRow(
                title: OpenAICopy.autoDetectLanguagesTitle,
                detail: OpenAICopy.autoDetectLanguagesTooltip,
                systemImage: "globe.badge.chevron.backward",
                detailLineLimit: nil,
                isOn: autoDetectBinding
            )
            .disabled(isLocked)
            .accessibilityIdentifier("openAIAutoDetectLanguagesToggle")

            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                HStack {
                    Label(OpenAICopy.promptTitle, systemImage: "text.quote")
                        .font(AirTranslateDesign.Typography.label.weight(.medium))
                    Spacer()
                    Text("\(session.openAIRealtimeOptions.prompt.count)/\(OpenAIRealtimeSessionOptions.maxPromptLength)")
                        .font(AirTranslateDesign.Typography.meta.monospacedDigit())
                        .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                }
                TextField(OpenAICopy.promptPlaceholder, text: promptBinding)
                    .textFieldStyle(.plain)
                    .font(AirTranslateDesign.Typography.label)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(
                        AirTranslateDesign.Palette.canvas,
                        in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                            .strokeBorder(AirTranslateDesign.Palette.hairline)
                    }
                    .disabled(isLocked)
                    .accessibilityIdentifier("openAIPromptField")
                Text(OpenAICopy.promptTooltip)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, AirTranslateDesign.Spacing.sm)
            .settingsRowSeparator()

            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                HStack {
                    Label(OpenAICopy.keywordsTitle, systemImage: "tag")
                        .font(AirTranslateDesign.Typography.label.weight(.medium))
                    Spacer()
                    Text("\(session.openAIRealtimeOptions.keywords.count)/\(OpenAIKeywordSanitizer.maxCount)")
                        .font(AirTranslateDesign.Typography.meta.monospacedDigit())
                        .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                }

                if !session.openAIRealtimeOptions.keywords.isEmpty {
                    OpenAIKeywordChipFlow(spacing: Self.keywordChipSpacing) {
                        ForEach(session.openAIRealtimeOptions.keywords, id: \.self) { keyword in
                            HStack(spacing: 4) {
                                Text(keyword)
                                    .font(AirTranslateDesign.Typography.meta.weight(.medium))
                                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                                    .lineLimit(1)
                                Button {
                                    session.removeOpenAIKeyword(keyword)
                                    keywordFeedback = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                                        .frame(
                                            minWidth: Self.keywordDeleteButtonMinimumTargetSize,
                                            minHeight: Self.keywordDeleteButtonMinimumTargetSize
                                        )
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .airFocusRing(cornerRadius: Self.keywordDeleteButtonMinimumTargetSize / 2)
                                .disabled(isLocked)
                                .accessibilityLabel(OpenAIUICopy.removeKeyword(keyword))
                            }
                            .padding(.leading, 9)
                            .padding(.trailing, 3)
                            .frame(minHeight: 28)
                            .background(
                                AirTranslateDesign.Palette.settledCard,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(AirTranslateDesign.Palette.hairline)
                            }
                        }
                    }
                }

                HStack(spacing: AirTranslateDesign.Spacing.xs) {
                    TextField(OpenAICopy.keywordsPlaceholder, text: $newKeywordInput)
                        .textFieldStyle(.plain)
                        .font(AirTranslateDesign.Typography.label)
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .background(
                            AirTranslateDesign.Palette.canvas,
                            in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                                .strokeBorder(AirTranslateDesign.Palette.hairline)
                        }
                        .onSubmit(commitKeywordInput)
                        .onChange(of: newKeywordInput) { _, updated in
                            if !updated.isEmpty {
                                keywordFeedback = nil
                            }
                        }
                        .disabled(isLocked)
                        .accessibilityIdentifier("openAIKeywordInputField")

                    Button(OpenAIUICopy.addKeyword) {
                        commitKeywordInput()
                    }
                    .buttonStyle(.bordered)
                    .disabled(isLocked || newKeywordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("openAIAddKeywordButton")
                }

                if let keywordFeedback {
                    let accent = keywordFeedback.isError
                        ? AirTranslateDesign.Palette.danger
                        : AirTranslateDesign.Palette.paused
                    let fill = keywordFeedback.isError
                        ? AirTranslateDesign.Palette.dangerFill
                        : AirTranslateDesign.Palette.pausedFill
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(accent)
                            .padding(.top, 1)
                            .accessibilityHidden(true)
                        Text(keywordFeedback.message)
                            .font(AirTranslateDesign.Typography.meta)
                            .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        fill,
                        in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                            .strokeBorder(accent.opacity(0.45))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("openAIKeywordFeedback")
                }

                Text(OpenAIUICopy.keywordSanitizationHelper)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, AirTranslateDesign.Spacing.sm)
        }
    }

    // MARK: - Bindings & Helpers

    private var formattedStrength: String {
        String(format: "%.2f", session.openAIRealtimeOptions.clampedNoiseReductionStrength)
    }

    private var noiseReductionModeBinding: Binding<OpenAINoiseReductionMode> {
        Binding(
            get: { session.openAIRealtimeOptions.noiseReductionMode },
            set: { mode in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.noiseReductionMode = mode
            }
        )
    }

    private var noiseReductionStrengthBinding: Binding<Double> {
        Binding(
            get: { session.openAIRealtimeOptions.clampedNoiseReductionStrength },
            set: { value in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.noiseReductionStrength =
                    OpenAIRealtimeSessionOptions.clampNoiseReductionStrength(value)
            }
        )
    }

    private var includeInputTranscriptBinding: Binding<Bool> {
        Binding(
            get: { session.openAIRealtimeOptions.includeTranslationInputTranscript },
            set: { value in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.includeTranslationInputTranscript = value
            }
        )
    }

    private var delayBinding: Binding<OpenAITranscriptionDelay> {
        Binding(
            get: { session.openAIRealtimeOptions.transcriptionDelay },
            set: { delay in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.transcriptionDelay = delay
            }
        )
    }

    private var turnDetectionBinding: Binding<OpenAITurnDetectionMode> {
        Binding(
            get: { session.openAIRealtimeOptions.turnDetectionMode },
            set: { mode in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.turnDetectionMode = mode
            }
        )
    }

    private var eagernessBinding: Binding<OpenAISemanticVADEagerness> {
        Binding(
            get: { session.openAIRealtimeOptions.semanticVADEagerness },
            set: { eagerness in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.semanticVADEagerness = eagerness
            }
        )
    }

    private var autoDetectBinding: Binding<Bool> {
        Binding(
            get: { session.openAIRealtimeOptions.autoDetectLanguages },
            set: { value in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.autoDetectLanguages = value
            }
        )
    }

    private var promptBinding: Binding<String> {
        Binding(
            get: { session.openAIRealtimeOptions.prompt },
            set: { value in
                guard !isLocked else { return }
                session.openAIRealtimeOptions.prompt = OpenAIRealtimeSessionOptions.normalizePrompt(value)
            }
        )
    }

    private func commitKeywordInput() {
        guard !isLocked else { return }
        let outcome = session.addOpenAIKeyword(newKeywordInput)
        if let message = OpenAICopy.keywordFeedbackMessage(for: outcome) {
            keywordFeedback = (message: message, isError: outcome.accepted.isEmpty)
            AccessibilityNotification.Announcement(message).post()
            if !outcome.accepted.isEmpty {
                newKeywordInput = ""
            }
        } else {
            keywordFeedback = nil
            newKeywordInput = ""
        }
    }

    private func noiseReductionOptionLabel(for mode: OpenAINoiseReductionMode) -> String {
        switch mode {
        case .auto:
            OpenAIUICopy.noiseReductionAutoDetailed
        case .nearField:
            OpenAICopy.noiseReductionNearField
        case .farField:
            OpenAICopy.noiseReductionFarField
        case .off:
            OpenAICopy.noiseReductionOff
        }
    }

    private func shortDelayTitle(for delay: OpenAITranscriptionDelay) -> String {
        switch delay {
        case .minimal: OpenAICopy.delayMinimal
        case .low:
            AppText.localized(english: "Low", korean: "낮음", japanese: "低", chineseSimplified: "低")
        case .medium: OpenAICopy.delayMedium
        case .high: OpenAICopy.delayHigh
        case .xhigh: OpenAICopy.delayXHigh
        }
    }

    private func shortEagernessTitle(for eagerness: OpenAISemanticVADEagerness) -> String {
        switch eagerness {
        case .auto: OpenAICopy.eagernessAuto
        case .low:
            AppText.localized(english: "Low", korean: "낮음", japanese: "低", chineseSimplified: "低")
        case .medium: OpenAICopy.eagernessMedium
        case .high:
            AppText.localized(english: "High", korean: "높음", japanese: "高", chineseSimplified: "高")
        }
    }
}

private struct OpenAIKeywordChipFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : currentX, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private enum OpenAIUICopy {
    static let headerSubtitle = AppText.localized(
        english: "Cloud realtime speech translation and live transcription.",
        korean: "클라우드 실시간 음성 번역과 전사 엔진을 설정합니다.",
        japanese: "クラウドのリアルタイム音声翻訳と文字起こしを設定します。",
        chineseSimplified: "配置云端实时语音翻译与转写引擎。"
    )
    static let sessionLockBanner = AppText.localized(
        english: "Output mode, model, and protocol options are locked while capturing.",
        korean: "캡처 중에는 출력 모드·모델·프로토콜 설정을 바꿀 수 없습니다.",
        japanese: "収録中は出力モード・モデル・プロトコル設定を変更できません。",
        chineseSimplified: "采集期间锁定输出模式、模型与协议参数。"
    )
    static let coreSection = AppText.localized(
        english: "Realtime Session",
        korean: "실시간 세션",
        japanese: "リアルタイムセッション",
        chineseSimplified: "实时会话"
    )
    static let translateSection = AppText.localized(
        english: "Translate",
        korean: "번역",
        japanese: "翻訳",
        chineseSimplified: "翻译"
    )
    static let transcribeSection = AppText.localized(
        english: "Transcribe",
        korean: "전사",
        japanese: "文字起こし",
        chineseSimplified: "转写"
    )
    static let contextSection = AppText.localized(
        english: "Context & Glossary",
        korean: "맥락 및 용어집",
        japanese: "コンテキストと用語集",
        chineseSimplified: "上下文与词汇表"
    )
    static let noiseReductionAutoDetailed = AppText.localized(
        english: "Auto (Mic: Near-field · Mac: Off)",
        korean: "자동 (마이크: 근거리 · Mac: 끔)",
        japanese: "自動（マイク: 近距離・Mac: オフ）",
        chineseSimplified: "自动（麦克风: 近场 · Mac: 关闭）"
    )
    static let strengthDetail = AppText.localized(
        english: "Adjusts filtering intensity from 0.00 to 1.00.",
        korean: "필터 적용 강도를 0.00~1.00 범위로 조절합니다.",
        japanese: "フィルター強度を 0.00〜1.00 の範囲で調整します。",
        chineseSimplified: "在 0.00 至 1.00 之间调节降噪强度。"
    )
    static let eagernessDetail = AppText.localized(
        english: "Balances patience against fast turn finalization.",
        korean: "문장 대기 여유와 빠른 확정 사이의 균형을 조절합니다.",
        japanese: "発話待機の余裕と確定速度のバランスを調整します。",
        chineseSimplified: "在等待耐心与快速断句之间取得平衡。"
    )
    static let addKeyword = AppText.localized(
        english: "Add",
        korean: "추가",
        japanese: "追加",
        chineseSimplified: "添加"
    )
    static func removeKeyword(_ keyword: String) -> String {
        AppText.localized(
            english: "Remove \(keyword)",
            korean: "\(keyword) 삭제",
            japanese: "\(keyword)を削除",
            chineseSimplified: "移除 \(keyword)"
        )
    }
    static let activeTierStatus = AppText.localized(
        english: "Active",
        korean: "선택됨",
        japanese: "選択中",
        chineseSimplified: "当前使用"
    )
    static let inactiveTierStatus = AppText.localized(
        english: "Inactive",
        korean: "비활성",
        japanese: "非選択",
        chineseSimplified: "未启用"
    )
    static let keywordSanitizationHelper = AppText.localized(
        english: "Sanitized automatically — angle brackets < > and line breaks are skipped.",
        korean: "자동으로 정리되며 꺾쇠(< >)와 줄바꿈이 포함된 항목은 제외됩니다.",
        japanese: "自動で整理され、山括弧 < > や改行を含む項目は除外されます。",
        chineseSimplified: "自动清理 — 包含尖括号 < > 或换行的词条会被忽略。"
    )
}
