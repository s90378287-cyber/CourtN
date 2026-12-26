import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class ScreenshotNameExtractorTests: XCTestCase {
    /// `top` 은 화면 위에서부터의 위치 (0 = 맨 위, 1 = 맨 아래)
    private func line(_ text: String, top: Double, x: Double = 0.2) -> OCRLine {
        OCRLine(text: text, boundingBox: CGRect(x: x, y: 1 - top - 0.02, width: 0.3, height: 0.02))
    }

    private func page(_ texts: [String], from top: Double = 0.2) -> [OCRLine] {
        texts.enumerated().map { line($1, top: top + Double($0) * 0.05) }
    }

    private func names(_ texts: [String]) -> [String] { ScreenshotNameExtractor.extractNames(from: [page(texts)]) }

    func testStatusBarAndMenuAboveHeaderAreRemoved() {
        let menu = ["일정", "톡보드", "공지", "투표", "통화", "챗봇", "우리모임 단체방"].enumerated().map { line($1, top: 0.1 + Double($0) * 0.04) }
        let status = [line("6:47", top: 0.02), line("94", top: 0.02, x: 0.9)]
        let list = page(["대화상대 25", "대화상대 초대하기", "초대하기", "민수", "이서연"], from: 0.45)
        XCTAssertEqual(ScreenshotNameExtractor.extractNames(from: [status + menu + list]), ["민수", "이서연"])
    }

    func testMenuWordsWithoutHeaderAreRemoved() {
        XCTAssertEqual(names(["일정", "공지 3", "일정 공지 투표", "친구 추가", "오후 6:47", "완료", "민수", "설정", "나가기"]), ["민수"])
        // 메뉴 단어가 이름에 들어 있을 뿐이면 남긴다
        XCTAssertEqual(names(["공지영", "통화왕 민수"]), ["공지영", "통화왕 민수"])
    }

    func testBadgesBeforeNameAreRemoved() {
        for text in ["나 민수", "L 민수", "U 민수", "• 나 민수", "•나 민수", "(나) 민수", "+ 민수", "? 민수", "  나   민수 "] {
            XCTAssertEqual(names([text]), ["민수"], text)
        }
        XCTAssertEqual(names(["나 박지훈 테니스 코치"]), ["박지훈 테니스 코치"])
        // 영문 이름의 첫 글자는 표시가 아니다
        XCTAssertEqual(names(["L Parker", "나윤"]), ["L Parker", "나윤"])
    }

    func testLongNicknamesAndShortNamesAreKept() {
        XCTAssertEqual(names(["박지훈 테니스 코치", "서연", "Coach Kim", "민수2"]), ["박지훈 테니스 코치", "서연", "Coach Kim", "민수2"])
    }

    func testMisreadPiecesAreRemoved() {
        XCTAssertEqual(names(["?", "+", "7", "25", "···", "민", "나", "O", String(repeating: "가", count: 21), "김코치"]), ["김코치"])
    }

    func testPagesAreMergedInOrderWithoutDuplicates() {
        let first = page(["대화상대 6", "민수", "이서연", "박지훈"]).shuffled()
        let second = page(["이서연", "박지훈", "김코치"]).reversed()
        let third = page(["김코치", "박지훈  테니스 코치", "박지훈 테니스  코치", "서연"])
        XCTAssertEqual(
            ScreenshotNameExtractor.extractNames(from: [first, Array(second), third]),
            ["민수", "이서연", "박지훈", "김코치", "박지훈 테니스 코치", "서연"]
        )
    }

    func testPlainListWithoutHeader() {
        XCTAssertEqual(names(["민수", "이서연", "박지훈"]), ["민수", "이서연", "박지훈"])
        XCTAssertEqual(ScreenshotNameExtractor.extractNames(from: []), [])
        XCTAssertEqual(ScreenshotNameExtractor.extractNames(from: [[]]), [])
    }

    func testUniqueNamesAfterEditing() {
        XCTAssertEqual(ScreenshotNameExtractor.uniqueNames([" 민수 ", "", "이서연", "민수", "   "]), ["민수", "이서연"])
    }
}
