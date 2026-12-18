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

    @Test(arguments: [true, false])
    func suspendedMicrophoneStartValidatesOnlyWithoutPause(pause: Bool) async throws {
        let suite = "MeetingPause.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        session.useAppleDefaultMode()
        let lane = try #require(session.makeMeetingMicLane(for: .meeting))
        session.attachMeetingLaneForTesting(lane)
        _ = session.activateLiveCallbackPipelineForTesting()
        let (results, continuation) = AsyncStream<TranslationSessionStore.SuspendedStartValidation>.makeStream()
        let generation = try #require(lane.beginPermissionSuspendedStartForTesting { result in
            continuation.yield(result)
            continuation.finish()
        })
        defer {
            lane.resumePermissionSuspendedStartForTesting(generation: generation)
            session.stop()
        }
        for _ in 0..<200 where !lane.isPermissionSuspendedStartForTesting(generation: generation) {
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(lane.isPermissionSuspendedStartForTesting(generation: generation))
        if pause { session.pause() }
        #expect(session.isPaused == pause)
        lane.resumePermissionSuspendedStartForTesting(generation: generation)
        var iterator = results.makeAsyncIterator()
        let outcome = await iterator.next()
        #expect(outcome == (pause ? .cancelled : .valid))
    }

    @Test func stoppedMeetingRetainsShortGeminiTurnsFromBothSpeakers() throws {
        let suite = "MeetingGemini.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        session.useGeminiTranslationMode()
        session.isTranscriptPersistenceEnabled = false
        let lane = try #require(session.makeMeetingMicLane(for: .meeting))
        session.attachMeetingLaneForTesting(lane)
        _ = session.activateLiveCallbackPipelineForTesting()
        _ = lane.activateLiveCallbackPipelineForTesting()
        session.deliverGeminiTurnForTesting(source: "One", translation: "Một")
        lane.deliverGeminiTurnForTesting(source: "Two", translation: "Hai")
        session.stop()
        let meeting = try #require(session.meetingTranscriptTexts())
        #expect(meeting.translated.contains("Một"))
        #expect(meeting.translated.contains("Hai"))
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

        session.attachMeetingLaneForTesting(qwenLane)
        session.isTranscriptPersistenceEnabled = true
        session.savedTranscriptContentMode = .originalAndTranslation
        let parent = session.activateLiveCallbackPipelineForTesting()
        let mic = qwenLane.activateLiveCallbackPipelineForTesting()
        for (store, generation, word) in [(session, parent.generation, "one"), (qwenLane, mic.generation, "two")] {
            store.deliverQwenTextForTesting(word, isFinal: true, isTranslation: false, generation: generation)
            store.deliverQwenTextForTesting("translated " + word, isFinal: true, isTranslation: true, generation: generation)
            store.deliverQwenTextForTesting("temporary", isFinal: false, isTranslation: false, generation: generation)
        }
        #expect(session.displayLines.allSatisfy { $0.sourceText.contains("temporary") })
        #expect(session.checkpointQwenTranscriptForTesting())
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let original = try #require(files.first { $0.lastPathComponent.contains("original") })
        let text = try String(contentsOf: original, encoding: .utf8)
        #expect(text.contains("one") && text.contains("two") && !text.contains("temporary"))
        qwenLane.finishQwenPipelineForTesting()
        session.finishQwenPipelineForTesting()
        let saved = try #require(session.meetingTranscriptTexts())
        #expect(!saved.source.contains("temporary"))
        #expect(saved.translated.contains("translated two"))
    }
}
