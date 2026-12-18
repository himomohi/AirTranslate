import AppKit
import CoreGraphics
import Metal
import os
import ScreenCaptureKit
@preconcurrency import Vision

/// Watches one screen region (for example a video's subtitle strip) and reports new
/// caption words as they appear.
///
/// The region is captured every `interval` and read line by line. `ScreenTextTracker`
/// turns those reads into new words and caption units (a finished line or a pause), so
/// roll-up captions are neither repeated nor cut into small chunks. AirTranslate's own
/// windows are left out of the capture, so captions may sit on top of the watched region.
private let ocrLog = Logger(subsystem: "dev.appcaster.AirTranslate", category: "ScreenTextOCR")

@MainActor
final class ScreenTextReader {
    /// Logs every OCR read and committed word to the unified log, for diagnosing misreads.
    /// Off by default: it records whatever text is on screen. Turn on with
    /// `defaults write dev.appcaster.AirTranslate ScreenTextDebugLog -bool YES`.
    private let logsReads = UserDefaults.standard.bool(forKey: "ScreenTextDebugLog")
    private var lastLoggedLines: [String] = []
    /// New words (possibly "") and whether they end a caption unit.
    var onText: ((String, Bool) -> Void)?
    /// Called once when capturing keeps failing (for example the display went away).
    var onFailure: ((Error) -> Void)?
    /// Called when the user moves or resizes the region with the outline.
    var onRegionChanged: ((CGRect) -> Void)?
    /// Reads only white or yellow text (the usual subtitle colors), skipping other text
    /// that moves through the region.
    var subtitleColorsOnly = false
    /// Set once mixed-case dialogue was read: from then on short all-caps text (game HUD,
    /// signs) is skipped even when no dialogue is on screen. Videos with all-caps subtitles
    /// never set it.
    private var seenDialogue = false

    private(set) var region: CGRect
    private let interval: Duration
    private let recognitionLanguages: [String]
    private var tracker = ScreenTextTracker()
    private var loopTask: Task<Void, Never>?
    private var outline: ScreenTextRegionOutline?
    private var filter: SCContentFilter?
    private var configuration: SCStreamConfiguration?
    private var consecutiveFailures = 0
    /// Bumped on every region change, so a read of the previous region is dropped.
    private var regionRevision = 0

    init(region: CGRect, language: LanguageOption, interval: Duration = .milliseconds(100)) {
        self.region = region
        self.interval = interval
        recognitionLanguages = Self.visionLanguages(for: language)
    }

    func start() {
        guard loopTask == nil else { return }
        let outline = ScreenTextRegionOutline(region: region)
        outline.onChange = { [weak self] region in
            self?.setRegion(region)
            self?.onRegionChanged?(region)
        }
        outline.orderFrontRegardless()
        self.outline = outline
        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                let started = ContinuousClock.now
                guard let self else { return }
                await self.tick()
                try? await Task.sleep(until: started + self.interval, clock: .continuous)
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
        outline?.close()
        outline = nil
    }

    /// Reads `region` from the next frame on. The caption tracker is kept, so text already
    /// spoken is not repeated if it is still in the new region.
    func setRegion(_ region: CGRect) {
        guard region != self.region else { return }
        self.region = region
        regionRevision += 1
        filter = nil
        outline?.region = region
    }

    private func tick() async {
        do {
            if filter == nil {
                do {
                    try await prepareCapture()
                } catch is CancellationError {
                    return
                } catch {
                    // Setting up asks macOS for screen access, and each refused attempt can
                    // show another permission prompt: give up at once instead of retrying.
                    fail(with: error)
                    return
                }
                // The region changed while setting up: set up again next time.
                guard filter != nil else { return }
            }
            let revision = regionRevision
            let started = ContinuousClock.now
            let image = try await captureFrame()
            consecutiveFailures = 0
            let captured = ContinuousClock.now
            let languages = recognitionLanguages
            let colorsOnly = subtitleColorsOnly
            let dropsLabels = seenDialogue
            // Vision takes ~40 ms here, so every frame is read; no change detection to miss words.
            let lines = await Task.detached(priority: .userInitiated) { () -> [String] in
                do {
                    return try Self.recognizeLines(
                        in: image, languages: languages, subtitleColorsOnly: colorsOnly, dropsLabels: dropsLabels
                    )
                } catch {
                    ocrLog.error("Vision text recognition failed: \(String(describing: error), privacy: .private)")
                    return []
                }
            }.value
            // The region changed while this frame was read: it shows the old region.
            guard !Task.isCancelled, revision == regionRevision else { return }
            if !seenDialogue { seenDialogue = lines.contains(where: Self.isDialogue) }
            let finished = ContinuousClock.now
            if logsReads, finished - started > .milliseconds(300) {
                ocrLog.notice("slow pass: capture \(String(describing: captured - started), privacy: .public), OCR \(String(describing: finished - captured), privacy: .public)")
            }
            if logsReads, lines != lastLoggedLines {
                lastLoggedLines = lines
                ocrLog.notice("read: \(lines.joined(separator: " | "), privacy: .public)")
            }
            for (text, endsUnit) in tracker.ingest(lines, now: .now) {
                if logsReads {
                    ocrLog.notice("commit\(endsUnit ? " ⏎" : "", privacy: .public): \(text, privacy: .public)")
                }
                onText?(text, endsUnit)
            }
        } catch is CancellationError {
            return
        } catch {
            if Self.isPermissionDenial(error) {
                fail(with: error)
                return
            }
            consecutiveFailures += 1
            // A display or window may have changed: rebuild once, but not on every failure.
            if consecutiveFailures == 2 { filter = nil }
            if consecutiveFailures >= 5 { fail(with: error) }
        }
    }

    private func fail(with error: Error) {
        guard loopTask != nil else { return }
        stop()
        onFailure?(error)
    }

    nonisolated static func isPermissionDenial(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == SCStreamErrorDomain && error.code == SCStreamError.Code.userDeclined.rawValue
    }

    // MARK: - Capture

    private func captureFrame() async throws -> CGImage {
        guard let filter, let configuration else { throw ScreenTextReaderError.captureFailed }
        return try await Self.withTimeout(.seconds(2)) {
            try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        }
    }

    /// Gives up on a capture that never returns, which would otherwise stall reading.
    /// (Unlike a task group, this does not wait for an operation that ignores cancellation.)
    private static func withTimeout<T: Sendable>(
        _ limit: Duration, _ operation: @escaping @MainActor () async throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            var finished = false
            let finish: @MainActor (Result<T, Error>) -> Void = { result in
                guard !finished else { return }
                finished = true
                continuation.resume(with: result)
            }
            let work = Task { @MainActor in
                do { finish(.success(try await operation())) } catch { finish(.failure(error)) }
            }
            Task { @MainActor in
                try? await Task.sleep(for: limit)
                work.cancel()
                finish(.failure(ScreenTextReaderError.captureFailed))
            }
        }
    }

    private func prepareCapture() async throws {
        let region = region
        let center = CGPoint(x: region.midX, y: region.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main,
              let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else { throw ScreenTextReaderError.noDisplay }

        let clipped = screen.frame.intersection(region)
        guard !clipped.isNull, clipped.width >= 4, clipped.height >= 4 else { throw ScreenTextReaderError.invalidRegion }

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw ScreenTextReaderError.noDisplay
        }
        let ownApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        let config = SCStreamConfiguration()
        config.sourceRect = Self.sourceRect(clipped, on: screen.frame)
        // Point resolution: subtitle text reads as well as at 2x, with fewer misreads
        // (SpeechDock measured "Donit" at 2x vs "Don't" at 1x).
        config.width = Int(ceil(clipped.width))
        config.height = Int(ceil(clipped.height))
        config.showsCursor = false

        guard region == self.region else { return }
        filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
        configuration = config
    }

    /// Converts a global AppKit rect (bottom-left origin) into the display's top-left coordinates.
    nonisolated static func sourceRect(_ region: CGRect, on screenFrame: CGRect) -> CGRect {
        CGRect(x: region.minX - screenFrame.minX, y: screenFrame.maxY - region.maxY,
               width: region.width, height: region.height)
    }

    // MARK: - Recognition

    /// Vision language codes for `language`, or [] to let Vision detect it.
    nonisolated static func visionLanguages(
        for language: LanguageOption,
        supported: [String] = supportedVisionLanguages()
    ) -> [String] {
        if supported.contains(language.id) { return [language.id] }
        let code = Locale.Language(identifier: language.id).languageCode?.identifier ?? language.id
        let wanted = code == "zh" ? "zh-Hans" : code
        if let match = supported.first(where: { $0 == wanted || $0.hasPrefix(wanted + "-") }) { return [match] }
        return []
    }

    private nonisolated static func supportedVisionLanguages() -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        return (try? request.supportedRecognitionLanguages()) ?? []
    }

    /// A recognized piece of text with its box in normalized image coordinates (origin bottom-left).
    struct TextBox: Equatable {
        var text: String
        var box: CGRect
    }

    private nonisolated static let needsCPU = MTLCreateSystemDefaultDevice() == nil

    /// Caption lines top to bottom, without lines cut off at the region's edge.
    nonisolated static func recognizeLines(
        in image: CGImage, languages: [String], subtitleColorsOnly: Bool = false, dropsLabels: Bool = false,
        useCPU: Bool = needsCPU
    ) throws -> [String] {
        // Subtitles only: OCR reads a mask where white or yellow pixels are white and the rest
        // black, so moving backgrounds and other text cannot confuse it.
        let pixels = subtitleColorsOnly ? RGBAPixels(image) : nil
        if subtitleColorsOnly, pixels == nil { return [] }
        guard let input = pixels.map({ $0.subtitleMask() }) ?? image else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if languages.isEmpty {
            request.automaticallyDetectsLanguage = true
        } else {
            request.recognitionLanguages = languages
        }
        if useCPU {
            // Pinning the accurate model to CPU can still yield no observations
            // on virtual Macs. Vision's fast recognizer runs entirely on CPU.
            if !languages.isEmpty {
                request.recognitionLevel = .fast
                let supported = try request.supportedRecognitionLanguages()
                if !languages.allSatisfy(supported.contains) { request.recognitionLevel = .accurate }
            }
            for (stage, devices) in try request.supportedComputeStageDevices {
                for case .cpu(let cpu) in devices { request.setComputeDevice(.cpu(cpu), for: stage) }
            }
        }
        try VNImageRequestHandler(cgImage: input, options: [:]).perform([request])
        let boxes = (request.results ?? []).compactMap { observation -> TextBox? in
            guard observation.confidence >= 0.3, let text = observation.topCandidates(1).first?.string else { return nil }
            return TextBox(text: text, box: observation.boundingBox)
        }
        guard let pixels else { return captionLines(from: boxes, dropsLabels: dropsLabels) }
        // A box mostly white in the mask is dark text on a bright background, not a subtitle.
        return captionLines(from: boxes.filter { hasSubtitleColor(pixels, in: $0.box) }, dropsLabels: dropsLabels)
    }

    /// Whether white or yellow pixels cover a share of `box` (normalized, origin bottom-left)
    /// that looks like letter strokes: enough to be the text itself, not so much that the
    /// text sits on a bright background.
    nonisolated static func hasSubtitleColor(_ pixels: RGBAPixels, in box: CGRect) -> Bool {
        let width = Double(pixels.width), height = Double(pixels.height)
        let x0 = max(0, Int(box.minX * width)), x1 = min(pixels.width, Int(ceil(box.maxX * width)))
        let y0 = max(0, Int((1 - box.maxY) * height)), y1 = min(pixels.height, Int(ceil((1 - box.minY) * height)))
        guard x1 > x0, y1 > y0 else { return false }
        var matching = 0
        for y in y0..<y1 {
            for x in x0..<x1 {
                let i = (y * pixels.width + x) * 4
                if isSubtitleColor(pixels.bytes[i], pixels.bytes[i + 1], pixels.bytes[i + 2]) { matching += 1 }
            }
        }
        let share = Double(matching) / Double((x1 - x0) * (y1 - y0))
        return share >= 0.03 && share <= 0.6
    }

    /// White (light, unsaturated) or subtitle yellow.
    nonisolated static func isSubtitleColor(_ red: UInt8, _ green: UInt8, _ blue: UInt8) -> Bool {
        let r = Int(red), g = Int(green), b = Int(blue)
        let white = min(r, g, b) >= 200 && max(r, g, b) - min(r, g, b) <= 40
        let yellow = r >= 190 && g >= 160 && b <= 140 && r - b >= 80 && abs(r - g) <= 70
        return white || yellow
    }

    /// Groups boxes into rows (top to bottom, left to right) and keeps only caption-like text:
    /// - boxes whose height is far from the caption height (taken from boxes with 3+ words)
    ///   are video graphics, and all-caps snippets are titles or map labels;
    /// - a box sitting well apart from the caption on the same row is not part of it;
    /// - a row that touches the top or bottom edge while shorter than the tallest row is a
    ///   line scrolled half out.
    /// With `dropsLabels`, short all-caps text is skipped even without dialogue next to it.
    nonisolated static func captionLines(from boxes: [TextBox], dropsLabels: Bool = false) -> [String] {
        let boxes = boxes.filter { looksLikeWords($0.text) }
        let wordy = boxes.filter { $0.text.split(separator: " ").count >= 3 }.map(\.box.height).sorted()
        let captionHeight = wordy.isEmpty ? nil : wordy[wordy.count / 2]
        // Drop all-caps snippets only next to normal dialogue, so all-caps subtitles still work.
        let hasDialogue = dropsLabels || boxes.contains { isDialogue($0.text) }
        let candidates = boxes.filter { box in
            if hasDialogue, isLabel(box.text) { return false }
            guard let captionHeight else { return true }
            return box.box.height > captionHeight * 0.75 && box.box.height < captionHeight * 1.35
        }
        var rows: [[TextBox]] = []
        for box in candidates.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.last, abs(last.box.midY - box.box.midY) < last.box.height / 2 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        rows = rows.map(mainRun)
        let tallest = rows.map { $0.map(\.box.height).max() ?? 0 }.max() ?? 0
        return rows.compactMap { row in
            let minY = row.map(\.box.minY).min() ?? 0
            let maxY = row.map(\.box.maxY).max() ?? 0
            let height = row.map(\.box.height).max() ?? 0
            let touchesEdge = minY < 0.02 || maxY > 0.98
            if touchesEdge, height < tallest * 0.85 { return nil }
            return row.map(\.text).joined(separator: " ")
        }
    }

    /// The horizontally adjacent boxes around the longest one (gaps under 1.5 line heights).
    private nonisolated static func mainRun(_ row: [TextBox]) -> [TextBox] {
        let sorted = row.sorted { $0.box.minX < $1.box.minX }
        var runs: [[TextBox]] = []
        for box in sorted {
            if let last = runs.last?.last, box.box.minX - last.box.maxX < last.box.height * 1.5 {
                runs[runs.count - 1].append(box)
            } else {
                runs.append([box])
            }
        }
        return runs.max { $0.map(\.text.count).reduce(0, +) < $1.map(\.text.count).reduce(0, +) } ?? sorted
    }

    /// Text that is mostly words, not HUD numbers or symbols ("T→1,10 91,10", "19-39 1552"):
    /// at least 60% of its pieces are made of letters, and one has two letters or more.
    nonisolated static func looksLikeWords(_ text: String) -> Bool {
        let pieces = text.split(whereSeparator: \.isWhitespace)
        let words = pieces.map { $0.trimmingCharacters(in: .punctuationCharacters.union(.symbols)) }
            .filter { !$0.isEmpty && $0.allSatisfy { $0.isLetter || "'’-".contains($0) } }
        return !pieces.isEmpty && words.count * 5 >= pieces.count * 3
            && words.contains { $0.filter(\.isLetter).count >= 2 }
    }

    /// Three or more words that are not an all-caps label.
    nonisolated static func isDialogue(_ text: String) -> Bool {
        !isLabel(text) && text.split(separator: " ").count >= 3
    }

    /// Short all-caps text (CHINA, MOUNTAIN RANGES RANKED) is a label, not dialogue.
    private nonisolated static func isLabel(_ text: String) -> Bool {
        let letters = text.filter(\.isLetter)
        return letters.count >= 2 && letters == letters.uppercased() && text.split(separator: " ").count <= 5
    }
}

/// An image as 8-bit RGBA, top row first.
struct RGBAPixels: Equatable {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init?(_ image: CGImage) {
        let width = image.width, height = image.height
        self.width = width
        self.height = height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
    }

    /// White where the pixel is a subtitle color, black elsewhere.
    func subtitleMask() -> CGImage? {
        var mask = [UInt8](repeating: 0, count: width * height)
        for index in mask.indices {
            let i = index * 4
            if ScreenTextReader.isSubtitleColor(bytes[i], bytes[i + 1], bytes[i + 2]) { mask[index] = 255 }
        }
        guard let provider = CGDataProvider(data: Data(mask) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}

enum ScreenTextReaderError: LocalizedError {
    case captureFailed
    case noDisplay
    case invalidRegion

    var errorDescription: String? { AppText.screenTextCaptureFailed }
}

// MARK: - Caption tracking

/// Turns per-frame caption lines into newly appeared words and caption units.
///
/// Committed words form a rolling transcript. Each frame is aligned against its tail with
/// fuzzy word matching (one misread word does not break the match), so roll-up captions
/// only yield their new words. A word is committed as soon as another word follows it;
/// the last word on screen waits until the frame has settled: briefly for a caption that
/// popped on whole, longer for a line still growing word by word (roll-up).
/// A unit ends when the bottom line scrolls up (a new line starts) or the text pauses, so a
/// two-line pop-on caption stays one unit.
struct ScreenTextTracker {
    /// Settle time for a line growing word by word (roll-up captions).
    static let settleDelay: Duration = .milliseconds(500)
    /// Settle time for a caption that appeared whole: one confirming read.
    static let popOnSettleDelay: Duration = .milliseconds(150)
    /// Blank this long before a caption shown again counts as new text; shorter blanks are
    /// missed reads or flicker.
    static let repeatAfterBlank: Duration = .milliseconds(1500)
    /// Words remembered to recognize text already read: a whole screen of dense text.
    private static let transcriptLimit = 400

    private(set) var transcript: [String] = []
    private var lastFrame: [String] = []
    private var lastRows: [String] = []
    private var settle = ScreenTextTracker.settleDelay
    /// Words of the last frame not committed yet (the last word, until it settles).
    private var uncommitted: [String] = []
    private var lastChange = ContinuousClock.now
    private var signaledPause = true
    /// Leading words of `lastFrame` already committed, so an unchanged frame resumes there
    /// even after its first words have left the bounded transcript.
    private var frameProgress = 0
    /// Leading words of `lastFrame` that two reads in a row agree on. Only these are
    /// committed: a misread changes from frame to frame and never gets confirmed.
    private var confirmed = 0
    /// The last frame with text and when it was read. A blank read between two reads of a
    /// caption is a common OCR miss, so a read is confirmed against this one, not the blank.
    private var lastText: [String] = []
    private var lastTextAt = ContinuousClock.now
    /// How long a read with text stays usable to confirm the next one across blank reads.
    static let confirmAcrossBlank: Duration = .milliseconds(1000)

    mutating func ingest(_ lines: [String], now: ContinuousClock.Instant) -> [(String, Bool)] {
        let rows = lines.map { $0.split(whereSeparator: \.isWhitespace).map(String.init) }.filter { !$0.isEmpty }
        let frame = rows.flatMap { $0 }
        var scrolled = false
        var out: [(String, Bool)] = []
        let known: Int
        if frame != lastFrame {
            // A frame sharing words with the previous one is a growing or scrolling line;
            // one with nothing in common popped on whole.
            let continues = !lastFrame.isEmpty && Self.overlap(lastFrame, frame) > 0
            settle = continues ? Self.settleDelay : Self.popOnSettleDelay
            // The previous bottom line now sits above the bottom: it scrolled up.
            if let previousBottom = lastRows.last.map(Self.normalizedLine), !previousBottom.isEmpty {
                scrolled = lines.dropLast().contains { Self.normalizedLine($0).hasPrefix(previousBottom) }
            }
            let pending = confirmedUncommitted
            let previousFrame = lastFrame, previousProgress = frameProgress
            if !continues, !frame.isEmpty, !pending.isEmpty,
               frame.prefix(pending.count).map(Self.normalized) != pending.map(Self.normalized) {
                // A different caption replaced this one before its last word settled.
                out.append((commit(pending), true))
                uncommitted = []
            }
            let reference = lastFrame.isEmpty && now - lastTextAt <= Self.confirmAcrossBlank ? lastText : lastFrame
            confirmed = reference == frame ? frame.count : (reference.isEmpty ? 0 : Self.overlap(reference, frame))
            lastFrame = frame
            lastRows = lines
            lastChange = now
            signaledPause = false
            if frame.isEmpty {
                // The caption cleared: whatever was still pending is complete.
                let rest = pending
                uncommitted = []
                frameProgress = 0
                return [(commit(rest), true)]
            }
            // Words of this caption committed from the previous read stay committed when only
            // its end changed ("Suit yoursel" after "Suit yourself").
            let carried = Self.overlap(Array(previousFrame.prefix(previousProgress)), frame, fromStart: true)
            known = max(Self.overlap(transcript, frame), carried)
        } else if frame.isEmpty {
            // Blank for longer than a missed read: a caption shown again is new text.
            if now - lastChange >= Self.repeatAfterBlank { transcript = [] }
            return []
        } else {
            known = frameProgress
            confirmed = frame.count
        }

        let stable = now - lastChange >= settle
        let bottomStart = frame.count - (rows.last?.count ?? 0)
        let commitEnd = max(known, min(stable ? frame.count : frame.count - 1, confirmed))

        if known < bottomStart {
            // Upper lines are complete; they end a unit only if they scrolled up.
            out.append((commit(Array(frame[known..<min(bottomStart, commitEnd)])), scrolled))
        } else if scrolled, known == bottomStart, commitEnd > bottomStart {
            // A new bottom line started after a line that scrolled up.
            out.append(("", true))
        }
        let start = max(known, bottomStart)
        if start < commitEnd {
            out.append((commit(Array(frame[start..<commitEnd])), false))
        }
        frameProgress = max(commitEnd, known)
        uncommitted = Array(frame[frameProgress...])
        lastText = frame
        lastTextAt = now
        if stable, !signaledPause {
            signaledPause = true
            out.append(("", true))
        }
        return out.filter { !$0.0.isEmpty || $0.1 }
    }

    /// Words of the last frame still to commit that two reads agreed on.
    private var confirmedUncommitted: [String] {
        Array(uncommitted.prefix(max(0, confirmed - frameProgress)))
    }

    private mutating func commit(_ words: [String]) -> String {
        transcript.append(contentsOf: words)
        if transcript.count > Self.transcriptLimit { transcript.removeFirst(transcript.count - Self.transcriptLimit) }
        return words.joined(separator: " ")
    }

    /// How many leading words of `frame` are already in the transcript. The match may sit at
    /// the end of the transcript (roll-up) or earlier (text scrolled, re-wrapped or briefly
    /// misread), so text already read is not read again.
    /// Words are compared as punctuation-split tokens, so OCR gluing or splitting words at a
    /// period ("shut.the" vs "shut the") does not shift the alignment.
    /// With `fromStart`, `transcript` and `frame` start the same way: any match counts.
    static func overlap(_ transcript: [String], _ frame: [String], fromStart: Bool = false) -> Int {
        let tail = transcript.suffix(transcriptLimit).flatMap(tokens)
        var words: [String] = []
        var wordEnds: [Int] = []
        for word in frame {
            words += tokens(word)
            wordEnds.append(words.count)
        }
        guard !tail.isEmpty, !words.isEmpty else { return 0 }
        var best = 0
        let starts = fromStart ? Array(tail.indices.prefix(1)) : Array(tail.indices)
        for start in starts where similar(tail[start], words[0]) {
            let length = matchedLength(tail[start...], words)
            let reachesEnd = start + length == tail.count
            let accepted = fromStart
                || (reachesEnd && (length >= 2 || words.count == 1))
                || (length == words.count && length >= 2)
                || length >= 4
            if accepted { best = max(best, extended(tail, from: start + length, words, matched: length)) }
            if best == words.count { break }
        }
        guard best > 0 else { return 0 }
        return wordEnds.prefix { $0 <= best }.count
    }

    /// Carries a match past a few transcript words the frame skips, such as a misread kept in
    /// the transcript ("forger sround") before the correct read ("to get around"): frame
    /// words found in order just after the match were already read.
    private static func extended(_ tail: [String], from: Int, _ words: [String], matched: Int) -> Int {
        var position = from, matched = matched, skipped = 0
        while matched < words.count, position < tail.count {
            if similar(tail[position], words[matched]) {
                matched += 1
            } else if skipped < 3 {
                skipped += 1
            } else {
                break
            }
            position += 1
        }
        return matched
    }

    /// Longest run of `words` matching `tail` from its start, allowing one misread word in four.
    private static func matchedLength(_ tail: ArraySlice<String>, _ words: [String]) -> Int {
        var best = 0
        var misses = 0
        for (offset, pair) in zip(tail, words).enumerated() {
            if similar(pair.0, pair.1) {
                if misses <= (offset + 1) / 4 { best = offset + 1 }
            } else {
                misses += 1
                if misses > (words.count + 3) / 4 { break }
            }
        }
        return best
    }

    private static func similar(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        guard a.count >= 4, b.count >= 4, abs(a.count - b.count) <= 1 else { return false }
        return editDistance(Array(a), Array(b)) <= 1
    }

    private static func normalizedLine(_ line: String) -> String {
        line.split(whereSeparator: \.isWhitespace).map { normalized(String($0)) }.joined(separator: " ")
    }

    /// Apostrophes are dropped rather than split on, so a misread contraction ("didn'?" vs
    /// "didn't") stays one similar word instead of shifting the alignment.
    private static func tokens(_ word: String) -> [String] {
        word.lowercased().filter { !"'’‘`".contains($0) }
            .split { $0.isPunctuation || $0.isWhitespace }.map(String.init)
    }

    private static func normalized(_ word: String) -> String {
        word.lowercased().trimmingCharacters(in: .punctuationCharacters)
    }

    private static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        var previous = Array(0...b.count)
        var current = previous
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}

// MARK: - Region

/// The watched region, in global AppKit screen coordinates (origin bottom-left).
enum ScreenTextRegion {
    static let minimumSize = CGSize(width: 40, height: 16)
    private static let defaultsKey = "screenTextRegion"

    static func saved(in defaults: UserDefaults = .standard) -> CGRect? {
        guard let values = defaults.array(forKey: defaultsKey) as? [Double], values.count == 4,
              values[2] > 0, values[3] > 0
        else { return nil }
        return CGRect(x: values[0], y: values[1], width: values[2], height: values[3])
    }

    static func save(_ region: CGRect, in defaults: UserDefaults = .standard) {
        defaults.set([region.minX, region.minY, region.width, region.height].map(Double.init), forKey: defaultsKey)
    }

    /// Whether enough of `region` lies on the screen holding its center to be read.
    static func isOnScreen(_ region: CGRect, screens: [CGRect]) -> Bool {
        let center = CGPoint(x: region.midX, y: region.midY)
        guard let screen = screens.first(where: { $0.contains(center) }) else { return false }
        let visible = screen.intersection(region)
        return visible.width >= minimumSize.width && visible.height >= minimumSize.height
    }

    /// `region` moved (and shrunk if needed) into the screen holding its center, or the
    /// nearest screen, and at least `minimumSize`.
    static func fitted(_ region: CGRect, screens: [CGRect]) -> CGRect {
        let center = CGPoint(x: region.midX, y: region.midY)
        func distance(_ screen: CGRect) -> CGFloat {
            hypot(max(screen.minX - center.x, 0, center.x - screen.maxX),
                  max(screen.minY - center.y, 0, center.y - screen.maxY))
        }
        guard let screen = screens.min(by: { distance($0) < distance($1) }) else { return region }
        let width = min(max(region.width, minimumSize.width), screen.width)
        let height = min(max(region.height, minimumSize.height), screen.height)
        return CGRect(x: min(max(region.minX, screen.minX), screen.maxX - width),
                      y: min(max(region.minY, screen.minY), screen.maxY - height),
                      width: width, height: height)
    }

    /// The readable part of `region` on the display holding its center, or the largest
    /// readable intersection if the center is outside those intersections.
    static func clipped(_ region: CGRect, screens: [CGRect]) -> CGRect? {
        let center = CGPoint(x: region.midX, y: region.midY)
        let visible = screens.map { $0.intersection(region) }.filter {
            $0.width >= minimumSize.width && $0.height >= minimumSize.height
        }
        return visible.first { $0.contains(center) }
            ?? visible.max { $0.width * $0.height < $1.width * $1.height }
    }

    struct Edges: OptionSet {
        let rawValue: Int
        static let left = Edges(rawValue: 1)
        static let right = Edges(rawValue: 2)
        static let bottom = Edges(rawValue: 4)
        static let top = Edges(rawValue: 8)
    }

    /// `region` with `edges` dragged by `delta` (no edges: the whole region moves),
    /// never smaller than `minimumSize`.
    static func adjusted(_ region: CGRect, edges: Edges, by delta: CGVector) -> CGRect {
        guard !edges.isEmpty else { return region.offsetBy(dx: delta.dx, dy: delta.dy) }
        var minX = region.minX, maxX = region.maxX, minY = region.minY, maxY = region.maxY
        if edges.contains(.left) { minX = min(minX + delta.dx, maxX - minimumSize.width) }
        if edges.contains(.right) { maxX = max(maxX + delta.dx, minX + minimumSize.width) }
        if edges.contains(.bottom) { minY = min(minY + delta.dy, maxY - minimumSize.height) }
        if edges.contains(.top) { maxY = max(maxY + delta.dy, minY + minimumSize.height) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// The edges `point` grabs when within `margin` of the region's border, or nil.
    static func edges(at point: CGPoint, of region: CGRect, margin: CGFloat) -> Edges? {
        guard region.insetBy(dx: -margin, dy: -margin).contains(point),
              !region.insetBy(dx: margin, dy: margin).contains(point)
        else { return nil }
        var edges: Edges = []
        if point.x < region.minX + margin { edges.insert(.left) } else if point.x > region.maxX - margin { edges.insert(.right) }
        if point.y < region.minY + margin { edges.insert(.bottom) } else if point.y > region.maxY - margin { edges.insert(.top) }
        return edges.isEmpty ? nil : edges
    }
}

// MARK: - Region outline

/// Dashed frame showing which region is being watched. It is click-through, except for a
/// grab handle that moves the region and its edges and corners, which resize it.
private final class ScreenTextRegionOutline: NSPanel {
    private static let margin: CGFloat = 6
    private static let handleSize = CGSize(width: 44, height: 14)

    /// Called with the new region when a move or resize ends.
    var onChange: ((CGRect) -> Void)?
    var region: CGRect { didSet { layout() } }
    private var handleAbove = true
    private var drag: (edges: ScreenTextRegion.Edges, start: CGPoint, region: CGRect)?
    private var hovered: ScreenTextRegion.Edges?
    private var mouseTimer: Timer?

    init(region: CGRect) {
        self.region = region
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        contentView = OutlineView(owner: self)
        layout()
        // Only the handle and edges take clicks: follow the mouse to switch hit testing,
        // since a click-through window gets no mouse events to track it with.
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateHitTesting() }
        }
        RunLoop.main.add(timer, forMode: .common)
        mouseTimer = timer
    }

    override func close() {
        mouseTimer?.invalidate()
        mouseTimer = nil
        super.close()
    }

    private var handleRect: CGRect {
        let size = Self.handleSize
        let y = handleAbove ? region.maxY + 4 : region.minY - 4 - size.height
        return CGRect(x: region.midX - size.width / 2, y: y, width: size.width, height: size.height)
    }

    private func layout() {
        // Put the handle below the region when there is no room above it.
        let top = CGPoint(x: region.midX, y: region.maxY)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(top) }) {
            handleAbove = region.maxY + 4 + Self.handleSize.height <= screen.frame.maxY
        }
        setFrame(region.insetBy(dx: -Self.margin, dy: -Self.margin).union(handleRect), display: true)
        contentView?.needsDisplay = true
    }

    /// What a press at `point` grabs: [] for the handle (move), edges to resize, nil for nothing.
    private func grab(at point: CGPoint) -> ScreenTextRegion.Edges? {
        handleRect.contains(point) ? [] : ScreenTextRegion.edges(at: point, of: region, margin: Self.margin)
    }

    private func updateHitTesting() {
        guard drag == nil else { return }
        let grab = grab(at: NSEvent.mouseLocation)
        ignoresMouseEvents = grab == nil
        if grab != hovered {
            hovered = grab
            (grab.map(Self.cursor) ?? .arrow).set()
        }
    }

    private static func cursor(for edges: ScreenTextRegion.Edges) -> NSCursor {
        let position: NSCursor.FrameResizePosition? = switch edges {
        case [.top]: .top
        case [.bottom]: .bottom
        case [.left]: .left
        case [.right]: .right
        case [.top, .left]: .topLeft
        case [.top, .right]: .topRight
        case [.bottom, .left]: .bottomLeft
        case [.bottom, .right]: .bottomRight
        default: nil
        }
        return position.map { NSCursor.frameResize(position: $0, directions: .all) } ?? .openHand
    }

    fileprivate func beginDrag() {
        let point = NSEvent.mouseLocation
        guard let edges = grab(at: point) else { return }
        drag = (edges, point, region)
        if edges.isEmpty { NSCursor.closedHand.set() }
    }

    fileprivate func continueDrag() {
        guard let drag else { return }
        let point = NSEvent.mouseLocation
        region = ScreenTextRegion.adjusted(
            drag.region, edges: drag.edges, by: CGVector(dx: point.x - drag.start.x, dy: point.y - drag.start.y)
        )
    }

    fileprivate func endDrag() {
        guard let drag else { return }
        continueDrag()
        self.drag = nil
        hovered = nil
        let screens = NSScreen.screens.map(\.frame)
        if drag.edges.isEmpty {
            region = ScreenTextRegion.fitted(region, screens: screens)
        } else {
            region = ScreenTextRegion.clipped(region, screens: screens) ?? drag.region
        }
        if region != drag.region { onChange?(region) }
    }

    private final class OutlineView: NSView {
        private unowned let owner: ScreenTextRegionOutline

        init(owner: ScreenTextRegionOutline) {
            self.owner = owner
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { owner.beginDrag() }
        override func mouseDragged(with event: NSEvent) { owner.continueDrag() }
        override func mouseUp(with event: NSEvent) { owner.endDrag() }

        override func draw(_ dirtyRect: NSRect) {
            // The window is transparent: erase the previous frame, or a moved outline and
            // handle stay on screen as a second box.
            NSColor.clear.set()
            dirtyRect.fill(using: .copy)
            let orange = NSColor.systemOrange.withAlphaComponent(0.85)
            let frame = owner.convertFromScreen(owner.region).insetBy(dx: -2.5, dy: -2.5)
            let path = NSBezierPath(roundedRect: frame, xRadius: 4, yRadius: 4)
            path.lineWidth = 2
            path.setLineDash([6, 4], count: 2, phase: 0)
            orange.setStroke()
            path.stroke()

            let handle = owner.convertFromScreen(owner.handleRect)
            orange.setFill()
            NSBezierPath(roundedRect: handle, xRadius: handle.height / 2, yRadius: handle.height / 2).fill()
            NSColor.white.setFill()
            for offset in [-3.0, 0, 3.0] {
                NSBezierPath(rect: CGRect(x: handle.midX - 9, y: handle.midY + offset - 0.5, width: 18, height: 1)).fill()
            }
        }
    }
}

// MARK: - Region picker

/// Full-screen overlay for dragging out the region to watch. Esc or a click cancels.
final class ScreenTextRegionPicker: NSWindow {
    var onPicked: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?

    init() {
        let frame = NSScreen.screens.reduce(CGRect.null) { $0.union($1.frame) }
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = PickerView(frame: CGRect(origin: .zero, size: frame.size))
        view.onFinish = { [weak self] rect in self?.finish(rect) }
        contentView = view
    }

    func begin() {
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        makeFirstResponder(contentView)
        NSCursor.crosshair.push()
    }

    func end() {
        NSCursor.pop()
        orderOut(nil)
    }

    private func finish(_ rect: CGRect?) {
        end()
        guard let rect,
              let region = ScreenTextRegion.clipped(convertToScreen(rect), screens: NSScreen.screens.map(\.frame))
        else {
            onCancel?()
            return
        }
        onPicked?(region)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish(nil) } else { super.keyDown(with: event) }
    }

    override var canBecomeKey: Bool { true }

    private final class PickerView: NSView {
        var onFinish: ((CGRect?) -> Void)?
        private var start: NSPoint?
        private var current: NSPoint?

        override var acceptsFirstResponder: Bool { true }

        private var selection: CGRect? {
            guard let start, let current else { return nil }
            return CGRect(x: min(start.x, current.x), y: min(start.y, current.y),
                          width: abs(start.x - current.x), height: abs(start.y - current.y))
        }

        override func draw(_ dirtyRect: NSRect) {
            NSColor.black.withAlphaComponent(0.3).setFill()
            bounds.fill()
            guard let selection else {
                drawHint()
                return
            }
            NSColor.clear.setFill()
            selection.fill(using: .copy)
            NSColor.systemOrange.withAlphaComponent(0.15).setFill()
            selection.fill()
            let border = NSBezierPath(rect: selection)
            border.lineWidth = 1.5
            border.setLineDash([5, 3], count: 2, phase: 0)
            NSColor.white.setStroke()
            border.stroke()
        }

        private func drawHint() {
            let text = NSAttributedString(string: AppText.screenTextPickRegionHint, attributes: [
                .font: NSFont.systemFont(ofSize: 20, weight: .medium),
                .foregroundColor: NSColor.white,
            ])
            let size = text.size()
            // Center on the screen under the mouse, not the union of all screens.
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
            let screenFrame = window.map { w in screen.map { w.convertFromScreen($0.frame) } ?? bounds } ?? bounds
            let pill = CGRect(x: screenFrame.midX - size.width / 2 - 20, y: screenFrame.midY - size.height / 2 - 14,
                              width: size.width + 40, height: size.height + 28)
            NSColor.black.withAlphaComponent(0.65).setFill()
            NSBezierPath(roundedRect: pill, xRadius: 14, yRadius: 14).fill()
            text.draw(at: CGPoint(x: pill.minX + 20, y: pill.minY + 14))
        }

        override func mouseDown(with event: NSEvent) {
            start = convert(event.locationInWindow, from: nil)
            current = start
            needsDisplay = true
        }

        override func mouseDragged(with event: NSEvent) {
            current = convert(event.locationInWindow, from: nil)
            needsDisplay = true
        }

        override func mouseUp(with event: NSEvent) {
            current = convert(event.locationInWindow, from: nil)
            let picked = selection
            start = nil
            current = nil
            onFinish?(picked)
        }
    }
}
