import Foundation

/// 화면 · 공유 문구에 쓰는 숫자 · 날짜 형식
enum Formats {
    /// 12000 → "12,000"
    static func number(_ value: Int) -> String {
        let digits = String(value.magnitude)
        var out = ""
        for (i, c) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append(",") }
            out.append(c)
        }
        return (value < 0 ? "-" : "") + out
    }

    static func won(_ value: Int) -> String { number(value) + "원" }

    static func signedWon(_ value: Int) -> String { (value > 0 ? "+" : "") + won(value) }

    /// "12월 28일(월)"
    static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let c = gregorian(calendar).dateComponents([.month, .day, .weekday], from: date)
        let weekday = ["일", "월", "화", "수", "목", "금", "토"][(c.weekday ?? 1) - 1]
        return "\(c.month ?? 0)월 \(c.day ?? 0)일(\(weekday))"
    }

    /// "19:00"
    static func time(_ date: Date, calendar: Calendar = .current) -> String {
        let c = gregorian(calendar).dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// 120 → "2시간", 150 → "2시간 30분"
    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return [h > 0 ? "\(h)시간" : nil, m > 0 || h == 0 ? "\(m)분" : nil].compactMap { $0 }.joined(separator: " ")
    }

    private static func gregorian(_ base: Calendar) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = base.timeZone
        return calendar
    }
}
