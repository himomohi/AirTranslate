import Foundation
import Testing
@testable import AirTranslate

struct CaptionHistorySizeTests {
    @Test func longBilingualUpdatesMatchFreshRenderingAfterEditsAndRetractions() {
        let source = String(repeating: "An earlier line.\n", count: 420)
        let translation = String(repeating: "앞에서 나온 긴 번역문입니다.\n", count: 380)
        let date = Date()
        var line = CaptionLine(sourceText: source, translatedText: translation, createdAt: date, isFinal: false)
        for (original, output) in [
            (source + "New.", translation),
            (source + "New.", translation + "첫 문장"),
            (source + "End.", translation + "끝 문장"),
            (source + "End.", ""),
            ("", translation + "👩🏽‍💻"),
            ("Short", "짧은 문장")
        ] {
            let fresh = CaptionLine(
                id: line.id, sourceText: original, translatedText: output, createdAt: date, isFinal: false
            )
            line = CaptionLine(
                id: line.id, sourceText: original, translatedText: output, createdAt: date, isFinal: false,
                usesLongSessionDisplay: true, reusingDisplayFrom: line
            )
            #expect(line == fresh)
        }
    }

    @Test func rangeClampsAndEarlierPageStaysStillWhileNewLinesArrive() {
        let size = CaptionHistorySize.recent
        #expect(size.range(count: 0, pinned: nil).isEmpty)
        #expect(size.range(count: 40, pinned: nil) == 28..<40)
        #expect(size.range(count: 40, pinned: 16..<28) == 16..<28)
        #expect(size.range(count: 50, pinned: 16..<28) == 16..<28)
        #expect(size.range(count: 3, pinned: 16..<28) == 0..<3)
        #expect(CaptionHistorySize.all.range(count: 3000, pinned: 16..<28) == 0..<3000)
        var viewport = CaptionFeedViewportState()
        viewport.pinnedPage = 16..<28
        viewport.returnToLatest()
        #expect(viewport.pinnedPage == nil && viewport.followState.shouldFollowUpdates)
    }

    @Test func shortFirstPageAndNewArrivalsDoNotDuplicateTurns() {
        let size = CaptionHistorySize.recent
        var page = size.range(count: 40, pinned: nil)
        var covered = Array(page)
        while page.lowerBound > 0 {
            page = size.earlier(than: page)
            covered = Array(page) + covered
        }
        #expect(covered == Array(0..<40))
        #expect(page == 0..<4)
        covered = Array(page)
        while page.upperBound < 42 {
            page = size.newer(than: page, count: 42)
            covered += page
        }
        #expect(covered == Array(0..<42))
        #expect(page == 40..<42)
    }

    @Test @MainActor func historyUsesTwelveUnlessExplicitlyChanged() throws {
        let name = "CaptionHistory.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        func make() -> TranslationSessionStore {
            TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] }, settingsDefaults: defaults)
        }
        let session = make()
        #expect(session.captionHistorySize == .recent)
        session.captionHistorySize = .all
        #expect(make().captionHistorySize == .all)
        defaults.set(-1, forKey: "captionHistorySize")
        #expect(make().captionHistorySize == .recent)
    }
}
