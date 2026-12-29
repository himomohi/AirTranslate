/// Groups converted mono samples into 20 ms packets on the tap's serial queue.
/// The packet pointer is borrowed only for the duration of the synchronous emit call.
package struct AudioTapChunker {
    // About -100 dBFS. A refused tap delivers exact zeros.
    private static let soundThreshold: Float = 0.000_01
    private let sampleRate: Double
    private var packet: [Float]
    private var filled = 0
    private var timelineStart: Double?
    private var emittedFrames = 0

    package init(sampleRate: Int) {
        precondition(sampleRate > 0)
        self.sampleRate = Double(sampleRate)
        packet = Array(repeating: 0, count: max(1, sampleRate / 50))
    }

    package mutating func reset() {
        filled = 0
        timelineStart = nil
        emittedFrames = 0
    }

    package mutating func append(
        _ samples: UnsafeBufferPointer<Float>,
        at hostSeconds: Double,
        emit: (UnsafeBufferPointer<Float>, Double, Bool) -> Void
    ) {
        guard !samples.isEmpty, let source = samples.baseAddress else { return }
        if let start = timelineStart {
            let expected = start + Double(emittedFrames + filled) / sampleRate
            if abs(expected - hostSeconds) > 0.25 { timelineStart = nil }
        }
        if timelineStart == nil {
            timelineStart = hostSeconds - Double(filled) / sampleRate
            emittedFrames = 0
        }
        guard let start = timelineStart else { return }
        packet.withUnsafeMutableBufferPointer { buffer in
            var offset = 0
            while offset < samples.count {
                let count = min(buffer.count - filled, samples.count - offset)
                buffer.baseAddress!.advanced(by: filled).update(from: source.advanced(by: offset), count: count)
                filled += count
                offset += count
                if filled == buffer.count {
                    let time = start + Double(emittedFrames) / sampleRate
                    emittedFrames += filled
                    filled = 0
                    emit(UnsafeBufferPointer(buffer), time, buffer.contains { abs($0) > Self.soundThreshold })
                }
            }
        }
    }
}
