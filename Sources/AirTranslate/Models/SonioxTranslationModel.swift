import Foundation

enum SonioxTranslationModel: String, CaseIterable, Identifiable, Sendable {
    case off
    case sttRTV6 = "stt-rt-v6"

    static let selectableCases: [Self] = [.sttRTV6]

    // Verified from https://docs.soniox.com/stt/concepts/supported-languages (60+ languages).
    static let supportedLanguageCodes: Set<String> = [
        "af", "sq", "ar", "az", "eu", "be", "bn", "bs", "bg", "ca",
        "zh", "hr", "cs", "da", "nl", "en", "et", "fi", "fr", "gl",
        "de", "el", "gu", "he", "hi", "hu", "is", "id", "it", "ja",
        "kn", "kk", "ko", "lv", "lt", "mk", "ms", "ml", "mr", "no",
        "fa", "pl", "pt", "pa", "ro", "ru", "sr", "sk", "sl", "es",
        "su", "sw", "sv", "tl", "ta", "te", "th", "tr", "uk", "ur",
        "uz", "vi", "cy",
    ]

    var id: String { rawValue }
    var isEnabled: Bool { self != .off }

    var title: String {
        switch self {
        case .off:
            AppText.localized(
                english: "Off",
                korean: "끔",
                japanese: "オフ",
                chineseSimplified: "关闭"
            )
        case .sttRTV6:
            "Soniox STT RT v6"
        }
    }

    static func languageCode(for language: LanguageOption) -> String? {
        normalizedLanguageCode(language.id)
    }

    static func normalizedLanguageCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let primary = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .split(separator: "-")
            .first
            .map(String.init) ?? ""
        let mapped = primary == "fil" ? "tl" : primary
        return supportedLanguageCodes.contains(mapped) ? mapped : nil
    }
}
