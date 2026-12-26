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
        let roster = RosterParser.parse("1. 이서연(여/2.5)\n2. 박지훈(남/3.0)\n3. 김하늘 게스트")
        XCTAssertEqual(roster.players.map(\.name), ["이서연", "박지훈", "김하늘"])
        XCTAssertEqual(roster.players.map(\.gender), [.female, .male, .unknown])
        XCTAssertEqual(roster.players.map(\.skill), [2.5, 3.0, nil])
        XCTAssertEqual(roster.players.map(\.isGuest), [false, false, true])
        XCTAssertTrue(roster.ignoredLines.isEmpty)
    }

    func testNumberMarkVariants() {
        XCTAssertEqual(names("1) 서연\n2) 하늘\n3)유진"), ["서연", "하늘", "유진"])
        XCTAssertEqual(names("① 서연\n② 하늘"), ["서연", "하늘"])
        XCTAssertEqual(names("1️⃣ 서연\n2️⃣ 하늘"), ["서연", "하늘"])
        XCTAssertEqual(names("1.서연 2.하늘 3. 지훈"), ["서연", "하늘", "지훈"])
        XCTAssertEqual(names("1.서연(여/2.5) 2.지훈(남 3) 3.유진"), ["서연", "지훈", "유진"])
        XCTAssertEqual(names("1 서연\n2 하늘"), ["서연", "하늘"])
    }

    func testHeaderAndEmptySlotsAreNotPlayers() {
        let roster = RosterParser.parse("""
        🎾 우리모임 토요 정모 🎾
        12/28(토) 19:00~21:00
        장소: 중앙코트 3번 코트
        회비 15,000원
        선착순 8명 모집합니다!

        1. 이서연 총무
        2. 박지훈 (남, 3.0)
        3. 김하늘 7시 도착
        4.
        5.
        """)
        XCTAssertEqual(roster.players.map(\.name), ["이서연", "박지훈", "김하늘"])
        XCTAssertEqual(roster.ignoredLines.count, 5)
    }

    func testNumberedLineUsesFirstWordAsName() {
        XCTAssertEqual(names("1. 이서연 컨디션 좋음\n2. 김 지훈\n3. 유진님"), ["이서연", "김지훈", "유진"])
    }

    func testTitleAboveUnnumberedList() {
        let roster = RosterParser.parse("🎾 평일모임 일요 정모\n회비 15,000원\n중앙코트 3번 코트\n서연, 하늘, 유진, 지훈")
        XCTAssertEqual(roster.players.map(\.name), ["서연", "하늘", "유진", "지훈"])
        XCTAssertEqual(roster.ignoredLines.count, 3)
    }

    // MARK: 패턴 2 — 이름만 나열

    func testCommaSlashAndSpaceSeparatedNames() {
        let expected = ["서연", "하늘", "유진", "지훈"]
        XCTAssertEqual(names("서연, 하늘, 유진, 지훈"), expected)
        XCTAssertEqual(names("서연,하늘,유진,지훈"), expected)
        XCTAssertEqual(names("서연/하늘/유진/지훈"), expected)
        XCTAssertEqual(names("서연 하늘 유진 지훈"), expected)
        XCTAssertEqual(names("서연\n하늘\n유진\n지훈"), expected)
        XCTAssertEqual(names("서연、하늘,유진·지훈"), expected)
    }

    func testCommaListWithInfoInParentheses() throws {
        let roster = RosterParser.parse("이서연(여, 2.5), 박지훈(남,3.0), 김하늘(게스트)")
        XCTAssertEqual(roster.players.map(\.name), ["이서연", "박지훈", "김하늘"])
        XCTAssertEqual(try player("이서연", in: roster).gender, .female)
        XCTAssertEqual(try player("박지훈", in: roster).skill, 3.0)
        XCTAssertTrue(try player("김하늘", in: roster).isGuest)
    }

    func testCommaSeparatedInfoBelongsToPreviousName() throws {
        let roster = RosterParser.parse("1. 서연, 여, 2.5\n2. 지훈, 남, 상")
        XCTAssertEqual(roster.players.map(\.name), ["서연", "지훈"])
        XCTAssertEqual(try player("서연", in: roster).skill, 2.5)
        XCTAssertEqual(try player("지훈", in: roster).skill, Skill.advanced)
    }

    // MARK: 패턴 3 — 구역 나눔

    func testSections() throws {
        let roster = RosterParser.parse("""
        <참석 5명>
        남: 지훈, 유진
        여: 서연, 하늘(2.5)
        [게스트]
        - 수아 여 초급
        불참: 철수, 영희
        대기
        1. 우진
        """)
        XCTAssertEqual(roster.players.map(\.name), ["지훈", "유진", "서연", "하늘", "수아"])
        XCTAssertEqual(roster.players.map(\.gender), [.male, .male, .female, .female, .female])
        XCTAssertEqual(roster.players.map(\.isGuest), [false, false, false, false, true])
        XCTAssertEqual(try player("수아", in: roster).skill, Skill.beginner)
        XCTAssertEqual(roster.excludedNames, ["철수", "영희", "우진"])
    }

    // MARK: 패턴 4 — 띄어쓰기 · 기호 · 붙여 쓰기

    func testBulletsAndLooseInfo() throws {
        let roster = RosterParser.parse("""
        - 서연 여 2.5 지각
        ✅ 지훈 / 남 / 중
        • 하늘 F NTRP 3.5
        * 유진(남3.0) 조퇴 70%
        수아2.5 게스트
        """)
        XCTAssertEqual(roster.players.map(\.name), ["서연", "지훈", "하늘", "유진", "수아"])
        // 지각 · 조퇴 · 비율은 이름으로 읽지 않고 넘어간다
        XCTAssertEqual(try player("서연", in: roster).skill, 2.5)
        XCTAssertEqual(try player("지훈", in: roster).skill, Skill.intermediate)
        XCTAssertEqual(try player("하늘", in: roster).gender, .female)
        XCTAssertEqual(try player("하늘", in: roster).skill, 3.5)
        XCTAssertEqual(try player("유진", in: roster).skill, 3.0)
        XCTAssertTrue(roster.excludedNames.isEmpty)
        XCTAssertEqual(try player("수아", in: roster).skill, 2.5)
        XCTAssertTrue(try player("수아", in: roster).isGuest)
    }

    /// 붙여넣기 칸의 안내 예시가 정말 읽히는지
    func testPlaceholderExample() {
        let roster = RosterParser.parse("민수\n이서연 여 2.5\n박지훈 게스트")
        XCTAssertEqual(roster.players.map(\.name), ["민수", "이서연", "박지훈"])
        XCTAssertEqual(roster.players.map(\.gender), [.unknown, .female, .unknown])
        XCTAssertEqual(roster.players.map(\.skill), [nil, 2.5, nil])
        XCTAssertEqual(roster.players.map(\.isGuest), [false, false, true])
    }

    // MARK: 패턴 5 — 대화 내용 복사

    func testChatReplies() {
        let roster = RosterParser.parse("""
        [이서연] [오후 3:12] 참석이요
        [박지훈] [오후 3:13] 저도 참석합니다
        [김하늘] [오후 3:14] 참석!
        [최유진] [오후 3:15] 불참
        [김하늘] [오후 5:01] 불참이요
        [이서연] [오후 5:20] 날씨가 춥네요
        """)
        XCTAssertEqual(roster.players.map(\.name), ["이서연", "박지훈"])
        XCTAssertEqual(Set(roster.excludedNames), ["최유진", "김하늘"])
        XCTAssertEqual(roster.ignoredLines.count, 1)
    }

    func testChatMessageContainingList() {
        XCTAssertEqual(names("[이서연] [오후 3:12] 1. 서연\n2. 하늘\n3. 지훈"), ["서연", "하늘", "지훈"])
        XCTAssertEqual(names("2026. 12. 24. 오후 3:12, 이서연 : 참석"), ["이서연"])
    }

    // MARK: 페어 · 동반 게스트 · 중복

    func testPairsAndCompanions() throws {
        let roster = RosterParser.parse("서연&지훈, 하늘+1\n유진/수아 페어")
        XCTAssertEqual(roster.players.map(\.name), ["서연", "지훈", "하늘", "하늘 게스트", "유진", "수아"])
        XCTAssertEqual(try player("서연", in: roster).partnerID, try player("지훈", in: roster).id)
        XCTAssertEqual(try player("수아", in: roster).partnerID, try player("유진", in: roster).id)
        XCTAssertTrue(try player("하늘 게스트", in: roster).isGuest)
    }

    func testUnnamedGuestsAreNumbered() {
        XCTAssertEqual(names("1. 서연\n2. 게스트\n3. 게스트(남/3.0)"), ["서연", "게스트1", "게스트2"])
    }

    func testDuplicateNamesAreMerged() throws {
        let roster = RosterParser.parse("1. 서연\n2. 하늘\n3. 서연(여/2.5)")
        XCTAssertEqual(roster.players.map(\.name), ["서연", "하늘"])
        XCTAssertEqual(roster.mergedNames, ["서연"])
        XCTAssertEqual(try player("서연", in: roster).skill, 2.5)
    }

    func testOddInputs() {
        XCTAssertTrue(names("").isEmpty)
        XCTAssertTrue(names("\n\n   \n").isEmpty)
        XCTAssertTrue(names("ㅋㅋㅋ!!! ((( )))").allSatisfy { $0 == "ㅋㅋㅋ" })
        XCTAssertEqual(names("1.서연(여/2.5)\r\n2.지훈"), ["서연", "지훈"])
        XCTAssertEqual(names("서연, 지훈".decomposedStringWithCanonicalMapping), ["서연", "지훈"])
        XCTAssertEqual(names("Mike, Anna(F/3.0)"), ["Mike", "Anna"])
    }
}
