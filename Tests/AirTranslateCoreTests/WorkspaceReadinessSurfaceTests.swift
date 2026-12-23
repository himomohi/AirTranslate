import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct WorkspaceReadinessSurfaceTests {
    private func withSession(_ body: (TranslationSessionStore) throws -> Void) throws {
        let name = "WorkspaceReadinessSurfaceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.hasOpenAIAPIKey = false
        session.hasGeminiAPIKey = false
        session.hasMetaAPIKey = false
        session.hasAzureSpeechAPIKey = false
        session.hasNariAPIKey = false
        session.hasGrokAPIKey = false
        session.hasSonioxAPIKey = false
        session.hasMistralAPIKey = false
        session.hasQwenAPIKey = false
        defer {
            session.isRunning = false
            session.isStarting = false
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        try body(session)
    }

    @Test func readyAppleModeSurfacesStartActionAndFourPresets() throws {
        try withSession { session in
            session.useAppleDefaultMode()
            session.modelAvailabilityByModelID[IntelligenceModel.appleSystem.id] = ModelAvailability(
                state: .installed,
                detail: "Installed"
            )
            let spec = WorkspaceReadinessSurfaceBuilder.build(
                session: session,
                isFloatingCaptionVisible: true,
                permissionReader: { _ in .allowed }
            )

            #expect(spec.checklist.count == 3)
            #expect(spec.checklist.map(\.status) == [.ready, .ready, .ready])
            #expect(spec.primaryAction == .startCapture)
            #expect(!spec.requiresRecovery)
            #expect(spec.isPrimaryActionEnabled)
            #expect(spec.presets.map(\.kind) == [
                .appleOnDevice,
                .cohereLocal,
                .geminiLiveTranslate,
                .geminiTranscribeLive,
            ])
            #expect(spec.presets.map(\.compactTitle) == ["Apple", "Cohere", "Gemini 4", "Transcribe"])
            #expect(spec.presets.first(where: { $0.kind == .appleOnDevice })?.isActive == true)
            #expect(spec.presets.first(where: { $0.kind == .appleOnDevice })?.isReady == true)
            #expect(spec.presets.first(where: { $0.kind == .geminiTranscribeLive })?.action == .openAPIKeySettings(.gemini))
        }
    }

    @Test func applePresetChecksTranslationAssetsEvenInTranscriptionMode() throws {
        try withSession { session in
            session.useTranscribeOnlyMode()
            session.modelAvailabilityByModelID[IntelligenceModel.appleSpeechOnly.id] = .init(state: .installed, detail: "")
            session.modelAvailabilityByModelID[IntelligenceModel.appleSystem.id] = .init(state: .downloadRequired, detail: "")
            let spec = WorkspaceReadinessSurfaceBuilder.build(session: session, permissionReader: { _ in .allowed })
            #expect(session.startReadinessAssessment().canStart)
            #expect(spec.presets.first(where: { $0.kind == .appleOnDevice })?.isReady == false)
            #expect(spec.presets.first(where: { $0.kind == .appleOnDevice })?.isEnabled == true)
        }
    }

    @Test func blockedPermissionElevatesSetupPermissionsToPrimaryAction() throws {
        try withSession { session in
            session.useAppleDefaultMode()
            session.modelAvailabilityByModelID[IntelligenceModel.appleSystem.id] = ModelAvailability(
                state: .installed,
                detail: "Installed"
            )
            let spec = WorkspaceReadinessSurfaceBuilder.build(
                session: session,
                permissionReader: { pane in
                    pane == .screenRecording ? .notGranted : .allowed
                }
            )

            let permissionItem = try #require(spec.checklist.first(where: { $0.id == "permission" }))
            #expect(permissionItem.status == .blocked)
            #expect(permissionItem.action == .setupPermissions)
            #expect(spec.primaryAction == .setupPermissions)
            #expect(spec.requiresRecovery)
        }
    }

    @Test func missingGeminiKeyRoutesPrimaryActionAndPresetsToAPIKeySettings() throws {
        try withSession { session in
            session.hasGeminiAPIKey = true
            session.useGeminiMode(.geminiTranscribeLive1)
            session.hasGeminiAPIKey = false

            let spec = WorkspaceReadinessSurfaceBuilder.build(
                session: session,
                permissionReader: { _ in .allowed }
            )

            let engineItem = try #require(spec.checklist.first(where: { $0.id == "engine" }))
            #expect(engineItem.status == .blocked)
            #expect(engineItem.action == .openAPIKeySettings(.gemini))
            #expect(spec.primaryAction == .openAPIKeySettings(.gemini))
            #expect(spec.requiresRecovery)
            #expect(spec.presets.first(where: { $0.kind == .geminiTranscribeLive })?.isActive == true)
            #expect(spec.presets.first(where: { $0.kind == .geminiTranscribeLive })?.isReady == false)
        }
    }

    @Test func readyGeminiKeyAllowsOneClickPresetSelectionAndLocksDuringCapture() throws {
        try withSession { session in
            session.hasGeminiAPIKey = true
            session.useGeminiMode(.geminiTranscribeLive1)

            let idleSpec = WorkspaceReadinessSurfaceBuilder.build(
                session: session,
                permissionReader: { _ in .allowed }
            )
            #expect(idleSpec.primaryAction == .startCapture)
            #expect(idleSpec.presets.first(where: { $0.kind == .geminiLiveTranslate })?.action == .selectPreset(.geminiLiveTranslate))
            #expect(idleSpec.presets.first(where: { $0.kind == .geminiTranscribeLive })?.isActive == true)
            #expect(idleSpec.presets.map(\.isEnabled) == [true, true, true, true])

            session.isStarting = true
            let startingSpec = WorkspaceReadinessSurfaceBuilder.build(
                session: session,
                permissionReader: { _ in .allowed }
            )
            #expect(!startingSpec.isPrimaryActionEnabled)
            #expect(startingSpec.presets.map(\.isEnabled) == [false, false, false, false])
        }
    }
}
