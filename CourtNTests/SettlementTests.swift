import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class SettlementTests: XCTestCase {
    private func amounts(_ total: Int, _ players: [Player], _ options: SettlementOptions = .init()) -> [Int] {
        Settlement(total: total, players: players, options: options).shares.map(\.amount)
    }

    func testEvenSplit() {
        XCTAssertEqual(amounts(96_000, Sample.players(8)), Array(repeating: 12_000, count: 8))
    }

    func testRoundingUnits() {
        let players = Sample.players(7)  // 100,000 / 7 = 14,285.7…
        XCTAssertEqual(amounts(100_000, players, .init(rounding: .one))[0], 14_286)
        XCTAssertEqual(amounts(100_000, players, .init(rounding: .hundred))[0], 14_300)
        XCTAssertEqual(amounts(100_000, players, .init(rounding: .thousand))[0], 15_000)
        XCTAssertEqual(Settlement(total: 100_000, players: players, options: .init(rounding: .thousand)).surplus, 5_000)
    }

    /// 딱 나누어떨어지는 금액이 소수점 오차로 한 단위 올라가면 안 된다
    func testExactAmountsAreNotRoundedUp() {
        for count in 1...30 {
            for each in [100, 1_100, 12_300, 33_300] {
                XCTAssertEqual(Set(amounts(each * count, Sample.players(count))), [each])
            }
        }
    }

    func testGuestSurchargeLowersOthers() {
        var players = Sample.players(8)
        players[7].isGuest = true
        // (96,000 − 2,000) ÷ 8 = 11,750 → 11,800 / 게스트 13,750 → 13,800
        XCTAssertEqual(amounts(96_000, players, .init(guestSurcharge: 2_000)), Array(repeating: 11_800, count: 7) + [13_800])
        XCTAssertEqual(amounts(96_000, players, .init(rounding: .one, guestSurcharge: 2_000)).reduce(0, +), 96_000)
    }

    func testAttendanceWeight() {
        var players = Sample.players(4)
        players[3].attendance = Attendance(.late, percent: 50)
        XCTAssertEqual(amounts(70_000, players), [20_000, 20_000, 20_000, 10_000])
    }

    func testFlatPercentDiscountIgnoresIndividualRatio() {
        var players = Sample.players(4)
        players[3].attendance = Attendance(.leaveEarly, percent: 25)
        XCTAssertEqual(amounts(70_000, players, .init(partialDiscount: .percent(50))), [20_000, 20_000, 20_000, 10_000])
    }

    func testFixedDiscount() {
        var players = Sample.players(4)
        players[0].attendance = Attendance(.late)
        // (79,000 + 5,000) ÷ 4 = 21,000
        XCTAssertEqual(amounts(79_000, players, .init(partialDiscount: .amount(5_000))), [16_000, 21_000, 21_000, 21_000])
    }

    func testDiscountLargerThanShareIsZeroAndRestCovers() {
        var players = Sample.players(4)
        players[0].attendance = Attendance(.late)
        XCTAssertEqual(amounts(30_000, players, .init(partialDiscount: .amount(50_000))), [0, 10_000, 10_000, 10_000])
    }

    func testLateGuest() {
        var players = Sample.players(3)
        players[2].isGuest = true
        players[2].attendance = Attendance(.late, percent: 50)
        // (52,000 − 2,000) ÷ 2.5 = 20,000 → 게스트 10,000 + 2,000
        XCTAssertEqual(amounts(52_000, players, .init(guestSurcharge: 2_000)), [20_000, 20_000, 12_000])
    }

    func testCollectedNeverFallsShort() {
        var random = SeededGenerator(seed: 11)
        for _ in 0..<500 {
            var players = Sample.players(Int.random(in: 1...20, using: &random))
            for i in players.indices {
                players[i].isGuest = Int.random(in: 0...3, using: &random) == 0
                if Bool.random(using: &random) { players[i].attendance = Attendance(.late, percent: [25, 50, 75].randomElement(using: &random)!) }
            }
            let unit = RoundingUnit.allCases.randomElement(using: &random)!
            let options = SettlementOptions(
                rounding: unit, guestSurcharge: [0, 2_000, 5_000].randomElement(using: &random)!,
                partialDiscount: [.byAttendance, .percent(30), .amount(3_000)].randomElement(using: &random)!
            )
            let total = Int.random(in: 1...300_000, using: &random)
            let result = Settlement(total: total, players: players, options: options)
            XCTAssertGreaterThanOrEqual(result.surplus, 0)
            XCTAssertTrue(result.shares.allSatisfy { $0.amount >= 0 && $0.amount % unit.rawValue == 0 })
        }
    }

    func testEmptyAndZero() {
        XCTAssertEqual(amounts(0, Sample.players(3)), [0, 0, 0])
        XCTAssertTrue(amounts(10_000, []).isEmpty)
        var guest = Sample.players(1)
        guest[0].isGuest = true
        XCTAssertEqual(amounts(10_000, guest, .init(guestSurcharge: 2_000)), [10_000])
    }

    /// 전원 100% 할인이면 낼 사람이 없다 → 부족한 돈이 드러나야 한다
    func testEveryoneFullyDiscounted() {
        var players = Sample.players(2)
        for i in players.indices { players[i].attendance = Attendance(.late) }
        let result = Settlement(total: 10_000, players: players, options: .init(partialDiscount: .percent(100)))
        XCTAssertEqual(result.surplus, -10_000)
    }

    func testNoticeText() {
        var players = ["서연", "하늘", "유진", "지훈"].map { Player(name: $0) }
        players[2].isGuest = true
        players[3].attendance = Attendance(.late, percent: 50)
        let meeting = Meeting(
            name: "우리모임", date: Sample.date, courtName: "중앙코트", courtFee: 60_000, ballFee: 12_000,
            players: players, settlement: .init(guestSurcharge: 2_000)
        )
        // (72,000 − 2,000) ÷ 3.5 = 20,000
        let text = SettlementNotice.make(meeting: meeting, account: BankAccount(bank: "코트은행", number: "3333-01-1234567", holder: "이서연"), calendar: Sample.seoul)
        XCTAssertEqual(text, """
        🎾 우리모임 정산 안내
        12월 28일(월) · 중앙코트 · 4명

        총 72,000원
        (코트비 60,000 + 캔볼비 12,000)
        💰 1인 20,000원
        · 게스트 22,000원 (유진)
        · 지각 10,000원 (지훈)

        🏦 코트은행 3333-01-1234567 (이서연)

        입금 후 알려 주세요 🙏
        """)
        XCTAssertFalse(SettlementNotice.make(meeting: meeting, account: BankAccount()).contains("🏦"))
    }

    /// 고치지 않았으면 비용을 따라가고, 고쳤으면 비용이 바뀌어도 그대로 둔다
    func testCustomNoticeIsKeptUntilReset() {
        var meeting = Meeting(courtFee: 40_000, players: Sample.players(4))
        let account = BankAccount()
        XCTAssertTrue(SettlementNotice.text(meeting: meeting, account: account).contains("1인 10,000원"))
        meeting.courtFee = 80_000
        XCTAssertTrue(SettlementNotice.text(meeting: meeting, account: account).contains("1인 20,000원"))

        meeting.customNotice = "8시까지 부탁해요"
        meeting.courtFee = 120_000
        XCTAssertEqual(SettlementNotice.text(meeting: meeting, account: account), "8시까지 부탁해요")
        meeting.customNotice = nil
        XCTAssertTrue(SettlementNotice.text(meeting: meeting, account: account).contains("1인 30,000원"))
    }

    func testUnpaidCount() {
        var meeting = Meeting(courtFee: 40_000, players: Sample.players(4))
        XCTAssertEqual(meeting.unpaidShares.count, 4)
        meeting.paidPlayerIDs = [meeting.players[0].id]
        XCTAssertEqual(meeting.unpaidShares.count, 3)
        meeting.courtFee = 0
        XCTAssertEqual(meeting.unpaidShares.count, 0)
    }
}
