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

    /// 추가금 합계가 비용보다 크면 회원은 0원, 비용은 게스트끼리 나눈다
    func testSurchargeLargerThanCostLeavesMembersAtZero() {
        var players = Sample.players(4)
        for i in [2, 3] { players[i].isGuest = true }
        XCTAssertEqual(amounts(10_000, players, .init(guestSurcharge: 8_000)), [0, 0, 5_000, 5_000])
    }

    func testCollectedNeverFallsShort() {
        var random = SeededGenerator(seed: 11)
        for _ in 0..<500 {
            var players = Sample.players(Int.random(in: 1...20, using: &random))
            for i in players.indices {
                players[i].isGuest = Int.random(in: 0...3, using: &random) == 0
            }
            let unit = RoundingUnit.allCases.randomElement(using: &random)!
            let options = SettlementOptions(
                rounding: unit, guestSurcharge: [0, 2_000, 5_000].randomElement(using: &random)!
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

    // MARK: 개인 지출

    private func expense(_ player: Player, _ label: String, _ amount: Int) -> PersonalExpense {
        PersonalExpense(playerID: player.id, label: label, amount: amount)
    }

    /// 코트비 120,000 + 하늘이 산 캔볼 9,000 → 129,000 ÷ 4 = 32,250
    private func ballMeeting() -> Meeting {
        let players = ["서연", "하늘", "유진", "지훈"].map { Player(name: $0) }
        return Meeting(
            name: "우리모임", date: Sample.date, courtFee: 120_000, players: players,
            settlement: .init(rounding: .one), personalExpenses: [expense(players[1], "캔볼", 9_000)]
        )
    }

    func testPersonalExpenseIsDeductedFromSpender() {
        let result = ballMeeting().settlementResult
        XCTAssertEqual(result.total, 129_000)
        XCTAssertEqual(result.baseAmount, 32_250)
        XCTAssertEqual(result.shares.map(\.amount), [32_250, 23_250, 32_250, 32_250])
        XCTAssertEqual(result.collected, 120_000)
        XCTAssertEqual(result.surplus, 0)
    }

    func testNoPersonalExpenseChangesNothing() {
        var players = Sample.players(7)
        players[5].isGuest = true
        let options = SettlementOptions(guestSurcharge: 2_000)
        let result = Settlement(total: 96_000, players: players, options: options, personalExpenses: [])
        XCTAssertEqual(result, Settlement(total: 96_000, players: players, options: options))
        // (96,000 − 2,000) ÷ 7 = 13,428.6 → 13,500 · 게스트 15,428.6 → 15,500
        XCTAssertEqual(result.shares.map(\.amount), Array(repeating: 13_500, count: 5) + [15_500, 13_500])
        XCTAssertEqual(result.total, 96_000)
        XCTAssertEqual(result.surplus, result.collected - 96_000)
    }

    func testManySpendersWithGuest() {
        var players = Sample.players(5)
        players[3].isGuest = true
        let expenses = [
            expense(players[0], "캔볼", 9_000), expense(players[0], "물", 3_000),
            expense(players[3], "간식", 5_000), expense(players[4], "테니스볼", 4_000),
        ]
        // 총 104,000 + 21,000 = 125,000 · (125,000 − 5,000) ÷ 5 = 24,000
        let result = Settlement(total: 104_000, players: players, options: .init(guestSurcharge: 5_000), personalExpenses: expenses)
        XCTAssertEqual(result.total, 125_000)
        XCTAssertEqual(result.shares.map(\.amount), [12_000, 24_000, 24_000, 24_000, 20_000])
        XCTAssertEqual(result.collected, 104_000)
        XCTAssertEqual(result.shares[0].deductionLabel, "캔볼 9,000 + 물 3,000 공제")
    }

    func testPersonalExpenseRounding() {
        var meeting = ballMeeting()
        meeting.settlement.rounding = .hundred
        XCTAssertEqual(meeting.settlementResult.shares.map(\.amount), [32_300, 23_300, 32_300, 32_300])
        XCTAssertEqual(meeting.settlementResult.surplus, 200)
        meeting.settlement.rounding = .thousand
        XCTAssertEqual(meeting.settlementResult.shares.map(\.amount), [33_000, 24_000, 33_000, 33_000])
        // 끝자리가 있는 지출: 120,000 + 8,750 = 128,750 ÷ 4 = 32,187.5 · 하늘 23,437.5
        meeting.personalExpenses[0].amount = 8_750
        meeting.settlement.rounding = .hundred
        XCTAssertEqual(meeting.settlementResult.shares.map(\.amount), [32_200, 23_500, 32_200, 32_200])
        meeting.settlement.rounding = .one
        XCTAssertEqual(meeting.settlementResult.shares.map(\.amount), [32_188, 23_438, 32_188, 32_188])
    }

    /// 먼저 낸 돈이 자기 몫보다 많으면 차액을 돌려받고, 다른 사람 몫은 달라지지 않는다
    func testSpenderGetsRefundWhenExpenseExceedsShare() {
        var meeting = ballMeeting()
        meeting.courtFee = 10_000
        meeting.personalExpenses[0].amount = 50_000
        let result = meeting.settlementResult
        XCTAssertEqual(result.shares.map(\.amount), [15_000, 0, 15_000, 15_000])
        XCTAssertEqual(result.shares[1].refund, 35_000)
        XCTAssertEqual(result.collected - result.refunded, 10_000)
        XCTAssertEqual(result.surplus, 0)
        XCTAssertEqual(meeting.unpaidShares.count, 3)
        XCTAssertTrue(SettlementNotice.make(meeting: meeting, account: BankAccount()).contains("· 하늘 35,000원 돌려받기 (캔볼 50,000 공제)"))
    }

    func testExpenseOfRemovedPlayerIsIgnored() {
        var meeting = ballMeeting()
        meeting.players.remove(at: 1)
        XCTAssertEqual(meeting.settlementResult.total, 120_000)
        XCTAssertEqual(meeting.settlementResult.shares.map(\.amount), [40_000, 40_000, 40_000])
    }

    func testPersonalExpensesNeverFallShort() {
        var random = SeededGenerator(seed: 23)
        for _ in 0..<500 {
            var players = Sample.players(Int.random(in: 1...16, using: &random))
            for i in players.indices {
                players[i].isGuest = Int.random(in: 0...3, using: &random) == 0
            }
            let expenses = (0..<Int.random(in: 0...4, using: &random)).map { _ in
                expense(players.randomElement(using: &random)!, "물", Int.random(in: 1...40_000, using: &random))
            }
            let unit = RoundingUnit.allCases.randomElement(using: &random)!
            let options = SettlementOptions(
                rounding: unit, guestSurcharge: [0, 2_000].randomElement(using: &random)!
            )
            let result = Settlement(total: Int.random(in: 1...200_000, using: &random), players: players, options: options, personalExpenses: expenses)
            XCTAssertGreaterThanOrEqual(result.surplus, 0)
            XCTAssertLessThan(result.surplus, unit.rawValue * players.count)
            XCTAssertTrue(result.shares.allSatisfy { $0.amount >= 0 && $0.refund >= 0 && ($0.amount == 0 || $0.refund == 0) })
        }
    }

    func testNoticeShowsPersonalExpenses() {
        var meeting = ballMeeting()
        XCTAssertEqual(SettlementNotice.make(meeting: meeting, account: BankAccount(), calendar: Sample.seoul), """
        🎾 우리모임 정산 안내
        12월 28일(월) · 4명

        총 129,000원
        (코트비 120,000 + 캔볼 9,000(하늘))
        💰 1인 32,250원
        · 하늘 23,250원 (캔볼 9,000 공제)

        입금 후 알려 주세요 🙏
        """)
        meeting.players[1].isGuest = true
        meeting.personalExpenses.append(expense(meeting.players[1], "캔볼", 1_000))
        XCTAssertTrue(SettlementNotice.make(meeting: meeting, account: BankAccount()).contains("· 하늘 22,500원 (게스트, 캔볼 10,000 공제)"))
    }

    func testNoticeText() {
        var players = ["서연", "하늘", "유진", "지훈"].map { Player(name: $0) }
        players[2].isGuest = true
        let meeting = Meeting(
            name: "우리모임", date: Sample.date, courtName: "중앙코트", courtFee: 66_000, ballFee: 16_000,
            players: players, settlement: .init(guestSurcharge: 2_000)
        )
        // (82,000 − 2,000) ÷ 4 = 20,000
        let text = SettlementNotice.make(meeting: meeting, account: BankAccount(bank: "코트은행", number: "3333-01-1234567", holder: "이서연"), calendar: Sample.seoul)
        XCTAssertEqual(text, """
        🎾 우리모임 정산 안내
        12월 28일(월) · 중앙코트 · 4명

        총 82,000원
        (코트비 66,000 + 캔볼비 16,000)
        💰 1인 20,000원
        · 게스트 22,000원 (유진)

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
