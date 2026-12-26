import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum DraftEditorField: Hashable {
    case source
    case translation
}

private enum TranscriptLibraryFilter: String, CaseIterable, Identifiable {
    case all, bilingual, sourceOnly
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: AppText.localized(english: "All", korean: "전체", japanese: "すべて", chineseSimplified: "全部")
        case .bilingual: AppText.originalAndTranslation
        case .sourceOnly: AppText.original
        }
    }
}

struct TranscriptLibraryView: View {
    @Bindable var session: TranslationSessionStore
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draftEditorTextViews: [DraftEditorField: NSTextView] = [:]
    @State private var isDeleteSelectedConfirmationPresented = false
    @State private var isDeleteAllConfirmationPresented = false
    @State private var isCopyFeedbackVisible = false
    @State private var copyFeedbackToken = 0
    @State private var searchQuery = ""
    @State private var includesBody = false
    @State private var searchResults = TranscriptSearch.Results()
    @State private var completedQuery = ""
    @State private var libraryRevision = 0
    @State private var currentMatch: TranscriptSearch.Match?

    private struct SearchRequest: Equatable {
        let query: String
        let revision: Int
    }

    private var bodyQuery: String {
        includesBody ? searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }
    private var isSearching: Bool { !bodyQuery.isEmpty && completedQuery != bodyQuery }
    private var excerpts: [String: String] {
        !bodyQuery.isEmpty && completedQuery == bodyQuery ? searchResults.excerpts : [:]
    }
    @State private var filter: TranscriptLibraryFilter = .all

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, AirTranslateDesign.Spacing.lg)
                .padding(.vertical, AirTranslateDesign.Spacing.md)

            Rectangle()
                .fill(AirTranslateDesign.Palette.hairline)
                .frame(height: 1)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(
            minWidth: AirTranslateDesign.libraryMinimumWidth,
            idealWidth: AirTranslateDesign.libraryIdealWidth,
            minHeight: AirTranslateDesign.libraryMinimumHeight,
            idealHeight: AirTranslateDesign.libraryIdealHeight
        )
        .tint(AirTranslateDesign.Palette.accent)
        .background(AirTranslateDesign.Palette.canvas)
        .alert(AppText.savedTranscripts, isPresented: Binding(
            get: { session.transcriptLibraryError != nil },
            set: { if !$0 { session.transcriptLibraryError = nil } }
        )) {
            Button(AppText.close, role: .cancel) {}
        } message: {
            Text(session.transcriptLibraryError ?? "")
        }
        .confirmationDialog(
            AppText.deleteSavedTranscriptConfirmation,
            isPresented: $isDeleteSelectedConfirmationPresented
        ) {
            Button(AppText.deleteSavedTranscript, role: .destructive) {
                session.deleteSelectedTranscript()
            }
            Button(AppText.cancel, role: .cancel) {}
        }
        .confirmationDialog(
            AppText.deleteAllSavedTranscriptsConfirmation,
            isPresented: $isDeleteAllConfirmationPresented
        ) {
            Button(AppText.deleteAllSavedTranscripts, role: .destructive) {
                session.deleteAllSavedTranscripts()
            }
            Button(AppText.cancel, role: .cancel) {}
        }
        .onAppear {
            session.setTranscriptLibraryPresented(true)
            ensureSelection()
        }
        .task {
            await session.refreshSavedTranscriptsAsync()
            ensureSelection()
        }
        .onDisappear {
            session.setTranscriptLibraryPresented(false)
        }
        .onChange(of: session.selectedSavedTranscriptID) { _, _ in currentMatch = nil }
        .onChange(of: session.savedTranscripts) { _, _ in
            ensureSelection()
            libraryRevision &+= 1
        }
        .task(id: SearchRequest(query: bodyQuery, revision: libraryRevision)) {
            let query = bodyQuery
            currentMatch = nil
            searchResults = .init()
            completedQuery = ""
            guard !query.isEmpty else { return }
            do {
                try await Task.sleep(for: .milliseconds(250))
                let result = try await session.searchTranscriptContents(query)
                try Task.checkCancellation()
                guard query == bodyQuery else { return }
                searchResults = result
                completedQuery = query
            } catch is CancellationError {
                return
            } catch {
                session.transcriptLibraryError = error.localizedDescription
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
            HStack(spacing: AirTranslateDesign.Spacing.sm) {
                Image(systemName: "tray.full")
                    .font(.system(size: AirTranslateDesign.iconRegular, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.accent)
                    .frame(width: 40, height: 40)
                    .background(
                        AirTranslateDesign.Palette.accentSoft,
                        in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xxs) {
                    Text(AppText.savedTranscripts)
                        .font(AirTranslateDesign.Typography.stageTitle)
                        .foregroundStyle(AirTranslateDesign.Palette.textPrimary)

                    Text(AppText.transcriptPersistenceDescription)
                        .font(AirTranslateDesign.Typography.meta)
                        .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 12)

                Button(AppText.close) {
                    dismissWindow(id: AirTranslateWindowID.library)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)
            }

            HStack(spacing: AirTranslateDesign.Spacing.sm) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                        .font(.system(size: 12, weight: .medium))
                    TextField(
                        includesBody ? LibrarySearchCopy.searchAll : LibrarySearchCopy.searchTitles,
                        text: $searchQuery
                    )
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("transcriptSearch")
                    .onSubmit { revealNextMatch() }
                    .font(AirTranslateDesign.Typography.label)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .airFocusRing(cornerRadius: 10)
                        .accessibilityLabel(AppText.localized(english: "Clear search", korean: "검색어 지우기", japanese: "検索をクリア", chineseSimplified: "清除搜索"))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: 300)
                .background(AirTranslateDesign.Palette.raised, in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous).strokeBorder(AirTranslateDesign.Palette.hairline) }

                Toggle(LibrarySearchCopy.includeBody, isOn: $includesBody)
                    .toggleStyle(.checkbox)
                    .fixedSize()
                    .accessibilityIdentifier("transcriptSearchIncludesBody")
                Picker(AppText.localized(english: "Filter transcripts", korean: "기록 필터", japanese: "記録を絞り込む", chineseSimplified: "筛选记录"), selection: $filter) {
                    ForEach(TranscriptLibraryFilter.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()

                Spacer(minLength: 8)
            }

            if !bodyQuery.isEmpty && !isSearching && searchResults.failedFiles > 0 {
                Label(LibrarySearchCopy.incomplete, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AirTranslateDesign.Spacing.sm) {
                    contentModeControl
                    Spacer(minLength: 12)
                    libraryActions
                }

                VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.sm) {
                    contentModeControl
                    libraryActions
                }
            }
        }
    }

    private var contentModeControl: some View {
        HStack(spacing: 8) {
            Text(AppText.savedTranscriptContent)
                .font(AirTranslateDesign.Typography.sectionLabel)
                .tracking(0.6)
                .textCase(.uppercase)
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                .fixedSize()

            if session.isTranscribeOnlyMode {
                Text(session.effectiveSavedTranscriptContentMode.title)
                    .font(AirTranslateDesign.Typography.label)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            } else {
                Picker(AppText.savedTranscriptContent, selection: $session.savedTranscriptContentMode) {
                    ForEach(session.availableSavedTranscriptContentModes) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .tint(AirTranslateDesign.Palette.accent)
                .fixedSize()
            }
        }
    }

    private var libraryActions: some View {
        HStack(spacing: 8) {
            Menu {
                Button(AppText.localized(english: "Export as Markdown (.md)", korean: "Markdown (.md)로 내보내기", japanese: "Markdown (.md) で書き出す", chineseSimplified: "导出为 Markdown (.md)")) {
                    exportSelectedTranscript(asMarkdown: true)
                }
                Button(AppText.localized(english: "Export as Plain Text (.txt)", korean: "텍스트 (.txt)로 내보내기", japanese: "テキスト (.txt) で書き出す", chineseSimplified: "导出为纯文本 (.txt)")) {
                    exportSelectedTranscript(asMarkdown: false)
                }
            } label: {
                Label(
                    AppText.localized(english: "Export", korean: "내보내기", japanese: "書き出し", chineseSimplified: "导出"),
                    systemImage: "square.and.arrow.up"
                )
            }
            .fixedSize()
            .disabled(visibleSelection == nil || !canCopyDraft)

            Button {
                session.openTranscriptsFolder()
            } label: {
                Label(AppText.openSaveFolder, systemImage: "folder")
            }
            .buttonStyle(.bordered)
            .tint(AirTranslateDesign.Palette.accent)
            .fixedSize()

            Button(role: .destructive) {
                isDeleteAllConfirmationPresented = true
            } label: {
                Label(AppText.deleteAllSavedTranscripts, systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .tint(AirTranslateDesign.Palette.danger)
            .fixedSize()
            .disabled(session.savedTranscripts.isEmpty)
            .help(AppText.deleteAllSavedTranscriptsHelp)
        }
    }

    private func matches(_ item: SavedTranscript, query: String) -> Bool {
        switch filter {
        case .bilingual where !item.isOriginalAndTranslation, .sourceOnly where item.isOriginalAndTranslation:
            return false
        default:
            return query.isEmpty || item.title.localizedCaseInsensitiveContains(query) || excerpts[item.id] != nil
        }
    }

    private var visibleSelection: SavedTranscript? {
        guard let item = session.selectedSavedTranscript,
              matches(item, query: searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))
        else { return nil }
        return item
    }

    @ViewBuilder
    private var content: some View {
        if session.savedTranscripts.isEmpty {
            VStack(spacing: AirTranslateDesign.Spacing.md) {
                AudioLevelWaveform(
                    level: nil,
                    date: .distantPast,
                    barCount: 11,
                    width: 92,
                    height: 30,
                    barWidth: 4,
                    barSpacing: 4,
                    tint: AirTranslateDesign.Palette.accent
                )

                Text(AppText.savedEmpty)
                    .font(AirTranslateDesign.Typography.stageTitle)
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)

                Text(AppText.transcriptPersistenceDescription)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }
            .padding(AirTranslateDesign.Spacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let results = session.savedTranscripts.filter { matches($0, query: query) }
            if isSearching && results.isEmpty {
                ProgressView(LibrarySearchCopy.searchAll)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if results.isEmpty {
                ContentUnavailableView(
                    AppText.localized(english: "No matching transcripts", korean: "조건에 맞는 기록이 없습니다", japanese: "一致する記録がありません", chineseSimplified: "没有匹配的记录"),
                    systemImage: "magnifyingglass"
                )
            } else {
                HStack(spacing: 0) {
                    transcriptList(results)
                        .frame(minWidth: 200, idealWidth: 240, maxWidth: 260)

                    Rectangle()
                        .fill(AirTranslateDesign.Palette.hairline)
                        .frame(width: 1)

                    editor
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func transcriptList(_ results: [SavedTranscript]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xxs) {
                ForEach(results) { transcript in
                    Button {
                        guard session.selectedSavedTranscriptID != transcript.id else { return }
                        session.selectSavedTranscript(transcript.id)
                    } label: {
                        TranscriptLibraryRow(
                            transcript: transcript,
                            excerpt: excerpts[transcript.id],
                            isSelected: session.selectedSavedTranscriptID == transcript.id
                        )
                        .contentShape(RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AirTranslateDesign.Spacing.xs)
        }
        .background(AirTranslateDesign.Palette.canvas)
    }

    @ViewBuilder
    private var editor: some View {
        if let selectedTranscript = visibleSelection {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(AppText.editSaved)
                        .font(AirTranslateDesign.Typography.stageTitle)
                        .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    Spacer(minLength: 0)

                    if !bodyQuery.isEmpty {
                        Button(action: revealNextMatch) {
                            Image(systemName: "text.magnifyingglass")
                        }
                        .keyboardShortcut("g", modifiers: .command)
                        .disabled(excerpts[selectedTranscript.id] == nil)
                        .help(LibrarySearchCopy.nextMatch)
                        .accessibilityLabel(LibrarySearchCopy.nextMatch)
                        .accessibilityIdentifier("transcriptNextMatch")
                    }

                    Button {
                        session.polishSelectedTranscriptDraftWithFoundationModel()
                    } label: {
                        if session.isFoundationTranscriptCleanupRunning {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 28, height: 28)
                        } else {
                            Label(AppText.foundationModelCleanupShort, systemImage: "wand.and.stars")
                                .font(AirTranslateDesign.Typography.meta.weight(.semibold))
                        }
                    }
                    .disabled(!canCopyDraft || session.isFoundationTranscriptCleanupRunning)
                    .help(AppText.foundationModelCleanupHelp)
                    .accessibilityLabel(AppText.foundationModelCleanup)

                    Button {
                        if copyDraftText() {
                            showCopyFeedback()
                        }
                    } label: {
                        Image(systemName: isCopyFeedbackVisible ? "checkmark" : "clipboard")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isCopyFeedbackVisible ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.textSecondary)
                            .frame(width: 26, height: 26)
                            .airTranslateInteractiveSurface(isSelected: isCopyFeedbackVisible)
                    }
                    .buttonStyle(AirTranslatePressButtonStyle())
                    .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
                    .help(isCopyFeedbackVisible ? AppText.copied : AppText.copy)
                    .accessibilityLabel(AppText.copy)
                    .disabled(!canCopyDraft)
                }

                draftEditor(for: selectedTranscript)

                HStack {
                    Button {
                        session.saveSelectedTranscriptEdits()
                    } label: {
                        Label(AppText.saveEdits, systemImage: "checkmark")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AirTranslateDesign.Palette.accent)
                    .keyboardShortcut("s", modifiers: [.command])
                    .disabled(!hasDraftText(for: .source))

                    Spacer(minLength: 0)

                    Button(role: .destructive) {
                        isDeleteSelectedConfirmationPresented = true
                    } label: {
                        Label(AppText.deleteSavedTranscript, systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .tint(AirTranslateDesign.Palette.danger)
                }
            }
            .padding(AirTranslateDesign.Spacing.md)
            .airRaisedSurface()
            .padding(AirTranslateDesign.Spacing.md)
        } else {
            ContentUnavailableView(AppText.noSavedTranscriptSelected, systemImage: "doc.text")
        }
    }

    @ViewBuilder
    private func draftEditor(for transcript: SavedTranscript) -> some View {
        if transcript.isOriginalAndTranslation {
            GeometryReader { geometry in
                // 두 배치가 같은 편집기를 사용해 창 크기를 바꿔도 선택과 실행 취소를 유지한다.
                let layout = geometry.size.width >= AirTranslateDesign.libraryEditorBreakpoint
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                layout {
                    sourceEditorPane
                    translationEditorPane
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        } else {
            draftEditorPane(
                title: AppText.original,
                text: $session.savedDraftSourceText,
                field: .source
            )
        }
    }

    private var sourceEditorPane: some View {
        draftEditorPane(
            title: AppText.original,
            text: $session.savedDraftSourceText,
            field: .source
        )
    }

    private var translationEditorPane: some View {
        draftEditorPane(
            title: AppText.translation,
            text: $session.savedDraftTranslationText,
            field: .translation
        )
    }

    private func draftEditorPane(
        title: String,
        text: Binding<String>,
        field: DraftEditorField
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                    .font(AirTranslateDesign.Typography.sectionLabel)
                    .tracking(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                writingToolsButton(for: field)
                    .disabled(!hasDraftText(for: field))
            }

            WritingToolsTextEditor(
                text: text,
                field: field
            ) { field, textView in
                draftEditorTextViews[field] = textView
            }
            .background(AirTranslateDesign.Palette.canvas, in: RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous)
                    .strokeBorder(AirTranslateDesign.Palette.hairline)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func revealNextMatch() {
        guard let selected = visibleSelection, !bodyQuery.isEmpty else { return }
        let fields: [DraftEditorField] = selected.isOriginalAndTranslation ? [.source, .translation] : [.source]
        let views = fields.compactMap { draftEditorTextViews[$0] }
        guard views.count == fields.count,
              let match = TranscriptSearch.nextMatch(in: views.map(\.string), query: bodyQuery, after: currentMatch)
        else { return }
        currentMatch = match
        let view = views[match.field]
        view.window?.makeFirstResponder(view)
        view.setSelectedRange(match.range)
        view.scrollRangeToVisible(match.range)
    }

    private func writingToolsButton(for field: DraftEditorField) -> some View {
        let fieldTitle = field == .source ? AppText.original : AppText.translation
        let label = "\(fieldTitle) · \(AppText.appleIntelligenceWritingTools)"
        return Button {
            showWritingTools(for: field)
        } label: {
            Image(systemName: "pencil.and.outline")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                .frame(width: 26, height: 26)
                .airTranslateInteractiveSurface()
        }
        .buttonStyle(AirTranslatePressButtonStyle())
        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
        .help(label)
        .accessibilityLabel(label)
    }

    private func exportSelectedTranscript(asMarkdown: Bool) {
        guard let selected = session.selectedSavedTranscript else { return }
        let sourceText = session.savedDraftSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let translatedText = session.savedDraftTranslationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let content: String
        if asMarkdown {
            var lines = ["# \(selected.title)", ""]
            if !sourceText.isEmpty {
                lines.append("## \(AppText.original)")
                lines.append(sourceText)
                lines.append("")
            }
            if selected.isOriginalAndTranslation && !translatedText.isEmpty {
                lines.append("## \(AppText.translation)")
                lines.append(translatedText)
                lines.append("")
            }
            content = lines.joined(separator: "\n")
        } else {
            if selected.isOriginalAndTranslation && !translatedText.isEmpty {
                content = "\(AppText.original)\n\(sourceText)\n\n\(AppText.translation)\n\(translatedText)\n"
            } else {
                content = sourceText + "\n"
            }
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [asMarkdown ? (UTType(filenameExtension: "md") ?? .plainText) : .plainText]
        let baseName = selected.title.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(baseName).\(asMarkdown ? "md" : "txt")"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            session.transcriptLibraryError = error.localizedDescription
        }
    }

    private var canCopyDraft: Bool {
        hasDraftText(for: .source) || hasDraftText(for: .translation)
    }

    private func hasDraftText(for field: DraftEditorField) -> Bool {
        let text = switch field {
        case .source:
            session.savedDraftSourceText
        case .translation:
            session.savedDraftTranslationText
        }
        return text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil
    }

    private func copyDraftText() -> Bool {
        let sourceText = session.savedDraftSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let translatedText = session.savedDraftTranslationText.trimmingCharacters(in: .whitespacesAndNewlines)
        let copiedText: String

        if session.selectedSavedTranscript?.isOriginalAndTranslation == true, !translatedText.isEmpty {
            copiedText = "\(AppText.original)\n\(sourceText)\n\n\(AppText.translation)\n\(translatedText)"
        } else {
            copiedText = sourceText
        }

        guard !copiedText.isEmpty else { return false }

        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(copiedText, forType: .string)
    }

    private func showWritingTools(for field: DraftEditorField) {
        DispatchQueue.main.async {
            guard let textView = draftEditorTextViews[field] else { return }
            textView.window?.makeFirstResponder(textView)
            NSApp.sendAction(#selector(NSResponder.showWritingTools(_:)), to: textView, from: nil)
        }
    }

    private func showCopyFeedback() {
        copyFeedbackToken += 1
        let token = copyFeedbackToken

        withAnimation(reduceMotion ? nil : AirTranslateDesign.Motion.quick) {
            isCopyFeedbackVisible = true
        }

        Task {
            try? await Task.sleep(for: .milliseconds(900))
            await MainActor.run {
                guard token == copyFeedbackToken else { return }

                withAnimation(reduceMotion ? nil : AirTranslateDesign.Motion.quick) {
                    isCopyFeedbackVisible = false
                }
            }
        }
    }

    private func ensureSelection() {
        if let selectedSavedTranscriptID = session.selectedSavedTranscriptID,
           session.savedTranscripts.contains(where: { $0.id == selectedSavedTranscriptID }) {
            return
        }

        if let firstTranscript = session.savedTranscripts.first {
            session.selectSavedTranscript(firstTranscript.id)
        }
    }
}

private struct WritingToolsTextEditor: NSViewRepresentable {
    @Binding var text: String
    let field: DraftEditorField
    let onTextViewResolved: (DraftEditorField, NSTextView?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let textView = NSTextView(frame: .zero)
        textView.delegate = context.coordinator
        textView.setAccessibilityLabel(field == .source ? AppText.original : AppText.translation)
        textView.string = text
        textView.font = .systemFont(ofSize: NSFont.systemFontSize)
        textView.textColor = .labelColor
        textView.drawsBackground = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.heightTracksTextView = false
        textView.writingToolsBehavior = .complete
        textView.allowedWritingToolsResultOptions = .plainText

        scrollView.documentView = textView
        context.coordinator.textView = textView
        DispatchQueue.main.async {
            onTextViewResolved(field, textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }

        if textView.string != text {
            textView.string = text
        }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        DispatchQueue.main.async {
            coordinator.parent.onTextViewResolved(coordinator.parent.field, nil)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: WritingToolsTextEditor
        weak var textView: NSTextView?

        init(_ parent: WritingToolsTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }
    }
}

private struct TranscriptLibraryRow: View {
    let transcript: SavedTranscript
    let excerpt: String?
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: transcript.isOriginalAndTranslation ? "doc.on.doc.fill" : (isSelected ? "doc.text.fill" : "doc.text"))
                .foregroundStyle(isSelected ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.textSecondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 3) {
                Text(transcript.title)
                    .font(AirTranslateDesign.Typography.libraryRowTitle)
                    .lineLimit(2)
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)

                if let excerpt {
                    Text(verbatim: excerpt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 5) {
                    if transcript.isOriginalAndTranslation {
                        Text(AppText.originalAndTranslation)
                    }

                    Text(transcript.updatedAt, style: .date)
                }
                .font(AirTranslateDesign.Typography.meta)
                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(
            isSelected ? AirTranslateDesign.Palette.accentSoft : AirTranslateDesign.Palette.transparent,
            in: RoundedRectangle(cornerRadius: AirTranslateDesign.controlRadius, style: .continuous)
        )
    }
}

private enum LibrarySearchCopy {
    static let searchTitles = AppText.localized(english: "Search titles", korean: "기록 제목 검색", japanese: "記録のタイトルを検索", chineseSimplified: "搜索记录标题")
    static let searchAll = AppText.localized(english: "Search titles and text", korean: "제목·원문·번역 검색", japanese: "タイトルと本文を検索", chineseSimplified: "搜索标题和正文")
    static let includeBody = AppText.localized(english: "Include text", korean: "본문 포함", japanese: "本文を含む", chineseSimplified: "包括正文")
    static let nextMatch = AppText.localized(english: "Find next in this transcript", korean: "이 기록에서 다음 일치 문장 찾기", japanese: "この記録内で次を検索", chineseSimplified: "在此记录中查找下一处")
    static let incomplete = AppText.localized(english: "Some files could not be searched.", korean: "일부 파일을 검색하지 못했습니다.", japanese: "一部のファイルを検索できませんでした。", chineseSimplified: "部分文件无法搜索。")
}
