import Foundation
import NaturalLanguage
import Observation

/// An ephemeral, local reading of the latest source sentence. The provider's
/// transcript remains the sole input to saving, copying, replay and dubbing.
@MainActor @Observable
final class GeminiCaptionPreview {
    private(set) var text = ""
    @ObservationIgnored private var latest = ""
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
        let sentence = Self.latestSentence(in: transcript)
        guard sentence.count >= 4, sentence != latest else { return }
        latest = sentence
        guard worker == nil else { return }
        worker = Task { [weak self, translate] in
            // Throttle instead of debouncing so uninterrupted speech still updates.
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(240)) } catch { return }
                guard let input = self?.latest, !input.isEmpty else { return }
                let result = try? await translate(input, source, target)
                guard !Task.isCancelled, let self else { return }
                if let result, !result.isEmpty, result != input, latest.hasPrefix(input) {
                    text = result
                    expiry?.cancel()
                    expiry = Task { [weak self] in
                        do { try await Task.sleep(for: .seconds(4)) } catch { return }
                        self?.text = ""
                    }
                }
                if latest == input {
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
        text = ""
    }

    static func latestSentence(in transcript: String) -> String {
        let tail = String(transcript.suffix(280)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tail.isEmpty else { return "" }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = tail
        let range = tokenizer.tokenRange(at: tail.index(before: tail.endIndex))
        return String(tail[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
