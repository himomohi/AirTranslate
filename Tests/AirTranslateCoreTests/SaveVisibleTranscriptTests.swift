import Foundation
import Testing
@testable import AirTranslate

@Suite(.serialized)
@MainActor
struct SaveVisibleTranscriptTests {
    @Test func savesOriginalAndTranslationFiles() throws {
        let name = "SaveVisibleTranscriptTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        #expect(!session.canSaveVisibleTranscript)

        session.lines = [
            CaptionLine(sourceText: "Sell your house.", translatedText: "Bán nhà đi.", createdAt: Date(), isFinal: true),
            CaptionLine(sourceText: "Fine, okay.", translatedText: "", createdAt: Date(), isFinal: true),
        ]
        #expect(session.canSaveVisibleTranscript)
        #expect(session.saveVisibleTranscript())

        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let texts = try files.map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(texts.contains { $0.contains("Sell your house.") && $0.contains("Fine, okay.") })
        #expect(texts.contains { $0.contains("Bán nhà đi.") })
    }

    @Test func clearEmptiesTheCaptionsAndKeepsSavedFiles() throws {
        let name = "SaveVisibleTranscriptTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        #expect(!session.canClearVisibleTranscript)
        session.lines = [
            CaptionLine(sourceText: "Sell your house.", translatedText: "Bán nhà đi.", createdAt: Date(), isFinal: true),
        ]
        #expect(session.saveVisibleTranscript())
        #expect(session.canClearVisibleTranscript)

        session.clearVisibleTranscript()

        #expect(session.lines.isEmpty)
        #expect(!session.canSaveVisibleTranscript)
        #expect(try !FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    @Test func excludesCancelledPlaceholderFromNonGeminiTranslationFile() throws {
        let name = "SaveVisibleTranscriptTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        session.lines = [
            CaptionLine(
                sourceText: "First sentence.",
                translatedText: AppText.translationCancelled,
                createdAt: Date(),
                isFinal: true
            ),
        ]
        #expect(session.saveVisibleTranscript())
        let cancelledOnlyFiles = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        #expect(cancelledOnlyFiles.count == 1)
        let cancelledOnlyText = try String(contentsOf: cancelledOnlyFiles[0], encoding: .utf8)
        #expect(cancelledOnlyText.contains("First sentence."))
        #expect(!cancelledOnlyText.contains(AppText.translationCancelled))

        try FileManager.default.removeItem(at: directory)
        session.lines.append(
            CaptionLine(
                sourceText: "Second sentence.",
                translatedText: "Câu thứ hai.",
                createdAt: Date(),
                isFinal: true
            )
        )
        #expect(session.saveVisibleTranscript())
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        #expect(files.count == 2)
        let texts = try files.map { try String(contentsOf: $0, encoding: .utf8) }
        #expect(texts.contains { $0.contains("Câu thứ hai.") && !$0.contains(AppText.translationCancelled) })
    }

    @Test func rollsBackWrittenFilesWhenSecondFileWriteFails() throws {
        let name = "SaveVisibleTranscriptTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let originalFileName = "2026-12-23_12-00_test_original.txt"
        let translationFileName = "2026-12-23_12-00_test_translation.txt"
        let blockingDirectoryURL = directory.appendingPathComponent(translationFileName)
        try FileManager.default.createDirectory(at: blockingDirectoryURL, withIntermediateDirectories: true)

        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults,
            transcriptsDirectoryURL: directory
        )
        let didWrite = session.writeTranscriptFiles([
            (fileName: originalFileName, text: "Original text"),
            (fileName: translationFileName, text: "Translated text"),
        ])

        #expect(!didWrite)
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent(originalFileName).path))
        let remaining = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        #expect(remaining.filter { $0.pathExtension == "txt" && $0.lastPathComponent != translationFileName }.isEmpty)
    }
}
