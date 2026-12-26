import Foundation

enum RoundingUnit: Int, Codable, CaseIterable, Hashable {
    case one = 1, hundred = 100, thousand = 1000

    var label: String { self == .one ? "안 함" : "\(Formats.number(rawValue))원" }
}

/// 예전 저장 파일에 있던 지각 · 조퇴 할인 값은 읽지 않고 넘어간다
struct SettlementOptions: Codable, Equatable {
    var rounding: RoundingUnit = .hundred
    var guestSurcharge = 0
}

struct SettlementShare: Identifiable, Equatable {
    let id: UUID
    let name: String
    /// 낼 돈 (개인 지출을 뺀 뒤, 0원 이상)
    let amount: Int
    let isGuest: Bool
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

/// N빵.
///
/// 걷는 돈의 합이 총 비용과 맞도록 나눈다: `Σ(1인 금액 + 게스트 추가금) = 총 비용`.
/// 그래서 게스트가 추가금을 더 내면 그만큼 다른 사람이 덜 낸다.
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
    /// 회원 한 명의 몫. 개인 지출을 빼기 전 금액이다 (모두 게스트면 nil)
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

        let extras = players.map { $0.isGuest ? max(0, options.guestSurcharge) : 0 }
        // 게스트 추가금이 비용보다 커서 0원보다 작아지는 사람은 0원으로 두고, 나머지끼리 다시 나눈다
        var paying = Set(players.indices)
        var pool = total
        while !paying.isEmpty {
            pool = total - paying.reduce(0) { $0 + extras[$1] }
            let negative = paying.filter { pool + extras[$0] * paying.count < 0 }
            if negative.isEmpty { break }
            paying.subtract(negative)
        }

        let unit = options.rounding.rawValue
        /// 한 사람 몫에서 먼저 낸 돈을 빼고 단위 올림한 금액. 0보다 작으면 돌려받을 돈이다.
        func roundedUp(_ index: Int, minus deduction: Int) -> Int {
            let denominator = max(1, paying.count)
            let share = paying.contains(index) ? pool + extras[index] * denominator : 0
            let numerator = share - deduction * denominator
            let step = denominator * unit
            return (numerator > 0 ? (numerator + step - 1) / step : numerator / step) * unit
        }

        shares = players.enumerated().map { index, player in
            let own = expenses.filter { $0.playerID == player.id }
            let amount = roundedUp(index, minus: own.reduce(0) { $0 + $1.amount })
            return SettlementShare(
                id: player.id, name: player.name, amount: max(0, amount), isGuest: player.isGuest,
                expenses: own, refund: max(0, -amount)
            )
        }
        baseAmount = players.indices.first { !players[$0].isGuest }.map { roundedUp($0, minus: 0) }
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
