import Foundation

enum CaptionHistorySize: Int, CaseIterable, Identifiable {
    case recent = 12
    case thirty = 30
    case sixty = 60
    case all = 0

    var id: Int { rawValue }
    var title: String {
        self == .all ? AppText.localized(english: "All", korean: "전체", japanese: "すべて", chineseSimplified: "全部") : String(rawValue)
    }

    // 새 자막이 추가돼도 읽고 있던 페이지의 양쪽 경계를 그대로 보존한다.
    func range(count: Int, pinned: Range<Int>?) -> Range<Int> {
        guard self != .all else { return 0..<count }
        if let pinned, pinned.lowerBound < count {
            return pinned.clamped(to: 0..<count)
        }
        return max(0, count - rawValue)..<count
    }

    func earlier(than page: Range<Int>) -> Range<Int> {
        max(0, page.lowerBound - rawValue)..<page.lowerBound
    }

    func newer(than page: Range<Int>, count: Int) -> Range<Int> {
        page.upperBound..<min(count, page.upperBound + rawValue)
    }

    static let label = AppText.localized(
        english: "Captions per page", korean: "페이지당 발화 수", japanese: "ページごとの発話数", chineseSimplified: "每页显示条数"
    )
    static let detail = AppText.localized(
        english: "Browse earlier captions without stopping capture. All loads rows as you scroll.",
        korean: "캡처 중에도 이전 발화를 볼 수 있습니다. 전체를 선택하면 스크롤할 때 필요한 자막만 불러옵니다.",
        japanese: "録音中でも前の字幕を確認できます。「すべて」ではスクロールに合わせて行を読み込みます。",
        chineseSimplified: "采集期间也可查看之前的字幕。选择“全部”时按滚动位置加载。"
    )
    static let previous = AppText.localized(english: "Earlier captions", korean: "이전 자막", japanese: "前の字幕", chineseSimplified: "更早的字幕")
    static let next = AppText.localized(english: "Newer captions", korean: "다음 자막", japanese: "次の字幕", chineseSimplified: "较新的字幕")
}
