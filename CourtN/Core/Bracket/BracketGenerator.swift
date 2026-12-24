import Foundation

enum BracketError: Error, Equatable {
    case notEnoughPlayers(Int)

    var message: String {
        switch self {
        case .notEnoughPlayers(let count): "복식은 4명부터 만들 수 있어요. 지금은 \(count)명이에요."
        }
    }
}

/// 복식 대진표 생성.
///
/// 라운드마다 선수 전원을 "코트 자리 + 휴식 자리"에 앉혀 두고, 자리를 맞바꾸며 벌점 합이 작아지는 배치를 찾는다.
/// 씨앗을 바꿔 전체 대진을 여러 벌 만든 뒤 벌점이 가장 작은 것을 쓴다.
/// 인원 · 코트 수 때문에 지킬 수 없는 규칙은 가장 덜 어기는 쪽으로 짜고, 결과는 `BracketReport` 로 알려 준다.
enum BracketGenerator {
    static func generate(
        players: [Player], courts: Int, rounds: Int, mode: MatchMode, minutesPerGame: Int = 30, usesSkill: Bool = true,
        seed: UInt64 = .random(in: .min ... .max)
    ) throws -> Schedule {
        guard players.count >= 4 else { throw BracketError.notEnoughPlayers(players.count) }
        let roundCount = max(1, rounds)
        let context = Context(players: players, courts: max(1, courts), rounds: roundCount, mode: mode, usesSkill: usesSkill)
        var random = SeededGenerator(seed: seed)

        // 인원이 많을수록 한 벌에 드는 시간이 길어 시도 횟수를 줄인다
        let attempts = players.count <= 12 ? 40 : (players.count <= 20 ? 20 : 10)
        var best: (cost: Double, rounds: [Seating])?
        for _ in 0..<attempts {
            let candidate = context.buildSchedule(using: &random)
            if best == nil || candidate.cost < best!.cost { best = candidate }
        }

        let result = best!.rounds.enumerated().map { index, seating in
            Round(
                number: index + 1,
                matches: (0..<seating.courts).map { c in
                    let s = seating.slots[(c * 4)..<(c * 4 + 4)].map { players[$0].id }
                    return Match(court: c + 1, teamA: [s[0], s[1]], teamB: [s[2], s[3]])
                },
                resting: seating.slots.dropFirst(seating.courts * 4).sorted().map { players[$0].id },
                absent: seating.absent.map { players[$0].id }
            )
        }
        return Schedule(mode: mode, minutesPerGame: minutesPerGame, rounds: result)
    }
}

/// 한 라운드의 자리: 앞의 `courts * 4` 칸이 코트(A팀 2 · B팀 2), 나머지는 휴식
private struct Seating {
    var slots: [Int]
    var courts: Int
    var absent: [Int]
}

/// 벌점. 큰 것부터 먼저 지켜진다.
private enum Penalty {
    static let brokenPair = 5_000.0
    static let consecutiveRest = 150.0
    static let thirdGameInARow = 110.0
    static let gameCountGap = 25.0
    /// 두 번째 함께하면 2배, 세 번째는 6배로 커진다
    static let repeatedPartner = 25.0
    static let repeatedOpponent = 5.0
    static let wrongGender = 110.0
}

private struct Context {
    let count: Int
    let courts: Int
    let rounds: Int
    let mode: MatchMode
    let skill: [Double]
    /// 0 남 · 1 여 · 2 미정
    let gender: [Int]
    /// 고정 페어 상대 (없으면 -1)
    let partner: [Int]
    let available: [[Int]]

    init(players: [Player], courts: Int, rounds: Int, mode: MatchMode, usesSkill: Bool) {
        count = players.count
        self.courts = courts
        self.rounds = rounds
        self.mode = mode
        // NTRP 를 끄면 모두 같은 실력으로 봐서 팀 실력 차 벌점이 늘 0 이 된다
        skill = players.map { usesSkill ? $0.matchSkill : 0 }
        gender = players.map { $0.gender == .male ? 0 : ($0.gender == .female ? 1 : 2) }
        let index = Dictionary(uniqueKeysWithValues: players.enumerated().map { ($1.id, $0) })
        partner = players.map { $0.partnerID.flatMap { index[$0] } ?? -1 }
        available = (0..<rounds).map { r in
            players.indices.filter { players[$0].attendance.isAvailable(round: r, of: rounds) }
        }
    }

    // MARK: 전체 대진 한 벌

    func buildSchedule(using random: inout SeededGenerator) -> (cost: Double, rounds: [Seating]) {
        var history = History(count: count)
        var total = 0.0
        var result: [Seating] = []
        for r in 0..<rounds {
            var best: (cost: Double, seating: Seating)?
            for _ in 0..<3 {
                let candidate = seatRound(r, history: history, using: &random)
                if best == nil || candidate.cost < best!.cost { best = candidate }
            }
            total += best!.cost
            history.record(best!.seating, available: available[r], partner: partner)
            result.append(best!.seating)
        }
        // 마지막에 경기 수 차이가 크게 남은 대진은 피한다 (끝까지 있던 선수끼리만 비교)
        let fullTime = (0..<count).filter { p in available.allSatisfy { $0.contains(p) } }.map { history.games[$0] }
        if let most = fullTime.max(), let fewest = fullTime.min(), most - fewest > 1 {
            total += Double(most - fewest - 1) * 200
        }
        return (total, result)
    }

    // MARK: 한 라운드

    private func seatRound(_ round: Int, history: History, using random: inout SeededGenerator) -> (cost: Double, seating: Seating) {
        let here = available[round]
        let courts = min(self.courts, here.count / 4)
        let absent = (0..<count).filter { !here.contains($0) }
        guard courts > 0 else { return (0, Seating(slots: here, courts: 0, absent: absent)) }

        var isHere = [Bool](repeating: false, count: count)
        for p in here { isHere[p] = true }
        var slots = startingOrder(here, isHere: isHere, history: history, using: &random)
        let playing = courts * 4

        // 자리 하나를 앉혔을 때의 벌점을 미리 계산
        var playCost = [Double](repeating: 0, count: count)
        var restCost = [Double](repeating: 0, count: count)
        for p in here {
            let streak = history.playStreak[p], rest = history.restStreak[p], debt = history.debt[p]
            let share = Double(playing) / Double(here.count)
            let afterPlay = debt + 1 - share, afterRest = debt - share
            playCost[p] = Penalty.gameCountGap * afterPlay * afterPlay + (streak >= 2 ? Penalty.thirdGameInARow * Double(streak - 1) : 0)
            restCost[p] = Penalty.gameCountGap * afterRest * afterRest + Penalty.consecutiveRest * Double(rest * rest)
        }

        func groupCost(_ slot: Int) -> Double {
            if slot < playing { return courtCost(slots, at: slot / 4 * 4, isHere: isHere, playCost: playCost, history: history) }
            return restCost[slots[slot]]
        }
        func costOfGroups(_ a: Int, _ b: Int) -> Double {
            let sameCourt = a < playing && b < playing && a / 4 == b / 4
            return sameCourt ? groupCost(a) : groupCost(a) + groupCost(b)
        }

        var order: [(Int, Int)] = []
        for a in 0..<playing { for b in (a + 1)..<slots.count { order.append((a, b)) } }
        order.shuffle(using: &random)
        // 고정 페어는 두 명이 함께 움직여야 하므로 "팀 ↔ 팀", "팀 ↔ 휴식 2명" 맞바꾸기도 해 본다
        let hasPairs = here.contains { partner[$0] >= 0 && isHere[partner[$0]] }

        var improved = true, passes = 0
        while improved, passes < 12 {
            improved = false
            passes += 1
            for (a, b) in order {
                let before = costOfGroups(a, b)
                slots.swapAt(a, b)
                if costOfGroups(a, b) < before - 1e-9 { improved = true } else { slots.swapAt(a, b) }
            }
            if hasPairs, moveTeams(&slots, playing: playing, isHere: isHere, playCost: playCost, restCost: restCost, history: history) {
                improved = true
            }
        }

        var total = 0.0
        for c in 0..<courts { total += courtCost(slots, at: c * 4, isHere: isHere, playCost: playCost, history: history) }
        for s in playing..<max(playing, slots.count) { total += restCost[slots[s]] }
        return (total, Seating(slots: slots, courts: courts, absent: absent))
    }

    /// 급한 사람(오래 쉰 사람) 먼저, 페어는 붙여서 앉힌 첫 배치
    private func startingOrder(_ here: [Int], isHere: [Bool], history: History, using random: inout SeededGenerator) -> [Int] {
        func urgency(_ p: Int) -> Double {
            Double(history.restStreak[p]) * 10 - history.debt[p] * 2 - (history.playStreak[p] >= 2 ? 15 : 0)
        }
        var units: [(members: [Int], key: Double)] = []
        for p in here {
            let mate = partner[p]
            if mate >= 0, isHere[mate] {
                if p < mate { units.append(([p, mate], max(urgency(p), urgency(mate)) + Double.random(in: 0..<1, using: &random))) }
            } else {
                units.append(([p], urgency(p) + Double.random(in: 0..<1, using: &random)))
            }
        }
        units.sort { $0.key > $1.key }
        // 페어가 팀 칸(짝수 자리)에서 시작하도록, 혼자 남은 한 명은 다음 한 명과 붙인다
        var slots: [Int] = []
        var waitingPairs: [[Int]] = []
        for unit in units {
            if unit.members.count == 2, slots.count % 2 == 1 { waitingPairs.append(unit.members); continue }
            slots += unit.members
            if slots.count % 2 == 0 { waitingPairs.forEach { slots += $0 }; waitingPairs = [] }
        }
        waitingPairs.forEach { slots.insert(contentsOf: $0, at: 0) }
        return slots
    }

    private func moveTeams(
        _ slots: inout [Int], playing: Int, isHere: [Bool], playCost: [Double], restCost: [Double], history: History
    ) -> Bool {
        func cost(_ slots: [Int]) -> Double {
            var total = 0.0
            for c in stride(from: 0, to: playing, by: 4) { total += courtCost(slots, at: c, isHere: isHere, playCost: playCost, history: history) }
            for s in playing..<max(playing, slots.count) { total += restCost[slots[s]] }
            return total
        }
        var current = cost(slots)
        var improved = false
        for team in stride(from: 0, to: playing, by: 2) {
            for other in stride(from: team + 2, to: playing, by: 2) where other / 4 != team / 4 {
                var trial = slots
                trial.swapAt(team, other)
                trial.swapAt(team + 1, other + 1)
                let value = cost(trial)
                if value < current - 1e-9 { slots = trial; current = value; improved = true }
            }
            guard slots.count - playing >= 2 else { continue }
            for i in playing..<(slots.count - 1) {
                for j in (i + 1)..<slots.count {
                    var trial = slots
                    trial.swapAt(team, i)
                    trial.swapAt(team + 1, j)
                    let value = cost(trial)
                    if value < current - 1e-9 { slots = trial; current = value; improved = true }
                }
            }
        }
        return improved
    }

    // MARK: 벌점

    private func courtCost(_ slots: [Int], at start: Int, isHere: [Bool], playCost: [Double], history: History) -> Double {
        let a = slots[start], b = slots[start + 1], c = slots[start + 2], d = slots[start + 3]
        var cost = playCost[a] + playCost[b] + playCost[c] + playCost[d]
        cost += teamCost(a, b, isHere: isHere, history: history) + teamCost(c, d, isHere: isHere, history: history)
        for (x, y) in [(a, c), (a, d), (b, c), (b, d)] {
            let met = Double(history.opponents[x * count + y])
            cost += Penalty.repeatedOpponent * met * met
        }

        let gap = abs((skill[a] + skill[b]) - (skill[c] + skill[d])) / 2
        switch mode {
        case .balanced: cost += 50 * gap + 30 * gap * gap
        case .mixed, .separated: cost += 15 * gap
        case .random: break
        }
        switch mode {
        case .mixed, .separated:
            cost += Penalty.wrongGender * GenderTable.cost(mode: mode, gender[a], gender[b], gender[c], gender[d])
        case .balanced, .random: break
        }
        return cost
    }

    private func teamCost(_ a: Int, _ b: Int, isHere: [Bool], history: History) -> Double {
        if partner[a] == b { return 0 }
        var cost = 0.0
        if partner[a] >= 0, isHere[partner[a]] { cost += Penalty.brokenPair }
        if partner[b] >= 0, isHere[partner[b]] { cost += Penalty.brokenPair }
        let together = Double(history.partners[a * count + b])
        return cost + Penalty.repeatedPartner * together * (together + 1)
    }
}

/// 네 명의 성별 조합이 모드에 얼마나 어긋나는지 (0 = 딱 맞음). 미정은 가장 좋은 쪽으로 본다.
enum GenderTable {
    private static let mixed = build(.mixed)
    private static let separated = build(.separated)

    static func cost(mode: MatchMode, _ a: Int, _ b: Int, _ c: Int, _ d: Int) -> Double {
        let index = a * 27 + b * 9 + c * 3 + d
        return mode == .mixed ? mixed[index] : separated[index]
    }

    private static func build(_ mode: MatchMode) -> [Double] {
        (0..<81).map { index in
            let raw = [index / 27, index / 9 % 3, index / 3 % 3, index % 3]
            var best = Double.infinity
            for bits in 0..<16 {
                // 미정 자리만 bits 로 채운다
                let g = raw.enumerated().map { $1 == 2 ? (bits >> $0) & 1 : $1 }
                best = min(best, known(mode, g))
            }
            return best
        }
    }

    private static func known(_ mode: MatchMode, _ g: [Int]) -> Double {
        let women = g.reduce(0, +)
        let teamA = g[0] + g[1], teamB = g[2] + g[3]
        if mode == .mixed {
            if teamA == 1, teamB == 1 { return 0 }
            if women == 0 || women == 4 { return 0.5 }  // 남은 사람끼리 남복 · 여복
            return teamA == 1 || teamB == 1 ? 1 : 2     // 혼복 팀 vs 동성 팀 / 남복 팀 vs 여복 팀
        }
        if women == 0 || women == 4 { return 0 }
        // 3:1 이 2:2 보다 아주 조금 싸야, 자리를 하나씩 바꾸며 2:2 두 코트 → 남복 + 여복으로 내려갈 수 있다
        if women != 2 { return 1 }
        return teamA == 1 ? 1.1 : 1.5
    }
}

private struct History {
    var games: [Int]
    var restStreak: [Int]
    var playStreak: [Int]
    /// 공평한 몫보다 더 친 경기 수 (음수 = 덜 침). 지각 · 조퇴한 선수는 있는 라운드만 센다.
    var debt: [Double]
    var partners: [Int]
    var opponents: [Int]
    private let count: Int

    init(count: Int) {
        self.count = count
        games = Array(repeating: 0, count: count)
        restStreak = games
        playStreak = games
        debt = Array(repeating: 0, count: count)
        partners = Array(repeating: 0, count: count * count)
        opponents = partners
    }

    mutating func record(_ seating: Seating, available: [Int], partner: [Int]) {
        guard seating.courts > 0 else { return }
        let playing = seating.courts * 4
        let share = Double(playing) / Double(available.count)
        for (slot, p) in seating.slots.enumerated() {
            if slot < playing {
                games[p] += 1
                playStreak[p] += 1
                restStreak[p] = 0
                debt[p] += 1 - share
            } else {
                playStreak[p] = 0
                restStreak[p] += 1
                debt[p] -= share
            }
        }
        for c in 0..<seating.courts {
            let s = Array(seating.slots[(c * 4)..<(c * 4 + 4)])
            for (x, y) in [(s[0], s[1]), (s[2], s[3])] where partner[x] != y { add(&partners, x, y) }
            for (x, y) in [(s[0], s[2]), (s[0], s[3]), (s[1], s[2]), (s[1], s[3])] { add(&opponents, x, y) }
        }
    }

    private func add(_ table: inout [Int], _ x: Int, _ y: Int) {
        table[x * count + y] += 1
        table[y * count + x] += 1
    }
}
