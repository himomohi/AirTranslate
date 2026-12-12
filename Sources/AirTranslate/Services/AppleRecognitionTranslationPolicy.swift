import AirTranslateCore
import Foundation

struct AppleRecognitionTranslationPolicy: Sendable {
    static let defaultPartialCadence: TimeInterval = 0.30
    static let defaultSmallPartialSilenceFallback: TimeInterval = 0.70
    private static let maxTrackedSegments = 8

    let partialCadence: TimeInterval
    let smallPartialSilenceFallback: TimeInterval
    let firstSmallPartialSilenceFallback: TimeInterval?

    init(
        partialCadence: TimeInterval = Self.defaultPartialCadence,
        smallPartialSilenceFallback: TimeInterval = Self.defaultSmallPartialSilenceFallback,
        firstSmallPartialSilenceFallback: TimeInterval? = nil
    ) {
        self.partialCadence = partialCadence
        self.smallPartialSilenceFallback = smallPartialSilenceFallback
        self.firstSmallPartialSilenceFallback = firstSmallPartialSilenceFallback
    }

    struct State: Equatable, Sendable {
        var lastRequestedAtBySegmentID: [String: Date] = [:]
        var pendingSmallPartialBySegmentID: [String: PendingSmallPartial] = [:]
        var finalizedAudioEndWatermark: Double?
        var finalizedRevisionBySegmentID: [String: Int] = [:]
    }

    struct PendingSmallPartial: Equatable, Sendable {
        let sourceText: String
        let lastChangedAt: Date
    }

    enum Decision: Equatable, Sendable {
        case requestNow(AppleTranslationRequestIdentity, firstRequestAfterSilence: Bool = false)
        case hold(until: Date)
        case ignoreStale
        case unchanged
    }

    func receive(
        sourceText: String,
        lineID: UUID,
        metadata: AppleSpeechRecognitionMetadata?,
        now: Date,
        canStartShortReply: @autoclosure () -> Bool = false,
        state: inout State
    ) -> Decision {
        let trimmedSourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedSourceText.isEmpty else { return .unchanged }

        let identity = AppleTranslationRequestIdentity(
            lineID: lineID,
            sourceText: trimmedSourceText,
            segmentID: metadata?.segmentID,
            revision: metadata?.revision ?? 0,
            isFinal: metadata?.isFinal ?? false
        )

        guard !isStaleRecognition(metadata, state: state) else {
            return .ignoreStale
        }

        // 잡음에서 나온 구두점은 번역하지 않되 확정 범위의 중복 방지는 유지한다.
        guard Self.hasTranslatableContent(trimmedSourceText) else {
            state.pendingSmallPartialBySegmentID[identity.segmentKey] = nil
            if metadata?.isFinal == true { markFinal(metadata, state: &state) }
            pruneTrackedSegments(state: &state)
            return .unchanged
        }

        if metadata?.isFinal == true {
            markFinal(metadata, state: &state)
            state.pendingSmallPartialBySegmentID[identity.segmentKey] = nil
            state.lastRequestedAtBySegmentID[identity.segmentKey] = now
            pruneTrackedSegments(state: &state)
            return .requestNow(identity)
        }

        if isSmallPartial(trimmedSourceText) {
            // 첫 짧은 대사에 분명한 끝 표시가 있으면 무음 대기를 생략한다.
            // 약어·소수점·말줄임표와 혼동할 수 있는 마침표는 기다린다.
            let closedReply = metadata != nil
                && trimmedSourceText.last.map { "?!？！。".contains($0) } == true
                && state.lastRequestedAtBySegmentID[identity.segmentKey] == nil
                && canStartShortReply()
            if !closedReply {
                return receiveSmallPartial(
                    trimmedSourceText,
                    identity: identity,
                    now: now,
                    state: &state
                )
            }
        }

        let lastRequestedAt = state.lastRequestedAtBySegmentID[identity.segmentKey]
        if lastRequestedAt.map({ now.timeIntervalSince($0) < partialCadence }) == true {
            return .hold(until: lastRequestedAt!.addingTimeInterval(partialCadence))
        }

        state.pendingSmallPartialBySegmentID[identity.segmentKey] = nil
        state.lastRequestedAtBySegmentID[identity.segmentKey] = now
        pruneTrackedSegments(state: &state)
        return .requestNow(identity)
    }

    func acceptsRecognition(
        _ metadata: AppleSpeechRecognitionMetadata?,
        state: State
    ) -> Bool {
        !isStaleRecognition(metadata, state: state)
    }

    func flushSmallPartial(
        lineID: UUID,
        metadata: AppleSpeechRecognitionMetadata?,
        now: Date,
        state: inout State
    ) -> Decision {
        let segmentKey = metadata?.segmentID ?? AppleTranslationRequestIdentity.legacySegmentKey
        guard let pending = state.pendingSmallPartialBySegmentID[segmentKey] else {
            return .unchanged
        }

        let dueAt = pending.lastChangedAt.addingTimeInterval(smallPartialWait(state))
        guard now >= dueAt else {
            return .hold(until: dueAt)
        }

        let identity = AppleTranslationRequestIdentity(
            lineID: lineID,
            sourceText: pending.sourceText,
            segmentID: metadata?.segmentID,
            revision: metadata?.revision ?? 0,
            isFinal: false
        )
        let firstForSegment = state.lastRequestedAtBySegmentID[segmentKey] == nil
        state.pendingSmallPartialBySegmentID[segmentKey] = nil
        state.lastRequestedAtBySegmentID[segmentKey] = now
        pruneTrackedSegments(state: &state)
        return .requestNow(identity, firstRequestAfterSilence: firstForSegment)
    }

    func acceptsTranslationResult(
        request: AppleTranslationRequestIdentity,
        current: AppleTranslationLineIdentity
    ) -> Bool {
        guard request.lineID == current.lineID else { return false }
        if let requestSegmentID = request.segmentID {
            guard current.segmentID == requestSegmentID else { return false }
        }
        guard current.revision >= request.revision else { return false }
        return Self.isCompatibleLiveSource(
            current: current.sourceText,
            requested: request.sourceText
        )
    }

    private func receiveSmallPartial(
        _ sourceText: String,
        identity: AppleTranslationRequestIdentity,
        now: Date,
        state: inout State
    ) -> Decision {
        let wait = smallPartialWait(state)
        if let pending = state.pendingSmallPartialBySegmentID[identity.segmentKey] {
            // 같은 문자열로 타이머가 재진입할 때는 마감을 밀지 않는다.
            let lastChangedAt = pending.sourceText == sourceText ? pending.lastChangedAt : now
            state.pendingSmallPartialBySegmentID[identity.segmentKey] = PendingSmallPartial(
                sourceText: sourceText,
                lastChangedAt: lastChangedAt
            )
            let dueAt = lastChangedAt.addingTimeInterval(wait)
            guard now >= dueAt else {
                return .hold(until: dueAt)
            }
            let firstForSegment = state.lastRequestedAtBySegmentID[identity.segmentKey] == nil
            state.pendingSmallPartialBySegmentID[identity.segmentKey] = nil
            state.lastRequestedAtBySegmentID[identity.segmentKey] = now
            pruneTrackedSegments(state: &state)
            return .requestNow(identity, firstRequestAfterSilence: firstForSegment)
        }

        let dueAt = now.addingTimeInterval(wait)
        state.pendingSmallPartialBySegmentID[identity.segmentKey] = PendingSmallPartial(
            sourceText: sourceText,
            lastChangedAt: now
        )
        pruneTrackedSegments(state: &state)
        return .hold(until: dueAt)
    }

    private func smallPartialWait(_ state: State) -> TimeInterval {
        if state.lastRequestedAtBySegmentID.isEmpty, let firstSmallPartialSilenceFallback {
            return firstSmallPartialSilenceFallback
        }
        return smallPartialSilenceFallback
    }

    private func isStaleRecognition(
        _ metadata: AppleSpeechRecognitionMetadata?,
        state: State
    ) -> Bool {
        guard let metadata else { return false }

        // 확정 구간은 불변이다. 재전달된 final도 새 발화로 추가하지 않는다.
        if state.finalizedRevisionBySegmentID[metadata.segmentID] != nil {
            return true
        }

        guard let watermark = state.finalizedAudioEndWatermark,
              metadata.hasValidAudioRange,
              metadata.audioEndSeconds <= watermark,
              state.finalizedRevisionBySegmentID[metadata.segmentID] == nil
        else {
            return false
        }

        return true
    }

    private func markFinal(
        _ metadata: AppleSpeechRecognitionMetadata?,
        state: inout State
    ) {
        guard let metadata else { return }
        state.finalizedRevisionBySegmentID[metadata.segmentID] = metadata.revision
        guard metadata.hasValidAudioRange else { return }
        state.finalizedAudioEndWatermark = max(
            state.finalizedAudioEndWatermark ?? metadata.audioEndSeconds,
            metadata.audioEndSeconds
        )
    }

    private func pruneTrackedSegments(state: inout State) {
        prune(&state.lastRequestedAtBySegmentID)
        prune(&state.pendingSmallPartialBySegmentID)
        prune(&state.finalizedRevisionBySegmentID)
    }

    private func prune<Value>(_ values: inout [String: Value]) {
        guard values.count > Self.maxTrackedSegments else { return }
        for key in values.keys.sorted().prefix(values.count - Self.maxTrackedSegments) {
            values[key] = nil
        }
    }

    private func isSmallPartial(_ sourceText: String) -> Bool {
        let tokens = sourceText.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let hasLatinLetter = sourceText.unicodeScalars.contains {
            (0x41...0x5A).contains($0.value) || (0x61...0x7A).contains($0.value)
        }
        if tokens.count <= 4, hasLatinLetter,
           sourceText.filter({ !$0.isWhitespace }).count <= 12 {
            return true
        }
        if tokens.count <= 1 {
            return sourceText.count <= 3 || isShortCJK(sourceText)
        }
        return false
    }

    static func hasTranslatableContent(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }

    private func isShortCJK(_ sourceText: String) -> Bool {
        let scalars = sourceText.unicodeScalars.filter { !$0.properties.isWhitespace }
        guard !scalars.isEmpty, scalars.count <= 2 else { return false }
        return scalars.allSatisfy { scalar in
            (0x3040...0x30FF).contains(Int(scalar.value))
                || (0x3400...0x9FFF).contains(Int(scalar.value))
                || (0xAC00...0xD7AF).contains(Int(scalar.value))
        }
    }

    private static func isCompatibleLiveSource(current: String, requested: String) -> Bool {
        TranscriptTextProcessor.isCompatibleLiveSource(current: current, requested: requested)
    }
}

struct AppleTranslationRequestIdentity: Equatable, Sendable {
    static let legacySegmentKey = "apple:legacy"

    let lineID: UUID
    let sourceText: String
    let segmentID: String?
    let revision: Int
    let isFinal: Bool

    var segmentKey: String {
        segmentID ?? Self.legacySegmentKey
    }
}

struct AppleTranslationLineIdentity: Equatable, Sendable {
    let lineID: UUID
    let sourceText: String
    let segmentID: String?
    let revision: Int
    let isFinal: Bool
}
