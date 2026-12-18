import CoreGraphics
import CoreText
import Foundation
import Testing
@testable import AirTranslate

@Suite
struct ScreenTextReaderTests {
    @Test func visionLanguagePrefersExactThenSameLanguage() {
        let supported = ["en-US", "zh-Hans", "zh-Hant", "ko-KR", "vi-VT"]
        #expect(ScreenTextReader.visionLanguages(for: .english, supported: supported) == ["en-US"])
        let chinese = LanguageOption(id: "zh-CN", title: "Chinese", locale: Locale(identifier: "zh-CN"))
        #expect(ScreenTextReader.visionLanguages(for: chinese, supported: supported) == ["zh-Hans"])
        let vietnamese = LanguageOption(id: "vi-VN", title: "Vietnamese", locale: Locale(identifier: "vi-VN"))
        #expect(ScreenTextReader.visionLanguages(for: vietnamese, supported: supported) == ["vi-VT"])
        let german = LanguageOption(id: "de-DE", title: "German", locale: Locale(identifier: "de-DE"))
        #expect(ScreenTextReader.visionLanguages(for: german, supported: supported).isEmpty)
    }

    @Test func sourceRectFlipsToDisplayCoordinates() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let rect = ScreenTextReader.sourceRect(CGRect(x: 100, y: 50, width: 300, height: 60), on: screen)
        #expect(rect == CGRect(x: 100, y: 690, width: 300, height: 60))
    }

    @Test func onlyAUserDeclinedCaptureCountsAsAPermissionDenial() {
        let declined = NSError(domain: "com.apple.ScreenCaptureKit.SCStreamErrorDomain", code: -3801)
        #expect(ScreenTextReader.isPermissionDenial(declined))
        #expect(!ScreenTextReader.isPermissionDenial(ScreenTextReaderError.captureFailed))
    }

    @Test func clippedEdgeLinesAreDroppedAndRowsJoined() {
        typealias Box = ScreenTextReader.TextBox
        let boxes = [
            Box(text: "because they are", box: CGRect(x: 0.1, y: 0.88, width: 0.6, height: 0.12)),  // cut at top
            Box(text: "architectures. Um,", box: CGRect(x: 0.1, y: 0.45, width: 0.4, height: 0.25)),
            Box(text: "it's just going", box: CGRect(x: 0.52, y: 0.46, width: 0.4, height: 0.25)),
            Box(text: "a game", box: CGRect(x: 0.1, y: 0.0, width: 0.2, height: 0.1)),  // cut at bottom
        ]
        #expect(ScreenTextReader.captionLines(from: boxes) == ["architectures. Um, it's just going"])
    }

    @Test func fullLinesTouchingAnEdgeAreKept() {
        typealias Box = ScreenTextReader.TextBox
        let boxes = [
            Box(text: "first line", box: CGRect(x: 0.1, y: 0.55, width: 0.6, height: 0.44)),
            Box(text: "second line", box: CGRect(x: 0.1, y: 0.01, width: 0.6, height: 0.44)),
        ]
        #expect(ScreenTextReader.captionLines(from: boxes) == ["first line", "second line"])
    }

    @Test func recognizesRenderedText() throws {
        let image = try #require(Self.renderText("Hello world"))
        let lines = ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], useCPU: true)
        #expect(lines.joined(separator: " ").lowercased().contains("hello world"))
    }

    @Test func subtitleColorsOnlyKeepsWhiteAndYellowText() throws {
        let yellow = CGColor(red: 1, green: 0.9, blue: 0.1, alpha: 1)
        let red = CGColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1)
        let image = try #require(Self.renderText([
            ("Hello world again", CGColor(gray: 1, alpha: 1)),
            ("Breaking news today", red),
            ("See you tomorrow", yellow),
        ]))
        let all = ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], useCPU: true).joined(separator: " ").lowercased()
        #expect(all.contains("breaking news"))
        let colored = ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], subtitleColorsOnly: true, useCPU: true)
            .joined(separator: " ").lowercased()
        #expect(colored.contains("hello world"))
        #expect(colored.contains("see you tomorrow"))
        #expect(!colored.contains("breaking"))
    }

    @Test func subtitleColorsOnlyReadsWhiteTextOverAClutteredBackground() throws {
        let image = try #require(Self.renderText([("Hello world again", CGColor(gray: 1, alpha: 1))],
                                                 background: CGColor(gray: 0.45, alpha: 1), stripes: true))
        let colored = ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], subtitleColorsOnly: true, useCPU: true)
        #expect(colored.joined(separator: " ").lowercased().contains("hello world again"))
    }

    @Test func subtitleColorsOnlySkipsTextOnABrightBackground() throws {
        let image = try #require(Self.renderText([("Hello world again", CGColor(gray: 0, alpha: 1))],
                                                 background: CGColor(gray: 1, alpha: 1)))
        #expect(!ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], useCPU: true).isEmpty)
        #expect(ScreenTextReader.recognizeLines(in: image, languages: ["en-US"], subtitleColorsOnly: true, useCPU: true).isEmpty)
    }

    private static func renderText(_ string: String) -> CGImage? {
        renderText([(string, CGColor(gray: 1, alpha: 1))])
    }

    /// Draws each string on its own line, top to bottom.
    private static func renderText(
        _ lines: [(String, CGColor)], background: CGColor = CGColor(gray: 0, alpha: 1), stripes: Bool = false
    ) -> CGImage? {
        let size = CGSize(width: 480, height: 120 * lines.count)
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(background)
        context.fill(CGRect(origin: .zero, size: size))
        if stripes {
            // Diagonal-ish clutter in shades a video background might have.
            for x in stride(from: 0, to: Int(size.width), by: 12) {
                context.setFillColor(CGColor(red: 0.2 + Double(x % 5) * 0.1, green: 0.3, blue: 0.6, alpha: 1))
                context.fill(CGRect(x: x, y: 0, width: 5, height: Int(size.height)))
            }
        }
        for (index, (string, color)) in lines.enumerated() {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: CTFontCreateWithName("Helvetica" as CFString, 40, nil),
                .foregroundColor: color,
            ]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
            context.textPosition = CGPoint(x: 20, y: 44 + 120 * (lines.count - 1 - index))
            CTLineDraw(line, context)
        }
        return context.makeImage()
    }
}

@Suite
struct ScreenTextTrackerTests {
    private let start = ContinuousClock.now
    private func at(_ ms: Int) -> ContinuousClock.Instant { start + .milliseconds(ms) }

    /// Text of all non-empty pieces, and whether any piece ended a unit.
    private func words(_ out: [(String, Bool)]) -> String {
        out.map(\.0).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Two reads of the same frame 50 ms apart: text is committed once two reads agree.
    private func twice(_ tracker: inout ScreenTextTracker, _ lines: [String], _ ms: Int) -> [(String, Bool)] {
        tracker.ingest(lines, now: at(ms)) + tracker.ingest(lines, now: at(ms + 50))
    }

    @Test func growingLineCommitsAllButTheLastWordUntilItSettles() {
        var tracker = ScreenTextTracker()
        #expect(words(twice(&tracker, ["we were going"], 0)) == "we were")
        #expect(words(twice(&tracker, ["we were going to the"], 100)) == "going to")
        let settled = tracker.ingest(["we were going to the"], now: at(700))
        #expect(words(settled) == "the")
        #expect(settled.last?.1 == true)  // A pause ends the unit.
    }

    @Test func rollUpYieldsOnlyNewWordsAndEndsTheScrolledLine() {
        var tracker = ScreenTextTracker()
        _ = twice(&tracker, ["because they are using very similar"], 0)
        // The line scrolls up and a new bottom line starts.
        let out = twice(&tracker, ["because they are using very similar", "architectures. Um, it's"], 100)
        #expect(out.first?.0 == "similar")
        #expect(out.first?.1 == true)
        #expect(words(out) == "similar architectures. Um,")
        // The top line scrolls away; nothing is repeated.
        let next = twice(&tracker, ["architectures. Um, it's just going to be"], 200)
        #expect(words(next) == "it's just going to")
    }

    @Test func oneMisreadWordInTheOverlapDoesNotRepeatText() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["they are using very similar architectures"], now: at(0))
        _ = tracker.ingest(["they are using very similar architectures"], now: at(600))
        let out = twice(&tracker, ["they are usinq very similar architectures", "and then"], 700)
        #expect(words(out) == "and")
    }

    @Test func briefMissOfTheBottomLineDoesNotRepeatTheTopLine() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["first line here", "second line here"], now: at(0))
        _ = tracker.ingest(["first line here", "second line here"], now: at(600))
        #expect(words(tracker.ingest(["first line here"], now: at(700))).isEmpty)
    }

    @Test func clearedCaptionCompletesThePendingWord() {
        var tracker = ScreenTextTracker()
        _ = twice(&tracker, ["see you"], 0)
        let out = tracker.ingest([], now: at(100))
        #expect(out.first?.0 == "you")
        #expect(out.first?.1 == true)
    }

    @Test func unchangedFrameLongerThanTheTranscriptIsNotReplayed() {
        var tracker = ScreenTextTracker()
        let line = (0...60).map { "w\($0)" }.joined(separator: " ")  // 61 distinct words
        #expect(words(twice(&tracker, [line], 0)).split(separator: " ").count == 60)
        #expect(words(tracker.ingest([line], now: at(200))) == "w60")
        #expect(words(tracker.ingest([line], now: at(300))).isEmpty)
        #expect(words(tracker.ingest([line], now: at(1000))).isEmpty)
    }

    @Test func replacedCaptionCompletesThePendingWordFirst() {
        var tracker = ScreenTextTracker()
        #expect(words(twice(&tracker, ["See you"], 0)) == "See")
        let out = twice(&tracker, ["Come back"], 100)
        #expect(out.first?.0 == "you")
        #expect(out.first?.1 == true)
        #expect(words(out) == "you Come")
        #expect(words(tracker.ingest(["Come back"], now: at(300))) == "back")
    }

    @Test func growingLineDoesNotFlushItsPendingWord() {
        var tracker = ScreenTextTracker()
        _ = twice(&tracker, ["we were going"], 0)
        let out = twice(&tracker, ["we were going to"], 100)
        #expect(words(out) == "going")
        #expect(!out.contains { $0.1 })
    }

    @Test func captionShownAgainAfterAClearIsReadAgain() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["Try again"], now: at(0))
        _ = tracker.ingest(["Try again"], now: at(200))
        _ = tracker.ingest([], now: at(300))
        _ = tracker.ingest([], now: at(2000))
        var out = tracker.ingest(["Try again"], now: at(2100))
        out += tracker.ingest(["Try again"], now: at(2300))
        #expect(words(out) == "Try again")
    }

    @Test func captionBackAfterAShortBlankIsNotRepeated() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["Try again later"], now: at(0))
        _ = tracker.ingest(["Try again later"], now: at(200))
        _ = tracker.ingest([], now: at(300))
        _ = tracker.ingest([], now: at(800))
        var out = tracker.ingest(["Try again later"], now: at(900))
        out += tracker.ingest(["Try again later"], now: at(1100))
        #expect(words(out).isEmpty)
    }

    @Test func denseTextWithOneChangedWordIsNotReadAgain() {
        var tracker = ScreenTextTracker()
        let text = (0..<90).map { "word\($0)" }
        let lines = stride(from: 0, to: 90, by: 10).map { text[$0..<$0 + 10].joined(separator: " ") }
        _ = tracker.ingest(lines, now: at(0))
        _ = tracker.ingest(lines, now: at(600))
        var misread = lines
        misread[4] = misread[4].replacingOccurrences(of: "word45", with: "w0rd45")
        #expect(words(tracker.ingest(misread, now: at(700))).isEmpty)
        #expect(words(tracker.ingest(misread, now: at(1400))).isEmpty)
    }

    @Test func readsThatDisagreeEveryFrameAreNotCommitted() {
        var tracker = ScreenTextTracker()
        let misreads = [
            "Nih, nai, bruh Don't aheot 1 charc aven tanns de thie",
            "Nah, nah, brut. Don't ahoot I didn't even tanno de thie",
            "Nhnh, nah, baui. Doo't aheot i chuet cren tanne do thie",
            "Nah, nai, broh Don': sheoti 1 didh't even tanns de",
        ]
        var out: [(String, Bool)] = []
        for (index, lines) in misreads.enumerated() { out += tracker.ingest([lines], now: at(index * 100)) }
        #expect(words(out).isEmpty)
        let clean = "Nah, nah, bruh. Don't shoot I didn't even wanna do this shit"
        out = tracker.ingest([clean], now: at(400)) + tracker.ingest([clean], now: at(500))
        out += tracker.ingest([clean], now: at(1000))
        #expect(words(out) == clean)
    }

    @Test func captionReadBetweenBlankReadsIsStillRead() {
        var tracker = ScreenTextTracker()
        var out: [(String, Bool)] = []
        let reads = [
            "In Spanish: Don't worry about it. Come on, get this shit off.", "",
            "In Spanish: Don't worry about it. Come on, get this shit off.", "",
            "In Spanish: Don't worry about it. Come on, get this shit of:", "",
        ]
        for (index, read) in reads.enumerated() {
            out += tracker.ingest(read.isEmpty ? [] : [read], now: at(index * 100))
        }
        #expect(words(out) == "In Spanish: Don't worry about it. Come on, get this shit off.")
    }

    @Test func captionReadWithDifferentPunctuationIsNotReadAgain() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["And shut.the damn dog up."], now: at(0))
        _ = tracker.ingest(["And shut.the damn dog up."], now: at(600))
        var out = tracker.ingest(["And shut the damn dog up"], now: at(700))
        out += tracker.ingest(["And shut the damn dog up"], now: at(1400))
        #expect(words(out).isEmpty)
    }

    @Test func textScrolledUpOnlyYieldsTheNewLines() {
        var tracker = ScreenTextTracker()
        let lines = [
            "the first line of the message", "a second line keeps going", "then the third line ends it",
        ]
        _ = tracker.ingest(lines, now: at(0))
        _ = tracker.ingest(lines, now: at(600))
        // The view scrolls: the top line leaves, the rest moves up and a new line appears.
        let scrolled = Array(lines.dropFirst()) + ["and a brand new reply"]
        var out = tracker.ingest(scrolled, now: at(700))
        out += tracker.ingest(scrolled, now: at(1400))
        #expect(words(out) == "and a brand new reply")
    }

    @Test func captionBackAfterOneMissedReadIsNotRepeated() {
        var tracker = ScreenTextTracker()
        _ = tracker.ingest(["Try again"], now: at(0))
        _ = tracker.ingest(["Try again"], now: at(200))
        _ = tracker.ingest([], now: at(300))
        var out = tracker.ingest(["Try again"], now: at(400))
        out += tracker.ingest(["Try again"], now: at(600))
        #expect(words(out).isEmpty)
    }
}

@Suite
struct ScreenTextCaptionFilterTests {
    typealias Box = ScreenTextReader.TextBox

    @Test func videoGraphicsAndLabelsAreIgnored() {
        let boxes = [
            Box(text: "the mountains between Vietnam and Laos", box: CGRect(x: 0.05, y: 0.55, width: 0.5, height: 0.2)),
            // A card in the video on the same row, apart from the caption and smaller.
            Box(text: "I ranked 10 MORE of the world", box: CGRect(x: 0.75, y: 0.6, width: 0.2, height: 0.1)),
            Box(text: "that I covered in my mountains video.", box: CGRect(x: 0.05, y: 0.3, width: 0.5, height: 0.2)),
            Box(text: "MOUNTAIN RANGES RANKED", box: CGRect(x: 0.6, y: 0.3, width: 0.3, height: 0.2)),
            Box(text: "CHINA", box: CGRect(x: 0.8, y: 0.1, width: 0.1, height: 0.1)),
        ]
        #expect(ScreenTextReader.captionLines(from: boxes)
            == ["the mountains between Vietnam and Laos", "that I covered in my mountains video."])
    }

    @Test func labelsAloneAreSkippedOnceDialogueWasSeen() {
        let boxes = [Box(text: "PICK UP", box: CGRect(x: 0.1, y: 0.4, width: 0.3, height: 0.2))]
        #expect(ScreenTextReader.captionLines(from: boxes) == ["PICK UP"])
        #expect(ScreenTextReader.captionLines(from: boxes, dropsLabels: true).isEmpty)
        let dialogue = [Box(text: "Suit yourself, man.", box: CGRect(x: 0.1, y: 0.4, width: 0.5, height: 0.2))]
        #expect(ScreenTextReader.captionLines(from: dialogue, dropsLabels: true) == ["Suit yourself, man."])
    }

    @Test func numbersAndSymbolsAreNotRead() {
        #expect(!ScreenTextReader.looksLikeWords("TФ1,/0 T→1,10 91,10 T$1,0 +91,10"))
        #expect(!ScreenTextReader.looksLikeWords("(L) 19-39 1552"))
        #expect(!ScreenTextReader.looksLikeWords("13:40"))
        #expect(ScreenTextReader.looksLikeWords("I have 3 kids."))
        #expect(ScreenTextReader.looksLikeWords("Don't shoot! I didn't even wanna do this."))
        #expect(ScreenTextReader.looksLikeWords("Không, tôi đâu muốn làm chuyện này."))
        #expect(ScreenTextReader.looksLikeWords("Hey!"))
    }

    @Test func boxesOfOneLineAreJoined() {
        let boxes = [
            Box(text: "architectures. Um,", box: CGRect(x: 0.1, y: 0.45, width: 0.3, height: 0.25)),
            Box(text: "it's just going", box: CGRect(x: 0.42, y: 0.46, width: 0.3, height: 0.25)),
        ]
        #expect(ScreenTextReader.captionLines(from: boxes) == ["architectures. Um, it's just going"])
    }
}

@Suite
struct ScreenTextAllCapsSubtitleTests {
    @Test func allCapsSubtitlesAreKeptWhenThereIsNoOtherDialogue() {
        let boxes = [ScreenTextReader.TextBox(text: "I DON'T KNOW", box: CGRect(x: 0.2, y: 0.4, width: 0.5, height: 0.2))]
        #expect(ScreenTextReader.captionLines(from: boxes) == ["I DON'T KNOW"])
    }
}

@Suite
struct ScreenTextPopOnCaptionTests {
    @Test func twoLinePopOnCaptionIsOneUnitAndSettlesQuickly() {
        var tracker = ScreenTextTracker()
        let start = ContinuousClock.now
        let caption = ["That pattern runs through", "almost everything in Indochina,"]
        let first = tracker.ingest(caption, now: start)
        #expect(!first.contains { $0.1 })  // No unit ends between the two lines.
        let settled = tracker.ingest(caption, now: start + .milliseconds(200))
        let all = (first + settled).map(\.0).filter { !$0.isEmpty }.joined(separator: " ")
        #expect(all == "That pattern runs through almost everything in Indochina,")
        #expect(settled.last?.1 == true)
    }
}
