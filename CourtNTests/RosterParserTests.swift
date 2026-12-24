import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class RosterParserTests: XCTestCase {
    private func names(_ text: String) -> [String] { RosterParser.parse(text).players.map(\.name) }
    private func player(_ name: String, in roster: ParsedRoster, line: UInt = #line) throws -> Player {
        try XCTUnwrap(roster.players.first { $0.name == name }, "\(name) 없음: \(roster.players.map(\.name))", line: line)
    }

    // MARK: 패턴 1 — 번호 명단

    func testNumberedListWithInfo() throws {
        let roster = RosterParser.parse("1. 김한울(여/2.5)\n2. 장재순(남/3.0)\n3. 박아름 게스트")
        XCTAssertEqual(roster.players.map(\.name), ["김한울", "장재순", "박아름"])
        XCTAssertEqual(roster.players.map(\.gender), [.female, .male, .unknown])
        XCTAssertEqual(roster.players.map(\.skill), [2.5, 3.0, nil])
        XCTAssertEqual(roster.players.map(\.isGuest), [false, false, true])
        XCTAssertTrue(roster.ignoredLines.isEmpty)
    }

    func testNumberMarkVariants() {
        XCTAssertEqual(names("1) 한울\n2) 아름\n3)지원"), ["한울", "아름", "지원"])
        XCTAssertEqual(names("① 한울\n② 아름"), ["한울", "아름"])
        XCTAssertEqual(names("1️⃣ 한울\n2️⃣ 아름"), ["한울", "아름"])
        XCTAssertEqual(names("1.한울 2.아름 3. 재순"), ["한울", "아름", "재순"])
        XCTAssertEqual(names("1.한울(여/2.5) 2.재순(남 3) 3.지원"), ["한울", "재순", "지원"])
        XCTAssertEqual(names("1 한울\n2 아름"), ["한울", "아름"])
    }

    func testHeaderAndEmptySlotsAreNotPlayers() {
        let roster = RosterParser.parse("""
        🎾 루키즈 토요 정모 🎾
        12/28(토) 19:00~21:00
        장소: 올림픽공원 3번 코트
        회비 15,000원
        선착순 8명 모집합니다!

        1. 김한울 총무
        2. 장재순 (남, 3.0)
        3. 박아름 7시 도착
        4.
        5.
        """)
        XCTAssertEqual(roster.players.map(\.name), ["김한울", "장재순", "박아름"])
        XCTAssertEqual(roster.ignoredLines.count, 5)
    }

    func testNumberedLineUsesFirstWordAsName() {
        XCTAssertEqual(names("1. 김한울 컨디션 좋음\n2. 김 재순\n3. 지원님"), ["김한울", "김재순", "지원"])
    }

    func testTitleAboveUnnumberedList() {
        let roster = RosterParser.parse("🎾 럽포 일요 정모\n회비 15,000원\n올림픽공원 3번 코트\n한울, 아름, 지원, 재순")
        XCTAssertEqual(roster.players.map(\.name), ["한울", "아름", "지원", "재순"])
        XCTAssertEqual(roster.ignoredLines.count, 3)
    }

    // MARK: 패턴 2 — 이름만 나열

    func testCommaSlashAndSpaceSeparatedNames() {
        let expected = ["한울", "아름", "지원", "재순"]
        XCTAssertEqual(names("한울, 아름, 지원, 재순"), expected)
        XCTAssertEqual(names("한울,아름,지원,재순"), expected)
        XCTAssertEqual(names("한울/아름/지원/재순"), expected)
        XCTAssertEqual(names("한울 아름 지원 재순"), expected)
        XCTAssertEqual(names("한울\n아름\n지원\n재순"), expected)
        XCTAssertEqual(names("한울、아름,지원·재순"), expected)
    }

    func testCommaListWithInfoInParentheses() throws {
        let roster = RosterParser.parse("김한울(여, 2.5), 장재순(남,3.0), 박아름(게스트)")
        XCTAssertEqual(roster.players.map(\.name), ["김한울", "장재순", "박아름"])
        XCTAssertEqual(try player("김한울", in: roster).gender, .female)
        XCTAssertEqual(try player("장재순", in: roster).skill, 3.0)
        XCTAssertTrue(try player("박아름", in: roster).isGuest)
    }

    func testCommaSeparatedInfoBelongsToPreviousName() throws {
        let roster = RosterParser.parse("1. 한울, 여, 2.5\n2. 재순, 남, 상")
        XCTAssertEqual(roster.players.map(\.name), ["한울", "재순"])
        XCTAssertEqual(try player("한울", in: roster).skill, 2.5)
        XCTAssertEqual(try player("재순", in: roster).skill, Skill.advanced)
    }

    // MARK: 패턴 3 — 구역 나눔

    func testSections() throws {
        let roster = RosterParser.parse("""
        <참석 5명>
        남: 재순, 지원
        여: 한울, 아름(2.5)
        [게스트]
        - 민지 여 초급
        불참: 철수, 영희
        대기
        1. 도윤
        """)
        XCTAssertEqual(roster.players.map(\.name), ["재순", "지원", "한울", "아름", "민지"])
        XCTAssertEqual(roster.players.map(\.gender), [.male, .male, .female, .female, .female])
        XCTAssertEqual(roster.players.map(\.isGuest), [false, false, false, false, true])
        XCTAssertEqual(try player("민지", in: roster).skill, Skill.beginner)
        XCTAssertEqual(roster.excludedNames, ["철수", "영희", "도윤"])
    }

    // MARK: 패턴 4 — 띄어쓰기 · 기호 · 붙여 쓰기

    func testBulletsAndLooseInfo() throws {
        let roster = RosterParser.parse("""
        - 한울 여 2.5 지각
        ✅ 재순 / 남 / 중
        • 아름 F NTRP 3.5
        * 지원(남3.0) 조퇴 70%
        민지2.5 게스트
        """)
        XCTAssertEqual(roster.players.map(\.name), ["한울", "재순", "아름", "지원", "민지"])
        XCTAssertEqual(try player("한울", in: roster).attendance, Attendance(.late, percent: 50))
        XCTAssertEqual(try player("재순", in: roster).skill, Skill.intermediate)
        XCTAssertEqual(try player("아름", in: roster).gender, .female)
        XCTAssertEqual(try player("아름", in: roster).skill, 3.5)
        XCTAssertEqual(try player("지원", in: roster).attendance, Attendance(.leaveEarly, percent: 70))
        XCTAssertEqual(try player("민지", in: roster).skill, 2.5)
        XCTAssertTrue(try player("민지", in: roster).isGuest)
    }

    // MARK: 패턴 5 — 카톡 대화 복사

    func testKakaoTalkReplies() {
        let roster = RosterParser.parse("""
        [김한울] [오후 3:12] 참석이요
        [장재순] [오후 3:13] 저도 참석합니다
        [박아름] [오후 3:14] 참석!
        [최지원] [오후 3:15] 불참
        [박아름] [오후 5:01] 불참이요
        [김한울] [오후 5:20] 날씨가 춥네요
        """)
        XCTAssertEqual(roster.players.map(\.name), ["김한울", "장재순"])
        XCTAssertEqual(Set(roster.excludedNames), ["최지원", "박아름"])
        XCTAssertEqual(roster.ignoredLines.count, 1)
    }

    func testKakaoTalkMessageContainingList() {
        XCTAssertEqual(names("[김한울] [오후 3:12] 1. 한울\n2. 아름\n3. 재순"), ["한울", "아름", "재순"])
        XCTAssertEqual(names("2026. 12. 24. 오후 3:12, 김한울 : 참석"), ["김한울"])
    }

    // MARK: 페어 · 동반 게스트 · 중복

    func testPairsAndCompanions() throws {
        let roster = RosterParser.parse("한울&재순, 아름+1\n지원/민지 페어")
        XCTAssertEqual(roster.players.map(\.name), ["한울", "재순", "아름", "아름 게스트", "지원", "민지"])
        XCTAssertEqual(try player("한울", in: roster).partnerID, try player("재순", in: roster).id)
        XCTAssertEqual(try player("민지", in: roster).partnerID, try player("지원", in: roster).id)
        XCTAssertTrue(try player("아름 게스트", in: roster).isGuest)
    }

    func testUnnamedGuestsAreNumbered() {
        XCTAssertEqual(names("1. 한울\n2. 게스트\n3. 게스트(남/3.0)"), ["한울", "게스트1", "게스트2"])
    }

    func testDuplicateNamesAreMerged() throws {
        let roster = RosterParser.parse("1. 한울\n2. 아름\n3. 한울(여/2.5)")
        XCTAssertEqual(roster.players.map(\.name), ["한울", "아름"])
        XCTAssertEqual(roster.mergedNames, ["한울"])
        XCTAssertEqual(try player("한울", in: roster).skill, 2.5)
    }

    func testOddInputs() {
        XCTAssertTrue(names("").isEmpty)
        XCTAssertTrue(names("\n\n   \n").isEmpty)
        XCTAssertTrue(names("ㅋㅋㅋ!!! ((( )))").allSatisfy { $0 == "ㅋㅋㅋ" })
        XCTAssertEqual(names("1.한울(여/2.5)\r\n2.재순"), ["한울", "재순"])
        XCTAssertEqual(names("한울, 재순".decomposedStringWithCanonicalMapping), ["한울", "재순"])
        XCTAssertEqual(names("Mike, Anna(F/3.0)"), ["Mike", "Anna"])
    }
}
