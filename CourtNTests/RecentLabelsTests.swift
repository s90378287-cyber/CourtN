import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class RecentLabelsTests: XCTestCase {
    /// 테스트마다 새로 만든 빈 저장 공간
    private func fresh() throws -> RecentLabels {
        let name = "recent-labels-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return RecentLabels(defaults: defaults)
    }

    func testEmptyOnFirstLaunch() throws {
        XCTAssertEqual(try fresh().all, [])
    }

    func testNewLabelGoesFirstAndOnlyFiveAreKept() throws {
        let recent = try fresh()
        recent.add("그립")
        recent.add("얼음")
        XCTAssertEqual(recent.all, ["얼음", "그립"])
        ["테이프", "커피", "김밥", "수건"].forEach(recent.add)
        XCTAssertEqual(recent.all, ["수건", "김밥", "커피", "테이프", "얼음"])
        XCTAssertEqual(RecentLabels(defaults: recent.defaults).all, recent.all)
    }

    func testSameLabelMovesToFrontWithoutDuplicate() throws {
        let recent = try fresh()
        ["Grip", "얼음", "커피"].forEach(recent.add)
        recent.add("  grip ")
        XCTAssertEqual(recent.all, ["grip", "커피", "얼음"])
        recent.add("   ")
        XCTAssertEqual(recent.all, ["grip", "커피", "얼음"])
        recent.clear()
        XCTAssertEqual(recent.all, [])
    }

    func testSuggestionsFollowInput() {
        let labels = ["Grip 테이프", "얼음물", "얼음"]
        XCTAssertEqual(RecentLabels.suggestions(labels, for: " "), labels)
        XCTAssertEqual(RecentLabels.suggestions(labels, for: "grip"), ["Grip 테이프"])
        XCTAssertEqual(RecentLabels.suggestions(labels, for: "얼음"), ["얼음물"])
        XCTAssertEqual(RecentLabels.suggestions(labels, for: "커피"), [])
    }
}
