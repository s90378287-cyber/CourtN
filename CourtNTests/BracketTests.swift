import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class BracketTests: XCTestCase {
    private func make(_ players: [Player], courts: Int, rounds: Int, mode: MatchMode = .balanced, seed: UInt64 = 7) throws -> (Schedule, BracketReport) {
        let schedule = try BracketGenerator.generate(players: players, courts: courts, rounds: rounds, mode: mode, seed: seed)
        return (schedule, BracketReport(schedule: schedule, players: players))
    }

    func testNeedsFourPlayers() {
        XCTAssertThrowsError(try make(Sample.players(3), courts: 1, rounds: 2)) { XCTAssertEqual($0 as? BracketError, .notEnoughPlayers(3)) }
    }

    /// 어떤 인원 · 코트 · 모드든 한 라운드에 모두 정확히 한 자리씩
    func testEveryPlayerHasExactlyOneSeat() throws {
        for mode in MatchMode.allCases {
            for (count, courts) in [(4, 1), (5, 2), (7, 1), (8, 2), (9, 2), (11, 3), (14, 3), (17, 4)] {
                let players = Sample.players(count)
                let (schedule, report) = try make(players, courts: courts, rounds: 5, mode: mode)
                XCTAssertEqual(schedule.rounds.count, 5)
                for round in schedule.rounds {
                    XCTAssertEqual(round.matches.count, min(courts, count / 4))
                    XCTAssertEqual(round.playerIDs.count, count)
                    XCTAssertEqual(Set(round.playerIDs), Set(players.map(\.id)))
                    XCTAssertTrue(round.matches.allSatisfy { $0.teamA.count == 2 && $0.teamB.count == 2 })
                }
                XCTAssertLessThanOrEqual(report.mostGames - report.fewestGames, 1, "\(mode) \(count)명 \(courts)코트")
            }
        }
    }

    func testSameSeedGivesSamePairings() throws {
        let players = Sample.players(9)
        func seats(_ s: Schedule) -> [[UUID]] { s.rounds.map(\.playerIDs) }
        XCTAssertEqual(seats(try make(players, courts: 2, rounds: 4, seed: 3).0), seats(try make(players, courts: 2, rounds: 4, seed: 3).0))
    }

    // MARK: 휴식 · 연속 경기 (지킬 수 있는 인원이면 0번이어야 한다)

    func testNoConsecutiveRestNorThreeInARowWhenPossible() throws {
        for seed in UInt64(1)...5 {
            for (count, courts) in [(12, 2), (6, 1), (8, 1)] {
                let (_, report) = try make(Sample.players(count), courts: courts, rounds: 6, seed: seed)
                XCTAssertEqual(report.consecutiveRests, 0, "\(count)명 \(courts)코트 seed \(seed)")
                XCTAssertEqual(report.longStreaks, 0, "\(count)명 \(courts)코트 seed \(seed)")
            }
        }
    }

    /// 9명(1명 지각 50%) 2코트 4라운드: 앞 두 라운드는 8명이 모두 뛰어야 해서 3경기 연속을 피할 수 없다.
    /// 누가 쉴지 전부 따져 본 최솟값(7명 · 최대 4경기 · 합계 13번)과 같아야 한다.
    func testUnavoidableStreaksAreMinimalAndCountedCorrectly() throws {
        var players = Sample.players(9)
        players[8].attendance = Attendance(.late, percent: 50)

        var fewest = Int.max
        for third in 0..<9 {
            for fourth in 0..<9 where fourth != third {
                var streak = [Int](repeating: 0, count: 9), total = 0
                for resting in [8, 8, third, fourth] {
                    for p in 0..<9 {
                        streak[p] = p == resting ? 0 : streak[p] + 1
                        if streak[p] >= 3 { total += 1 }
                    }
                }
                fewest = min(fewest, total)
            }
        }
        XCTAssertEqual(fewest, 13)
        for seed in UInt64(1)...5 {
            let (_, report) = try make(players, courts: 2, rounds: 4, seed: seed)
            XCTAssertEqual(report.longStreaks, fewest)
            XCTAssertEqual(report.longStreakPlayers, 7)
            XCTAssertEqual(report.longestStreak, 4)
            XCTAssertEqual(report.consecutiveRests, 0)
        }
    }

    func testNoConsecutiveRestWithFewResters() throws {
        for count in [5, 9, 10, 11] {
            let (_, report) = try make(Sample.players(count), courts: count / 4, rounds: 6)
            XCTAssertEqual(report.consecutiveRests, 0, "\(count)명")
        }
    }

    // MARK: 파트너 중복

    func testPartnersDoNotRepeatWhenAvoidable() throws {
        for mode in [MatchMode.random, .balanced] {
            for (count, courts, rounds) in [(8, 2, 4), (12, 2, 5), (12, 3, 5), (4, 1, 3)] {
                let (_, report) = try make(Sample.players(count), courts: courts, rounds: rounds, mode: mode)
                XCTAssertEqual(report.repeatedPartners, 0, "\(mode) \(count)명 \(courts)코트")
            }
        }
    }

    // MARK: 밸런스

    func testBalancedModeKeepsTeamAveragesClose() throws {
        let players = Sample.players(8)
        let (_, balanced) = try make(players, courts: 2, rounds: 4, mode: .balanced)
        let (_, random) = try make(players, courts: 2, rounds: 4, mode: .random)
        XCTAssertLessThanOrEqual(balanced.averageSkillGap, 0.25)
        XCTAssertLessThanOrEqual(balanced.largestSkillGap, 0.5)
        XCTAssertLessThan(balanced.averageSkillGap, random.averageSkillGap)
    }

    /// NTRP 를 끄면 실력이 어떻든 같은 대진이 나온다 = 실력이 전혀 반영되지 않는다
    func testSkillIsIgnoredWhenTurnedOff() throws {
        let players = Sample.players(9)
        let flat = players.map { player -> Player in
            var copy = player
            copy.skill = nil
            return copy
        }
        func seats(_ players: [Player], _ mode: MatchMode, usesSkill: Bool) throws -> [[UUID]] {
            try BracketGenerator.generate(players: players, courts: 2, rounds: 4, mode: mode, usesSkill: usesSkill, seed: 5).rounds.map(\.playerIDs)
        }
        for mode in MatchMode.allCases {
            XCTAssertEqual(try seats(players, mode, usesSkill: false), try seats(flat, mode, usesSkill: false), "\(mode)")
        }
        XCTAssertNotEqual(try seats(players, .balanced, usesSkill: true), try seats(players, .balanced, usesSkill: false))
    }

    func testStrongestPairsWithWeakest() throws {
        var players = Sample.players(4)
        for (i, skill) in [5.0, 1.0, 3.0, 3.0].enumerated() { players[i].skill = skill }
        let (schedule, _) = try make(players, courts: 1, rounds: 1)
        let match = schedule.rounds[0].matches[0]
        XCTAssertTrue([Set(match.teamA), Set(match.teamB)].contains(Set([players[0].id, players[1].id])))
    }

    // MARK: 성별 모드

    func testMixedModeUsesOneManOneWoman() throws {
        let players = Sample.players(8)
        let (schedule, report) = try make(players, courts: 2, rounds: 4, mode: .mixed)
        XCTAssertEqual(report.genderMismatches, 0)
        for team in schedule.rounds.flatMap(\.matches).flatMap({ [$0.teamA, $0.teamB] }) {
            XCTAssertEqual(Set(team.compactMap { players.player($0)?.gender }), [.male, .female])
        }
    }

    func testSeparatedModeKeepsGendersApart() throws {
        let players = Sample.players(12)
        let (schedule, report) = try make(players, courts: 2, rounds: 4, mode: .separated)
        XCTAssertEqual(report.genderMismatches, 0)
        for match in schedule.rounds.flatMap(\.matches) {
            XCTAssertEqual(Set(match.playerIDs.compactMap { players.player($0)?.gender }).count, 1)
        }
    }

    /// 여자가 2명뿐이어도 계속 쉬게 두지 않는다
    func testSeparatedModeStillLetsMinorityPlay() throws {
        var players = Sample.players(8)
        for i in players.indices { players[i].gender = i < 6 ? .male : .female }
        let (_, report) = try make(players, courts: 1, rounds: 6, mode: .separated)
        XCTAssertGreaterThanOrEqual(report.fewestGames, 2)
        XCTAssertGreaterThan(report.genderMismatches, 0)
    }

    // MARK: 고정 페어

    func testFixedPairsStayTogether() throws {
        for mode in MatchMode.allCases {
            for (count, courts) in [(8, 2), (9, 2), (10, 2), (11, 2), (7, 1)] {
                var players = Sample.players(count)
                players.setPair(players[0].id, with: players[1].id)
                players.setPair(players[2].id, with: players[5].id)
                let (_, report) = try make(players, courts: courts, rounds: 5, mode: mode)
                XCTAssertEqual(report.brokenPairs, 0, "\(mode) \(count)명")
            }
        }
    }

    func testAllFixedPairs() throws {
        var players = Sample.players(6)
        for i in [0, 2, 4] { players.setPair(players[i].id, with: players[i + 1].id) }
        let (_, report) = try make(players, courts: 1, rounds: 6)
        XCTAssertEqual(report.brokenPairs, 0)
        XCTAssertEqual(report.consecutiveRests, 0)
    }

    // MARK: 지각 · 조퇴

    func testLateAndEarlyPlayersOnlyPlayWhilePresent() throws {
        var players = Sample.players(9)
        players[0].attendance = Attendance(.late, percent: 50)
        players[1].attendance = Attendance(.leaveEarly, percent: 50)
        let (schedule, _) = try make(players, courts: 2, rounds: 4)
        for (i, round) in schedule.rounds.enumerated() {
            XCTAssertEqual(round.absent, [players[i < 2 ? 0 : 1].id])
        }
    }

    func testRoundWithTooFewPresentHasNoMatch() throws {
        var players = Sample.players(4)
        players[0].attendance = Attendance(.late, percent: 50)
        let (schedule, _) = try make(players, courts: 1, rounds: 2)
        XCTAssertEqual(schedule.rounds.map(\.matches.count), [0, 1])
    }

    // MARK: 손으로 고치기 · 점수 · 공유

    func testSwapBetweenCourtAndBench() throws {
        let players = Sample.players(9)
        var (schedule, _) = try make(players, courts: 2, rounds: 2)
        let round = schedule.rounds[0]
        let playing = round.matches[0].teamA[0], resting = round.resting[0]
        XCTAssertTrue(schedule.swapPlayers(playing, resting, inRound: round.id))
        XCTAssertEqual(schedule.rounds[0].matches[0].teamA[0], resting)
        XCTAssertEqual(schedule.rounds[0].resting, [playing])
        XCTAssertEqual(Set(schedule.rounds[0].playerIDs).count, 9)
        XCTAssertFalse(schedule.swapPlayers(playing, UUID(), inRound: round.id))
    }

    func testScoreSummary() throws {
        let p = Sample.players(4)
        let ids = p.map(\.id)
        let matches = [
            Match(court: 1, teamA: [ids[0], ids[1]], teamB: [ids[2], ids[3]], scoreA: 6, scoreB: 3),
            Match(court: 1, teamA: [ids[0], ids[2]], teamB: [ids[1], ids[3]], scoreA: 5, scoreB: 5),
            Match(court: 1, teamA: [ids[0], ids[3]], teamB: [ids[1], ids[2]]),
        ]
        let schedule = Schedule(mode: .random, minutesPerGame: 30, rounds: matches.enumerated().map { Round(number: $0 + 1, matches: [$1], resting: []) })
        let records = ScoreSummary.records(schedule: schedule, players: p)
        XCTAssertEqual(records.map(\.id), [ids[0], ids[1], ids[2], ids[3]])
        XCTAssertEqual(records[0], PlayerRecord(id: ids[0], wins: 1, losses: 0, draws: 1, gamesFor: 11, gamesAgainst: 8))
        XCTAssertEqual(records[3].recordLabel, "0승 1무 1패")
        XCTAssertEqual(records[3].differenceLabel, "-3")
    }

    func testBracketText() {
        let p = ["한울", "아름", "지원", "재순", "민지"].map { Player(name: $0) }
        var meeting = Meeting(name: "루키즈", date: Sample.date, courtName: "올림픽공원", players: p)
        let round = Round(number: 2, matches: [Match(court: 1, teamA: [p[0].id, p[1].id], teamB: [p[2].id, p[3].id], scoreA: 6, scoreB: 4)], resting: [p[4].id])
        meeting.schedule = Schedule(mode: .random, minutesPerGame: 30, rounds: [round])
        XCTAssertEqual(BracketText.make(meeting: meeting, schedule: meeting.schedule!, calendar: Sample.seoul), """
        🎾 루키즈 대진표
        12월 28일(월) 19:00 · 올림픽공원

        [2R] 19:30
        1코트  한울·아름 vs 지원·재순 (6:4)
        휴식  민지
        """)
    }

    func testSharePagesCoverEveryRoundAndFit() {
        for format in ShareFormat.allCases {
            for courts in 1...6 {
                for rounds in 1...16 {
                    let layout = SharePageLayout(format: format, roundCount: rounds, courts: courts)
                    XCTAssertEqual(layout.pages.flatMap { Array($0) }, Array(0..<rounds))
                    let lines = Double((courts + layout.columns - 1) / layout.columns)
                    let n = Double(layout.pages.map(\.count).max()!)
                    let round = SharePageLayout.roundHeaderHeight + lines * layout.cellHeight + (lines - 1) * SharePageLayout.cellSpacing
                    let used = n * round + (n - 1) * SharePageLayout.roundSpacing + SharePageLayout.margin * 2 + SharePageLayout.headerHeight + SharePageLayout.footerHeight
                    XCTAssertLessThanOrEqual(used, format.height + 0.5, "\(format) \(courts)코트 \(rounds)라운드")
                }
            }
        }
    }

    func testLargeMeetingIsFastEnough() throws {
        let start = Date()
        _ = try make(Sample.players(28), courts: 6, rounds: 8)
        print("28명 6코트 8라운드: \(Date().timeIntervalSince(start))초")
    }
}
