import Foundation

enum RoundingUnit: Int, Codable, CaseIterable, Hashable {
    case one = 1, hundred = 100, thousand = 1000

    var label: String { self == .one ? "안 함" : "\(Formats.number(rawValue))원" }
}

/// 지각 · 조퇴한 사람에게 깎아 주는 방법
enum PartialDiscount: Codable, Equatable, Hashable {
    /// 선수마다 정한 참석 비율만큼만 낸다
    case byAttendance
    /// 모두 같은 % 를 깎는다
    case percent(Int)
    /// 정해진 금액을 뺀다
    case amount(Int)
}

struct SettlementOptions: Codable, Equatable {
    var rounding: RoundingUnit = .hundred
    var guestSurcharge = 0
    var partialDiscount: PartialDiscount = .byAttendance
    /// 지각 · 조퇴한 사람을 깎아 줄지. 끄면 참석 시간과 상관없이 똑같이 나눈다.
    var usesPartialDiscount = true
}

extension SettlementOptions {
    /// `usesPartialDiscount` 가 없는 예전 저장 파일도 읽는다 (없으면 켜짐)
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            rounding: try values.decode(RoundingUnit.self, forKey: .rounding),
            guestSurcharge: try values.decode(Int.self, forKey: .guestSurcharge),
            partialDiscount: try values.decode(PartialDiscount.self, forKey: .partialDiscount),
            usesPartialDiscount: try values.decodeIfPresent(Bool.self, forKey: .usesPartialDiscount) ?? true
        )
    }
}

struct SettlementShare: Identifiable, Equatable {
    let id: UUID
    let name: String
    /// 낼 돈 (개인 지출을 뺀 뒤, 0원 이상)
    let amount: Int
    let isGuest: Bool
    /// 지각 · 조퇴 차등을 끄면 항상 `.full`
    let attendance: Attendance
    /// 이 사람이 먼저 낸 돈
    var expenses: [PersonalExpense] = []
    /// 먼저 낸 돈이 자기 몫보다 많아 돌려받을 돈
    var refund = 0

    /// "캔볼 9,000 + 물 3,000 공제" (먼저 낸 돈이 없으면 nil)
    var deductionLabel: String? {
        expenses.isEmpty ? nil : expenses.mergedByLabel.map { "\($0.label) \(Formats.number($0.amount))" }.joined(separator: " + ") + " 공제"
    }
}

extension [PersonalExpense] {
    /// 같은 사람이 같은 이름으로 여러 번 낸 돈은 하나로 합친다
    var mergedByLabel: [PersonalExpense] {
        reduce(into: []) { merged, expense in
            if let i = merged.firstIndex(where: { $0.playerID == expense.playerID && $0.label == expense.label }) {
                merged[i].amount += expense.amount
            } else {
                merged.append(expense)
            }
        }
    }
}

/// 차등 N빵.
///
/// 걷는 돈의 합이 총 비용과 맞도록 나눈다: `Σ(참석 비율 × 1인 금액 + 추가금 − 할인) = 총 비용`.
/// 그래서 게스트가 추가금을 더 내면 그만큼 다른 사람이 덜 내고, 할인해 주면 나머지가 나눠 낸다.
/// 마지막에 한 명씩 단위 올림을 하므로 걷는 돈은 총 비용보다 모자라지 않는다 (남는 돈 = `surplus`).
///
/// 개인 지출은 모두가 나눠 낼 비용에 더한 다음, 먼저 낸 사람의 몫에서 뺀다. 그래서 걷는 돈은 `함께 걷을 비용`과 맞는다.
/// 먼저 낸 돈이 자기 몫보다 많으면 그 차이를 돌려받는다 (다른 사람 몫은 그대로).
/// 소수점 오차로 100원이 더 올라가지 않게 전부 정수 분수로 계산한다.
struct Settlement: Equatable {
    /// 함께 걷을 비용 + 개인 지출
    let total: Int
    /// 선수들이 먼저 낸 돈의 합
    let deducted: Int
    let shares: [SettlementShare]
    /// 끝까지 참석한 회원 한 명의 몫. 개인 지출을 빼기 전 금액이다 (그런 사람이 없으면 nil)
    let baseAmount: Int?

    var collected: Int { shares.reduce(0) { $0 + $1.amount } }
    var refunded: Int { shares.reduce(0) { $0 + $1.refund } }
    var surplus: Int { collected - refunded - (total - deducted) }

    func amount(for id: UUID) -> Int { shares.first { $0.id == id }?.amount ?? 0 }

    /// `sharedCost`: 함께 걷을 비용 (개인 지출은 빼고)
    init(total sharedCost: Int, players: [Player], options: SettlementOptions, personalExpenses: [PersonalExpense] = []) {
        // 명단에 없는 사람의 지출은 뺄 곳이 없으므로 계산하지 않는다
        let ids = Set(players.map(\.id))
        let expenses = personalExpenses.filter { $0.amount > 0 && ids.contains($0.playerID) }
        let deducted = expenses.reduce(0) { $0 + $1.amount }
        let total = max(0, sharedCost) + deducted
        self.total = total
        self.deducted = deducted

        // 차등을 끄면 모두 끝까지 참석한 것으로 본다
        let attendances = players.map { options.usesPartialDiscount ? $0.attendance : .full }

        struct Line { var weight: Int; var adjustment: Int }  // weight: %
        let lines = zip(players, attendances).map { player, attendance -> Line in
            var line = Line(weight: 100, adjustment: player.isGuest ? max(0, options.guestSurcharge) : 0)
            guard attendance.isPartial else { return line }
            switch options.partialDiscount {
            case .byAttendance: line.weight = attendance.percent
            case .percent(let off): line.weight = 100 - min(100, max(0, off))
            case .amount(let off): line.adjustment -= max(0, off)
            }
            return line
        }

        // 할인이 커서 0원보다 작아지는 사람은 0원으로 두고, 나머지끼리 다시 나눈다
        var paying = Set(lines.indices)
        var pool = 0, weights = 0
        while true {
            pool = total - paying.reduce(0) { $0 + lines[$1].adjustment }
            weights = paying.reduce(0) { $0 + lines[$1].weight }
            guard weights > 0 else { break }
            let negative = paying.filter { lines[$0].weight * pool + lines[$0].adjustment * weights < 0 }
            if negative.isEmpty { break }
            paying.subtract(negative)
        }

        let unit = options.rounding.rawValue
        /// 한 사람 몫에서 먼저 낸 돈을 빼고 단위 올림한 금액. 0보다 작으면 돌려받을 돈이다.
        func roundedUp(_ index: Int, minus deduction: Int) -> Int {
            let isPaying = weights > 0 && paying.contains(index)
            let denominator = max(1, weights)
            let share = isPaying ? max(0, lines[index].weight * pool + lines[index].adjustment * weights) : 0
            let numerator = share - deduction * denominator
            let step = denominator * unit
            return (numerator > 0 ? (numerator + step - 1) / step : numerator / step) * unit
        }

        shares = players.enumerated().map { index, player in
            let own = expenses.filter { $0.playerID == player.id }
            let amount = roundedUp(index, minus: own.reduce(0) { $0 + $1.amount })
            return SettlementShare(
                id: player.id, name: player.name, amount: max(0, amount), isGuest: player.isGuest,
                attendance: attendances[index], expenses: own, refund: max(0, -amount)
            )
        }
        baseAmount = players.indices.first { !players[$0].isGuest && !attendances[$0].isPartial }.map { roundedUp($0, minus: 0) }
    }
}

extension Meeting {
    var settlementResult: Settlement {
        Settlement(total: totalCost, players: players, options: settlement, personalExpenses: personalExpenses)
    }

    /// 낼 돈이 있는데 아직 입금하지 않은 사람
    var unpaidShares: [SettlementShare] {
        settlementResult.shares.filter { $0.amount > 0 && !paidPlayerIDs.contains($0.id) }
    }
}
