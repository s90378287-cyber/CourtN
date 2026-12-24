import Foundation
// Xcode(앱 모듈)와 `swift test`(계산 코드만) 둘 다에서 같은 테스트를 돌린다
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

enum Sample {
    static var seoul: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    /// 2026-12-28(월) 19:00 KST
    static let date = Date(timeIntervalSince1970: 1_798_452_000)

    static func players(_ count: Int) -> [Player] {
        let skills = [2.0, 3.0, 2.5, 3.5, 4.0, 1.5, 3.0, 2.5]
        return (0..<count).map { Player(name: "선수\($0 + 1)", gender: $0 % 2 == 0 ? .male : .female, skill: skills[$0 % skills.count]) }
    }
}
