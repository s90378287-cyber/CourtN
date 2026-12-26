import Foundation

enum MatchMode: String, Codable, CaseIterable, Hashable {
    case balanced, random, mixed, separated

    var label: String {
        switch self {
        case .balanced: "밸런스"
        case .random: "랜덤 셔플"
        case .mixed: "혼복 우선"
        case .separated: "남복·여복"
        }
    }

    var detail: String {
        switch self {
        case .balanced: "두 팀 실력 평균을 맞춰요"
        case .random: "실력과 상관없이 섞어요"
        case .mixed: "남녀 한 명씩 한 팀으로"
        case .separated: "남자끼리, 여자끼리"
        }
    }
}

struct BracketOptions: Codable, Equatable {
    var mode: MatchMode = .balanced
    var minutesPerGame = 30
    /// nil = 총 시간 ÷ 경기 시간으로 자동
    var manualRounds: Int?
    /// NTRP(실력 등급)를 쓸지. 끄면 실력 숫자를 감추고 대진에도 반영하지 않는다 (입력해 둔 값은 지우지 않는다).
    var usesSkill = true

    static let roundRange = 1...16
    static let minuteChoices = [15, 20, 25, 30, 40, 60]
}

extension BracketOptions {
    /// `usesSkill` 이 없는 예전 저장 파일도 읽는다 (없으면 켜짐)
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            mode: try values.decode(MatchMode.self, forKey: .mode),
            minutesPerGame: try values.decode(Int.self, forKey: .minutesPerGame),
            manualRounds: try values.decodeIfPresent(Int.self, forKey: .manualRounds),
            usesSkill: try values.decodeIfPresent(Bool.self, forKey: .usesSkill) ?? true
        )
    }
}

struct Match: Identifiable, Codable, Equatable {
    var id = UUID()
    /// 1부터
    var court: Int
    var teamA: [UUID]
    var teamB: [UUID]
    var scoreA: Int?
    var scoreB: Int?

    var playerIDs: [UUID] { teamA + teamB }
    var hasScore: Bool { scoreA != nil && scoreB != nil }
}

struct Round: Identifiable, Codable, Equatable {
    var id = UUID()
    /// 1부터
    var number: Int
    var matches: [Match]
    /// 이번 라운드에 쉬는 선수
    var resting: [UUID]

    var playerIDs: [UUID] { matches.flatMap(\.playerIDs) + resting }
}

extension Round {
    private enum OldKeys: String, CodingKey { case absent }

    /// 지각 · 조퇴가 있던 때의 저장 파일은 늦거나 먼저 간 선수를 `absent` 에 따로 적었다. 빠지는 선수가 없게 휴식으로 읽는다.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let absent = try decoder.container(keyedBy: OldKeys.self).decodeIfPresent([UUID].self, forKey: .absent) ?? []
        self.init(
            id: try values.decode(UUID.self, forKey: .id),
            number: try values.decode(Int.self, forKey: .number),
            matches: try values.decode([Match].self, forKey: .matches),
            resting: try values.decode([UUID].self, forKey: .resting) + absent
        )
    }
}

struct Schedule: Codable, Equatable {
    var mode: MatchMode
    var minutesPerGame: Int
    var rounds: [Round]

    var playerIDs: [UUID] { rounds.first?.playerIDs ?? [] }
    var hasAnyScore: Bool { rounds.contains { $0.matches.contains(where: \.hasScore) } }

    /// 같은 라운드 안에서 두 선수의 자리를 맞바꾼다 (코트 ↔ 코트, 코트 ↔ 휴식). 적어 둔 점수는 그대로 둔다.
    @discardableResult
    mutating func swapPlayers(_ a: UUID, _ b: UUID, inRound roundID: UUID) -> Bool {
        guard a != b, let r = rounds.firstIndex(where: { $0.id == roundID }) else { return false }
        let ids = rounds[r].playerIDs
        guard ids.contains(a), ids.contains(b) else { return false }
        func exchange(_ list: [UUID]) -> [UUID] { list.map { $0 == a ? b : ($0 == b ? a : $0) } }
        for m in rounds[r].matches.indices {
            rounds[r].matches[m].teamA = exchange(rounds[r].matches[m].teamA)
            rounds[r].matches[m].teamB = exchange(rounds[r].matches[m].teamB)
        }
        rounds[r].resting = exchange(rounds[r].resting)
        return true
    }

    mutating func setScore(_ a: Int?, _ b: Int?, matchID: UUID) {
        for r in rounds.indices {
            if let m = rounds[r].matches.firstIndex(where: { $0.id == matchID }) {
                rounds[r].matches[m].scoreA = a
                rounds[r].matches[m].scoreB = b
            }
        }
    }
}
