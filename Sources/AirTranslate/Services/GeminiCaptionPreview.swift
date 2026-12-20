import Foundation
import NaturalLanguage
import Observation

/// An ephemeral, local reading of the latest source sentence. The provider's
/// transcript remains the sole input to saving, copying, replay and dubbing.
@MainActor @Observable
final class GeminiCaptionPreview {
    private(set) var text = ""
    @ObservationIgnored private var latest = ""
    @ObservationIgnored private var transcript = ""
    @ObservationIgnored private var lastAttempt = ""
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var lastChange = ContinuousClock.now
    @ObservationIgnored private var pendingSince: ContinuousClock.Instant?
    @ObservationIgnored private var languages: (source: LanguageOption, target: LanguageOption)?
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    typealias Translate = @Sendable (String, LanguageOption, LanguageOption) async throws -> String?
    private let translate: Translate

    init(translate: Translate? = nil) {
        let service = AppleTranslationService()
        self.translate = translate ?? { text, source, target in
            try await service.installedPreview(text, source: source, target: target)
        }
    }

    func receive(_ transcript: String, languageCode: String?, source: LanguageOption, target: LanguageOption) {
        let detected = languageCode?.prefix(2).lowercased()
        guard source != target, detected == nil || detected == source.id.prefix(2).lowercased() else {
            reset()
            return
        }
        if let languages, languages.source != source || languages.target != target {
            reset()
        }
        languages = (source, target)
        let sentence = Self.latestSentence(in: transcript)
        guard sentence.rangeOfCharacter(from: .alphanumerics) != nil else {
            reset()
            return
        }
        let isRevision = sentence != latest && !transcript.hasPrefix(self.transcript)
        self.transcript = transcript
        guard sentence != latest else { return }
        if isRevision {
            revision += 1
            lastAttempt = ""
            text = ""
            expiry?.cancel()
            pendingSince = nil
        }
        latest = sentence
        lastChange = .now
        if pendingSince == nil { pendingSince = lastChange }
        guard worker == nil else { return }
        worker = Task { [weak self, translate] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard let self, let pendingSince = self.pendingSince else { return }
                let elapsed = pendingSince.duration(to: .now)
                let quiet = lastChange.duration(to: .now)
                let context = Self.contextUnits(latest, source: source)
                let growth = Self.contextUnits(latest, since: lastAttempt, source: source)
                let enoughContext = context >= (Self.usesCharacterCount(source) ? 8 : 4)
                let enoughGrowth = growth >= (Self.usesCharacterCount(source) ? 4 : 2)
                let complete = Self.isCompleteSentence(latest)
                // Short fragments and small corrections get extra context. A bounded
                // wait for substantial growth keeps previews moving during continuous speech.
                let quietPeriod: Duration = complete ? .milliseconds(250)
                    : enoughContext && enoughGrowth ? .milliseconds(500) : .milliseconds(950)
                let catchUp = quiet < quietPeriod && enoughContext && enoughGrowth && elapsed >= .milliseconds(1100)
                guard quiet >= quietPeriod || catchUp else { continue }

                var input = latest
                if catchUp, !Self.usesCharacterCount(source), !complete,
                   self.transcript.last?.isWhitespace != true, let boundary = input.lastIndex(where: \.isWhitespace) {
                    // A growing word may be incomplete until the next space arrives.
                    input = String(input[..<boundary]).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard Self.contextUnits(input, source: source) >= 4,
                          Self.contextUnits(input, since: lastAttempt, source: source) >= 2 else { continue }
                }
                self.pendingSince = input == latest ? nil : .now
                lastAttempt = input
                let requestedRevision = revision
                let translationInput = String(input.suffix(280))
                let result = try? await translate(translationInput, source, target)
                guard !Task.isCancelled else { return }
                let canPublish = requestedRevision == revision && (latest == input || (
                    catchUp && Self.isWordBoundaryPrefix(input, of: latest, source: source)
                ))
                if let result = result?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !result.isEmpty, result != translationInput, canPublish {
                    if text != result { text = result }
                    expiry?.cancel()
                    expiry = Task { [weak self] in
                        do { try await Task.sleep(for: .seconds(4)) } catch { return }
                        self?.text = ""
                    }
                }
                if self.pendingSince == nil {
                    worker = nil
                    return
                }
            }
        }
    }

    func reset() {
        worker?.cancel()
        expiry?.cancel()
        worker = nil
        expiry = nil
        latest = ""
        transcript = ""
        lastAttempt = ""
        pendingSince = nil
        languages = nil
        text = ""
    }

    private static func usesCharacterCount(_ source: LanguageOption) -> Bool {
        ["zh", "ja", "ko"].contains(String(source.id.prefix(2)))
    }

    private static func contextUnits(_ text: String, since previous: String = "", source: LanguageOption) -> Int {
        let added = if text.hasPrefix(previous) { String(text.dropFirst(previous.count)) } else { text }
        if usesCharacterCount(source) {
            return added.filter { $0.isLetter || $0.isNumber }.count
        }
        return added.split(whereSeparator: \.isWhitespace).filter { word in
            word.contains { $0.isLetter || $0.isNumber }
        }.count
    }

    private static func isCompleteSentence(_ sentence: String) -> Bool {
        let content = sentence.trimmingCharacters(in: CharacterSet(charactersIn: "\"'”’」』）》】)"))
        return content.last.map { ".!?。！？".contains($0) } ?? false
    }

    private static func isWordBoundaryPrefix(_ prefix: String, of text: String, source: LanguageOption) -> Bool {
        guard text.hasPrefix(prefix), let next = text.dropFirst(prefix.count).first else { return false }
        return usesCharacterCount(source) || next.isWhitespace || ",.!?;:".contains(next)
    }

    static func latestSentence(in transcript: String) -> String {
        let content = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return "" }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = content
        let range = tokenizer.tokenRange(at: content.index(before: content.endIndex))
        return String(content[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
