import Foundation

struct GeminiPlaybackTiming: Sendable, Equatable {
    let pace: Double
    let lag: Double
    let handoff: Bool

    static let neutral = Self(pace: 1, lag: 0, handoff: false)
}

/// Track the rhythm of 16 kHz mono input, independent of WebSocket packet sizes,
/// ASR revisions and language. Only timings survive the current 20 ms frame.
struct GeminiSpeechTiming {
    private struct Phrase {
        let start: Double
        var end: Double
        var beats: [Double]
        var consumed: Double = 0

        var pace: Double {
            guard beats.count >= 4, let first = beats.first, let last = beats.last, last > first else { return 1 }
            // Weight the median gap more heavily so one missed peak or a
            // sustained vowel doesn't make the rest of a fast phrase drag.
            let gaps = zip(beats, beats.dropFirst()).map { $1 - $0 }.sorted()
            let median = gaps[gaps.count / 2]
            let mean = (last - first) / Double(gaps.count)
            let beatsPerSecond = 1 / (0.7 * median + 0.3 * mean)
            // A modest correction around conversational rhythm. Gemini also
            // varies the generated speech rate, so don't scale it one-for-one.
            return min(1.18, max(0.94, 1 + (beatsPerSecond - 4.5) * 0.08))
        }
    }

    private var phrases: [Phrase] = []
    private var sampleCount = 0
    private var energy = 0.0
    private var peak = 0.0
    private var valley = 0.0
    private var rising = false
    private var lastCapture: Double?

    mutating func capture(_ pcm: Data, endingAt time: Double) {
        let frames = pcm.count / 2
        let duration = Double(frames) / 16_000
        var start = time - duration
        if let lastCapture, abs(start - lastCapture) < 0.1 {
            // The same PCM can arrive in bursts as capture callbacks jitter.
            start = lastCapture
        } else {
            sampleCount = 0
            energy = 0
        }
        lastCapture = start + duration
        pcm.withUnsafeBytes { bytes in
            for index in 0..<frames {
                let sample = Double(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: 2 * index, as: Int16.self)))
                energy += sample * sample
                sampleCount += 1
                if sampleCount == 320 {
                    let end = start + Double(index + 1) / 16_000
                    observe(rms: sqrt(energy / 320) / 32768, at: end)
                    energy = 0
                    sampleCount = 0
                }
            }
        }
    }

    private mutating func observe(rms: Double, at time: Double) {
        // Use peaks separated by a dip in the amplitude envelope as a proxy
        // for syllables. A steady tone or background hum has no rhythmic peaks.
        let audible = rms >= 0.008
        if audible, time - (phrases.last?.end ?? -.infinity) >= 0.42 {
            if phrases.count >= 12 { phrases.removeFirst() }
            phrases.append(Phrase(start: time - 0.02, end: time, beats: []))
            rising = false
            valley = 0
        }
        guard !phrases.isEmpty else { return }
        let i = phrases.count - 1
        if audible { phrases[i].end = time }
        if rising {
            peak = max(peak, rms)
            if rms < peak * 0.6 {
                rising = false
                valley = rms
            }
        } else {
            valley = min(valley, rms)
            if audible, rms * 0.6 > valley, time - (phrases[i].beats.last ?? -.infinity) >= 0.105 {
                peak = rms
                rising = true
                phrases[i].beats.removeAll { time - $0 > 2.4 }
                phrases[i].beats.append(time)
            }
        }
    }

    // Live Translate can emit a continuous stream with no server turn events.
    // Match generated duration to the oldest outstanding source phrase. This
    // estimates upstream lag only, before the player's own backlog is added.
    mutating func output(duration: Double, at time: Double) -> GeminiPlaybackTiming {
        while let first = phrases.first,
              time - first.end > 8 || (phrases.count > 1 && first.start + first.consumed >= first.end) {
            phrases.removeFirst()
        }
        guard let phrase = phrases.first else { return .neutral }
        let pace = phrase.pace
        let cursor = min(phrase.end, phrase.start + phrase.consumed)
        // Count original PCM time here. Local speed adjustments and queued
        // audio belong to the player and must not compound the lag estimate.
        phrases[0].consumed += duration
        return GeminiPlaybackTiming(pace: pace, lag: max(0, time - cursor), handoff: phrases.count > 1)
    }

    mutating func finishTurn() {
        // The following speaker may already be on the wire.
        if let first = phrases.first, first.consumed > 0 { phrases.removeFirst() }
    }
}
