import Foundation

/// 정산 공지 문구
enum SettlementNotice {
    /// 화면에 보여 주고 복사할 문구: 직접 고친 문구가 있으면 그대로, 없으면 지금 금액 · 계좌로 새로 만든다
    static func text(meeting: Meeting, account: BankAccount, calendar: Calendar = .current) -> String {
        meeting.customNotice ?? make(meeting: meeting, account: account, calendar: calendar)
    }

    /// 자동으로 만든 문구
    static func make(meeting: Meeting, account: BankAccount, calendar: Calendar = .current) -> String {
        let result = meeting.settlementResult
        var lines = ["🎾 \(meeting.displayName) 정산 안내"]
        lines.append(([Formats.day(meeting.date, calendar: calendar)]
            + (meeting.courtName.isEmpty ? [] : [meeting.courtName])
            + ["\(meeting.players.count)명"]).joined(separator: " · "))
        lines.append("")

        lines.append("총 \(Formats.won(result.total))")
        let costs = [("코트비", meeting.courtFee), ("캔볼비", meeting.ballFee), ("기타", meeting.otherFee)].filter { $0.1 > 0 }
            .map { "\($0.0) \(Formats.number($0.1))" }
        let expenses = result.shares.flatMap { share in
            share.expenses.mergedByLabel.map { "\($0.label) \(Formats.number($0.amount))(\(share.name))" }
        }
        if costs.count > 1 || !expenses.isEmpty {
            lines.append("(" + (costs + expenses).joined(separator: " + ") + ")")
        }

        // 기본 금액이 같은 사람은 한 줄로 끝내고, 다른 금액만 이름을 적는다
        let base = result.baseAmount
        if let base {
            lines.append("💰 1인 \(Formats.won(base))")
        }
        var groups: [(title: String, amount: Int, names: [String])] = []
        var deductions: [String] = []
        for share in result.shares {
            let title = [share.isGuest ? "게스트" : nil, share.attendance.isPartial ? share.attendance.kind.label : nil]
                .compactMap { $0 }.joined(separator: "·")
            if let deduction = share.deductionLabel {
                let amount = share.refund > 0 ? "\(Formats.won(share.refund)) 돌려받기" : Formats.won(share.amount)
                deductions.append("· \(share.name) \(amount) (\([title, deduction].filter { !$0.isEmpty }.joined(separator: ", ")))")
                continue
            }
            if title.isEmpty || share.amount == base { continue }
            if let i = groups.firstIndex(where: { $0.title == title && $0.amount == share.amount }) {
                groups[i].names.append(share.name)
            } else {
                groups.append((title, share.amount, [share.name]))
            }
        }
        for group in groups {
            lines.append("· \(group.title) \(Formats.won(group.amount)) (\(group.names.joined(separator: ", ")))")
        }

        lines += deductions

        if account.isComplete {
            lines.append("")
            lines.append("🏦 \(account.line)")
        }
        lines.append("")
        lines.append("입금 후 알려 주세요 🙏")
        return lines.joined(separator: "\n")
    }
}
