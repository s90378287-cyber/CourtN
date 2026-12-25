import Foundation

struct Meeting: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var date = Meeting.nextHour(after: Date())
    var courtName = ""
    var courtCount = 2
    var totalMinutes = 120
    var courtFee = 0
    var ballFee = 0
    var otherFee = 0
    var players: [Player] = []
    var bracketOptions = BracketOptions()
    var schedule: Schedule?
    var settlement = SettlementOptions()
    var paidPlayerIDs: Set<UUID> = []
    /// 총무가 직접 고친 정산 공지. nil = 자동 문구 (이 항목이 없는 예전 저장 파일도 nil 로 읽는다)
    var customNotice: String?

    static let courtRange = 1...6
    static let minuteRange = 30...480

    /// 새 모임의 처음 시각: 다음 정각
    static func nextHour(after date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 3600).rounded(.down) * 3600 + 3600)
    }

    var totalCost: Int { courtFee + ballFee + otherFee }

    /// 새 모임으로 넘어갈 때 보관할 만한 내용이 있는지
    var hasContent: Bool {
        !players.isEmpty || totalCost > 0 || !name.isEmpty || !courtName.isEmpty
    }

    var displayName: String { name.isEmpty ? "테니스 모임" : name }

    var suggestedRounds: Int {
        min(BracketOptions.roundRange.upperBound, max(1, totalMinutes / max(1, bracketOptions.minutesPerGame)))
    }

    var roundCount: Int { bracketOptions.manualRounds ?? suggestedRounds }

    /// 대진표를 만든 뒤 선수가 추가되거나 빠졌는지
    var isScheduleStale: Bool {
        guard let schedule else { return false }
        return Set(schedule.playerIDs) != Set(players.map(\.id))
    }
}

/// 보관함에 저장한 모임 명단 (우리모임, 평일모임 …)
struct SavedRoster: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var players: [Player]
    var courtName = ""
    var courtCount = 2
    var updatedAt = Date()
}

/// 총무 계좌. 기기 안에만 저장한다.
struct BankAccount: Codable, Equatable {
    var bank = ""
    var number = ""
    var holder = ""

    var isComplete: Bool {
        ![bank, number].contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var line: String {
        let base = "\(bank) \(number)"
        return holder.isEmpty ? base : "\(base) (\(holder))"
    }
}

/// 저장 파일 전체. 속성 이름은 저장 파일에 들어가므로 바꾸려면 `formatVersion` 을 올리고 옮기는 코드를 먼저 만든다.
struct AppData: Codable, Equatable {
    static let currentVersion = 1

    var formatVersion = AppData.currentVersion
    var current = Meeting()
    var history: [Meeting] = []
    var rosters: [SavedRoster] = []
    var account = BankAccount()
}
