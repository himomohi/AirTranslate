import AVFoundation
import CoreMedia
import Foundation
import Testing
@testable import AirTranslate

@Suite
struct GeminiLiveAudioConverterTests {
    @Test func configuredMonoPCM16KeepsTheOriginalSamples() throws {
        let converter = GeminiLiveAudioConverter()
        let expected: [Int16] = [0, .min, -1_000, 1_000, .max]
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false
        ))
        let input = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(expected.count)))
        input.frameLength = AVAudioFrameCount(expected.count)
        let channel = try #require(input.int16ChannelData?[0])
        for (index, sample) in expected.enumerated() { channel[index] = sample }

        let sample = try makeSample(from: input)
        let result = try #require(converter.pcm16AudioData(from: sample))
        #expect(decodePCM16(result) == expected)
    }

    @Test func configuredMonoFloat32ConvertsWithoutChangingDuration() throws {
        let converter = GeminiLiveAudioConverter()
        let input = try makeFloatBuffer(rate: 16_000, channels: 1, interleaved: false, frames: 320)
        let sample = try makeSample(from: input)
        let result = try #require(converter.pcm16AudioData(from: sample))
        #expect(decodePCM16(result) == Array(repeating: Int16(0.25 * Float(Int16.max)), count: 320))
    }

    @Test func stereoIsDownmixedWithTheCorrectDurationForBothChannelLayouts() throws {
        for interleaved in [true, false] {
            for sampleRate in [16_000.0, 48_000.0] {
                let converter = GeminiLiveAudioConverter()
                let input = try makeFloatBuffer(rate: sampleRate, channels: 2, interleaved: interleaved, frames: 1_024)
                let sample = try makeSample(from: input)
                var outputSampleCount = 0
                for _ in 0..<3 {
                    let result = try #require(converter.pcm16AudioData(from: sample))
                    let values = decodePCM16(result)
                    outputSampleCount += values.count
                    let center = try #require(values.dropFirst(values.count / 2).first)
                    // The two constant channels are mixed to approximately 0.375 of full scale.
                    #expect(abs(Int(center) - 12_288) < 100)
                }
                let expected = Int(3 * 1_024 * 16_000 / sampleRate)
                #expect(outputSampleCount == expected)
            }
        }
    }

    private func makeFloatBuffer(
        rate: Double, channels: AVAudioChannelCount, interleaved: Bool, frames: AVAudioFrameCount
    ) throws -> AVAudioPCMBuffer {
        let format = try #require(AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: channels, interleaved: interleaved
        ))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let data = try #require(buffer.floatChannelData)
        for channel in 0..<Int(channels) {
            for frame in 0..<Int(frames) {
                let value = Float(channel + 1) * 0.25
                if interleaved {
                    data[0][frame * Int(channels) + channel] = value
                } else {
                    data[channel][frame] = value
                }
            }
        }
        return buffer
    }

    private func makeSample(from buffer: AVAudioPCMBuffer) throws -> CMSampleBuffer {
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: Int32(buffer.format.sampleRate)),
            presentationTimeStamp: .zero, decodeTimeStamp: .invalid
        )
        var sample: CMSampleBuffer?
        #expect(CMSampleBufferCreate(
            allocator: kCFAllocatorDefault, dataBuffer: nil, dataReady: false,
            makeDataReadyCallback: nil, refcon: nil, formatDescription: buffer.format.formatDescription,
            sampleCount: Int(buffer.frameLength), sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample
        ) == noErr)
        let value = try #require(sample)
        #expect(CMSampleBufferSetDataBufferFromAudioBufferList(
            value, blockBufferAllocator: kCFAllocatorDefault, blockBufferMemoryAllocator: kCFAllocatorDefault,
            flags: 0, bufferList: buffer.audioBufferList
        ) == noErr)
        #expect(CMSampleBufferSetDataReady(value) == noErr)
        return value
    }

    private func decodePCM16(_ data: Data) -> [Int16] {
        data.withUnsafeBytes { bytes in
            stride(from: 0, to: bytes.count, by: MemoryLayout<Int16>.size).map {
                Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: $0, as: Int16.self))
            }
        }
    }
}
