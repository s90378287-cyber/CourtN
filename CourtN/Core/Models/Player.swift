import Foundation

enum Gender: String, Codable, CaseIterable, Hashable {
    case male, female, unknown

    var label: String {
        switch self {
        case .male: "남"
        case .female: "여"
        case .unknown: "미정"
        }
    }

    /// 칩을 한 번 누를 때마다 남 → 여 → 미정
    var next: Gender {
        switch self {
        case .male: .female
        case .female: .unknown
        case .unknown: .male
        }
    }
}

/// 실력 1.0~5.0 (NTRP 식). 초 · 중 · 상은 숫자로 바꿔 저장한다.
enum Skill {
    static let range: ClosedRange<Double> = 1.0...5.0
    static let steps: [Double] = stride(from: 1.0, through: 5.0, by: 0.5).map { $0 }
    static let beginner = 2.0
    static let intermediate = 3.0
    static let advanced = 4.0
    /// 실력을 모르는 선수는 대진을 짤 때만 중간값으로 본다 (화면에는 "실력 미정")
    static let assumed = 2.5

    static func label(_ value: Double?) -> String {
        guard let value else { return "실력 미정" }
        return String(format: "%.1f", value)
    }
}

struct Player: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var gender: Gender = .unknown
    /// nil = 미정
    var skill: Double?
    var isGuest = false
    /// 고정 페어 상대. 항상 양쪽이 서로를 가리킨다 (`[Player].setPair` 로만 바꾼다)
    var partnerID: UUID?

    var matchSkill: Double { skill ?? Skill.assumed }
}

extension Array where Element == Player {
    func player(_ id: UUID) -> Player? { first { $0.id == id } }

    /// 고정 페어를 맺거나(`b`), 푼다(nil). 예전 상대가 있으면 양쪽 다 정리한다.
    mutating func setPair(_ a: UUID, with b: UUID?) {
        guard a != b else { return }
        for i in indices where self[i].id == a || self[i].id == b || self[i].partnerID == a || (b != nil && self[i].partnerID == b) {
            self[i].partnerID = nil
        }
        guard let b, let ia = firstIndex(where: { $0.id == a }), let ib = firstIndex(where: { $0.id == b }) else { return }
        self[ia].partnerID = b
        self[ib].partnerID = a
    }

    mutating func removePlayer(_ id: UUID) {
        setPair(id, with: nil)
        removeAll { $0.id == id }
    }

    /// 보관함 명단을 불러올 때: 새 id 로 복사하고 페어 연결을 옮긴다.
    func copiedForNewMeeting() -> [Player] {
        let newIDs = Dictionary(uniqueKeysWithValues: map { ($0.id, UUID()) })
        return map { old in
            var copy = old
            copy.id = newIDs[old.id]!
            copy.partnerID = old.partnerID.flatMap { newIDs[$0] }
            return copy
        }
    }

    /// 새 명단을 더한다. 이름이 같은 선수는 새로 만들지 않고, 새 명단에 적힌 정보만 덮어쓴다.
    mutating func merge(_ incoming: [Player]) {
        var idMap: [UUID: UUID] = [:]
        for new in incoming {
            if let i = firstIndex(where: { $0.name == new.name }) {
                idMap[new.id] = self[i].id
                if new.gender != .unknown { self[i].gender = new.gender }
                if let skill = new.skill { self[i].skill = skill }
                if new.isGuest { self[i].isGuest = true }
            } else {
                idMap[new.id] = new.id
                var added = new
                added.partnerID = nil
                append(added)
            }
        }
        for new in incoming {
            if let partner = new.partnerID, let a = idMap[new.id], let b = idMap[partner] { setPair(a, with: b) }
        }
    }
}
