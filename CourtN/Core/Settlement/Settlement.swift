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
}

struct SettlementShare: Identifiable, Equatable {
    let id: UUID
    let name: String
    let amount: Int
    let isGuest: Bool
    let attendance: Attendance
}

/// 차등 N빵.
///
/// 걷는 돈의 합이 총 비용과 맞도록 나눈다: `Σ(참석 비율 × 1인 금액 + 추가금 − 할인) = 총 비용`.
/// 그래서 게스트가 추가금을 더 내면 그만큼 다른 사람이 덜 내고, 할인해 주면 나머지가 나눠 낸다.
/// 마지막에 한 명씩 단위 올림을 하므로 걷는 돈은 총 비용보다 모자라지 않는다 (남는 돈 = `surplus`).
/// 소수점 오차로 100원이 더 올라가지 않게 전부 정수 분수로 계산한다.
struct Settlement: Equatable {
    let total: Int
    let shares: [SettlementShare]
    /// 끝까지 참석한 회원 한 명이 내는 돈 (그런 사람이 없으면 nil)
    let baseAmount: Int?

    var collected: Int { shares.reduce(0) { $0 + $1.amount } }
    var surplus: Int { collected - total }

    func amount(for id: UUID) -> Int { shares.first { $0.id == id }?.amount ?? 0 }

    init(total: Int, players: [Player], options: SettlementOptions) {
        let total = max(0, total)
        self.total = total

        struct Line { var weight: Int; var adjustment: Int }  // weight: %
        let lines = players.map { player -> Line in
            var line = Line(weight: 100, adjustment: player.isGuest ? max(0, options.guestSurcharge) : 0)
            guard player.attendance.isPartial else { return line }
            switch options.partialDiscount {
            case .byAttendance: line.weight = player.attendance.percent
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
        func roundedUp(_ line: Line) -> Int {
            guard weights > 0 else { return 0 }
            let numerator = max(0, line.weight * pool + line.adjustment * weights)
            let denominator = weights * unit
            return (numerator + denominator - 1) / denominator * unit
        }

        shares = players.enumerated().map { index, player in
            SettlementShare(
                id: player.id, name: player.name, amount: paying.contains(index) ? roundedUp(lines[index]) : 0,
                isGuest: player.isGuest, attendance: player.attendance
            )
        }
        baseAmount = shares.first { !$0.isGuest && !$0.attendance.isPartial }?.amount
    }
}

extension Meeting {
    var settlementResult: Settlement { Settlement(total: totalCost, players: players, options: settlement) }

    /// 낼 돈이 있는데 아직 입금하지 않은 사람
    var unpaidShares: [SettlementShare] {
        settlementResult.shares.filter { $0.amount > 0 && !paidPlayerIDs.contains($0.id) }
    }
}
