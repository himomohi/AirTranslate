import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct CohereSettingsView: View {
    @Bindable var session: TranslationSessionStore
    @State private var confirmsRemoval = false

    private var locked: Bool {
        session.isRunning || session.isStarting || session.isCohereModelDownloading || session.isCohereModelChecking
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(CohereCopy.detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            SettingsControlRow(
                title: CohereCopy.modelLabel,
                detail: CohereCopy.modelDetail,
                systemImage: "cpu"
            ) {
                Picker(CohereCopy.modelLabel, selection: modelBinding) {
                    ForEach(CohereTranscribeModel.allCases) { model in
                        Text(model.title).tag(model)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(minWidth: 230, idealWidth: 260, maxWidth: 320)
                .disabled(locked)
                .accessibilityIdentifier("cohereModelPicker")
            }

            SettingsControlRow(
                title: CohereCopy.transcriptModeLabel,
                detail: session.cohereTranscriptMode.detail,
                systemImage: "text.quote"
            ) {
                Picker(CohereCopy.transcriptModeLabel, selection: transcriptModeBinding) {
                    ForEach(CohereTranscriptMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(width: 240)
                .disabled(session.isRunning || session.isStarting)
                .accessibilityIdentifier("cohereTranscriptModePicker")
            }

            SettingsControlRow(
                title: CohereCopy.liveLanguageLabel,
                detail: CohereCopy.autoDetectDetail,
                systemImage: "globe"
            ) {
                Picker(CohereCopy.liveLanguageLabel, selection: liveLanguageBinding) {
                    Text(CohereCopy.autoLanguageOption).tag(nil as LanguageOption?)
                    ForEach(CohereLanguage.languageOptions) { language in
                        Text(language.localizedTitle).tag(language as LanguageOption?)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(session.isRunning || session.isStarting)
                .accessibilityIdentifier("cohereLiveLanguagePicker")
            }

            SettingsControlRow(
                title: CohereCopy.captionPacingLabel,
                detail: CohereCopy.captionPacingDetail,
                systemImage: "captions.bubble"
            ) {
                Picker(CohereCopy.captionPacingLabel, selection: $session.cohereCaptionPacing) {
                    ForEach(CohereCaptionPacing.allCases) { pacing in
                        Text(pacing.title).tag(pacing)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(session.isRunning || session.isStarting)
                .accessibilityIdentifier("cohereCaptionPacingPicker")
            }

            SettingsControlRow(
                title: CohereCopy.previewTranslation,
                detail: CohereCopy.previewTranslationDetail,
                systemImage: "character.bubble"
            ) {
                Toggle(CohereCopy.previewTranslation, isOn: $session.coherePreviewTranslationEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(session.isRunning || session.isStarting || !session.supportsCoherePreviewTranslation)
                    .accessibilityIdentifier("coherePreviewTranslation")
            }

            CohereModelManagementRow(session: session, confirmsRemoval: $confirmsRemoval)

            if session.isCohereModelInstalled {
                Divider()
                CohereFileTranscriptionSection(session: session, includesHeader: true)
            }

            Link(
                session.cohereTranscribeModel.referenceLinkLabel,
                destination: session.cohereTranscribeModel.referenceLinkURL
            )
                .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .confirmationDialog(CohereCopy.removeDetail, isPresented: $confirmsRemoval) {
            Button(CohereCopy.remove, role: .destructive) { session.removeCohereModel() }
        }
        .onAppear { session.refreshCohereModel() }
    }

    private var modelBinding: Binding<CohereTranscribeModel> {
        Binding {
            session.cohereTranscribeModel
        } set: { value in
            guard !locked else { return }
            session.cohereTranscribeModel = value
        }
    }

    private var transcriptModeBinding: Binding<CohereTranscriptMode> {
        Binding {
            session.cohereTranscriptMode
        } set: { value in
            guard !session.isRunning, !session.isStarting else { return }
            session.cohereTranscriptMode = value
        }
    }

    private var liveLanguageBinding: Binding<LanguageOption?> {
        Binding {
            session.isCohereSourceAutoDetectionEnabled ? nil : session.sourceLanguage
        } set: { value in
            session.useCohereInputLanguage(value)
        }
    }
}

struct CohereFileTranscriptionToolView: View {
    @Bindable var session: TranslationSessionStore
    @State private var confirmsRemoval = false

    private var locked: Bool {
        session.isRunning || session.isStarting || session.isCohereModelDownloading || session.isCohereModelChecking
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
            Text(CohereCopy.fileSectionTitle)
                .font(AirTranslateDesign.Typography.sectionLabel)
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)

            VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
                Text(CohereCopy.fileSectionDetail)
                Picker(CohereCopy.modelLabel, selection: Binding(
                    get: { session.cohereTranscribeModel },
                    set: { if !locked { session.cohereTranscribeModel = $0 } }
                )) {
                    ForEach(CohereTranscribeModel.allCases) { model in
                        Text(model.title).tag(model)
                    }
                }
                .disabled(locked)

                CohereModelManagementRow(session: session, confirmsRemoval: $confirmsRemoval)

                if session.isCohereModelInstalled {
                    Divider()
                    CohereFileTranscriptionSection(session: session, includesHeader: false)
                }

                Link(
                    session.cohereTranscribeModel.referenceLinkLabel,
                    destination: session.cohereTranscribeModel.referenceLinkURL
                )
            }
            .font(.caption)
            .fixedSize(horizontal: false, vertical: true)
            .padding(AirTranslateDesign.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .airRaisedSurface()
        }
        .confirmationDialog(CohereCopy.removeDetail, isPresented: $confirmsRemoval) {
            Button(CohereCopy.remove, role: .destructive) { session.removeCohereModel() }
        }
        .onAppear { session.refreshCohereModel() }
    }
}

private struct CohereModelManagementRow: View {
    @Bindable var session: TranslationSessionStore
    @Binding var confirmsRemoval: Bool

    private var locked: Bool { session.isRunning || session.isStarting }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(session.cohereTranscribeModel.shortTitle)
                    .font(.callout.weight(.semibold))
                Spacer()
                if session.isCohereModelChecking {
                    ProgressView().controlSize(.small)
                    Text(CohereCopy.checking)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if session.isCohereModelInstalled {
                    Label(CohereCopy.ready, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AirTranslateDesign.Palette.live)
                } else {
                    Text(CohereCopy.notInstalled)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if session.isCohereModelDownloading {
                ProgressView(value: session.cohereDownloadProgress, total: 1)
                    .accessibilityLabel(CohereCopy.downloading)
                HStack {
                    Text(session.cohereDownloadProgress, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .font(.caption)
                    Spacer()
                    Button(CohereCopy.cancel) { session.cancelCohereModelDownload() }
                        .accessibilityIdentifier("cohereCancelDownload")
                }
            } else {
                HStack {
                    if session.isCohereModelInstalled {
                        Button(CohereCopy.remove, role: .destructive) { confirmsRemoval = true }
                            .accessibilityIdentifier("cohereRemoveModel")
                    } else {
                        Button(CohereCopy.download(for: session.cohereTranscribeModel)) {
                            session.downloadCohereModel()
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("cohereDownloadModel")
                    }
                }
                .disabled(locked || session.isCohereModelChecking)
            }

            if let message = session.cohereModelMessage, !message.isEmpty {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(AirTranslateDesign.Palette.warning)
                    .textSelection(.enabled)
            }
        }
    }
}

private struct CohereFileTranscriptionSection: View {
    @Bindable var session: TranslationSessionStore
    let includesHeader: Bool

    @State private var selectedLanguage: CohereLanguage? = nil
    @State private var selectedTranscriptMode: CohereTranscriptMode?
    @State private var audioURL: URL?
    @State private var result: CohereFileTranscriptionResult?
    @State private var errorMessage: String?
    @State private var progress = 0.0
    @State private var isWorking = false
    @State private var isCancelling = false
    @State private var operationID = UUID()
    @State private var operationTask: Task<Void, Never>?

    private var isCaptureActive: Bool { session.isRunning || session.isStarting }
    private var fileTranscriptMode: Binding<CohereTranscriptMode> {
        Binding(
            get: { selectedTranscriptMode ?? session.cohereTranscriptMode },
            set: { selectedTranscriptMode = $0 }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
            if includesHeader {
                Text(CohereCopy.fileSectionTitle)
                    .font(.callout.weight(.semibold))
                Text(CohereCopy.fileSectionDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if isCaptureActive {
                Label(CohereCopy.captureActive, systemImage: "pause.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(CohereCopy.fileLanguageLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Picker(CohereCopy.fileLanguageLabel, selection: $selectedLanguage) {
                    Text(CohereCopy.autoLanguageOption).tag(nil as CohereLanguage?)
                    ForEach(CohereLanguage.allCases) { language in
                        Text(language.localizedTitle).tag(language as CohereLanguage?)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(isCaptureActive || isWorking)
                .accessibilityIdentifier("cohereFileLanguagePicker")
            }

            HStack(spacing: 8) {
                Text(CohereCopy.transcriptModeLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Picker(CohereCopy.transcriptModeLabel, selection: fileTranscriptMode) {
                    ForEach(CohereTranscriptMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(isCaptureActive || isWorking)
                .accessibilityIdentifier("cohereFileTranscriptModePicker")
            }

            ViewThatFits(in: .horizontal) {
                HStack { controls }
                VStack(alignment: .leading) { controls }
            }
            .disabled(isCaptureActive || isWorking || !session.isCohereModelInstalled)

            if let audioURL {
                Text(audioURL.lastPathComponent)
                    .font(.caption)
                    .lineLimit(2)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("cohereAudioFile")
            }

            if isWorking {
                ProgressView(value: progress, total: 1)
                    .accessibilityLabel(CohereCopy.transcribingFile)
                HStack {
                    Text(isCancelling ? CohereCopy.stopping : CohereCopy.transcribingFile)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(CohereCopy.cancel, action: cancel)
                        .disabled(isCancelling)
                        .accessibilityIdentifier("cohereCancelFile")
                }
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(AirTranslateDesign.Palette.warning)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("cohereFileError")
            }

            if let result {
                Text(CohereCopy.measurements(duration: result.duration, elapsed: result.processingSeconds))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if result.text.isEmpty {
                    Text(CohereCopy.emptyResult)
                        .font(.caption)
                } else {
                    ScrollView {
                        Text(result.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .frame(minHeight: 70, maxHeight: 190)
                    .background(AirTranslateDesign.Palette.raised, in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityIdentifier("cohereFileResult")
                    HStack {
                        Button(CohereCopy.copyResult) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(result.text, forType: .string)
                        }
                        .accessibilityIdentifier("cohereFileCopy")
                        Button(CohereCopy.saveResult) { save(result.text) }
                            .accessibilityIdentifier("cohereFileSave")
                    }
                }
            }
        }
        .onDisappear { cancel() }
        .onChange(of: isCaptureActive) { _, active in
            if active { cancel() }
        }
        .onChange(of: session.cohereTranscribeModel) { _, _ in
            cancel()
        }
    }

    @ViewBuilder private var controls: some View {
        Button(CohereCopy.chooseAudio, action: chooseAudio)
            .accessibilityIdentifier("cohereChooseAudio")
        Button(CohereCopy.startFileTranscription, action: transcribe)
            .disabled(audioURL == nil || !session.isCohereModelInstalled)
            .accessibilityIdentifier("cohereTranscribeFile")
    }

    private func chooseAudio() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        audioURL = url
        result = nil
        errorMessage = nil
    }

    private func transcribe() {
        guard let audioURL, !isWorking, !isCaptureActive else { return }
        let token = UUID()
        operationID = token
        isWorking = true
        isCancelling = false
        progress = 0
        result = nil
        errorMessage = nil
        let targetModel = session.cohereTranscribeModel
        let mode = fileTranscriptMode.wrappedValue
        let language = selectedLanguage

        operationTask = Task {
            do {
                let store = await CohereTranscribeModelStore.shared(for: targetModel)
                guard let directory = try await store.installedDirectory() else {
                    throw CohereLiveError.modelUnavailable
                }
                let granted = audioURL.startAccessingSecurityScopedResource()
                defer { if granted { audioURL.stopAccessingSecurityScopedResource() } }
                let output = try await CohereTranscribePipeline.shared.transcribeFile(
                    fileURL: audioURL,
                    model: targetModel,
                    directory: directory,
                    language: language,
                    transcriptMode: mode
                ) { fraction in
                    Task { @MainActor in
                        guard operationID == token, isWorking, !isCancelling else { return }
                        progress = min(1, max(0, fraction))
                    }
                }
                guard !Task.isCancelled, operationID == token else { return }
                result = output
            } catch is CancellationError {
            } catch {
                if operationID == token, !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
            }
            guard operationID == token else { return }
            isWorking = false
            isCancelling = false
            operationTask = nil
        }
    }

    private func cancel() {
        guard isWorking, !isCancelling else { return }
        isCancelling = true
        operationTask?.cancel()
    }

    private func save(_ text: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = (audioURL?.deletingPathExtension().lastPathComponent ?? "cohere-transcript") + ".txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try text.write(to: url, atomically: true, encoding: .utf8) }
        catch { errorMessage = error.localizedDescription }
    }
}
