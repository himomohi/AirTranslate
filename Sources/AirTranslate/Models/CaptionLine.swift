import Foundation
import AirTranslateCore

struct CaptionLine: Identifiable, Equatable {
    private static let maxDisplayCharacters = 4_000

    let id: UUID
    let sourceText: String
    let sourceDisplayText: String
    let translatedText: String
    let translatedDisplayText: String
    let translatedSourceText: String
    let createdAt: Date
    let isFinal: Bool
    let isTranslationPreview: Bool
    let revision: Int
    let speakerLabel: String?
    /// Set only on the merged lines of a meeting transcript.
    private(set) var meetingRole: MeetingSpeakerRole?

    init(
        id: UUID = UUID(),
        sourceText: String,
        translatedText: String,
        translatedSourceText: String = "",
        createdAt: Date,
        isFinal: Bool,
        isTranslationPreview: Bool = false,
        revision: Int = 0,
        speakerLabel: String? = nil,
        usesLongSessionDisplay: Bool = false,
        reusingDisplayFrom previous: CaptionLine? = nil
    ) {
        self.id = id
        self.sourceText = sourceText
        self.sourceDisplayText = Self.displayText(
            for: sourceText, usesLongSessionDisplay: usesLongSessionDisplay,
            previous: previous.map { ($0.sourceText, $0.sourceDisplayText) }
        )
        self.translatedText = translatedText
        self.translatedDisplayText = Self.displayText(
            for: translatedText, usesLongSessionDisplay: usesLongSessionDisplay,
            previous: previous.map { ($0.translatedText, $0.translatedDisplayText) }
        )
        self.translatedSourceText = translatedSourceText
        self.createdAt = createdAt
        self.isFinal = isFinal
        self.isTranslationPreview = isTranslationPreview
        self.revision = revision
        self.speakerLabel = speakerLabel
    }

    func replayText(isRunning: Bool) -> String? {
        guard isFinal || !isRunning, !isTranslationPreview else { return nil }
        let text = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text != AppText.translating, text != AppText.translationCancelled,
              text != NariCopy.translationLanguageUnavailable, text != GrokCopy.translationLanguageUnavailable,
              text != CohereCopy.translationLanguageUnavailable else { return nil }
        return text
    }

    func labeled(_ role: MeetingSpeakerRole) -> CaptionLine {
        var line = self
        line.meetingRole = role
        return line
    }

    private static func displayText(
        for text: String, usesLongSessionDisplay: Bool, previous: (text: String, display: String)?
    ) -> String {
        guard usesLongSessionDisplay
            || text.utf8.count > Self.maxDisplayCharacters
        else {
            return text
        }

        // 원문과 번역은 별도로 도착한다. 같은 UTF-8 버퍼를 그대로 보유한 쪽만 재사용한다.
        if let previous, text.utf8.count > Self.maxDisplayCharacters,
           sharesUTF8Storage(text, previous.text) {
            return previous.display
        }
        return TranscriptTextProcessor.displayTail(
            from: text,
            maxCharacters: Self.maxDisplayCharacters
        )
    }

    // 두 버퍼가 모두 유효한 범위 안에서만 주소를 확인하고 긴 문자열 전체를 비교하지 않는다.
    private static func sharesUTF8Storage(_ text: String, _ previous: String) -> Bool {
        guard text.utf8.count == previous.utf8.count else { return false }
        return text.utf8.withContiguousStorageIfAvailable { current in
            previous.utf8.withContiguousStorageIfAvailable { prior in
                current.baseAddress == prior.baseAddress
            } ?? false
        } ?? false
    }
}
