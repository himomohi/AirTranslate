import AVFoundation
import CoreMedia
import Foundation

/// Converts capture buffers to the 16 kHz mono PCM16 wire format. The caller serializes access.
final class GeminiLiveAudioConverter {
    private static let sampleRate = 16_000.0
    private var converter: AVAudioConverter?

    func pcm16AudioData(from sampleBuffer: CMSampleBuffer) -> Data? {
        guard CMSampleBufferGetNumSamples(sampleBuffer) > 0,
              let description = CMSampleBufferGetFormatDescription(sampleBuffer),
              let stream = CMAudioFormatDescriptionGetStreamBasicDescription(description),
              stream.pointee.mFormatID == kAudioFormatLinearPCM,
              stream.pointee.mSampleRate.isFinite, stream.pointee.mSampleRate > 0 else {
            return nil
        }

        if CapturedPCMBuffer.supports16kHzMonoFastPath(stream.pointee) {
            converter = nil
            return AzureMAITranscriber.pcm16AudioData(from: sampleBuffer)
        }

        guard let input = try? CapturedPCMBuffer.copy(from: sampleBuffer) else { return nil }
        if converter?.inputFormat != input.format {
            guard let outputFormat = AVAudioFormat(
                commonFormat: .pcmFormatInt16,
                sampleRate: Self.sampleRate,
                channels: 1,
                interleaved: false
            ), let newConverter = AVAudioConverter(from: input.format, to: outputFormat) else {
                converter = nil
                return nil
            }
            newConverter.downmix = true
            // Avoid startup padding; reuse the converter to retain fractional frame state between callbacks.
            newConverter.primeMethod = .none
            converter = newConverter
        }

        let capacity = ceil(Double(input.frameLength) * Self.sampleRate / input.format.sampleRate) + 32
        guard let converter, capacity <= Double(AVAudioFrameCount.max),
              let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: AVAudioFrameCount(capacity)) else {
            return nil
        }

        var hasInput = true
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            guard hasInput else {
                state.pointee = .noDataNow
                return nil
            }
            hasInput = false
            state.pointee = .haveData
            return input
        }
        guard status != .error, error == nil else {
            self.converter = nil
            return nil
        }
        guard output.frameLength > 0, let samples = output.int16ChannelData?[0] else { return nil }
        return Data(bytes: samples, count: Int(output.frameLength) * MemoryLayout<Int16>.size)
    }
}
