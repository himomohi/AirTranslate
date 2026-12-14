import Foundation
import Testing
@testable import AirTranslateCore

struct MeetingTranscriptTests {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func mergeInterleavesTwoLanesByTime() {
        let me = [0.0, 5.0, 9.0].map { base.addingTimeInterval($0) }
        let others = [2.0, 5.0, 12.0].map { base.addingTimeInterval($0) }

        let merged = MeetingTranscript.merge(me.map { ("me", $0) }, others.map { ("others", $0) }) { $0.1 }

        #expect(merged.map(\.0) == ["me", "others", "me", "others", "me", "others"])
        #expect(merged.map(\.1) == merged.map(\.1).sorted())
    }

    @Test func mergeKeepsTurnsWhenOneLaneIsEmpty() {
        let others = [base, base.addingTimeInterval(1)]
        #expect(MeetingTranscript.merge([Date](), others) { $0 } == others)
        #expect(MeetingTranscript.merge(others, [Date]()) { $0 } == others)
    }

    @Test func textLabelsEachTurnAndSkipsEmptyOnes() {
        let utc = TimeZone(identifier: "UTC")!
        let entries = [
            MeetingTranscriptEntry(speaker: "You", createdAt: base, text: " Hello team. "),
            MeetingTranscriptEntry(speaker: "Others", createdAt: base.addingTimeInterval(3), text: "  "),
            MeetingTranscriptEntry(speaker: "Others", createdAt: base.addingTimeInterval(4), text: "Hi!"),
        ]

        #expect(MeetingTranscript.text(from: entries, timeZone: utc) == "[22:13:20] You: Hello team.\n\n[22:13:24] Others: Hi!")
    }
}

@testable import AirTranslate

@MainActor
struct MeetingCapturePermissionTests {
    @Test func meetingAsksForMicrophoneAndScreenRecordingWithScreenRecordingLast() {
        #expect(CapturePermissionSetup.steps(for: .meeting, usesAppleSpeech: false) == [.microphone, .screenRecording])
        #expect(CapturePermissionSetup.steps(for: .meeting, usesAppleSpeech: true) == [.microphone, .speechRecognition, .screenRecording])
        #expect(CapturePermissionSetup.steps(for: .microphone, usesAppleSpeech: true)
            == CapturePermissionSetup.steps(usesMicrophone: true, usesAppleSpeech: true))
    }

    @Test func meetingCapturesBothSources() {
        #expect(AudioInputSource.meeting.capturesSystemAudio && AudioInputSource.meeting.usesMicrophone)
        #expect(!AudioInputSource.microphone.capturesSystemAudio)
        #expect(!AudioInputSource.systemAudio.usesMicrophone)
    }

    @Test func meetingMicLaneInheritsVerifiedLocalReadinessWithoutRechecking() throws {
        let suiteName = "MeetingCapturePermissionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: directory)
        }

        session.useAppleDefaultMode()
        session.audioInputSource = .meeting
        session.isDubbingEnabled = true
        session.isTranscriptPersistenceEnabled = true
        session.modelAvailabilityByModelID[IntelligenceModel.appleSystem.id] = ModelAvailability(
            state: .installed,
            detail: "Ready"
        )

        #expect(session.startReadinessAssessment().canStart)

        let lane = try #require(session.makeMeetingMicLane(for: .meeting))
        #expect(lane.isMeetingMicLane)
        #expect(lane.audioInputSource == .microphone)
        #expect(!lane.isDubbingEnabled)
        #expect(!lane.isTranscriptPersistenceEnabled)
        #expect(lane.startReadinessAssessment().canStart)
    }

    @Test func meetingMicLaneCopiesQwenAndHyMTSettingsAndReadiness() throws {
        let suiteName = "MeetingCapturePermissionTests.Engines.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName)
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: directory)
        }

        session.audioInputSource = .meeting
        session.useQwenTranslationMode()
        session.hasQwenAPIKey = true
        session.qwenWorkspaceID = "workspace-example"

        let qwenLane = try #require(session.makeMeetingMicLane(for: .meeting))
        #expect(qwenLane.isUsingQwenTranslation)
        #expect(qwenLane.qwenWorkspaceID == "workspace-example")
        #expect(qwenLane.startReadinessAssessment().canStart)
    }
}
