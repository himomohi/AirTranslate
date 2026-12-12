import Foundation
import Observation

// 첫 입력과 첫 표시만 측정한다. 자막 본문이나 사용자 설정은 보관하지 않는다.
@Observable @MainActor
final class LiveCaptionTiming {
    private(set) var firstAudio: TimeInterval?
    private(set) var firstSource: TimeInterval?
    private(set) var firstTranslation: TimeInterval?
    private(set) var firstQueueMS: Double?
    private(set) var receivedSamples = false
    private var interrupted = false

    func reset() {
        firstAudio = nil
        firstSource = nil
        firstTranslation = nil
        firstQueueMS = nil
        receivedSamples = false
        interrupted = false
    }

    func receive(level: Float?, at uptime: @autoclosure () -> TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if !receivedSamples { receivedSamples = true }
        guard firstAudio == nil, let level, level.isFinite, level >= -55, !interrupted else { return }
        firstAudio = uptime()
    }

    func markSource(at uptime: @autoclosure () -> TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard firstSource == nil, !interrupted else { return }
        firstSource = uptime()
    }

    func markTranslation(at uptime: @autoclosure () -> TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard firstTranslation == nil, !interrupted else { return }
        firstTranslation = uptime()
    }

    func markQueue(start: TimeInterval, enqueued: TimeInterval) {
        guard firstQueueMS == nil, !interrupted, start >= enqueued else { return }
        firstQueueMS = (start - enqueued) * 1_000
    }

    func pause() {
        // 일시정지 시간이 첫 표시 지연으로 집계되지 않도록 미완료 측정을 닫는다.
        if firstAudio != nil { interrupted = true }
    }

    var sourceMS: Double? { elapsed(until: firstSource) }
    var translationMS: Double? { elapsed(until: firstTranslation) }

    private func elapsed(until timestamp: TimeInterval?) -> Double? {
        guard let firstAudio, let timestamp, timestamp >= firstAudio else { return nil }
        return (timestamp - firstAudio) * 1_000
    }
}
