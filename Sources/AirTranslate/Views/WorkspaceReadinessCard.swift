import SwiftUI

struct WorkspaceReadinessCard: View {
    @Bindable var session: TranslationSessionStore
    let description: String
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.scenePhase) private var scenePhase
    @State private var isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
    @State private var permissionRefreshTick = 0

    private var spec: WorkspaceReadinessSurfaceSpec {
        _ = permissionRefreshTick
        return WorkspaceReadinessSurfaceBuilder.build(
            session: session,
            isFloatingCaptionVisible: isFloatingCaptionVisible
        )
    }

    var body: some View {
        let currentSpec = spec
        VStack(spacing: AirTranslateDesign.Spacing.lg) {
            VStack(spacing: AirTranslateDesign.Spacing.sm) {
                Group {
                    if session.isStarting {
                        ProgressView()
                            .controlSize(.large)
                            .frame(width: 132, height: 48)
                            .accessibilityHidden(true)
                    } else {
                        AudioLevelWaveform(
                            level: nil,
                            date: Date(timeIntervalSinceReferenceDate: 0),
                            barCount: 13,
                            width: 132,
                            height: 48,
                            barWidth: 5,
                            barSpacing: 5
                        )
                    }
                }

                Text(currentSpec.title)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    .multilineTextAlignment(.center)

                Text(session.isStarting ? session.statusMessage : description)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: 560)
            }

            if !session.isStarting {
                readinessStrip(items: currentSpec.checklist)
                    .frame(maxWidth: 660)
            }

            if session.isStarting {
                Button {
                    session.stop()
                } label: {
                    Label(AppText.cancel, systemImage: "xmark")
                        .frame(minHeight: 40)
                }
                .buttonStyle(AirPillButtonStyle(kind: .stop))
                .accessibilityHint(session.statusMessage)
            } else {
                Button {
                    perform(currentSpec.primaryAction)
                } label: {
                    Label(currentSpec.primaryActionTitle, systemImage: currentSpec.primaryActionSystemImage)
                        .font(AirTranslateDesign.Typography.consolePrimary)
                        .padding(.horizontal, AirTranslateDesign.Spacing.sm)
                        .frame(minHeight: 40)
                }
                .buttonStyle(AirPillButtonStyle(kind: .start))
                .disabled(!currentSpec.isPrimaryActionEnabled)
                .airFocusRing(cornerRadius: 22)
                .accessibilityIdentifier("readinessPrimaryAction")
                .accessibilityLabel(currentSpec.primaryActionTitle)
            }

            if !session.isStarting {
                quickPresetStrip(presets: currentSpec.presets)
                    .frame(maxWidth: 740)
            }
        }
        .padding(AirTranslateDesign.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            syncVisibilityAndPermissions()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                syncVisibilityAndPermissions()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: FloatingCaptionWindowController.visibilityDidChangeNotification)) { _ in
            isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
        }
    }

    private func readinessStrip(items: [ReadinessChecklistItem]) -> some View {
        HStack(spacing: AirTranslateDesign.Spacing.xs) {
            ForEach(items) { item in
                ReadinessChecklistTile(item: item) {
                    if let action = item.action {
                        perform(action)
                    }
                }
            }
        }
        .padding(AirTranslateDesign.Spacing.xs)
        .background(
            AirTranslateDesign.Palette.raised,
            in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                .strokeBorder(AirTranslateDesign.Palette.hairline)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workspaceReadinessChecklist")
    }

    private func quickPresetStrip(presets: [WorkflowPresetSpec]) -> some View {
        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
            Text(
                AppText.localized(
                    english: "Quick workflows",
                    korean: "빠른 전환",
                    japanese: "クイック切り替え",
                    chineseSimplified: "快捷切换"
                )
            )
            .font(AirTranslateDesign.Typography.meta.weight(.semibold))
            .foregroundStyle(AirTranslateDesign.Palette.textSecondary)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: AirTranslateDesign.Spacing.xs), count: 4),
                spacing: AirTranslateDesign.Spacing.xs
            ) {
                ForEach(presets) { preset in
                    WorkflowPresetTile(preset: preset) {
                        perform(preset.action)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workspaceQuickPresets")
    }

    private func syncVisibilityAndPermissions() {
        isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
        permissionRefreshTick &+= 1
    }

    private func perform(_ action: ReadinessSurfaceAction) {
        switch action {
        case .startCapture:
            session.start()
        case .setupPermissions:
            session.requestPermissionSettings()
            openSettings()
            session.startCapturePermissionSetup()
        case let .openAPIKeySettings(provider):
            session.requestAPIKeySettings(provider: provider)
            openSettings()
        case .openGeneralSettings:
            session.requestGeneralSettings()
            openSettings()
        case let .selectPreset(kind):
            guard !session.isRunning, !session.isStarting else { return }
            switch kind {
            case .appleOnDevice:
                session.useAppleDefaultMode()
            case .cohereLocal:
                session.useCohereMode()
            case .geminiLiveTranslate:
                session.useGeminiMode(.gemini4LiveTranslate)
            case .geminiTranscribeLive:
                session.useGeminiMode(.geminiTranscribeLive1)
            }
        case .toggleFloatingCaptions:
            CaptionControlActions.toggleVisibility(session: session, using: openWindow)
            isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
        case .relaunchApp:
            AirTranslateAppRelaunch.relaunchCurrentApp()
        }
    }
}

private struct ReadinessChecklistTile: View {
    let item: ReadinessChecklistItem
    let action: () -> Void
    @State private var isHovered = false

    private var indicatorColor: Color {
        switch item.status {
        case .ready: AirTranslateDesign.Palette.live
        case .attention: AirTranslateDesign.Palette.paused
        case .blocked: AirTranslateDesign.Palette.danger
        }
    }

    var body: some View {
        Group {
            if item.action != nil {
                Button(action: action) {
                    tileContent
                }
                .buttonStyle(.plain)
                .airFocusRing(cornerRadius: AirTranslateDesign.Radius.control)
            } else {
                tileContent
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.title)
        .accessibilityValue(item.detail)
        .accessibilityIdentifier("readinessItem.\(item.id)")
    }

    private var tileContent: some View {
        HStack(spacing: AirTranslateDesign.Spacing.xs) {
            Circle()
                .fill(indicatorColor)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(AirTranslateDesign.Typography.label)
                    .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                    .lineLimit(1)

                Text(item.detail)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(
                        item.status == .ready
                            ? AirTranslateDesign.Palette.textSecondary
                            : indicatorColor
                    )
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if item.action != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AirTranslateDesign.Palette.textTertiary)
            }
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.sm)
        .padding(.vertical, AirTranslateDesign.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isHovered && item.action != nil ? AirTranslateDesign.Palette.raisedHover : Color.clear,
            in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.control, style: .continuous))
        .onHover { isHovered = $0 }
    }
}

private struct WorkflowPresetTile: View {
    let preset: WorkflowPresetSpec
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: preset.systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(preset.isActive ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.textSecondary)

                    Text(preset.title)
                        .font(AirTranslateDesign.Typography.label)
                        .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if preset.isActive {
                        Circle()
                            .fill(AirTranslateDesign.Palette.accent)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    }
                }

                Text(preset.subtitle)
                    .font(AirTranslateDesign.Typography.meta)
                    .foregroundStyle(
                        preset.isReady
                            ? AirTranslateDesign.Palette.textSecondary
                            : AirTranslateDesign.Palette.warning
                    )
                    .lineLimit(1)
            }
            .padding(.horizontal, AirTranslateDesign.Spacing.sm)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                preset.isActive
                    ? AirTranslateDesign.Palette.accentSoft
                    : (isHovered ? AirTranslateDesign.Palette.raisedHover : AirTranslateDesign.Palette.raised),
                in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                    .strokeBorder(
                        preset.isActive ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairline
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!preset.isEnabled)
        .airFocusRing(cornerRadius: AirTranslateDesign.Radius.surface)
        .onHover { isHovered = $0 }
        .accessibilityLabel(preset.title)
        .accessibilityValue(preset.subtitle)
        .accessibilityAddTraits(preset.isActive ? .isSelected : [])
        .accessibilityIdentifier("workflowPreset.\(preset.kind.rawValue)")
    }
}

enum AirTranslateAppRelaunch {
    @MainActor
    static func relaunchCurrentApp() {
        let bundleURL = Bundle.main.bundleURL
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration) { _, error in
            guard error == nil else { return }
            Task { @MainActor in
                NSApp.terminate(nil)
            }
        }
    }
}
