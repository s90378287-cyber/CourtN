import Foundation

enum ShareFormat: String, CaseIterable, Hashable {
    case story, square

    var label: String { self == .story ? "세로 9:16" : "정사각 1:1" }
    var width: Double { 1080 }
    var height: Double { self == .story ? 1920 : 1080 }
}

/// 공유 이미지 한 장에 라운드를 몇 개씩 넣을지, 경기 칸을 얼마나 크게 그릴지. 글자가 작아지면 여러 장으로 나눈다.
struct SharePageLayout: Equatable {
    static let margin = 56.0
    static let headerHeight = 210.0
    static let footerHeight = 70.0
    static let roundSpacing = 22.0
    static let cellSpacing = 12.0
    /// 라운드 제목 줄(1R 19:00 · 휴식)
    static let roundHeaderHeight = 46.0
    static let minimumCellHeight = 104.0
    static let maximumCellHeight = 190.0

    var columns: Int
    var pages: [Range<Int>]
    var cellHeight: Double

    init(format: ShareFormat, roundCount: Int, courts: Int) {
        let courts = max(1, courts)
        columns = switch courts {
        case 1: 1
        case 2, 4: 2
        default: 3
        }
        let lines = Double((courts + columns - 1) / columns)
        let body = format.height - Self.margin * 2 - Self.headerHeight - Self.footerHeight
        func roundHeight(_ cell: Double) -> Double { Self.roundHeaderHeight + lines * cell + (lines - 1) * Self.cellSpacing }

        let perPage = max(1, Int((body + Self.roundSpacing) / (roundHeight(Self.minimumCellHeight) + Self.roundSpacing)))
        let pageCount = max(1, (roundCount + perPage - 1) / perPage)
        // 마지막 장만 텅 비지 않게 고르게 나눈다
        let base = roundCount / pageCount, extra = roundCount % pageCount
        var start = 0
        pages = (0..<pageCount).map { page in
            let size = base + (page < extra ? 1 : 0)
            defer { start += size }
            return start..<(start + size)
        }
        let most = Double(max(1, pages.first?.count ?? 1))
        let perRound = (body - (most - 1) * Self.roundSpacing) / most
        let fitted = (perRound - Self.roundHeaderHeight - (lines - 1) * Self.cellSpacing) / lines
        cellHeight = min(Self.maximumCellHeight, max(Self.minimumCellHeight, fitted))
    }
}
