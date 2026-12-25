import Foundation

/// 개인 지출에 직접 적은 항목 이름을 최근 것부터 5개까지 기억한다 (기기 안 UserDefaults). 처음에는 비어 있다.
struct RecentLabels {
    static let key = "recentExpenseLabels"
    static let limit = 5

    let defaults: UserDefaults

    var all: [String] { Array((defaults.stringArray(forKey: Self.key) ?? []).prefix(Self.limit)) }

    /// 맨 앞에 넣는다. 앞뒤 공백 · 대소문자만 다른 이름은 같은 것으로 보고 하나만 남긴다.
    func add(_ label: String) {
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { return }
        let others = all.filter { Self.normalized($0) != Self.normalized(label) }
        defaults.set(Array(([label] + others).prefix(Self.limit)), forKey: Self.key)
    }

    func clear() { defaults.removeObject(forKey: Self.key) }

    /// 입력한 글자가 들어 있는 것만. 비어 있으면 모두, 이미 똑같이 적은 것은 뺀다.
    static func suggestions(_ labels: [String], for input: String) -> [String] {
        let input = normalized(input)
        return input.isEmpty ? labels : labels.filter { normalized($0).contains(input) && normalized($0) != input }
    }

    private static func normalized(_ label: String) -> String {
        label.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping.lowercased()
    }
}
