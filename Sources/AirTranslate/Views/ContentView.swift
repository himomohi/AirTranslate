import SwiftUI

struct ContentView: View {
    @Bindable var session: TranslationSessionStore
    @Environment(\.openWindow) private var openWindow
    @State private var isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
    @State private var isMainCaptionVisible = false
    @State private var captionViewport = CaptionFeedViewportState()

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                AirTranslateDesign.Palette.canvas
                    .ignoresSafeArea()

                if isMainCaptionVisible {
                    VStack(spacing: 0) {
                        StageHeaderView(session: session)

                        ZStack(alignment: .top) {
                            CaptionBoardView(session: session, viewportState: $captionViewport)
                            ContentStatusOverlaysView(session: session)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        VStack(alignment: .leading, spacing: AirTranslateDesign.Spacing.xs) {
                            ConsoleBarView(
                                session: session,
                                isCompact: ConsoleBarLayout.isCompact(
                                    width: geometry.size.width,
                                    usesMicrophone: session.audioInputSource.usesMicrophone
                                )
                            )
                            AppUpdateFooter(session: session)
                        }
                        .frame(maxWidth: AirTranslateDesign.consoleBarMaximumWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.horizontal, AirTranslateDesign.Spacing.lg)
                        .padding(.top, AirTranslateDesign.Spacing.xs)
                        .padding(.bottom, AirTranslateDesign.Spacing.sm)
                    }
                }
            }
        }
        .background {
            MainCaptionWindowObserver(isCaptionVisible: $isMainCaptionVisible)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ContentSessionEffectsView(session: session, isMainCaptionVisible: isMainCaptionVisible)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    openWindow(id: AirTranslateWindowID.library)
                } label: {
                    Image(systemName: "tray.full")
                }
                .help(AppText.manageSavedTranscripts)
                .accessibilityLabel(AppText.library)

                Button {
                    toggleFloatingCaptions()
                } label: {
                    Image(systemName: isFloatingCaptionVisible ? "captions.bubble.fill" : "captions.bubble")
                        .foregroundStyle(
                            isFloatingCaptionVisible
                                ? AirTranslateDesign.Palette.accent
                                : AirTranslateDesign.Palette.textPrimary
                        )
                }
                .help(AppText.floatingCaptions)
                .accessibilityLabel(AppText.floatingCaptions)
                .accessibilityValue(
                    isFloatingCaptionVisible
                        ? AppText.floatingCaptionPowerOn
                        : AppText.floatingCaptionPowerOff
                )
                .accessibilityAddTraits(isFloatingCaptionVisible ? .isSelected : [])

                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .help(AppText.configureTranslationSettings)
                .accessibilityLabel(AppText.translationSettings)
            }
        }
        .controlSize(.regular)
        .task(id: session.alternateReadinessPairs, priority: .utility) {
            await session.refreshAlternateReadiness()
        }
        .onChange(of: session.isRunning) { _, running in
            if running { captionViewport.returnToLatest() }
        }
        .onAppear {
            syncFloatingCaptionVisibility()
        }
        .onReceive(NotificationCenter.default.publisher(for: FloatingCaptionWindowController.visibilityDidChangeNotification)) { _ in
            syncFloatingCaptionVisibility()
        }
    }

    private func toggleFloatingCaptions() {
        CaptionControlActions.toggleVisibility(session: session, using: openWindow)
        syncFloatingCaptionVisibility()
    }

    private func syncFloatingCaptionVisibility() {
        isFloatingCaptionVisible = FloatingCaptionWindowController.isOpen
    }
}

private struct ContentStatusOverlaysView: View {
    let session: TranslationSessionStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: AirTranslateDesign.Spacing.xs) {
            if let failureMessage = session.captureStartFailureMessage {
                CaptureStartFailureView(
                    message: failureMessage,
                    recoveryAction: session.captureStartRecoveryAction,
                    recover: recoverFromCaptureStartFailure,
                    dismiss: session.dismissCaptureStartFailure
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let toastMessage = session.toastMessage {
                ToastMessageView(message: toastMessage)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, AirTranslateDesign.Spacing.sm)
        .padding(.horizontal, AirTranslateDesign.Spacing.lg)
        .animation(reduceMotion ? nil : AirTranslateDesign.Motion.state, value: session.toastSequence)
        .animation(reduceMotion ? nil : AirTranslateDesign.Motion.enter, value: session.toastMessage)
    }

    private func recoverFromCaptureStartFailure(_ action: CaptureStartRecoveryAction) {
        switch action {
        case .apiKeys:
            session.requestAPIKeySettings()
            openSettings()
        case .generalSettings:
            session.requestGeneralSettings()
            openSettings()
        case .privacy:
            session.requestPermissionSettings()
            openSettings()
            session.startCapturePermissionSetup()
        case .retry:
            session.start()
        case .retryScreenTextReading:
            session.startScreenTextReading()
        }
    }
}

private struct ContentSessionEffectsView: View {
    let session: TranslationSessionStore
    let isMainCaptionVisible: Bool

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: session.captureControlState.phase) { oldPhase, newPhase in
                // 시작 실패 배너의 알림과 중복하지 않고 준비·전환의 진입/완료만 알린다.
                guard isMainCaptionVisible, session.captureStartFailureMessage == nil,
                      oldPhase.showsProgress || newPhase.showsProgress else { return }
                AccessibilityNotification.Announcement(session.statusMessage).post()
            }
            .confirmationDialog(
                AppText.autoDetectionLanguageChangeTitle,
                isPresented: autoDetectionLanguageChangeBinding,
                titleVisibility: .visible
            ) {
                Button(AppText.startNewAutoDetectionSession) {
                    session.confirmAutoDetectionLanguageChange()
                }

                Button(AppText.keepCurrentAutoDetectionLanguage, role: .cancel) {
                    session.keepCurrentAutoDetectionLanguage()
                }
            } message: {
                if let languageChange = session.pendingAutoDetectionLanguageChange {
                    Text(
                        AppText.autoDetectionLanguageChangeMessage(
                            current: languageChange.currentLanguage.localizedTitle,
                            detected: languageChange.detectedLanguage.localizedTitle,
                            target: languageChange.targetLanguage.localizedTitle
                        )
                    )
                }
            }
    }

    private var autoDetectionLanguageChangeBinding: Binding<Bool> {
        Binding(
            get: { session.pendingAutoDetectionLanguageChange != nil },
            set: { isPresented in
                if !isPresented {
                    session.keepCurrentAutoDetectionLanguage()
                }
            }
        )
    }
}

private struct CaptureStartFailureView: View {
    let message: String
    let recoveryAction: CaptureStartRecoveryAction?
    let recover: (CaptureStartRecoveryAction) -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: AirTranslateDesign.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AirTranslateDesign.Palette.warning)
                .accessibilityHidden(true)

            Text(message)
                .font(AirTranslateDesign.Typography.label.weight(.semibold))
                .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)

            if let recoveryAction {
                HStack(spacing: AirTranslateDesign.Spacing.xs) {
                    Button(actionTitle(for: recoveryAction)) {
                        recover(recoveryAction)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AirTranslateDesign.Palette.accent)
                    .controlSize(.small)

                    if case .privacy = recoveryAction {
                        Button(
                            AppText.localized(
                                english: "Relaunch",
                                korean: "앱 재실행",
                                japanese: "再起動",
                                chineseSimplified: "重新启动"
                            )
                        ) {
                            AirTranslateAppRelaunch.relaunchCurrentApp()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("relaunchAfterPermissionButton")
                    }
                }
            }

            Button(action: dismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(AppText.dismissStartFailure)
        }
        .padding(.horizontal, AirTranslateDesign.Spacing.md)
        .padding(.vertical, AirTranslateDesign.Spacing.sm)
        .frame(maxWidth: 680)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AirTranslateDesign.Radius.surface, style: .continuous)
                .strokeBorder(AirTranslateDesign.Palette.warning)
        }
        .shadow(
            color: AirTranslateDesign.Palette.shadow.opacity(AirTranslateDesign.Elevation.floatingOpacity),
            radius: AirTranslateDesign.Elevation.floatingRadius,
            y: AirTranslateDesign.Elevation.floatingY
        )
        .accessibilityElement(children: .contain)
        .onAppear {
            AccessibilityNotification.Announcement(message).post()
        }
        .onChange(of: message) { _, newValue in
            AccessibilityNotification.Announcement(newValue).post()
        }
    }

    private func actionTitle(for action: CaptureStartRecoveryAction) -> String {
        switch action {
        case .apiKeys: AppText.openAPIKeySettings
        case .generalSettings: NariCopy.chooseGAModel
        case .privacy: PermissionSetupCopy.start
        case .retry, .retryScreenTextReading: AppText.retry
        }
    }
}

private struct ToastMessageView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(AirTranslateDesign.Typography.label.weight(.semibold))
            .foregroundStyle(AirTranslateDesign.Palette.textPrimary)
            .padding(.horizontal, AirTranslateDesign.Spacing.sm)
            .padding(.vertical, AirTranslateDesign.Spacing.xs)
            .airConsoleSurface()
            .accessibilityAddTraits(.updatesFrequently)
    }
}
