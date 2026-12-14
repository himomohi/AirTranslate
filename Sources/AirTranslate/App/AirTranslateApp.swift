import AppKit
import SwiftUI

@main
struct AirTranslateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var menuBarPanelController = MenuBarPanelController()

    // 창과 앱 종료 처리가 같은 캡처 세션을 사용한다.
    private var session: TranslationSessionStore { appDelegate.session }

    var body: some Scene {
        WindowGroup("AirTranslate", id: AirTranslateWindowID.main) {
            ContentView(session: session)
                .frame(
                    minWidth: AirTranslateDesign.mainWindowMinimumWidth,
                    minHeight: AirTranslateDesign.mainWindowMinimumHeight
                )
                .tint(AirTranslateDesign.Palette.accent)
                .background(MenuBarPanelInstaller(session: session, controller: menuBarPanelController))
        }
        .defaultSize(
            width: AirTranslateDesign.mainWindowDefaultWidth,
            height: AirTranslateDesign.mainWindowDefaultHeight
        )
        .commands {
            CommandGroup(after: .appInfo) {
                Button(AppUpdateCopy.checkForUpdatesMenuItem) {
                    session.appUpdate.openPanelAndCheck()
                }
            }
            CommandGroup(replacing: .newItem) {}
            CaptureCommands(session: session)
            CaptionCommands(session: session)
        }

        Window(AppText.floatingCaptionModeChoiceTitle, id: AirTranslateWindowID.floatingCaptionModeChoice) {
            FloatingCaptionModeChoiceView(session: session)
                .windowMinimizeBehavior(.disabled)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)

        Window(AppText.savedTranscripts, id: AirTranslateWindowID.library) {
            TranscriptLibraryView(session: session)
        }
        .defaultSize(width: AirTranslateDesign.libraryIdealWidth, height: AirTranslateDesign.libraryIdealHeight)
        .windowResizability(.contentMinSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)

        Settings {
            SettingsView(session: session)
                .tint(AirTranslateDesign.Palette.accent)
        }
    }
}

@MainActor
private struct CaptureCommands: Commands {
    @Bindable var session: TranslationSessionStore

    var body: some Commands {
        CommandMenu(AppText.capture) {
            Button(session.captureControlState.phase.actionTitle) {
                if session.isRunning || session.isStarting {
                    session.stop()
                } else {
                    session.start()
                }
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(!session.captureControlState.canToggleCapture)

            Button(session.isPaused ? AppText.resume : AppText.pause) {
                session.isPaused ? session.resume() : session.pause()
            }
            .keyboardShortcut(.space, modifiers: [.command, .shift])
            .disabled(!session.captureControlState.canTogglePause)

            Divider()

            Button(session.isReadingScreenText || session.isPickingScreenTextRegion
                ? AppText.stopReadingScreenText : AppText.readScreenText) {
                session.toggleScreenTextReading()
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(!session.isReadingScreenText && (session.isRunning || session.isStarting))

            Button(AppText.changeScreenTextRegion) {
                session.changeScreenTextRegion()
            }
            .disabled(!session.canChangeScreenTextRegion)

            Toggle(AppText.screenTextUsesGeminiLive, isOn: $session.screenTextUsesGeminiLive)
                .disabled(session.isReadingScreenText || !session.hasGeminiAPIKey)

            Toggle(AppText.screenTextSubtitleColorsOnly, isOn: $session.screenTextSubtitleColorsOnly)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let session = TranslationSessionStore()
    private var isTerminating = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let appIcon = NSImage(named: "AppIcon") {
            NSApp.applicationIconImage = appIcon
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        ReadScreenShortcut.shared.start { [weak self] in
            self?.session.toggleScreenTextReading()
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if session.appUpdate.isReadyToTerminate { return .terminateNow }
        if session.appUpdate.isFinishingUpdate { return .terminateCancel }
        guard !isTerminating else { return .terminateLater }
        isTerminating = true
        session.appUpdate.cancelInstallation()
        Task { @MainActor in
            await session.finishApplicationTermination()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if !isTerminating {
            session.resumeCapturePermissionSetupIfApproved()
            session.appUpdate.checkIfStale()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        session.appUpdate.finishTermination()
    }
}
