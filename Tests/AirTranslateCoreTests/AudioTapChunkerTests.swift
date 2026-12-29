import Testing
@testable import AirTranslateCore

struct AudioTapChunkerTests {
    @Test
    func unevenInputPreservesEveryCompletePacketAndReusesStorage() {
        var chunker = AudioTapChunker(sampleRate: 16_000)
        let samples = (0..<(320 * 29)).map { Float($0) / 10_000 }
        var result: [Float] = []
        var addresses: Set<UInt> = []
        var times: [Double] = []
        var offset = 0
        for size in [0, 1, 318, 2, 8192, 17, 750] {
            let end = offset + size
            samples[offset..<end].withUnsafeBufferPointer { input in
                chunker.append(input, at: 12 + Double(offset) / 16_000) { packet, time, hasSound in
                    #expect(packet.count == 320)
                    #expect(hasSound)
                    addresses.insert(UInt(bitPattern: packet.baseAddress!))
                    result.append(contentsOf: packet)
                    times.append(time)
                }
            }
            offset = end
        }
        #expect(offset == samples.count)
        #expect(result == samples)
        #expect(addresses.count == 1)
        #expect(times == (0..<29).map { 12 + Double($0) / 50 })
    }

    @Test
    func silenceAndSoundAreEvaluatedSeparatelyEvenWithinOneCallback() {
        var chunker = AudioTapChunker(sampleRate: 48_000)
        var samples = Array(repeating: Float(0), count: 4 * 960)
        samples[960] = -0.000_011
        samples[1920] = 0.000_01
        samples[3839] = 0.1
        var flags: [Bool] = []
        samples.withUnsafeBufferPointer { input in
            chunker.append(input, at: 0) { _, _, audible in flags.append(audible) }
        }
        #expect(flags == [false, true, false, true])
    }

    @Test
    func resetDropsPartialAudioAndGapsReanchorTheClock() {
        var chunker = AudioTapChunker(sampleRate: 16_000)
        let partial = [Float](repeating: 1, count: 160)
        partial.withUnsafeBufferPointer { samples in
            chunker.append(samples, at: 1) { _, _, _ in Issue.record("Premature packet") }
        }
        chunker.reset()
        let silence = [Float](repeating: 0, count: 320)
        var times: [Double] = []
        for start in [7.0, 7.019, 9.0] {
            silence.withUnsafeBufferPointer { input in
                chunker.append(input, at: start) { _, time, audible in
                    #expect(!audible)
                    times.append(time)
                }
            }
        }
        #expect(times == [7, 7.02, 9])
    }
}
