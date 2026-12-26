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
        VStack(spacing: AirTranslateDesign.Spacing.xl) {
            Spacer(minLength: 0)

            VStack(spacing: AirTranslateDesign.Spacing.md) {
                if session.isStarting {
                    ProgressView()
                        .controlSize(.large)
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)

                    Button {
                        session.stop()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(AirIconButton())
                    .airFocusRing(cornerRadius: 20)
                    .help(AppText.cancel)
                    .accessibilityLabel(AppText.cancel)
                    .accessibilityHint(session.statusMessage)
                } else {
                    AudioLevelWaveform(
                        level: nil,
                        date: Date(timeIntervalSinceReferenceDate: 0),
                        barCount: 13,
                        width: 112,
                        height: 36,
                        barWidth: 4,
                        barSpacing: 5
                    )

                    if currentSpec.requiresRecovery {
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
                        .help(description)
                        .accessibilityIdentifier("readinessPrimaryAction")
                        .accessibilityLabel(currentSpec.primaryActionTitle)
                        .accessibilityHint(description)
                    } else {
                        Button {
                            perform(currentSpec.primaryAction)
                        } label: {
                            Image(systemName: currentSpec.primaryActionSystemImage)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(AirTranslateDesign.Palette.canvas)
                                .offset(x: 1.5)
                                .frame(width: 64, height: 64)
                                .background(AirTranslateDesign.Palette.accent, in: Circle())
                                .shadow(color: AirTranslateDesign.Palette.accent.opacity(0.28), radius: 14, y: 4)
                        }
                        .buttonStyle(AirTranslatePressButtonStyle())
                        .disabled(!currentSpec.isPrimaryActionEnabled)
                        .airFocusRing(cornerRadius: 32)
                        .help("\(currentSpec.primaryActionTitle) · \(description)")
                        .accessibilityIdentifier("readinessPrimaryAction")
                        .accessibilityLabel(currentSpec.primaryActionTitle)
                        .accessibilityHint(description)
                    }
                }
            }

            if !session.isStarting {
                readinessStrip(items: currentSpec.checklist)
                quickPresetStrip(presets: currentSpec.presets)
            }

            Spacer(minLength: 0)
        }
        .padding(AirTranslateDesign.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            syncVisibilityAndPermissions()
            if !session.isRunning, !session.isStarting, !session.isUsingCohere, !session.isCohereModelInstalled {
                session.refreshCohereModel()
            }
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
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(AirTranslateDesign.Palette.hairline)
                        .frame(width: 1, height: 18)
                }

                ReadinessChecklistTile(item: item) {
                    if let action = item.action {
                        perform(action)
                    }
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background(AirTranslateDesign.Palette.raised, in: Capsule())
        .overlay {
            Capsule().strokeBorder(AirTranslateDesign.Palette.hairline)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workspaceReadinessChecklist")
    }

    private func quickPresetStrip(presets: [WorkflowPresetSpec]) -> some View {
        HStack(spacing: AirTranslateDesign.Spacing.xs) {
            ForEach(presets) { preset in
                WorkflowPresetTile(preset: preset) {
                    perform(preset.action)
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
        .accessibilityValue("\(item.status.accessibleStatusLabel), \(item.detail)")
        .accessibilityIdentifier("readinessItem.\(item.id)")
    }

    private var tileContent: some View {
        HStack(spacing: 5) {
            Image(systemName: item.status.statusBadgeSystemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(indicatorColor)
                .accessibilityHidden(true)

            Image(systemName: item.systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    item.status == .ready
                        ? AirTranslateDesign.Palette.textPrimary
                        : indicatorColor
                )
                .accessibilityHidden(true)

            Text(item.compactStatusText)
                .font(AirTranslateDesign.Typography.meta.weight(item.status == .ready ? .medium : .semibold))
                .foregroundStyle(
                    item.status == .ready
                        ? AirTranslateDesign.Palette.textPrimary
                        : indicatorColor
                )
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(
            isHovered && item.action != nil ? AirTranslateDesign.Palette.raisedHover : Color.clear,
            in: Capsule()
        )
        .contentShape(Capsule())
        .help("\(item.title) · \(item.detail)")
        .onHover { isHovered = $0 }
    }
}

private struct WorkflowPresetTile: View {
    let preset: WorkflowPresetSpec
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: preset.systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(preset.isActive ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.textSecondary)

                Text(preset.compactTitle)
                    .font(AirTranslateDesign.Typography.meta.weight(preset.isActive ? .semibold : .medium))
                    .foregroundStyle(preset.isActive ? AirTranslateDesign.Palette.textPrimary : AirTranslateDesign.Palette.textSecondary)
                    .lineLimit(1)

                if !preset.isReady {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(AirTranslateDesign.Palette.warning)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(
                preset.isActive
                    ? AirTranslateDesign.Palette.accentSoft
                    : (isHovered ? AirTranslateDesign.Palette.raisedHover : AirTranslateDesign.Palette.raised),
                in: Capsule()
            )
            .overlay {
                Capsule()
                    .strokeBorder(
                        preset.isActive ? AirTranslateDesign.Palette.accent : AirTranslateDesign.Palette.hairline
                    )
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!preset.isEnabled)
        .airFocusRing(cornerRadius: 15)
        .help("\(preset.title) · \(preset.subtitle)")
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
