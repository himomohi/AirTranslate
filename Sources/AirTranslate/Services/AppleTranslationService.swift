import Foundation
@preconcurrency import Translation

actor AppleTranslationService {
    struct CacheKey: Hashable, Sendable {
        let sourceID: String
        let targetID: String
        let quality: AppleTranslationQuality
    }

    private var availabilityByQuality: [AppleTranslationQuality: LanguageAvailability] = [:]
    private var sessionsByLanguagePair: [CacheKey: TranslationSession] = [:]
    private var availabilityByLanguagePair: [CacheKey: LanguageAvailability.Status] = [:]
    private var readySessionKeys = Set<CacheKey>()
    private var activationAttempts = Set<CacheKey>()

    private static let warmupSentences = [
        "en-US": "This is a test.", "ko-KR": "이것은 테스트입니다.", "ja-JP": "これはテストです。",
        "zh-CN": "这是一个测试。", "es-ES": "Esto es una prueba.",
        "fr-FR": "Ceci est un test.", "de-DE": "Dies ist ein Test.",
        "vi-VN": "Đây là một bài kiểm tra."
    ]

    private var realtimeFallbackPairs = Set<String>()
    private(set) var didKeepOriginalForProtectedTerms = false
#if DEBUG
    private var translationForTesting: (@Sendable (String, AppleTranslationOptions) async throws -> String)?
    init(translationForTesting: (@Sendable (String, AppleTranslationOptions) async throws -> String)? = nil) {
        self.translationForTesting = translationForTesting
    }
#endif

    func usesRealtimeFallback(source: LanguageOption, target: LanguageOption) -> Bool {
        realtimeFallbackPairs.contains(Self.pairID(source: source, target: target))
    }

    private nonisolated static func pairID(source: LanguageOption, target: LanguageOption) -> String {
        "\(source.id)\t\(target.id)"
    }

    private func resolvedOptions(_ options: AppleTranslationOptions, source: LanguageOption, target: LanguageOption) -> AppleTranslationOptions {
        guard options.effectiveQuality == .highQuality, usesRealtimeFallback(source: source, target: target) else { return options }
        var fallback = options
        fallback.quality = .realtime
        return fallback
    }

    func prepare(
        source: LanguageOption, target: LanguageOption, model: IntelligenceModel,
        options: AppleTranslationOptions = .init(), activatesRealtimeSession: Bool = false
    ) async throws {
        let resolved = resolvedOptions(options, source: source, target: target)
        do {
            try await prepareOnce(
                source: source, target: target, model: model, options: resolved,
                activatesRealtimeSession: activatesRealtimeSession
            )
        } catch {
            try Task.checkCancellation()
            guard resolved.effectiveQuality == .highQuality, !(error is CancellationError),
                  !(TranslationError.alreadyCancelled ~= error) else { throw error }
            realtimeFallbackPairs.insert(Self.pairID(source: source, target: target))
            var fallback = options
            fallback.quality = .realtime
            try await prepareOnce(source: source, target: target, model: model, options: fallback)
        }
    }

    /// Never download assets or prompt for permission during a live session.
    func installedPreview(_ text: String, source: LanguageOption, target: LanguageOption) async throws -> String? {
        let options = AppleTranslationOptions(quality: .realtime)
        let key = Self.cacheKey(source: source, target: target, options: options)
        guard try await availabilityStatus(source: source, target: target, cacheKey: key) == .installed else {
            return nil
        }
        try Task.checkCancellation()
        let session = translationSession(source: source, target: target, cacheKey: key)
        return try await session.translate(text).targetText
    }

    func translate(
        _ text: String, source: LanguageOption, target: LanguageOption, model: IntelligenceModel,
        options: AppleTranslationOptions = .init()
    ) async throws -> String {
        didKeepOriginalForProtectedTerms = false
        let resolved = resolvedOptions(options, source: source, target: target)
        do {
            let result = try await translateOnce(text, source: source, target: target, model: model, options: resolved)
            return checkedProtectedTerms(result, source: text, options: options)
        } catch {
            try Task.checkCancellation()
            guard resolved.effectiveQuality == .highQuality, !(error is CancellationError),
                  !(TranslationError.alreadyCancelled ~= error) else { throw error }
            // 같은 언어쌍에서 실패한 고품질 모델을 매 문장마다 재호출하지 않는다.
            realtimeFallbackPairs.insert(Self.pairID(source: source, target: target))
            var fallback = options
            fallback.quality = .realtime
            let result = try await translateOnce(text, source: source, target: target, model: model, options: fallback)
            return checkedProtectedTerms(result, source: text, options: options)
        }
    }

    private func checkedProtectedTerms(_ result: String, source: String, options: AppleTranslationOptions) -> String {
        guard AppleTranslationOptions.supportsStrategySelection,
              !options.preservesRegisteredText(source: source, translated: result) else { return result }
        didKeepOriginalForProtectedTerms = true
        return source
    }

    private func prepareOnce(
        source: LanguageOption,
        target: LanguageOption,
        model: IntelligenceModel,
        options: AppleTranslationOptions = .init(),
        activatesRealtimeSession: Bool = false
    ) async throws {
        guard model != .appleSpeechOnly else { return }

        let cacheKey = Self.cacheKey(source: source, target: target, options: options)
        let status = try await availabilityStatus(
            source: source,
            target: target,
            cacheKey: cacheKey
        )
        guard status != .unsupported else {
            throw TranslationServiceError.unsupportedPair(source.localizedTitle, target.localizedTitle)
        }

        let session = translationSession(
            source: source,
            target: target,
            cacheKey: cacheKey
        )
        try await ensureSessionReady(session, cacheKey: cacheKey)

        _ = activatesRealtimeSession
        if source != target, !Task.isCancelled,
           let sample = Self.warmupSentences[source.id],
           activationAttempts.insert(cacheKey).inserted {
            // 캡처 시작 직후 설치된 엔진을 한 번 호출해 초기 비용을 앞당긴다.
            // 정해진 예문의 결과는 자막, 기록, 번역 캐시에 사용하지 않는다.
            _ = try? await session.translate(sample)
        }
    }

    private func translateOnce(
        _ text: String,
        source: LanguageOption,
        target: LanguageOption,
        model: IntelligenceModel,
        options: AppleTranslationOptions = .init()
    ) async throws -> String {
        guard !text.isEmpty else { return text }
        guard model != .appleSpeechOnly else { return text }
#if DEBUG
        if let translationForTesting { return try await translationForTesting(text, options) }
#endif

        let cacheKey = Self.cacheKey(source: source, target: target, options: options)
        let status = try await availabilityStatus(
            source: source,
            target: target,
            cacheKey: cacheKey
        )

        guard status != .unsupported else {
            throw TranslationServiceError.unsupportedPair(source.localizedTitle, target.localizedTitle)
        }

        let session = translationSession(
            source: source,
            target: target,
            cacheKey: cacheKey
        )
        try await ensureSessionReady(session, cacheKey: cacheKey)

        activationAttempts.insert(cacheKey)
        do {
            let response: TranslationSession.Response
            if #available(macOS 26.4, *),
               let attributed = options.attributedTextPreservingTerms(in: text) {
                response = try await session.translate(attributed)
            } else {
                response = try await session.translate(text)
            }
            return response.targetText
        } catch {
            if !(error is CancellationError), !(TranslationError.alreadyCancelled ~= error) {
                readySessionKeys.remove(cacheKey)
            }
            throw error
        }
    }

    nonisolated static func cacheKey(
        source: LanguageOption,
        target: LanguageOption,
        options: AppleTranslationOptions,
        supportsStrategySelection: Bool = AppleTranslationOptions.supportsStrategySelection
    ) -> CacheKey {
        CacheKey(
            sourceID: source.id, targetID: target.id,
            quality: options.effectiveQuality(supportsStrategySelection: supportsStrategySelection)
        )
    }

    private func ensureSessionReady(_ session: TranslationSession, cacheKey: CacheKey) async throws {
        guard !readySessionKeys.contains(cacheKey) else { return }
        if !(await session.isReady) {
            try await session.prepareTranslation()
        }
        readySessionKeys.insert(cacheKey)
    }

    private func availabilityStatus(
        source: LanguageOption,
        target: LanguageOption,
        cacheKey: CacheKey
    ) async throws -> LanguageAvailability.Status {
        if let status = availabilityByLanguagePair[cacheKey] {
            if status == .unsupported {
                throw TranslationServiceError.unsupportedPair(source.localizedTitle, target.localizedTitle)
            }
            return status
        }

        let sourceLanguage = Locale.Language(identifier: source.id)
        let targetLanguage = Locale.Language(identifier: target.id)
        let status = await languageAvailability(quality: cacheKey.quality).status(from: sourceLanguage, to: targetLanguage)
        availabilityByLanguagePair[cacheKey] = status
        if status == .unsupported {
            throw TranslationServiceError.unsupportedPair(source.localizedTitle, target.localizedTitle)
        }
        return status
    }

    private func translationSession(
        source: LanguageOption,
        target: LanguageOption,
        cacheKey: CacheKey
    ) -> TranslationSession {
        if let session = sessionsByLanguagePair[cacheKey] {
            return session
        }

        let sourceLanguage = Locale.Language(identifier: source.id)
        let targetLanguage = Locale.Language(identifier: target.id)
        let session: TranslationSession
        if #available(macOS 26.4, *) {
            session = TranslationSession(
                installedSource: sourceLanguage, target: targetLanguage, preferredStrategy: cacheKey.quality.strategy
            )
        } else {
            session = TranslationSession(installedSource: sourceLanguage, target: targetLanguage)
        }
        sessionsByLanguagePair[cacheKey] = session
        return session
    }

    private func languageAvailability(quality: AppleTranslationQuality) -> LanguageAvailability {
        if let availability = availabilityByQuality[quality] { return availability }
        let availability: LanguageAvailability
        if #available(macOS 26.4, *) {
            availability = LanguageAvailability(preferredStrategy: quality.strategy)
        } else {
            availability = LanguageAvailability()
        }
        availabilityByQuality[quality] = availability
        return availability
    }
}

enum TranslationServiceError: LocalizedError {
    case unsupportedPair(String, String)
    case protectedTermsNotPreserved

    var errorDescription: String? {
        switch self {
        case let .unsupportedPair(source, target):
            AppText.unsupportedTranslation(source: source, target: target)
        case .protectedTermsNotPreserved:
            AppleTranslationCopy.termsFallback
        }
    }
}
