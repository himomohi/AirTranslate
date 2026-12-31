import SwiftUI

private enum EngineHubFilter: String, CaseIterable, Identifiable {
    case all, ready, onDevice, cloud
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: AppText.localized(english: "All", korean: "전체", japanese: "すべて", chineseSimplified: "全部")
        case .ready: AppText.localized(english: "Ready", korean: "사용 가능", japanese: "利用可能", chineseSimplified: "可用")
        case .onDevice: AppText.localized(english: "On-Device", korean: "온디바이스", japanese: "オンデバイス", chineseSimplified: "本地")
        case .cloud: AppText.localized(english: "Cloud", korean: "클라우드", japanese: "クラウド", chineseSimplified: "云端")
        }
    }

    var systemImage: String {
        switch self {
        case .all: "square.grid.2x2"
        case .ready: "checkmark.circle"
        case .onDevice: "desktopcomputer"
        case .cloud: "cloud"
        }
    }
}

struct ProcessingModePicker: View {
    @Bindable var session: TranslationSessionStore
    @Environment(\.openSettings) private var openSettings
    @State private var isPresented = false
    @State private var filter: EngineHubFilter = .all
    @State private var providerListHeight: CGFloat = ProcessingModePicker.maximumListHeight

    private var currentEngine: ProcessingEngine { .current(for: session) }

    nonisolated private static let maximumListHeight: CGFloat = 375
    private static let onDeviceEngines: [ProcessingEngine] = [.apple, .hyMT, .cohere]
    private static let cloudRealtimeEngines: [ProcessingEngine] = [.openAI, .gemini, .qwen, .soniox]
    private static let cloudTranscribeEngines: [ProcessingEngine] = [.azure, .grok, .nari, .meta, .mistral]

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: currentEngine.credentialProvider == nil ? "desktopcomputer" : "cpu")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
                Text(currentModelTitle)
                    .font(AirTranslateDesign.Typography.label)
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            }
            .padding(.horizontal, AirTranslateDesign.Spacing.xs)
            .frame(minWidth: 100, maxWidth: 210, minHeight: 32)
            .background(AirTranslateDesign.Palette.raisedHover, in: Capsule())
            .overlay { Capsule().strokeBorder(AirTranslateDesign.Palette.hairline) }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .airFocusRing(cornerRadius: 16)
        .help(ModePickerCopy.chooseProviderAndModel)
        .accessibilityLabel(ModePickerCopy.chooseProviderAndModel)
        .accessibilityValue(currentModelTitle)
        .accessibilityIdentifier("processingModePicker")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(ModePickerCopy.chooseProviderAndModel)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if session.isRunning || session.isStarting {
                        InlineHelpIcon(symbol: "lock.fill", help: AppText.lockedDuringSession)
                            .accessibilityIdentifier("processingModeLockInfo")
                    }
                    InlineHelpIcon(symbol: "dollarsign.circle", help: ProcessingModeInfo.pricingNote)
                        .accessibilityIdentifier("processingModePricingInfo")
                }

                Picker(ModePickerCopy.filterLabel, selection: $filter) {
                    ForEach(EngineHubFilter.allCases) { item in
                        Image(systemName: item.systemImage)
                            .accessibilityLabel(item.title)
                            .tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .help("\(ModePickerCopy.filterLabel): \(filter.title)")
                .accessibilityValue(filter.title)

                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        let visibleOnDevice = visibleEngines(from: Self.onDeviceEngines)
                        let visibleCloudRealtime = visibleEngines(from: Self.cloudRealtimeEngines)
                        let visibleCloudTranscribe = visibleEngines(from: Self.cloudTranscribeEngines)

                        if filter == .ready && visibleOnDevice.isEmpty && visibleCloudRealtime.isEmpty && visibleCloudTranscribe.isEmpty {
                            Text(ModePickerCopy.noneReady)
                                .foregroundStyle(.secondary)
                                .padding(.vertical)
                        }
                        if filter != .cloud && !visibleOnDevice.isEmpty {
                            engineSection(title: ModePickerCopy.onDeviceSection) {
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                    ForEach(visibleOnDevice) { engine in
                                        engineCard(engine)
                                    }
                                }
                            }
                        }

                        if filter != .onDevice && !visibleCloudRealtime.isEmpty {
                            engineSection(title: ModePickerCopy.cloudRealtimeSection) {
                                VStack(spacing: 6) {
                                    ForEach(visibleCloudRealtime) { engine in
                                        engineCard(engine)
                                    }
                                }
                            }
                        }

                        if filter != .onDevice && !visibleCloudTranscribe.isEmpty {
                            engineSection(title: ModePickerCopy.cloudTranscribeSection) {
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                    ForEach(visibleCloudTranscribe) { engine in
                                        engineCard(engine)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        min(Self.maximumListHeight, geometry.size.height.rounded(.up))
                    } action: { height in
                        if height > 0 { providerListHeight = height }
                    }
                }
                .frame(height: providerListHeight)
                .scrollBounceBehavior(.basedOnSize)
                .accessibilityIdentifier("processingProviderList")

                Divider()

                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Text(ModePickerCopy.model)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                        Spacer(minLength: 4)
                        providerModelPicker
                    }
                    .accessibilityIdentifier("mainProviderModelSelection")

                    if !session.isTranscribeOnlyMode {
                        HStack(spacing: 8) {
                            Text(ModePickerCopy.speechModel)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                            InlineHelpIcon(symbol: "info.circle", help: ModePickerCopy.speechModelAvailabilityDetail)
                            Spacer(minLength: 4)
                            Picker(ModePickerCopy.speechModel, selection: $session.speechSynthesisModel) {
                                ForEach(SpeechSynthesisModel.allCases) { model in
                                    Text(model.title).tag(model)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .disabled(session.isRunning || session.isStarting)
                            .accessibilityLabel(ModePickerCopy.speechModel)
                            .accessibilityValue(session.speechSynthesisModel.title)
                            .accessibilityIdentifier("mainSpeechSynthesisModelPicker")
                        }
                        if session.speechSynthesisModel.isMAIVoice && !session.hasOpenRouterAPIKey {
                            Button(MAIVoiceCopy.configure) {
                                session.requestedSettingsCategoryID = "apiKeys"
                                session.requestedAPIKeyProvider = .openRouter
                                isPresented = false
                                openSettings()
                            }
                            .help(MAIVoiceCopy.keyRequired)
                            .accessibilityIdentifier("mainMAIVoiceConfigure")
                        }
                        if session.speechSynthesisModel.isQwenTTS && !session.hasQwenAPIKey {
                            Button(QwenCopy.ttsConfigure) {
                                session.requestedSettingsCategoryID = "apiKeys"
                                session.requestedAPIKeyProvider = .qwen
                                isPresented = false
                                openSettings()
                            }
                            .help(QwenCopy.ttsKeyRequired)
                            .accessibilityIdentifier("mainQwenTTSConfigure")
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "creditcard")
                            .font(.system(size: 11))
                            .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                        Text(currentEngine.information(in: session).price)
                            .font(AirTranslateDesign.Typography.meta)
                            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer()
                        Button {
                            session.requestAPIKeySettings()
                            isPresented = false
                            openSettings()
                        } label: {
                            Image(systemName: "key.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AirTranslateDesign.Palette.accent)
                                .frame(width: 26, height: 24)
                                .background(AirTranslateDesign.Palette.accentSoft, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .airFocusRing(cornerRadius: 12)
                        .help(ModePickerCopy.manageKeys)
                        .accessibilityLabel(ModePickerCopy.manageKeys)
                    }
                }
            }
            .padding(14)
            .frame(width: 520)
            .onAppear {
                guard !session.isRunning, !session.isStarting else { return }
                if !session.isUsingHyMT && !session.isHyMTModelInstalled { session.refreshHyMTModel() }
                if !session.isUsingCohere && !session.isCohereModelInstalled { session.refreshCohereModel() }
            }
            .background(AirTranslateDesign.Palette.raised)
        }
    }

    private func visibleEngines(from engines: [ProcessingEngine]) -> [ProcessingEngine] {
        guard filter == .ready else { return engines }
        return engines.filter { session.engineReadiness(for: $0).canStart }
    }

    private func engineSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            content()
        }
    }

    private func engineCard(_ engine: ProcessingEngine) -> some View {
        let readiness = session.engineReadiness(for: engine)
        return ProcessingModeRow(
            engine: engine,
            information: engine.information(in: session),
            isSelected: engine == currentEngine,
            hasKey: engine.hasRequiredKey(in: session),
            blockingReason: readiness.canStart ? nil : session.statusMessage(for: readiness),
            canSelect: engine.canSelect(in: session),
            displayTitle: engine == .cohere ? session.cohereTranscribeModel.shortTitle : engine.title,
            select: {
                guard engine.select(in: session) else { return }
                isPresented = false
            },
            settings: {
                engine.requestSettings(in: session)
                isPresented = false
                openSettings()
            }
        )
    }

    private var currentModelTitle: String {
        switch currentEngine {
        case .hyMT: session.selectedHyMTModel.displayModelLabel
        case .cohere: session.cohereTranscribeModel.shortTitle
        case .apple:
            session.isTranscribeOnlyMode ? IntelligenceModel.appleSpeechOnly.title : AppText.appleProcessingMode
        case .openAI:
            if session.openAIOutputMode == .translation {
                OpenAIRealtimeTranslationModel.gptRealtimeTranslate.rawValue
            } else {
                (session.preferredOpenAITranscriptionModel.isSelectable
                    ? session.preferredOpenAITranscriptionModel
                    : .gptLiveTranscribe).rawValue
            }
        case .gemini:
            (session.geminiTranslationModel.isEnabled ? session.geminiTranslationModel : session.preferredGeminiModel).title
        case .meta:
            MetaTranscriptionModel.museVoiceTranscribe.title
        case .azure:
            session.azureTranscriptionModel.title
        case .nari:
            (session.nariTranscriptionModel.isEnabled ? session.nariTranscriptionModel : .qwen3ASRFast).title
        case .grok:
            GrokTranscriptionModel.voiceTranscribe2.title
        case .qwen:
            (session.qwenTranslationModel.isEnabled ? session.qwenTranslationModel : session.preferredQwenModel).title
        case .soniox:
            SonioxTranslationModel.sttRTV6.title
        case .mistral:
            MistralTranscriptionModel.voxtralMiniRealtime31.title
        }
    }

    @ViewBuilder
    private var providerModelPicker: some View {
        Group {
            switch currentEngine {
            case .hyMT:
                Picker(ModePickerCopy.model, selection: Binding(
                    get: { session.selectedHyMTModel },
                    set: { if !session.isRunning && !session.isStarting { session.selectHyMTModel($0) } }
                )) {
                    ForEach(HyMTLocalModel.allCases) { model in
                        Text(model.shortTitle).tag(model)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityLabel(ModePickerCopy.model)
                .accessibilityValue(session.selectedHyMTModel.shortTitle)
                .accessibilityIdentifier("mainProviderModelPicker.hyMT")
            case .cohere:
                Picker(ModePickerCopy.model, selection: Binding(
                    get: { session.cohereTranscribeModel },
                    set: { if !session.isRunning && !session.isStarting { session.cohereTranscribeModel = $0 } }
                )) {
                    ForEach(CohereTranscribeModel.allCases) { model in
                        Text(model.shortTitle).tag(model)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityLabel(ModePickerCopy.model)
                .accessibilityValue(session.cohereTranscribeModel.shortTitle)
                .accessibilityIdentifier("mainProviderModelPicker.cohere")
            case .apple:
                Picker(ModePickerCopy.model, selection: appleModelSelection) {
                    Text(AppText.appleProcessingMode).tag(IntelligenceModel.appleSystem)
                    Text(IntelligenceModel.appleSpeechOnly.title).tag(IntelligenceModel.appleSpeechOnly)
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityIdentifier("mainProviderModelPicker.apple")
            case .openAI:
                Menu {
                    Section(ModePickerCopy.realtimeTranslationModels) {
                        Button {
                            selectOpenAITranslation()
                        } label: {
                            modelMenuLabel(
                                "\(OpenAIRealtimeTranslationModel.gptRealtimeTranslate.rawValue) · $0.034/min",
                                isSelected: session.openAIOutputMode == .translation
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }
                    Section(ModePickerCopy.realtimeTranscriptionModels) {
                        ForEach(OpenAIRealtimeTranscriptionModel.selectableCases) { model in
                            Button {
                                selectOpenAITranscription(model)
                            } label: {
                                modelMenuLabel(
                                    "\(model.rawValue) · \(model.ratePillText)",
                                    isSelected: session.openAIOutputMode == .transcription
                                        && session.preferredOpenAITranscriptionModel == model
                                )
                            }
                            .disabled(session.isRunning || session.isStarting)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(currentModelTitle)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel(ModePickerCopy.model)
                .accessibilityValue(currentModelTitle)
                .accessibilityIdentifier("mainProviderModelPicker.openAI")
            case .gemini:
                Menu {
                    Section(ModePickerCopy.realtimeTranslationModels) {
                        Button {
                            selectGeminiRealtimeModel(.gemini4LiveTranslate)
                        } label: {
                            modelMenuLabel(
                                GeminiTranslationModel.gemini4LiveTranslate.title,
                                isSelected: selectedGeminiRealtimeModel == .gemini4LiveTranslate
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }

                    Section(ModePickerCopy.realtimeTranscriptionModels) {
                        Button {
                            selectGeminiRealtimeModel(.geminiTranscribeLive1)
                        } label: {
                            modelMenuLabel(
                                GeminiTranslationModel.geminiTranscribeLive1.title,
                                isSelected: selectedGeminiRealtimeModel == .geminiTranscribeLive1
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }
                }
                label: {
                    HStack(spacing: 6) {
                        Text(currentModelTitle)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel(ModePickerCopy.model)
                .accessibilityValue(currentModelTitle)
                .accessibilityIdentifier("mainProviderModelPicker.gemini")
            case .qwen:
                Menu {
                    Section(ModePickerCopy.qwenDedicatedTranslation) {
                        Button {
                            qwenModelSelection.wrappedValue = .liveTranslateFlashRealtime
                        } label: {
                            modelMenuLabel(
                                QwenTranslationModel.liveTranslateFlashRealtime.title,
                                isSelected: selectedQwenRealtimeModel == .liveTranslateFlashRealtime
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }

                    Section(ModePickerCopy.qwenPromptedVoiceConversation) {
                        Button {
                            qwenModelSelection.wrappedValue = .audio4Live
                        } label: {
                            modelMenuLabel(
                                QwenTranslationModel.audio4Live.title,
                                isSelected: selectedQwenRealtimeModel == .audio4Live
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)

                        Button {
                            qwenModelSelection.wrappedValue = .audio31RealtimePlus
                        } label: {
                            modelMenuLabel(
                                QwenTranslationModel.audio31RealtimePlus.title,
                                isSelected: selectedQwenRealtimeModel == .audio31RealtimePlus
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)

                        Button {
                            qwenModelSelection.wrappedValue = .audio31RealtimeFlash
                        } label: {
                            modelMenuLabel(
                                QwenTranslationModel.audio31RealtimeFlash.title,
                                isSelected: selectedQwenRealtimeModel == .audio31RealtimeFlash
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }

                    Section(ModePickerCopy.qwenStreamingRecognition) {
                        Button {
                            qwenModelSelection.wrappedValue = .audio4ASRStreaming
                        } label: {
                            modelMenuLabel(
                                QwenTranslationModel.audio4ASRStreaming.title,
                                isSelected: selectedQwenRealtimeModel == .audio4ASRStreaming
                            )
                        }
                        .disabled(session.isRunning || session.isStarting)
                    }
                }
                label: {
                    HStack(spacing: 6) {
                        Text(currentModelTitle)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel(ModePickerCopy.model)
                .accessibilityValue(currentModelTitle)
                .accessibilityIdentifier("mainProviderModelPicker.qwen")
            case .nari:
                Picker(ModePickerCopy.model, selection: nariModelSelection) {
                    if session.nariTranscriptionModel.isLegacyFreeEndpoint {
                        Text(session.nariTranscriptionModel.title)
                            .tag(session.nariTranscriptionModel)
                            .disabled(true)
                    }
                    ForEach(NariTranscriptionModel.selectableCases.filter(\.canStart)) { model in
                        Text(model.title).tag(model)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityIdentifier("mainProviderModelPicker.nari")
            case .soniox:
                Text(SonioxTranslationModel.sttRTV6.title)
                    .accessibilityLabel(ModePickerCopy.model)
                    .accessibilityValue(SonioxTranslationModel.sttRTV6.title)
                    .accessibilityIdentifier("mainProviderModelPicker.soniox")
            case .mistral:
                Text(MistralTranscriptionModel.voxtralMiniRealtime31.title)
                    .accessibilityLabel(ModePickerCopy.model)
                    .accessibilityValue(MistralTranscriptionModel.voxtralMiniRealtime31.title)
                    .accessibilityIdentifier("mainProviderModelPicker.mistral")
            case .grok:
                Text(GrokTranscriptionModel.voiceTranscribe2.title)
                    .accessibilityLabel(ModePickerCopy.model)
                    .accessibilityValue(GrokTranscriptionModel.voiceTranscribe2.title)
                    .accessibilityIdentifier("mainProviderModelPicker.grok")
            case .meta:
                Text(MetaTranscriptionModel.museVoiceTranscribe.title)
                    .accessibilityLabel(ModePickerCopy.model)
                    .accessibilityValue(MetaTranscriptionModel.museVoiceTranscribe.title)
                    .accessibilityIdentifier("mainProviderModelPicker.meta")
            case .azure:
                Picker(ModePickerCopy.model, selection: Binding(
                    get: { session.azureTranscriptionModel },
                    set: { if !session.isRunning && !session.isStarting { session.azureTranscriptionModel = $0 } }
                )) {
                    ForEach(AzureTranscriptionModel.allCases) { model in Text(model.title).tag(model) }
                }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .accessibilityLabel(ModePickerCopy.model)
                    .accessibilityValue(session.azureTranscriptionModel.title)
                    .accessibilityIdentifier("mainProviderModelPicker.azure")
            }
        }
        .frame(maxWidth: 210, alignment: .trailing)
        .disabled(session.isRunning || session.isStarting)
        .accessibilityLabel(ModePickerCopy.model)
        .accessibilityValue(currentModelTitle)
    }

    private var appleModelSelection: Binding<IntelligenceModel> {
        Binding {
            session.isTranscribeOnlyMode ? .appleSpeechOnly : .appleSystem
        } set: { model in
            guard !session.isRunning, !session.isStarting else { return }
            if model == .appleSpeechOnly {
                session.useTranscribeOnlyMode()
            } else {
                session.useAppleDefaultMode()
            }
        }
    }

    private func selectOpenAITranslation() {
        guard !session.isRunning, !session.isStarting else { return }
        session.useOpenAIMode(.translation)
    }

    private func selectOpenAITranscription(_ model: OpenAIRealtimeTranscriptionModel) {
        guard !session.isRunning, !session.isStarting else { return }
        session.preferredOpenAITranscriptionModel = model
        if session.isUsingOpenAIRealtime && session.openAIOutputMode == .transcription {
            session.useGPTTranscriptionMode(model: model)
        } else {
            session.useOpenAIMode(.transcription)
        }
    }

    private var selectedGeminiRealtimeModel: GeminiTranslationModel {
        session.geminiTranslationModel.isEnabled ? session.geminiTranslationModel : session.preferredGeminiModel
    }

    private var selectedQwenRealtimeModel: QwenTranslationModel {
        session.qwenTranslationModel.isEnabled ? session.qwenTranslationModel : session.preferredQwenModel
    }

    private func selectGeminiRealtimeModel(_ model: GeminiTranslationModel) {
        guard !session.isRunning, !session.isStarting else { return }
        session.useGeminiMode(model)
    }

    @ViewBuilder
    private func modelMenuLabel(_ title: String, isSelected: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .opacity(isSelected ? 1 : 0)
                .frame(width: 12)
            Text(title)
        }
    }

    private var qwenModelSelection: Binding<QwenTranslationModel> {
        Binding {
            session.qwenTranslationModel.isEnabled ? session.qwenTranslationModel : session.preferredQwenModel
        } set: { model in
            guard !session.isRunning, !session.isStarting else { return }
            session.qwenTranslationModel = model
        }
    }

    private var nariModelSelection: Binding<NariTranscriptionModel> {
        Binding {
            session.nariTranscriptionModel.isEnabled ? session.nariTranscriptionModel : .qwen3ASRFast
        } set: { model in
            guard !session.isRunning, !session.isStarting else { return }
            session.nariTranscriptionModel = model
        }
    }
}

private struct ProcessingModeRow: View {
    let engine: ProcessingEngine
    let information: ProcessingModeInfo
    let isSelected: Bool
    let hasKey: Bool
    let blockingReason: String?
    let canSelect: Bool
    let displayTitle: String
    let select: () -> Void
    let settings: () -> Void
    @State private var isHovered = false

    private var status: String {
        if !hasKey { return ModePickerCopy.keyRequired }
        if let blockingReason { return blockingReason }
        return engine.credentialProvider == nil ? ModePickerCopy.noKeyRequired : ModePickerCopy.keySaved
    }

    private var statusColor: Color {
        blockingReason == nil ? AirTranslateDesign.Palette.live : AirTranslateDesign.Palette.warning
    }

    private var statusSymbol: String {
        if !hasKey { return "key.fill" }
        if blockingReason != nil { return "exclamationmark.triangle.fill" }
        return engine.credentialProvider == nil ? "desktopcomputer" : "checkmark.circle.fill"
    }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: select) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(isSelected ? AirTranslateDesign.Palette.accent : statusColor)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)

                    Text(displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)

                    Spacer(minLength: 4)

                    Image(systemName: statusSymbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(
                            blockingReason == nil && isSelected ? AirTranslateDesign.Palette.accent : statusColor
                        )
                        .accessibilityHidden(true)
                }
                .foregroundStyle(canSelect ? AirTranslateDesign.Palette.textPrimary : AirTranslateDesign.Palette.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(ModeSelectionButtonStyle())
            .disabled(!canSelect)
            .airFocusRing(cornerRadius: 8)
            .accessibilityLabel(engine.title)
            .accessibilityHint(information.tooltip)
            .accessibilityValue(isSelected ? "\(ModePickerCopy.selected), \(status)" : status)
            .accessibilityIdentifier("processingMode.\(engine.rawValue)")
            .help(status + "\n" + information.tooltip)

            Button(action: settings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .frame(width: 26, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .airFocusRing(cornerRadius: 8)
            .help("\(engine.title) · \(AppText.translationSettings)")
            .accessibilityLabel("\(engine.title) · \(AppText.translationSettings)")
            .accessibilityIdentifier("processingModeSettings.\(engine.rawValue)")
            .padding(.trailing, 4)
        }
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? AirTranslateDesign.Palette.accentSoft
                      : (isHovered ? AirTranslateDesign.Palette.raisedHover : AirTranslateDesign.Palette.canvas.opacity(0.45)))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairline)
        }
        .onHover { isHovered = $0 }
    }
}

// 비활성 상태는 회색으로 구분하되 기본 plain 스타일의 추가 감광은 피한다.
private struct ModeSelectionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.75 : 1)
    }
}

private enum ModePickerCopy {
    static let noneReady = AppText.localized(
        english: "No engines are ready. Choose All to check setup.",
        korean: "준비된 엔진이 없습니다. 전체에서 필요한 설정을 확인하세요.",
        japanese: "利用可能なエンジンがありません。「すべて」で設定をご確認ください。",
        chineseSimplified: "暂无可用引擎。请选择“全部”检查设置。"
    )
    static let chooseProviderAndModel = AppText.localized(english: "Choose Provider and Model", korean: "공급자와 모델 선택", japanese: "プロバイダーとモデルを選択", chineseSimplified: "选择提供商和模型")
    static let model = AppText.localized(english: "Model", korean: "모델", japanese: "モデル", chineseSimplified: "模型")
    static let speechModel = AppText.localized(english: "Text Translation Voice", korean: "텍스트 번역 음성", japanese: "テキスト翻訳の音声", chineseSimplified: "文本翻译语音")
    static let realtimeTranslationModels = AppText.localized(english: "Realtime speech translation", korean: "실시간 음성 번역", japanese: "リアルタイム音声翻訳", chineseSimplified: "实时语音翻译")
    static let realtimeTranscriptionModels = AppText.localized(english: "Realtime transcription", korean: "실시간 음성 전사", japanese: "リアルタイム音声文字起こし", chineseSimplified: "实时语音转写")
    static let qwenDedicatedTranslation = AppText.localized(english: "Dedicated realtime translation", korean: "실시간 번역 전용", japanese: "リアルタイム翻訳専用", chineseSimplified: "专用实时翻译")
    static let qwenPromptedVoiceConversation = AppText.localized(english: "Voice conversation · app translation instructions", korean: "음성 대화 · 앱 번역 지시 적용", japanese: "音声会話 · アプリの翻訳指示を適用", chineseSimplified: "语音对话 · 应用翻译指令")
    static let qwenStreamingRecognition = AppText.localized(english: "Realtime speech recognition (153 languages)", korean: "실시간 음성 인식 (153개 언어)", japanese: "リアルタイム音声認識（153言語）", chineseSimplified: "实时语音识别（153 种语言）")
    static let speechModelAvailabilityDetail = AppText.localized(
        english: "Choose how AirTranslate reads translated text in its Apple or local Hy-MT2 text translation workflow, including text transcribed by STT providers: Apple system speech, Gemini TTS, or MAI Voice through OpenRouter. Realtime speech-translation providers use their own audio output.",
        korean: "Apple 또는 로컬 Hy-MT2로 텍스트를 번역하는 흐름(전사 제공자의 결과를 번역하는 경우 포함)에서 번역문을 읽을 음성을 선택합니다(Apple 시스템 음성, Gemini TTS 또는 OpenRouter의 MAI Voice). 실시간 음성 번역 제공자는 자체 오디오 출력을 사용합니다.",
        japanese: "AppleまたはローカルHy-MT2でテキストを翻訳するフロー（音声認識プロバイダーの文字起こし結果を翻訳する場合を含む）で読み上げる音声を選択します（Appleシステム音声、Gemini TTS または OpenRouter の MAI Voice）。リアルタイム音声翻訳プロバイダーは独自の音声出力を使用します。",
        chineseSimplified: "选择在 Apple 或本地 Hy-MT2 文本翻译流程中朗读译文的语音，也包括翻译语音识别提供方转写出的文本（Apple 系统语音、Gemini TTS 或 OpenRouter 的 MAI Voice）。实时语音翻译提供方使用自己的音频输出。"
    )
    static let keyRequired = AppText.localized(english: "API key required", korean: "API 키 필요", japanese: "APIキーが必要", chineseSimplified: "需要 API 密钥")
    static let keySaved = AppText.localized(english: "API key saved", korean: "API 키 저장됨", japanese: "APIキー保存済み", chineseSimplified: "API 密钥已保存")
    static let keyRequiredShort = AppText.localized(english: "Key Needed", korean: "키 필요", japanese: "キー必要", chineseSimplified: "需密钥")
    static let keySavedShort = AppText.localized(english: "Key Saved", korean: "저장됨", japanese: "保存済", chineseSimplified: "已保存")
    static let localReady = AppText.localized(english: "Local · Free", korean: "로컬 · 무료", japanese: "ローカル · 無料", chineseSimplified: "本地 · 免费")
    static let noKeyRequired = AppText.localized(english: "No API key needed", korean: "API 키 없이 사용", japanese: "APIキー不要", chineseSimplified: "无需 API 密钥")
    static let selected = AppText.localized(english: "Selected", korean: "선택됨", japanese: "選択中", chineseSimplified: "已选择")
    static let filterLabel = AppText.localized(english: "Filter engines", korean: "엔진 필터", japanese: "エンジン絞り込み", chineseSimplified: "筛选引擎")
    static let onDeviceSection = AppText.localized(english: "On-Device · Private & Free", korean: "온디바이스 · 무료/프라이빗", japanese: "オンデバイス · 無料", chineseSimplified: "本地 · 隐私免费")
    static let cloudRealtimeSection = AppText.localized(english: "Cloud Realtime Translation", korean: "클라우드 실시간 번역", japanese: "クラウドリアルタイム翻訳", chineseSimplified: "云端实时翻译")
    static let cloudTranscribeSection = AppText.localized(english: "Cloud Transcribe + Local Translate", korean: "클라우드 전사 + 로컬 번역", japanese: "クラウド文字起こし + ローカル翻訳", chineseSimplified: "云端转写 + 本地翻译")
    static let manageKeys = AppText.localized(english: "Manage API Keys", korean: "API 키 관리", japanese: "APIキー管理", chineseSimplified: "管理 API 密钥")
}
