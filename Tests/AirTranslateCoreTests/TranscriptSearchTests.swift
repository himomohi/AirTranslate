import Foundation
import Testing
@testable import AirTranslate

struct TranscriptSearchTests {
    @Test func nextMatchWrapsThroughOriginalAndTranslationUsingTextViewRanges() throws {
        let fields = ["🌿 code CODE", "한글 Code"]
        let first = try #require(TranscriptSearch.nextMatch(in: fields, query: "code", after: nil))
        #expect(first == .init(field: 0, range: NSRange(location: 3, length: 4)))
        let second = try #require(TranscriptSearch.nextMatch(in: fields, query: "code", after: first))
        #expect(second == .init(field: 0, range: NSRange(location: 8, length: 4)))
        let third = try #require(TranscriptSearch.nextMatch(in: fields, query: "code", after: second))
        #expect(third == .init(field: 1, range: NSRange(location: 3, length: 4)))
        #expect(TranscriptSearch.nextMatch(in: fields, query: "code", after: third) == first)
        #expect(TranscriptSearch.nextMatch(in: ["new"], query: "code", after: third) == nil)
    }

    @Test func findsBothFilesBeyondThePreviewAndSkipsReplacedLinks() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source.txt")
        let translation = root.appendingPathComponent("translation.txt")
        // 첫 64 KiB 경계가 영어 검색어와 한글의 UTF-8 바이트 사이에 걸리도록 한다.
        let text = String(repeating: "한글 🌿 ", count: 5_461)
        #expect(text.utf8.count == 65_532)
        try (text + "Apple Speech").write(to: source, atomically: true, encoding: .utf8)
        try (text + "번역이 보입니다").write(to: translation, atomically: true, encoding: .utf8)
        let item = SavedTranscript(id: "pair", sourceFileName: "source.txt", translationFileName: "translation.txt",
                                   sourceText: "title", translatedText: "preview", updatedAt: Date())
        let original = try await TranscriptSearch.scan([item], in: root, query: " apple speech ")
        #expect(original.excerpts[item.id]?.contains("Apple Speech") == true)
        let translated = try await TranscriptSearch.scan([item], in: root, query: "번역이")
        #expect(translated.excerpts[item.id]?.contains("번역이 보입니다") == true)
        try FileManager.default.removeItem(at: translation)
        try FileManager.default.createSymbolicLink(at: translation, withDestinationURL: source)
        let result = try await TranscriptSearch.scan([item], in: root, query: "absent")
        #expect(result.excerpts.isEmpty)
        #expect(result.failedFiles == 1)
        let empty = try await TranscriptSearch.scan([item], in: root, query: "  ")
        #expect(empty == .init())
    }
}
