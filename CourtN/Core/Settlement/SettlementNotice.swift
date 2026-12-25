import Foundation

/// 카톡 정산 공지 문구
enum SettlementNotice {
    static func make(meeting: Meeting, account: BankAccount, calendar: Calendar = .current) -> String {
        let result = meeting.settlementResult
        var lines = ["🎾 \(meeting.displayName) 정산 안내"]
        lines.append(([Formats.day(meeting.date, calendar: calendar)]
            + (meeting.courtName.isEmpty ? [] : [meeting.courtName])
            + ["\(meeting.players.count)명"]).joined(separator: " · "))
        lines.append("")

        lines.append("총 \(Formats.won(meeting.totalCost))")
        let costs = [("코트비", meeting.courtFee), ("캔볼비", meeting.ballFee), ("기타", meeting.otherFee)].filter { $0.1 > 0 }
        if costs.count > 1 {
            lines.append("(" + costs.map { "\($0.0) \(Formats.number($0.1))" }.joined(separator: " + ") + ")")
        }

        // 기본 금액이 같은 사람은 한 줄로 끝내고, 다른 금액만 이름을 적는다
        let base = result.baseAmount
        if let base {
            lines.append("💰 1인 \(Formats.won(base))")
        }
        var groups: [(title: String, amount: Int, names: [String])] = []
        for share in result.shares where share.isGuest || share.attendance.isPartial {
            if let base, share.amount == base { continue }
            let title = [share.isGuest ? "게스트" : nil, share.attendance.isPartial ? share.attendance.kind.label : nil]
                .compactMap { $0 }.joined(separator: "·")
            if let i = groups.firstIndex(where: { $0.title == title && $0.amount == share.amount }) {
                groups[i].names.append(share.name)
            } else {
                groups.append((title, share.amount, [share.name]))
            }
        }
        for group in groups {
            lines.append("· \(group.title) \(Formats.won(group.amount)) (\(group.names.joined(separator: ", ")))")
        }

        if account.isComplete {
            lines.append("")
            lines.append("🏦 \(account.line)")
        }
        lines.append("")
        lines.append("입금 후 톡 남겨 주세요 🙏")
        return lines.joined(separator: "\n")
    }
}
