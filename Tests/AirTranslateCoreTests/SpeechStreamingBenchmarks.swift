import Foundation
import Testing
@testable import AirTranslate

/// 네트워크, 실제 녹음, 스피커 재생 없이 같은 입력으로 두 빌드를 비교한다.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_STREAM_BENCH"] == "1"))
@MainActor
struct SpeechStreamingBenchmarks {
    private static let tokens = [" Hello", " 세계", " 👩‍💻", "  ", "e\u{301}", "\n안녕", "!", " 42"]

    @Test(.timeLimit(.minutes(6)))
    func replay() async throws {
        let input = (0..<18_000).map { Self.tokens[$0 % Self.tokens.count] }
        let speaker = SpeechOutputDeviceCatalog.connectedOutputDevices().first
        if let speaker {
            try #require(SpeechOutputDeviceCatalog.deviceID(forUID: speaker.uid) == speaker.id)
        }
        try measureLedger(input.prefix(100), sample: 0)
        try await measureBurst(input.prefix(100), sample: 0)
        for sample in 1...3 {
            try Task.checkCancellation()
            if let speaker {
                let player = SpeechDevicePlayer()
                player.setDevice(uid: speaker.uid)
                let start = DispatchTime.now().uptimeNanoseconds
                for _ in 0..<1_000 { player.preparePlaybackRoute(uid: speaker.uid) }
                let elapsed = DispatchTime.now().uptimeNanoseconds - start
                try #require(player.currentOutputDeviceID == speaker.id)
                print("STREAM_BENCH sample=\(sample) route1000_ns=\(elapsed)")
            } else {
                print("STREAM_BENCH sample=\(sample) route=unavailable")
            }
            for count in [4_500, 9_000, 18_000] {
                try measureLedger(input.prefix(count), sample: sample)
            }
            try await measureBurst(input.prefix(4_500), sample: sample)
        }
    }

    private func measureLedger(_ input: ArraySlice<String>, sample: Int) throws {
        var ledger = MistralTranscriptLedger()
        var blocks = [UInt64]()
        var totalBytes = 0
        let start = DispatchTime.now().uptimeNanoseconds
        var blockStart = start
        for (index, token) in input.enumerated() {
            let update = try ledger.apply(.delta(token)).first
            totalBytes += update?.text.utf8.count ?? 0
            if (index + 1).isMultiple(of: 100) {
                let now = DispatchTime.now().uptimeNanoseconds
                blocks.append(now - blockStart)
                blockStart = now
                try Task.checkCancellation()
            }
        }
        let elapsed = blockStart - start
        let final = try ledger.apply(.done("  Corrected.  ", "en"))
        try #require(final.first?.text == "Corrected." && final.first?.isFinal == true)
        guard sample != 0 else { return }
        let sorted = blocks.sorted()
        let p95 = sorted[Int(ceil(Double(sorted.count) * 0.95)) - 1]
        print("STREAM_BENCH sample=\(sample) deltas=\(input.count) ledger_ns=\(elapsed) block100_p95_ns=\(p95) first100_ns=\(blocks[0]) last100_ns=\(blocks[blocks.count - 1]) visible_bytes_sum=\(totalBytes)")
    }

    private func measureBurst(_ input: ArraySlice<String>, sample: Int) async throws {
        let socket = MistralSocketStub(autoDone: false)
        let service = MistralRealtimeTranscriber(
            keyProvider: { "test-only" }, connectionFactory: { _ in socket }, finishTimeout: .seconds(60)
        )
        defer { service.stop() }
        let sink = Sink()
        service.onTranscript = { update in await sink.receive(update) }
        try await service.start(sourceLanguage: .english, autoDetectLanguage: true)
        var frames = try input.map { try JSONSerialization.data(withJSONObject: ["type": "transcription.text.delta", "text": $0]) }
        let expected = "교정된 시작" + input.joined() + "."
        frames.append(try JSONSerialization.data(withJSONObject: ["type": "transcription.done", "text": expected, "language": "ko"]))
        let start = DispatchTime.now().uptimeNanoseconds
        socket.emitBatch(frames)
        try await service.finish()
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        try #require(sink.finals == 1 && sink.last?.isFinal == true && sink.last?.languageCode == "ko")
        try #require(sink.last?.text.utf8.elementsEqual(expected.utf8) == true)
        guard sample != 0 else { return }
        print("STREAM_BENCH sample=\(sample) burst_frames=\(input.count) main_partials=\(sink.partials) finals=\(sink.finals) burst_ns=\(elapsed)")
    }

    @MainActor private final class Sink {
        var last: MistralTranscriptUpdate?
        var partials = 0
        var finals = 0

        func receive(_ update: MistralTranscriptUpdate) {
            if update.isFinal { finals += 1 } else { partials += 1 }
            last = update
        }
    }
}
