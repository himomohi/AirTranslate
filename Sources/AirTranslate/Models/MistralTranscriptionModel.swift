import Foundation

enum MistralTranscriptionModel: String, CaseIterable, Identifiable, Sendable {
    case off
    case voxtralMiniRealtime31 = "voxtral-mini-transcribe-realtime-3-1"

    static let selectableCases: [Self] = [.voxtralMiniRealtime31]
    static let supportedLanguageCount = 46
    static let pricePerMinuteUSD = 0.008
    static let defaultTargetStreamingDelayMs = 480
    // Mistral Realtime accepts trained multiples of 80 ms from 80 to 1200 ms, or 2400 ms.
    static let supportedStreamingDelaysMs: Set<Int> = Set(stride(from: 80, through: 1_200, by: 80)).union([2_400])
    static let supportedSampleRates: Set<Int> = [16_000, 24_000]

    var id: String { rawValue }
    var isEnabled: Bool { self != .off }
    var isPublicPreview: Bool { self == .voxtralMiniRealtime31 }

    var title: String {
        switch self {
        case .off:
            AppText.localized(
                english: "Off",
                korean: "끔",
                japanese: "オフ",
                chineseSimplified: "关闭"
            )
        case .voxtralMiniRealtime31:
            "Voxtral Mini Transcribe Realtime 3.1 · Preview"
        }
    }

    var billingSummary: String {
        switch self {
        case .off:
            ""
        case .voxtralMiniRealtime31:
            MistralCopy.billingSummary
        }
    }

    static func languageCode(for language: LanguageOption) -> String? {
        let primary = language.id
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .split(separator: "-")
            .first
            .map(String.init) ?? ""
        return isValidLanguageCode(primary) ? primary : nil
    }

    static func isValidLanguageCode(_ code: String) -> Bool {
        code.count == 2 && code.utf8.allSatisfy { $0 >= 0x61 && $0 <= 0x7A }
    }
}
