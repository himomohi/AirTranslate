import Foundation

struct HyMTTranslationOptions: Equatable, Sendable {
    private static let acronymRegex = try! NSRegularExpression(pattern: "[A-Z]{2,}")
    private static let wordRegex = try! NSRegularExpression(pattern: "[A-Za-z][A-Za-z0-9]*")

    var terminology: [String] = []
    var context: String = ""

    var normalizedTerminology: [String] { Self.parseTerminology(terminology.joined(separator: "\n")) }
    var boundedContext: String { String(context.suffix(800)).trimmingCharacters(in: .whitespacesAndNewlines) }

    // 사전과 문맥이 다른 요청은 같은 문장의 캐시도 공유하지 않는다.
    var cacheID: String {
        (normalizedTerminology + [boundedContext]).map { "\($0.utf8.count):\($0)" }.joined()
    }

    static func parseTerminology(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: \.isNewline).compactMap { raw in
            let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, term.count <= 80,
                  !term.contains("<｜"), !term.contains("<|"), !term.contains("|>"),
                  seen.insert(term.lowercased()).inserted else { return nil }
            return term
        }.prefix(32).map { $0 }
    }

    /// 사용자가 지정한 약어 포함 용어만 대상으로 한다. 화면의 인식 원문은 변경하지 않는다.
    func preparedSource(_ source: String) -> String {
        let terms = normalizedTerminology.filter { term in
            let range = NSRange(location: 0, length: (term as NSString).length)
            return Self.acronymRegex.firstMatch(in: term, range: range) != nil
        }
        let grouped = Dictionary(grouping: terms, by: Self.soundKey)
        let unambiguous = grouped.compactMapValues { values in values.count == 1 ? values.first : nil }
        guard !unambiguous.isEmpty else { return source }
        let text = source as NSString
        let words = Self.wordRegex.matches(in: source, range: NSRange(location: 0, length: text.length))
        var replacements: [(NSRange, String)] = []
        var index = 0
        while index < words.count {
            var found: (NSRange, String, Int)?
            // 한 단어로 일치하면 뒤의 I 같은 독립 단어를 더 소비하지 않는다.
            for count in 1...min(5, words.count - index) {
                let range = NSRange(location: words[index].range.location,
                    length: NSMaxRange(words[index + count - 1].range) - words[index].range.location)
                let candidate = text.substring(with: range)
                // 문장 부호를 넘어 서로 다른 문장이나 단어를 합치지 않는다.
                let separators = candidate.filter { !$0.isLetter && !$0.isNumber }
                guard separators.allSatisfy({ $0.isWhitespace || $0 == "-" }),
                      let canonical = unambiguous[Self.soundKey(candidate)],
                      candidate.filter(\.isNumber) == canonical.filter(\.isNumber),
                      count <= canonical.split(whereSeparator: \.isWhitespace).count,
                      Self.soundKey(canonical).count >= 5 else { continue }
                found = (range, canonical, count)
                break
            }
            if let (range, canonical, count) = found {
                if text.substring(with: range) != canonical { replacements.append((range, canonical)) }
                index += count
            } else { index += 1 }
        }
        let result = NSMutableString(string: source)
        for (range, canonical) in replacements.reversed() { result.replaceCharacters(in: range, with: canonical) }
        return result as String
    }

    private static func soundKey(_ text: String) -> String {
        let letters = Array(text.uppercased().unicodeScalars.filter { (65...90).contains($0.value) }.map(Character.init))
        var result = ""
        var previous: Character?
        var index = 0
        while index < letters.count {
            let letter = letters[index]
            let next = index + 1 < letters.count ? letters[index + 1] : " "
            let code: Character?
            switch letter {
            case "A", "E", "I", "O", "U", "Y": code = index == 0 ? letter : nil
            case "B", "P": code = "P"
            case "D", "T": code = "T"
            case "V", "F": code = "F"
            case "Z", "S": code = "S"
            case "C":
                if next == "H" { code = "X"; index += 1 }
                else { code = ["E", "I", "Y"].contains(next) ? "S" : "K" }
            case "G", "Q", "K": code = "K"
            case "H", "W": code = nil
            default: code = letter
            }
            if let code, code != previous { result.append(code); previous = code }
            index += 1
        }
        return result
    }
}

enum HyMTDecodingPolicy: Sendable, CaseIterable, Equatable {
    case stable
    case recommended
}

enum HyMTPromptFormat: String, Sendable, Equatable {
    case hySentence
    case startOfTextExtra0

    var openingTokens: String {
        switch self {
        case .hySentence:
            "<｜hy_begin▁of▁sentence｜><｜hy_User｜>"
        case .startOfTextExtra0:
            "<|startoftext|>"
        }
    }

    var closingTokens: String {
        switch self {
        case .hySentence:
            "<｜hy_Assistant｜>"
        case .startOfTextExtra0:
            "<|extra_0|>"
        }
    }

    func format(content: String) -> String {
        openingTokens + content + closingTokens
    }

    func tokenizedSegments(for content: String) -> [(text: String, parseSpecial: Bool)] {
        [
            (openingTokens, true),
            (content, false),
            (closingTokens, true)
        ]
    }
}

enum HyMTLocalModel: String, CaseIterable, Identifiable, Sendable {
    case hyMT2_1_8B = "hy-mt2-1.8b"
    case hyMT3_1_8B = "hy-mt3-1.8b"
    case hyMT3_7B = "hy-mt3-7b"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .hyMT2_1_8B: "Hy-MT2 1.8B"
        case .hyMT3_1_8B: "Hy-MT3 1.8B"
        case .hyMT3_7B: "Hy-MT3 7B"
        }
    }

    var displayModelLabel: String {
        "\(shortTitle) · Q4_K_M"
    }

    var downloadSizeLabel: String {
        switch self {
        case .hyMT2_1_8B: "1.13 GB"
        case .hyMT3_1_8B: "1.35 GB"
        case .hyMT3_7B: "5.15 GB"
        }
    }

    var minimumFreeDiskLabel: String {
        switch self {
        case .hyMT2_1_8B: "2.5 GB"
        case .hyMT3_1_8B: "2.8 GB"
        case .hyMT3_7B: "7.0 GB"
        }
    }

    var title: String {
        switch self {
        case .hyMT2_1_8B:
            AppText.localized(
                english: "Hy-MT2 1.8B · Q4_K_M (1.13 GB)",
                korean: "Hy-MT2 1.8B · Q4_K_M (1.13GB)",
                japanese: "Hy-MT2 1.8B · Q4_K_M（1.13 GB）",
                chineseSimplified: "Hy-MT2 1.8B · Q4_K_M（1.13 GB）"
            )
        case .hyMT3_1_8B:
            AppText.localized(
                english: "Hy-MT3 1.8B · Q4_K_M (1.35 GB)",
                korean: "Hy-MT3 1.8B · Q4_K_M (1.35GB)",
                japanese: "Hy-MT3 1.8B · Q4_K_M（1.35 GB）",
                chineseSimplified: "Hy-MT3 1.8B · Q4_K_M（1.35 GB）"
            )
        case .hyMT3_7B:
            AppText.localized(
                english: "Hy-MT3 7B · Q4_K_M (5.15 GB)",
                korean: "Hy-MT3 7B · Q4_K_M (5.15GB)",
                japanese: "Hy-MT3 7B · Q4_K_M（5.15 GB）",
                chineseSimplified: "Hy-MT3 7B · Q4_K_M（5.15 GB）"
            )
        }
    }

    var note: String {
        switch self {
        case .hyMT2_1_8B:
            AppText.localized(
                english: "Default lightweight model · 38 languages · Apache-2.0 · requires 2.5 GB free space.",
                korean: "기본 경량 모델 · 38개 언어 · Apache-2.0 · 여유 공간 2.5GB 이상 필요.",
                japanese: "標準の軽量モデル · 38言語 · Apache-2.0 · 空き容量2.5 GB以上が必要。",
                chineseSimplified: "默认轻量模型 · 38 种语言 · Apache-2.0 · 需 2.5 GB 以上可用空间。"
            )
        case .hyMT3_1_8B:
            AppText.localized(
                english: "Upgraded 1.8B model · 102 languages · Apache-2.0 · requires 2.8 GB free space.",
                korean: "업그레이드 1.8B 모델 · 102개 언어 · Apache-2.0 · 여유 공간 2.8GB 이상 필요.",
                japanese: "改良版1.8Bモデル · 102言語 · Apache-2.0 · 空き容量2.8 GB以上が必要。",
                chineseSimplified: "升级版 1.8B 模型 · 102 种语言 · Apache-2.0 · 需 2.8 GB 以上可用空间。"
            )
        case .hyMT3_7B:
            AppText.localized(
                english: "Higher-accuracy 7B model · 102 languages · Apache-2.0 · requires 7.0 GB free space (16 GB+ RAM recommended).",
                korean: "고정밀 7B 모델 · 102개 언어 · Apache-2.0 · 여유 공간 7.0GB 이상 필요 (16GB+ RAM 권장).",
                japanese: "高精度7Bモデル · 102言語 · Apache-2.0 · 空き容量7.0 GB以上が必要（16 GB以上のRAM推奨）。",
                chineseSimplified: "高精度 7B 模型 · 102 种语言 · Apache-2.0 · 需 7.0 GB 以上可用空间（建议 16 GB+ 内存）。"
            )
        }
    }

    var repository: String {
        switch self {
        case .hyMT2_1_8B: "tencent/Hy-MT2-1.8B-GGUF"
        case .hyMT3_1_8B: "tencent/Hy-MT3-1.8B-GGUF"
        case .hyMT3_7B: "tencent/Hy-MT3-7B-GGUF"
        }
    }

    var revision: String {
        switch self {
        case .hyMT2_1_8B: "a0c709d9fac510f2c807aa3af52872340dc37a4a"
        case .hyMT3_1_8B: "02969629feae5b30a9c084179517a5de188f8862"
        case .hyMT3_7B: "4447cb3fa166b0a9b7219fe942a7fa979ac46423"
        }
    }

    var modelFileName: String {
        switch self {
        case .hyMT2_1_8B: "Hy-MT2-1.8B-Q4_K_M.gguf"
        case .hyMT3_1_8B: "Hy-MT3-1.8B-Q4_K_M.gguf"
        case .hyMT3_7B: "Hy-MT3-7B-Q4_K_M.gguf"
        }
    }

    var totalBytes: Int64 {
        switch self {
        case .hyMT2_1_8B: 1_133_080_448
        case .hyMT3_1_8B: 1_348_432_160
        case .hyMT3_7B: 5_145_531_232
        }
    }

    var sha256: String {
        switch self {
        case .hyMT2_1_8B: "dc5f44fcf1fa496ee7ad725982c0c8c553a4de00259b53af84c4b89fb0c06699"
        case .hyMT3_1_8B: "bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942"
        case .hyMT3_7B: "e08a5098918c6615e1a84fbe714637237bfdc832e17761bdde4bb65878eb17c9"
        }
    }

    var minimumFreeDiskBytes: Int64 {
        switch self {
        case .hyMT2_1_8B: 2_500_000_000
        case .hyMT3_1_8B: 2_800_000_000
        case .hyMT3_7B: 7_000_000_000
        }
    }

    var storageDirectoryName: String {
        switch self {
        case .hyMT2_1_8B: "HyMT2"
        case .hyMT3_1_8B: "HyMT3-1.8B"
        case .hyMT3_7B: "HyMT3-7B"
        }
    }

    var promptFormat: HyMTPromptFormat {
        switch self {
        case .hyMT2_1_8B, .hyMT3_1_8B: .hySentence
        case .hyMT3_7B: .startOfTextExtra0
        }
    }

    var supportedLanguageCount: Int {
        switch self {
        case .hyMT2_1_8B: 38
        case .hyMT3_1_8B, .hyMT3_7B: 102
        }
    }

    var manifest: EmbeddingGemmaModelFile {
        EmbeddingGemmaModelFile(
            relativePath: modelFileName,
            byteCount: totalBytes,
            sha256: sha256
        )
    }

    var modelDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AirTranslate/Models/\(storageDirectoryName)", isDirectory: true)
            .appendingPathComponent(revision, isDirectory: true)
    }

    var huggingFaceURL: URL {
        URL(string: "https://huggingface.co/\(repository)/tree/\(revision)")!
    }

    var license: String { "Apache-2.0" }
}
