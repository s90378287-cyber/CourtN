import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class SplashTimingTests: XCTestCase {
    func testDisappearsInTime() {
        XCTAssertEqual(SplashTiming.total(reduceMotion: false), 1.35, accuracy: 0.001)
        XCTAssertEqual(SplashTiming.total(reduceMotion: true), 1.1, accuracy: 0.001)
        XCTAssertLessThan(SplashTiming.fade, SplashTiming.visible, "글자가 다 나타나기 전에 사라지면 안 돼요")
    }

    func testSkipArgument() {
        XCTAssertTrue(SplashTiming.isSkipped(arguments: ["CourtN", "-AppleLocale", "ko_KR", "-skipSplash"]))
        XCTAssertFalse(SplashTiming.isSkipped(arguments: ["CourtN", "-AppleLocale", "ko_KR"]))
    }
}
