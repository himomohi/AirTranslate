import Foundation

/// One spoken turn of a meeting transcript.
public struct MeetingTranscriptEntry: Equatable, Sendable {
    public let speaker: String
    public let createdAt: Date
    public let text: String

    public init(speaker: String, createdAt: Date, text: String) {
        self.speaker = speaker
        self.createdAt = createdAt
        self.text = text
    }
}

/// Builds a meeting transcript from the turns of two speakers' lanes (microphone and Mac audio).
public enum MeetingTranscript {
    /// Interleaves two lanes, each already in time order, into one time-ordered list.
    /// On equal times the turn from `first` comes first.
    public static func merge<Turn>(_ first: [Turn], _ second: [Turn], date: (Turn) -> Date) -> [Turn] {
        var merged: [Turn] = []
        merged.reserveCapacity(first.count + second.count)
        var i = first.startIndex
        var j = second.startIndex
        while i < first.endIndex, j < second.endIndex {
            if date(second[j]) < date(first[i]) {
                merged.append(second[j])
                j += 1
            } else {
                merged.append(first[i])
                i += 1
            }
        }
        merged.append(contentsOf: first[i...])
        merged.append(contentsOf: second[j...])
        return merged
    }

    /// "[HH:mm:ss] Speaker: text" per turn, with a blank line between turns. Empty turns are left out.
    public static func text(from entries: [MeetingTranscriptEntry], timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm:ss"
        return entries.compactMap { entry in
            let text = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return "[\(formatter.string(from: entry.createdAt))] \(entry.speaker): \(text)"
        }
        .joined(separator: "\n\n")
    }
}
