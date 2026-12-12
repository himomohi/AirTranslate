import Darwin
import Foundation

enum TranscriptSearch {
    struct Results: Equatable, Sendable {
        var excerpts: [String: String] = [:]
        var failedFiles = 0
    }

    struct Match: Equatable {
        let field: Int
        let range: NSRange
    }

    // NSTextView와 같은 UTF-16 범위를 사용해 이모지 앞뒤와 원문·번역 간 이동을 일치시킨다.
    static func nextMatch(in fields: [String], query: String, after previous: Match?) -> Match? {
        guard !fields.isEmpty, !query.isEmpty else { return nil }
        let start = previous.flatMap { fields.indices.contains($0.field) ? $0 : nil }
        for step in 0...fields.count {
            let field = ((start?.field ?? 0) + step) % fields.count
            let text = fields[field] as NSString
            let offset = step == 0 ? min(start.map { NSMaxRange($0.range) } ?? 0, text.length) : 0
            let range = text.range(of: query, options: .caseInsensitive,
                                   range: NSRange(location: offset, length: text.length - offset), locale: .current)
            if range.location != NSNotFound { return Match(field: field, range: range) }
        }
        return nil
    }

    // 검색 시 한 번에 한 파일만 읽고, 화면에는 일치한 행의 짧은 발췌만 남긴다.
    @concurrent
    static func scan(_ transcripts: [SavedTranscript], in directory: URL, query: String) async throws -> Results {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return Results() }
        var results = Results()
        for item in transcripts {
            for name in [item.sourceFileName, item.translationFileName].compactMap({ $0 }) {
                try Task.checkCancellation()
                do {
                    let text = try read(name, in: directory)
                    if let range = text.range(of: query, options: .caseInsensitive, locale: .current) {
                        let start = text.index(range.lowerBound, offsetBy: -20, limitedBy: text.startIndex) ?? text.startIndex
                        let excerpt = text[start...].prefix(100).replacingOccurrences(of: "\n", with: " ")
                        results.excerpts[item.id] = (start == text.startIndex ? "" : "…") + excerpt
                        break
                    }
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    results.failedFiles += 1
                }
            }
        }
        try Task.checkCancellation()
        return results
    }

    private static func read(_ name: String, in directory: URL) throws -> String {
        guard !name.contains("/"), name.hasSuffix(".txt") else { throw CocoaError(.fileReadInvalidFileName) }
        // 목록을 읽은 뒤 파일이 심볼릭 링크나 파이프로 교체된 경우에도 따라가지 않는다.
        let file = directory.appendingPathComponent(name)
        let fd = file.withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK) } ?? -1
        }
        guard fd >= 0 else { throw CocoaError(.fileReadUnknown) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { throw CocoaError(.fileReadUnknown) }
        var data = Data()
        while let chunk = try handle.read(upToCount: 65_536), !chunk.isEmpty {
            try Task.checkCancellation()
            data.append(chunk)
        }
        guard let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        return text
    }
}
