import Foundation

/// 오늘의 승 · 패와 게임 득실
struct PlayerRecord: Identifiable, Equatable {
    let id: UUID
    var wins = 0
    var losses = 0
    var draws = 0
    var gamesFor = 0
    var gamesAgainst = 0

    var difference: Int { gamesFor - gamesAgainst }
    var played: Int { wins + losses + draws }

    var recordLabel: String {
        "\(wins)승 " + (draws > 0 ? "\(draws)무 " : "") + "\(losses)패"
    }
    var differenceLabel: String { difference > 0 ? "+\(difference)" : "\(difference)" }
}

enum ScoreSummary {
    /// 점수를 적은 경기만 센다. 승 많은 순 → 득실 → 얻은 게임 → 명단 순서.
    static func records(schedule: Schedule, players: [Player]) -> [PlayerRecord] {
        var table: [UUID: PlayerRecord] = [:]
        for match in schedule.rounds.flatMap(\.matches) {
            guard let a = match.scoreA, let b = match.scoreB else { continue }
            for (team, own, other) in [(match.teamA, a, b), (match.teamB, b, a)] {
                for id in team {
                    var record = table[id] ?? PlayerRecord(id: id)
                    if own > other { record.wins += 1 } else if own < other { record.losses += 1 } else { record.draws += 1 }
                    record.gamesFor += own
                    record.gamesAgainst += other
                    table[id] = record
                }
            }
        }
        let order = Dictionary(players.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        return table.values.filter { order[$0.id] != nil }.sorted {
            ($1.wins, $1.difference, $1.gamesFor, order[$0.id]!) < ($0.wins, $0.difference, $0.gamesFor, order[$1.id]!)
        }
    }
}
