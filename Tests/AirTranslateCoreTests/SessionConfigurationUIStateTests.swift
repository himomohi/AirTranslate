import Foundation
import Testing
@testable import AirTranslate

@Suite
struct SessionConfigurationUIStateTests {
    @Test
    func menuBarStartingPhaseOffersCancellationAndReportsCurrentStatus() {
        let phase = MenuBarCapturePhase(
            isRunning: false,
            isStarting: true,
            isPaused: false
        )
        let status = AppText.connectingGeminiLiveTranslation

        #expect(phase == .starting)
        #expect(phase.actionSystemImage == "xmark")
        #expect(phase.actionTitle == AppText.cancel)
        #expect(phase.actionSubtitle(statusMessage: status) == status)
    }

    @Test
    func menuBarIdleAndRunningPhasesPreserveStartStopActions() {
        let idle = MenuBarCapturePhase(
            isRunning: false,
            isStarting: false,
            isPaused: false
        )
        let running = MenuBarCapturePhase(
            isRunning: true,
            isStarting: false,
            isPaused: false
        )

        #expect(idle.actionTitle == AppText.start)
        #expect(idle.actionSystemImage == "play.fill")
        #expect(running.actionTitle == AppText.stop)
        #expect(running.actionSystemImage == "stop.fill")

        let paused = MenuBarCapturePhase(
            isRunning: true,
            isStarting: false,
            isPaused: true
        )

        #expect(paused == .paused)
        #expect(paused.actionTitle == AppText.stop)
        #expect(paused.actionSystemImage == "stop.fill")
        #expect(paused.actionSubtitle(statusMessage: "ignored") == AppText.paused)
    }

    @Test
    func sidebarConfigurationIsLockedForRunningOrStartingSessions() {
        #expect(
            SidebarSessionConfigurationAccess.isLocked(
                isRunning: false,
                isStarting: false
            ) == false
        )
        #expect(
            SidebarSessionConfigurationAccess.isLocked(
                isRunning: true,
                isStarting: false
            )
        )
        #expect(
            SidebarSessionConfigurationAccess.isLocked(
                isRunning: false,
                isStarting: true
            )
        )
        #expect(
            SidebarSessionConfigurationAccess.isLocked(
                isRunning: true,
                isStarting: true
            )
        )
    }

    @Test
    func sidebarSegmentedControlsUsePassiveSummaryWhileConfigurationIsLocked() {
        #expect(
            SidebarSessionConfigurationAccess.segmentedControlPresentation(
                isRunning: false,
                isStarting: false
            ) == .picker
        )
        #expect(
            SidebarSessionConfigurationAccess.segmentedControlPresentation(
                isRunning: false,
                isStarting: true
            ) == .lockedSummary
        )
        #expect(
            SidebarSessionConfigurationAccess.segmentedControlPresentation(
                isRunning: true,
                isStarting: false
            ) == .lockedSummary
        )
    }

    @Test
    func settingsSegmentedControlsBlockPointerAndAccessibilityInteractionWithoutChangingControlEnabledState() {
        #expect(
            SettingsSegmentedControlAccess.allowsHitTesting(
                isRunning: false,
                isStarting: false
            )
        )
        #expect(
            !SettingsSegmentedControlAccess.allowsHitTesting(
                isRunning: false,
                isStarting: true
            )
        )
        #expect(
            !SettingsSegmentedControlAccess.allowsHitTesting(
                isRunning: true,
                isStarting: false
            )
        )
        #expect(
            !SettingsSegmentedControlAccess.allowsHitTesting(
                isRunning: false,
                isStarting: false,
                isOtherwiseAvailable: false
            )
        )
    }

    @Test
    func mainWindowSizingAndConsoleBarCompactBreakpointsPreventOverlap() {
        #expect(AirTranslateDesign.mainWindowMinimumWidth >= ConsoleBarLayout.standardCompactThreshold)
        #expect(AirTranslateDesign.mainWindowDefaultWidth >= AirTranslateDesign.mainWindowMinimumWidth)
        #expect(AirTranslateDesign.mainWindowDefaultHeight >= AirTranslateDesign.mainWindowMinimumHeight)
        #expect(AirTranslateDesign.consoleBarMaximumWidth >= AirTranslateDesign.mainWindowDefaultWidth)

        #expect(!ConsoleBarLayout.isCompact(width: AirTranslateDesign.mainWindowMinimumWidth, usesMicrophone: false))
        #expect(ConsoleBarLayout.isCompact(width: ConsoleBarLayout.standardCompactThreshold - 1, usesMicrophone: false))
        #expect(ConsoleBarLayout.isCompact(width: AirTranslateDesign.mainWindowDefaultWidth, usesMicrophone: true))
        #expect(!ConsoleBarLayout.isCompact(width: ConsoleBarLayout.microphoneCompactThreshold, usesMicrophone: true))
    }

    @Test
    @MainActor
    func voiceOutputAndVolumeCanBeAdjustedWhileSessionIsActive() throws {
        let suiteName = "SessionConfigurationUIStateTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            session.finishQwenPipelineForTesting()
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: directory)
        }

        session.useQwenTranslationMode()
        session.isDubbingEnabled = true
        session.translatedVoiceVolume = 0.8

        let active = session.activateLiveCallbackPipelineForTesting()
        #expect(session.isRunning)

        session.isDubbingEnabled = false
        #expect(!session.isDubbingEnabled)
        session.isDubbingEnabled = true
        #expect(session.isDubbingEnabled)

        session.translatedVoiceVolume = 0.35
        #expect(session.translatedVoiceVolume == 0.35)

        _ = active
    }
}
