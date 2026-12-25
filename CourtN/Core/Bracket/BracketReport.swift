import Foundation

/// 만들어진(또는 손으로 고친) 대진표가 규칙을 얼마나 지켰는지
struct BracketReport: Equatable {
    /// 연속으로 쉰 횟수 (한 명이 세 번 이어 쉬면 2)
    var consecutiveRests = 0
    /// 3경기 이상 연속으로 뛴 횟수를 모두 더한 값 (한 명이 네 경기 연속이면 2). 대진끼리 비교할 때 쓴다.
    var longStreaks = 0
    /// 3경기 이상 연속으로 뛴 사람 수와 가장 긴 연속 경기 수. 화면에는 이 값을 보여 준다.
    var longStreakPlayers = 0
    var longestStreak = 0
    /// 고정 페어가 아닌데 같은 파트너를 또 만난 횟수
    var repeatedPartners = 0
    /// 같은 코트에서 갈라졌거나 따로 쉰 고정 페어 횟수
    var brokenPairs = 0
    /// 혼복 · 남복/여복 모드에서 성별 조합이 어긋난 경기 수
    var genderMismatches = 0
    /// 끝까지 참석한 선수들의 최소 · 최대 경기 수
    var fewestGames = 0
    var mostGames = 0
    /// 두 팀 실력 평균 차이의 평균
    var averageSkillGap = 0.0
    var largestSkillGap = 0.0
    var games: [UUID: Int] = [:]

    init(schedule: Schedule, players: [Player]) {
        var restStreak: [UUID: Int] = [:], playStreak: [UUID: Int] = [:]
        var longStreakIDs: Set<UUID> = []
        var pairsSeen: Set<Set<UUID>> = []
        var gaps: [Double] = []
        var absentOnce: Set<UUID> = []
        let byID = Dictionary(players.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func genderCode(_ id: UUID) -> Int {
            switch byID[id]?.gender ?? .unknown { case .male: 0; case .female: 1; case .unknown: 2 }
        }

        for round in schedule.rounds {
            absentOnce.formUnion(round.absent)
            // 코트에 4명이 안 모인 라운드(지각 등)는 모두 기다리는 시간이라 세지 않는다
            guard !round.matches.isEmpty else { continue }
            for id in round.resting {
                restStreak[id, default: 0] += 1
                playStreak[id] = 0
                if restStreak[id]! >= 2 { consecutiveRests += 1 }
            }
            for id in round.absent { restStreak[id] = 0; playStreak[id] = 0 }
            for match in round.matches {
                for id in match.playerIDs {
                    games[id, default: 0] += 1
                    restStreak[id] = 0
                    playStreak[id, default: 0] += 1
                    longestStreak = max(longestStreak, playStreak[id]!)
                    if playStreak[id]! >= 3 {
                        longStreaks += 1
                        longStreakIDs.insert(id)
                    }
                }
                for team in [match.teamA, match.teamB] where team.count == 2 {
                    if byID[team[0]]?.partnerID == team[1] { continue }
                    if !pairsSeen.insert(Set(team)).inserted { repeatedPartners += 1 }
                }
                func average(_ team: [UUID]) -> Double {
                    team.map { byID[$0]?.matchSkill ?? Skill.assumed }.reduce(0, +) / Double(max(1, team.count))
                }
                gaps.append(abs(average(match.teamA) - average(match.teamB)))
                if schedule.mode == .mixed || schedule.mode == .separated, match.playerIDs.count == 4 {
                    let g = match.playerIDs.map(genderCode)
                    if GenderTable.cost(mode: schedule.mode, g[0], g[1], g[2], g[3]) >= 1 { genderMismatches += 1 }
                }
            }
            let teams = Set(round.matches.flatMap { [Set($0.teamA), Set($0.teamB)] })
            let resting = Set(round.resting), absent = Set(round.absent)
            for player in players {
                guard let mate = player.partnerID, player.id.uuidString < mate.uuidString,
                      !absent.contains(player.id), !absent.contains(mate) else { continue }
                let bothRest = resting.contains(player.id) && resting.contains(mate)
                if !bothRest, !teams.contains([player.id, mate]) { brokenPairs += 1 }
            }
        }
        longStreakPlayers = longStreakIDs.count
        let fullTime = schedule.playerIDs.filter { !absentOnce.contains($0) }.map { games[$0] ?? 0 }
        fewestGames = fullTime.min() ?? 0
        mostGames = fullTime.max() ?? 0
        averageSkillGap = gaps.isEmpty ? 0 : gaps.reduce(0, +) / Double(gaps.count)
        largestSkillGap = gaps.max() ?? 0
    }
}
