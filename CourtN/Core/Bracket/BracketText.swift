import Foundation

/// 메시지로 보내는 텍스트 대진표
enum BracketText {
    static func make(meeting: Meeting, schedule: Schedule, calendar: Calendar = .current) -> String {
        func names(_ ids: [UUID], _ separator: String) -> String {
            ids.map { meeting.players.player($0)?.name ?? "(빠진 선수)" }.joined(separator: separator)
        }
        var lines = ["🎾 \(meeting.displayName) 대진표"]
        lines.append((["\(Formats.day(meeting.date, calendar: calendar)) \(Formats.time(meeting.date, calendar: calendar))"]
            + (meeting.courtName.isEmpty ? [] : [meeting.courtName])).joined(separator: " · "))
        for round in schedule.rounds {
            lines.append("")
            lines.append("[\(round.number)R] \(startTime(of: round, meeting: meeting, schedule: schedule, calendar: calendar))")
            for match in round.matches {
                let score = match.hasScore ? " (\(match.scoreA!):\(match.scoreB!))" : ""
                lines.append("\(Formats.court(match.court))  \(names(match.teamA, "·")) vs \(names(match.teamB, "·"))\(score)")
            }
            if !round.resting.isEmpty { lines.append("휴식  \(names(round.resting, ", "))") }
        }
        return lines.joined(separator: "\n")
    }

    static func startTime(of round: Round, meeting: Meeting, schedule: Schedule, calendar: Calendar = .current) -> String {
        Formats.time(meeting.date.addingTimeInterval(Double((round.number - 1) * schedule.minutesPerGame * 60)), calendar: calendar)
    }
}
