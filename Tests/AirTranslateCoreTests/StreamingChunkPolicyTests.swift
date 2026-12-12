import SwiftUI
import Testing
@testable import AirTranslate

@Suite
struct StreamingChunkPolicyTests {
    @Test @MainActor
    func captionBoardDrawsReadableTextOnItsFirstFrame() throws {
        let sentence = "Is this the last train? 이게 막차예요?"
        let font = Font.system(size: 22, weight: .medium)
        // 같은 시스템 글꼴로 그린 일반 텍스트와 비교해 첫 프레임의 공백과 흐림을 잡는다.
        func brightness(_ content: some View) throws -> Double {
            let renderer = ImageRenderer(content: content
                .frame(width: 410, height: 56, alignment: .leading)
                .background(Color.black))
            let image = try #require(renderer.cgImage)
            let context = try #require(CGContext(
                data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let pixels = try #require(context.data?.assumingMemoryBound(to: UInt8.self))
            let bytes = UnsafeBufferPointer(start: pixels, count: image.width * image.height)
            return withExtendedLifetime(context) { bytes.reduce(0.0) { $0 + Double($1) } }
        }
        let expected = try brightness(Text(verbatim: sentence).font(font).foregroundStyle(.white))
        let displayed = try brightness(StreamingTranscriptText(
            text: sentence, font: font, foregroundColor: .white, streamsAppendedTextInChunks: false
        ))
        try #require(expected > 0)
        #expect(displayed >= expected * 0.95)
    }

    private func totalAnimationNanoseconds(for text: String) -> UInt64 {
        let chunks = StreamingChunkPolicy.chunks(for: text)
        let delay = StreamingChunkPolicy.chunkDelayNanoseconds(chunkCount: chunks.count)
        return UInt64(chunks.count) * delay
    }

    @Test
    func koreanDeltaWithFrequentSpacesStaysWithinAnimationBudget() {
        let delta = String(String(repeating: "지금 회의 중이에요 ", count: 40).prefix(360))

        #expect(delta.count == 360)
        let chunks = StreamingChunkPolicy.chunks(for: delta)
        #expect(chunks.count <= StreamingChunkPolicy.targetChunkCount)
        #expect(totalAnimationNanoseconds(for: delta) <= StreamingChunkPolicy.totalAnimationBudgetNanoseconds)
    }

    @Test
    func englishDeltaStaysWithinAnimationBudget() {
        let delta = String(String(repeating: "the quick brown fox jumps over the lazy dog. ", count: 8).prefix(360))

        #expect(delta.count == 360)
        let chunks = StreamingChunkPolicy.chunks(for: delta)
        #expect(chunks.count <= StreamingChunkPolicy.targetChunkCount)
        #expect(totalAnimationNanoseconds(for: delta) <= StreamingChunkPolicy.totalAnimationBudgetNanoseconds)
    }

    @Test
    func spacelessCJKDeltaStaysWithinAnimationBudget() {
        let delta = String(String(repeating: "現在進行中の会議内容を翻訳しています", count: 20).prefix(360))

        #expect(delta.count == 360)
        let chunks = StreamingChunkPolicy.chunks(for: delta)
        #expect(chunks.count <= StreamingChunkPolicy.targetChunkCount)
        #expect(totalAnimationNanoseconds(for: delta) <= StreamingChunkPolicy.totalAnimationBudgetNanoseconds)
    }

    @Test
    func everyDeltaLengthUpToAnimatedLimitStaysWithinAnimationBudget() {
        let base = String(repeating: "안녕 hi 。", count: 60)

        for length in 1...360 {
            let delta = String(base.prefix(length))
            let chunks = StreamingChunkPolicy.chunks(for: delta)
            #expect(chunks.count <= StreamingChunkPolicy.targetChunkCount)
            #expect(totalAnimationNanoseconds(for: delta) <= StreamingChunkPolicy.totalAnimationBudgetNanoseconds)
        }
    }

    @Test
    func shortDeltaKeepsMaximumPerChunkDelay() {
        #expect(StreamingChunkPolicy.chunkDelayNanoseconds(chunkCount: 2) == StreamingChunkPolicy.maxChunkDelayNanoseconds)
    }

    @Test
    func chunksPreserveGraphemeClustersOnReassembly() {
        let delta = "가족 이모지 👨‍👩‍👧‍👦 결합 자모 \u{1100}\u{1161}\u{11A8} flag 🇰🇷 끝"

        let chunks = StreamingChunkPolicy.chunks(for: delta)
        #expect(chunks.joined() == delta)
        #expect(chunks.allSatisfy { !$0.isEmpty })
    }

    @Test
    func emptyDeltaProducesNoChunksAndZeroDelay() {
        #expect(StreamingChunkPolicy.chunks(for: "").isEmpty)
        #expect(StreamingChunkPolicy.chunkDelayNanoseconds(chunkCount: 0) == 0)
    }
}
