import Foundation

enum CohereTranslationPreview {
    // 연속 두 번의 인식 결과에서 일치하는 부분만 사용한다. 단어 중간에서 잘린 영문은 제외한다.
    static func stablePrefix(previous: String, current: String, language: LanguageOption) -> String? {
        let unspaced = language.id.hasPrefix("ja-") || language.id.hasPrefix("zh-")
        var prefix = previous.commonPrefix(with: current, options: .literal)
        if !unspaced, !matches(prefix, in: current, language: language) || !matches(prefix, in: previous, language: language) {
            guard let boundary = prefix.lastIndex(where: { $0.isWhitespace || $0.isPunctuation }) else { return nil }
            prefix = String(prefix[...boundary])
        }
        prefix = prefix.trimmingCharacters(in: .whitespacesAndNewlines)
        guard prefix.filter({ $0.isLetter || $0.isNumber }).count >= (unspaced ? 4 : 6) else { return nil }
        return prefix
    }

    static func matches(_ prefix: String, in source: String, language: LanguageOption) -> Bool {
        guard !prefix.isEmpty, source.hasPrefix(prefix) else { return false }
        if language.id.hasPrefix("ja-") || language.id.hasPrefix("zh-")
            || prefix.last?.isWhitespace == true || prefix.last?.isPunctuation == true { return true }
        guard let next = source.dropFirst(prefix.count).first else { return true }
        return next.isWhitespace || next.isPunctuation
    }
}
