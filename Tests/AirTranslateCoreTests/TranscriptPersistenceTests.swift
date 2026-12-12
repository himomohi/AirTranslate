import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
struct TranscriptPersistenceTests {
    @Test
    @MainActor
    func transcriptPersistenceIsOffByDefaultAndOptInPersists() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }

        #expect(!session.isTranscriptPersistenceEnabled)

        session.isTranscriptPersistenceEnabled = true
        let restored = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )

        #expect(restored.isTranscriptPersistenceEnabled)
    }

    @Test
    @MainActor
    func stopDoesNotCreateTranscriptFilesWhenPersistenceIsDisabled() async throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }

        await deliverTranscript("Stop must not persist this text.", to: session)
        session.stop()

        #expect(session.lines.last?.sourceText == "Stop must not persist this text.")
        #expect(transcriptFiles(in: directory).isEmpty)
    }

    @Test
    @MainActor
    func quitDoesNotCreateTranscriptFilesWhenPersistenceIsDisabled() async throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }

        await deliverTranscript("Quit must not persist this text.", to: session)
        session.prepareForTermination()

        #expect(session.lines.last?.sourceText == "Quit must not persist this text.")
        #expect(transcriptFiles(in: directory).isEmpty)
    }

    @Test
    @MainActor
    func optInPersistenceStillWritesTheSelectedTranscriptContent() async throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }

        session.isTranscriptPersistenceEnabled = true
        await deliverTranscript("Opt-in persistence writes this text.", to: session)
        session.stop()

        let savedText = transcriptFiles(in: directory)
            .compactMap { try? String(contentsOf: $0, encoding: .utf8) }
            .joined(separator: "\n")
        #expect(savedText.contains("Opt-in persistence writes this text."))
    }

    @Test
    @MainActor
    func screenshotLibraryEditsAndDeletionStayInDemoStorage() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }
        let existing = directory.appending(path: "existing.txt")
        let original = Data("Existing library entry".utf8)
        try original.write(to: existing)
        session.isRunning = false
        session.useAppleDefaultMode()
        session.targetLanguage = .korean
        let savedSettings = defaults.persistentDomain(forName: suiteName) as NSDictionary?
        let demo = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory,
            screenshotDemoEnabled: true
        )
        demo.setTranscriptLibraryPresented(true)
        #expect(demo.savedTranscripts.count == 1)
        #expect(demo.selectedSavedTranscript?.isOriginalAndTranslation == true)
        #expect(demo.sourceLanguage.id == "en-US")
        #expect(demo.targetLanguage.id == "ko-KR")
        #expect(!demo.isTranscribeOnlyMode)
        #expect(demo.lines.count > CaptionHistorySize.recent.rawValue)
        #expect(demo.lines.last?.translatedText.contains("자막") == true)
        demo.captionHistorySize = .sixty
        demo.coherePreviewTranslationEnabled = true
        demo.targetLanguage = .english
        #expect((defaults.persistentDomain(forName: suiteName) as NSDictionary?) == savedSettings)
        demo.savedDraftSourceText = "Edited demo"
        demo.saveSelectedTranscriptEdits()
        #expect(demo.selectedSavedTranscript?.sourceText == "Edited demo")
        demo.deleteAllSavedTranscripts()
        demo.setTranscriptLibraryPresented(true)
        #expect(demo.savedTranscripts.isEmpty)
        #expect(demo.transcriptLibraryError == nil)
        #expect(try Data(contentsOf: existing) == original)
    }

    @Test
    @MainActor
    func unreadableBilingualRecordPreservesTheOpenDraft() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }
        try "First".write(to: directory.appending(path: "first.txt"), atomically: true, encoding: .utf8)
        try "Original".write(to: directory.appending(path: "pair_original.txt"), atomically: true, encoding: .utf8)
        let translated = directory.appending(path: "pair_translation.txt")
        try "Translated".write(to: translated, atomically: true, encoding: .utf8)
        session.setTranscriptLibraryPresented(true)
        session.selectSavedTranscript("first.txt")
        session.savedDraftSourceText = "Unsaved edit"
        try Data([0xff, 0xff]).write(to: translated)
        session.selectSavedTranscript("pair.txt")
        #expect(session.selectedSavedTranscriptID == "first.txt")
        #expect(session.savedDraftSourceText == "Unsaved edit")
        #expect(session.transcriptLibraryError != nil)
    }

    @Test
    @MainActor
    func savingDraftPreservesLaterFileEditsUntilRecordIsReloaded() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }
        let source = directory.appending(path: "meeting_original.txt")
        let translation = directory.appending(path: "meeting_translation.txt")
        try Data("Source".utf8).write(to: source)
        try Data("0123".utf8).write(to: translation)
        session.setTranscriptLibraryPresented(true)
        session.selectSavedTranscript("meeting.txt")
        session.savedDraftSourceText = "My draft"
        try Data("4567".utf8).write(to: translation)
        session.saveSelectedTranscriptEdits()
        #expect(try Data(contentsOf: source) == Data("Source".utf8))
        #expect(try Data(contentsOf: translation) == Data("4567".utf8))
        #expect(session.savedDraftSourceText == "My draft")
        #expect(session.transcriptLibraryError != nil)
        session.selectSavedTranscript("meeting.txt")
        #expect(session.savedDraftTranslationText == "4567")
        session.savedDraftSourceText = "My draft"
        session.saveSelectedTranscriptEdits()
        #expect(try Data(contentsOf: source) == Data("My draft".utf8))
        #expect(try Data(contentsOf: translation) == Data("4567".utf8))
    }

    @Test
    @MainActor
    func failedBilingualEditRestoresOriginalBytesAndCanBeRetried() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }
        let source = directory.appending(path: "pair_original.txt")
        let translation = directory.appending(path: "pair_translation.txt")
        let originalBytes = Data("  Original\r\n".utf8)
        try originalBytes.write(to: source)
        try Data("Translated".utf8).write(to: translation)
        session.setTranscriptLibraryPresented(true)
        session.selectSavedTranscript("pair.txt")
        session.savedDraftSourceText = "New source"
        session.savedDraftTranslationText = "New translation"
        try FileManager.default.removeItem(at: translation)
        try FileManager.default.createDirectory(at: translation, withIntermediateDirectories: false)
        try Data().write(to: translation.appending(path: "keep"))
        session.saveSelectedTranscriptEdits()
        #expect(try Data(contentsOf: source) == originalBytes)
        #expect(session.savedDraftSourceText == "New source")
        #expect(session.savedDraftTranslationText == "New translation")
        #expect(session.transcriptLibraryError != nil)
        try FileManager.default.removeItem(at: translation)
        try Data("Translated".utf8).write(to: translation)
        session.saveSelectedTranscriptEdits()
        #expect(try String(contentsOf: source, encoding: .utf8) == "New source")
        #expect(try String(contentsOf: translation, encoding: .utf8) == "New translation")
    }

    @Test
    @MainActor
    func libraryDeletionPreservesDirectoriesAndLinksAndReconcilesPartialDeletion() throws {
        let (session, directory, defaults, suiteName) = try makeSession()
        defer { cleanup(directory: directory, defaults: defaults, suiteName: suiteName) }
        let manager = FileManager.default
        let original = directory.appending(path: "pair_original.txt")
        let translation = directory.appending(path: "pair_translation.txt")
        let linked = directory.appending(path: "linked.txt")
        try "source".write(to: original, atomically: true, encoding: .utf8)
        try "translated".write(to: translation, atomically: true, encoding: .utf8)
        try manager.createSymbolicLink(at: linked, withDestinationURL: translation)
        session.setTranscriptLibraryPresented(true)
        #expect(session.savedTranscripts.map(\.id) == ["pair.txt"])
        session.selectSavedTranscript("pair.txt")
        try manager.removeItem(at: translation)
        try manager.createDirectory(at: translation, withIntermediateDirectories: false)
        let nested = translation.appending(path: "keep.txt")
        try "keep".write(to: nested, atomically: true, encoding: .utf8)
        session.deleteSelectedTranscript()
        #expect(session.transcriptLibraryError != nil)
        #expect(session.selectedSavedTranscriptID == nil)
        #expect(!manager.fileExists(atPath: original.path))
        try "another".write(to: directory.appending(path: "another.txt"), atomically: true, encoding: .utf8)
        session.setTranscriptLibraryPresented(true)
        #expect(session.savedTranscripts.map(\.id) == ["another.txt"])
        session.deleteAllSavedTranscripts()
        #expect(try String(contentsOf: nested, encoding: .utf8) == "keep")
        #expect(try manager.destinationOfSymbolicLink(atPath: linked.path) == translation.path)
        #expect(!manager.fileExists(atPath: directory.appending(path: "another.txt").path))
    }

    @Test
    func cleanupSplitsUnbrokenLinesAtGraphemeAndWordBoundaries() {
        let family = "👨‍👩‍👧‍👦"
        let unbroken = String(repeating: family, count: 5_601)
        let chunks = FoundationTranscriptPolisher.chunks(from: unbroken)
        #expect(chunks.map(\.count) == [2_800, 2_800, 1])
        #expect(chunks.joined() == unbroken)

        let words = Array(repeating: "회의자료", count: 1_700)
        let wordChunks = FoundationTranscriptPolisher.chunks(from: words.joined(separator: " "))
        #expect(wordChunks.allSatisfy { $0.count <= 2_800 })
        #expect(wordChunks.flatMap { $0.split(separator: " ").map(String.init) } == words)
    }

    @MainActor
    private func makeSession() throws -> (
        TranslationSessionStore,
        URL,
        UserDefaults,
        String
    ) {
        let suiteName = "TranscriptPersistenceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AirTranslateTranscriptPersistenceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.useTranscribeOnlyMode()
        session.sourceLanguage = .english
        session.targetLanguage = .korean
        session.isRunning = true
        return (session, directory, defaults, suiteName)
    }

    @MainActor
    private func deliverTranscript(_ text: String, to session: TranslationSessionStore) async {
        let pipeline = session.activateLiveCallbackPipelineForTesting()
        session.liveSpeechTranscriber(
            pipeline.transcriber,
            didRecognize: text,
            language: .english,
            confidence: 0.9
        )

        for _ in 0..<50 {
            if session.lines.last?.sourceText == text {
                return
            }
            await Task.yield()
        }
    }

    private func transcriptFiles(in directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ))?.filter { $0.pathExtension == "txt" } ?? []
    }

    private func cleanup(directory: URL, defaults: UserDefaults, suiteName: String) {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }
}
