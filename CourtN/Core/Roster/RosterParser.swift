import Foundation

/// 카톡에서 복사한 명단 글을 선수 목록으로 바꾼다.
///
/// 읽을 수 있는 모양 (섞여 있어도 된다)
/// 1. 번호 명단      `1. 김한울(여/2.5)` · `3. 박아름 게스트` · `① 한울`
/// 2. 이름만 나열     `한울, 아름, 지원, 재순` · `한울/아름/지원` · `한울 아름 지원`
/// 3. 구역 나눔       `남: 재순, 지원` · `[게스트]` 다음 줄들 · `불참: 민수`(뺀다)
/// 4. 띄어쓰기 · 기호  `- 한울 여 2.5 지각` · `✅ 재순 / 남 / 중`
/// 5. 카톡 대화 복사   `[김한울] [오후 3:12] 참석이요`
/// 그 밖에 `한울&재순`(고정 페어), `한울+1`(동반 게스트)도 읽는다.
struct ParsedRoster: Equatable {
    var players: [Player] = []
    /// 선수로 읽지 않은 줄 (제목 · 장소 · 날짜 등). 사용자가 빠진 사람이 없는지 확인할 수 있게 보여 준다.
    var ignoredLines: [String] = []
    /// 불참 · 대기로 적혀 뺀 이름
    var excludedNames: [String] = []
    /// 두 번 이상 적혀 하나로 합친 이름
    var mergedNames: [String] = []
}

enum RosterParser {
    static func parse(_ text: String) -> ParsedRoster {
        var state = State()
        let lines = splitInlineNumbers(normalize(text))
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // 번호가 붙은 줄이 2개 이상이면, 번호도 정보도 없는 줄은 제목이나 인사말로 본다
        state.hasNumberedList = lines.filter { stripMarker(chatBody($0)?.body ?? $0).isNumbered }.count >= 2
        for line in lines { state.readLine(line) }
        return state.finish()
    }

    // MARK: - 단어 분류

    fileprivate enum Section { case normal, guest, male, female, excluded }

    fileprivate enum Attribute: Equatable {
        case gender(Gender)
        case skill(Double)
        case guest
        case attendance(AttendanceKind)
        case percent(Int)
        case pair
        case plusGuest(Int)
        case excluded
        /// 이름이 아닌 것은 분명하지만 쓰지 않는 말 (총무, 7시, 구력 3년 …)
        case noise
    }

    private static let genderWords: [String: Gender] = [
        "남": .male, "남자": .male, "남성": .male, "m": .male, "male": .male, "♂": .male,
        "여": .female, "여자": .female, "여성": .female, "f": .female, "w": .female, "female": .female, "♀": .female,
    ]
    private static let skillWords: [String: Double] = [
        "초": Skill.beginner, "초급": Skill.beginner, "초보": Skill.beginner, "초심": Skill.beginner, "하": Skill.beginner,
        "초중": 2.5, "초중급": 2.5,
        "중": Skill.intermediate, "중급": Skill.intermediate,
        "중상": 3.5, "중상급": 3.5, "중고급": 3.5,
        "상": Skill.advanced, "상급": Skill.advanced, "고급": Skill.advanced,
    ]
    private static let guestWords: Set<String> = ["게스트", "게", "g", "guest", "손님", "용병"]
    private static let lateWords: Set<String> = ["지각", "늦참", "늦음", "늦게", "늦어요", "늦어", "늦게참석"]
    private static let earlyWords: Set<String> = ["조퇴", "일찍", "먼저", "조기퇴근", "일찍감", "먼저감"]
    private static let pairWords: Set<String> = ["페어", "파트너", "짝", "고정페어"]
    private static let excludedWords: Set<String> = ["불참", "불참이요", "불참합니다", "불참해요", "못가요", "못감", "취소", "대기"]
    private static let joinWords: Set<String> = [
        "참석", "참가", "참여", "확정", "ㅊㅅ", "ㅇㅇ", "저요", "저도", "저두", "저", "저는", "나도", "네", "넵", "갑니다", "가요", "콜", "o", "ok",
    ]
    private static let noiseWords: Set<String> = [
        "총무", "회장", "부회장", "코치", "님", "씨", "회원", "정회원", "준회원", "ntrp", "구력", "실력", "성별", "이름",
        "입금", "입금완료", "완료", "정모", "모임", "번개", "명단", "선수", "코트", "테니스", "테니스장", "오늘", "내일", "이번주",
        "토요일", "일요일", "월요일", "화요일", "수요일", "목요일", "금요일", "오전", "오후", "저녁", "아침",
        "예정", "도착", "출발", "부터", "까지", "정도", "친구", "지인", "동반", "신규", "주차", "가능", "하실분", "하실", "분", "선착순",
        "마감", "모집", "공지", "투표", "회비", "참가비", "코트비", "볼비", "장소", "시간", "일시", "날짜", "일정", "안내", "문의",
        "토요", "일요", "주말", "평일", "정기", "복식", "단식", "난타", "게임", "vs", "및", "외",
    ]
    private static let sectionLabels: [String: Section] = [
        "참석": .normal, "참가": .normal, "참석자": .normal, "참가자": .normal, "참석명단": .normal, "참가명단": .normal, "참여": .normal,
        "명단": .normal, "선수": .normal, "선수명단": .normal, "멤버": .normal, "회원": .normal, "정회원": .normal, "확정": .normal,
        "게스트": .guest, "게스트명단": .guest, "guest": .guest,
        "남": .male, "남자": .male, "남성": .male, "남자회원": .male,
        "여": .female, "여자": .female, "여성": .female, "여자회원": .female,
        "불참": .excluded, "불참자": .excluded, "대기": .excluded, "대기자": .excluded, "취소": .excluded, "미정": .excluded, "대기명단": .excluded,
    ]

    fileprivate static func attributes(of raw: String) -> [Attribute]? {
        let token = raw.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".!~^:=*"))
        if token.isEmpty { return [.noise] }
        if let g = genderWords[token] { return [.gender(g)] }
        if let s = skillWords[token] { return [.skill(s)] }
        if guestWords.contains(token) { return [.guest] }
        if lateWords.contains(token) { return [.attendance(.late)] }
        if earlyWords.contains(token) { return [.attendance(.leaveEarly)] }
        if pairWords.contains(token) { return [.pair] }
        if excludedWords.contains(token) { return [.excluded] }
        if joinWords.contains(token) || noiseWords.contains(token) { return [.noise] }

        if token.hasPrefix("+"), let n = Int(token.dropFirst()) { return [.plusGuest(min(4, n))] }
        if token.hasSuffix("%"), let n = Int(token.dropLast()) { return [.percent(n)] }
        if let value = Double(token) {
            if Skill.range.contains(value) { return [.skill(value)] }
            if value > 0, value < 1 { return [.percent(Int((value * 100).rounded()))] }
            return [.noise]
        }
        // 붙여 쓴 정보: "여2.5" · "2.5남" · "ntrp3.0" · "남중"
        for (word, gender) in genderWords where token.count > word.count {
            let rest: Substring? = token.hasPrefix(word) ? token.dropFirst(word.count)
                : (token.hasSuffix(word) ? token.dropLast(word.count) : nil)
            guard let rest else { continue }
            if let value = Double(rest), Skill.range.contains(value) { return [.gender(gender), .skill(value)] }
            if ["남", "여"].contains(word), token.hasPrefix(word), let value = skillWords[String(rest)] {
                return [.gender(gender), .skill(value)]
            }
        }
        if token.hasPrefix("ntrp"), let value = Double(token.dropFirst(4)), Skill.range.contains(value) { return [.skill(value)] }

        // 숫자가 섞인 말(7시, 19:30, 12/28, 3년, 90년생, 5분)은 이름이 아니다
        if token.first?.isNumber == true { return [.noise] }
        if token.contains("늦") { return [.attendance(.late)] }
        if token.contains("불참") { return [.excluded] }
        if token.contains("참석") || token.contains("참가") { return [.noise] }
        if token.count >= 3, ["요", "니다", "세요", "할게", "갈게"].contains(where: token.hasSuffix) { return [.noise] }
        return nil
    }

    fileprivate static func isNameLike(_ token: String) -> Bool {
        guard token.contains(where: \.isLetter) else { return false }
        if token.allSatisfy(isHangulSyllable) { return (1...5).contains(token.count) }
        return token.count <= 12 && token.allSatisfy { $0.isLetter || $0.isNumber }
    }

    fileprivate static func isHangulSyllable(_ c: Character) -> Bool {
        c.unicodeScalars.count == 1 && ("가"..."힣").contains(c)
    }

    // MARK: - 글 다듬기

    private static func normalize(_ text: String) -> String {
        // 자모가 풀린 한글(NFD)과 전각 기호를 하나로 맞춘다
        var out = String.UnicodeScalarView()
        for scalar in text.replacingOccurrences(of: "\r\n", with: "\n").precomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x0D, 0x2028, 0x2029: out.append("\n")
            case 0x09, 0xA0, 0x3000: out.append(" ")
            case 0x200B, 0xFEFF, 0x200E, 0x200F: continue
            case 0x3010: out.append("[")
            case 0x3011: out.append("]")
            case 0x3001, 0x3B, 0x060C: out.append(",")
            case 0xFF01...0xFF5E: out.append(Unicode.Scalar(scalar.value - 0xFEE0)!)
            default: out.append(scalar)
            }
        }
        return String(out)
    }

    /// `1. 한울 2. 아름 3. 재순` 처럼 한 줄에 이어 쓴 번호를 줄로 나눈다 (괄호 안은 건드리지 않는다)
    private static func splitInlineNumbers(_ text: String) -> String {
        let chars = Array(text)
        var out: [Character] = []
        var depth = 0
        for i in chars.indices {
            let c = chars[i]
            if c == "\n" { depth = 0 }
            if c == "(" { depth += 1 }
            if c == ")" { depth = max(0, depth - 1) }
            if depth == 0, c.isASCII, c.isNumber, i > 0, chars[i - 1] == " " {
                var j = i
                while j < chars.count, chars[j].isASCII, chars[j].isNumber, j - i < 2 { j += 1 }
                if j < chars.count, chars[j] == "." || chars[j] == ")" {
                    j += 1
                    while j < chars.count, chars[j] == " " { j += 1 }
                    if j < chars.count, chars[j].isLetter { out.append("\n") }
                }
            }
            out.append(c)
        }
        return String(out)
    }

    /// 줄 앞의 번호 · 기호 · 이모지를 뗀다
    fileprivate static func stripMarker(_ line: String) -> (text: String, isNumbered: Bool) {
        var rest = Substring(line)
        var numbered = false
        while let c = rest.first {
            if c.isASCII, c.isNumber {
                let digits = rest.prefix { $0.isASCII && $0.isNumber }
                let after = rest.dropFirst(digits.count)
                guard !numbered, digits.count <= 2, let mark = after.first else { break }
                let next = after.dropFirst()
                if (mark == "." || mark == ")" || mark == ":" || mark == "-"), !(next.first?.isNumber ?? false) {
                    rest = next
                } else if mark == "번" {
                    rest = next
                } else if mark == " ", next.drop(while: { $0 == " " }).first?.isLetter == true {
                    rest = next
                } else if mark.isLetter, isHangulSyllable(mark), !["시", "분", "월", "일", "명", "년", "코", "면", "회", "차", "주", "인"].contains(mark) {
                    rest = after
                } else {
                    break
                }
                numbered = true
            } else if ("①"..."⑳").contains(c) {
                numbered = true
                rest = rest.dropFirst()
            } else if c.unicodeScalars.count == 3, c.unicodeScalars.contains("\u{20E3}") { // 1️⃣
                numbered = true
                rest = rest.dropFirst()
            } else if c == " " {
                rest = rest.dropFirst()
            } else if !(c.isLetter || c.isNumber || "([<{+:♂♀\"'".contains(c)) {
                rest = rest.dropFirst()
            } else {
                break
            }
        }
        return (String(rest).trimmingCharacters(in: .whitespaces), numbered)
    }

    /// 카톡 대화 줄이면 보낸 사람과 내용을 나눈다
    /// PC: `[김한울] [오후 3:12] 참석` · 휴대폰: `2026. 12. 24. 오후 3:12, 김한울 : 참석`
    fileprivate static func chatBody(_ line: String) -> (sender: String, body: String)? {
        func trim(_ s: Substring) -> String { s.trimmingCharacters(in: .whitespaces) }
        if line.hasPrefix("["), let close = line.firstIndex(of: "]") {
            let sender = trim(line[line.index(after: line.startIndex)..<close])
            let rest = trim(line[line.index(after: close)...])
            guard rest.hasPrefix("["), let timeEnd = rest.firstIndex(of: "]") else { return nil }
            let time = rest[..<timeEnd]
            guard time.contains(":"), time.contains(where: \.isNumber) else { return nil }
            return (sender, trim(rest[rest.index(after: timeEnd)...]))
        }
        if line.first?.isNumber == true, line.hasPrefix("20"), line.contains("오전") || line.contains("오후"),
           let comma = line.firstIndex(of: ",") {
            let rest = line[line.index(after: comma)...]
            guard let colon = rest.range(of: " : ") else { return nil }
            return (trim(rest[..<colon.lowerBound]), trim(rest[colon.upperBound...]))
        }
        return nil
    }

    // MARK: - 줄 읽기

    fileprivate struct Draft {
        var name: String
        var attributes: [Attribute] = []
        var section: Section
        var pairKey: Int?
    }

    fileprivate struct State {
        var hasNumberedList = false
        var section = Section.normal
        var drafts: [Draft] = []
        var ignored: [String] = []
        var nextPairKey = 0

        mutating func readLine(_ original: String) {
            if let chat = chatBody(original) {
                let words = chat.body.split(separator: " ").map(String.init)
                let isReply = !words.isEmpty && !stripMarker(chat.body).isNumbered
                    && words.allSatisfy { attributes(of: $0) != nil }
                if isReply {
                    // "참석이요" 같은 답장 → 보낸 사람이 선수
                    let known = words.compactMap { attributes(of: $0) }.flatMap { $0 }
                    let joins = words.contains { joinWords.contains(clean($0)) || $0.contains("참석") || $0.contains("참가") || $0.hasPrefix("+") }
                    let senderNames = names(in: chat.sender)
                    if known.contains(.excluded) || joins, let name = senderNames.first {
                        // 마지막 답장이 맞다: 참석 → 불참으로 바꾼 사람은 뺀다
                        drafts.removeAll { $0.name == name }
                        drafts.append(Draft(name: name, attributes: known, section: .normal))
                        return
                    }
                    ignored.append(original)
                    return
                }
                readContent(chat.body, original: original)
                return
            }
            readContent(original, original: original)
        }

        private func names(in text: String) -> [String] {
            text.split(whereSeparator: { " /_".contains($0) }).map { clean(String($0)) }.filter { isNameLike($0) && attributes(of: $0) == nil }
        }

        mutating func readContent(_ content: String, original: String) {
            let (text, numbered) = stripMarker(content)
            if text.isEmpty {
                // 빈 번호 칸("9.")은 조용히 넘긴다
                if !numbered { ignored.append(original) }
                return
            }

            if !numbered, let label = sectionLabel(text) {
                section = label
                return
            }
            if let colon = text.firstIndex(of: ":"), !isTime(text, at: colon) {
                let label = String(text[..<colon])
                let body = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                if let labelled = sectionLabel(label) {
                    let before = section
                    section = labelled
                    if !body.isEmpty {
                        readItems(body, numbered: false, explicit: true, original: original)
                        section = before
                    }
                    return
                }
                // "장소: 올림픽공원" · "회비: 만원"
                ignored.append(original)
                return
            }
            readItems(text, numbered: numbered, explicit: false, original: original)
        }

        /// 한 줄에서 선수를 찾는다. `explicit` = "참석:" 같은 구역 이름이 붙어 명단인 것이 분명한 줄
        private mutating func readItems(_ text: String, numbered: Bool, explicit: Bool, original: String) {
            let items = splitTopLevel(text)
            let isList = items.count > 1
            var found: [Draft] = []

            for item in items {
                var itemDrafts = readItem(item, numbered: numbered)
                if itemDrafts.first?.name == "", !found.isEmpty {
                    // "한울, 여, 2.5" → 앞사람의 정보
                    found[found.count - 1].attributes += itemDrafts.removeFirst().attributes
                }
                found += itemDrafts
            }

            let named = found.filter { !$0.name.isEmpty }
            let standaloneGuest = found.count == 1 && found[0].name.isEmpty && numbered && found[0].attributes.contains(.guest)
            if standaloneGuest {
                var guest = found[0]
                guest.name = "게스트"
                drafts.append(guest)
                return
            }
            guard !named.isEmpty else { ignored.append(original); return }

            let hasInfo = named.contains { $0.attributes.contains { $0 != .noise } }
            let hasNoise = named.contains { $0.attributes.contains(.noise) }
            if hasNumberedList, !numbered, !explicit, !hasInfo, section == .normal {
                ignored.append(original)
                return
            }
            // 번호도 기호도 없는 "루키즈 정모" · "올림픽공원 3번 코트" 같은 제목
            if !numbered, !explicit, !isList, !hasInfo, hasNoise {
                let onlyJoinWords = text.split(separator: " ").map(String.init).filter { attributes(of: $0) == [.noise] }
                    .allSatisfy { joinWords.contains($0) || $0.contains("참석") || $0.contains("참가") || ["님", "씨", "총무", "회장", "코치"].contains($0) }
                if !onlyJoinWords { ignored.append(original); return }
            }
            drafts += named
        }

        private mutating func readItem(_ item: String, numbered: Bool) -> [Draft] {
            var result: [Draft] = []
            var leading: [Attribute] = []

            // 괄호 안은 바로 앞사람의 정보. 정보가 아닌 말(동네, 별명)은 버린다.
            for segment in splitParentheses(item) {
                if segment.isInside {
                    let words = segment.text.split(whereSeparator: { " /,·|-".contains($0) }).map(String.init)
                    let found = words.flatMap { attributes(of: $0) ?? [] }
                    if result.isEmpty { leading += found } else { result[result.count - 1].attributes += found }
                    continue
                }
                var tokens: [String] = []
                for word in segment.text.split(whereSeparator: { " /|·_".contains($0) }) {
                    tokens += splitPairMark(String(word))
                }
                tokens = joinSplitSurname(tokens)
                let usesSlash = segment.text.contains("/") || segment.text.contains("·")
                var pairNext = false

                for token in tokens {
                    if token == "&" { pairNext = true; continue }
                    if let found = attributes(of: token) {
                        if result.isEmpty { leading += found } else { result[result.count - 1].attributes += found }
                        continue
                    }
                    let (name, suffix) = splitGluedInfo(clean(token))
                    guard isNameLike(name) else { continue }
                    if numbered, !result.isEmpty, !pairNext, !usesSlash {
                        // "1. 김한울 오늘 컨디션" → 첫 단어만 이름
                        continue
                    }
                    var draft = Draft(name: name, attributes: suffix, section: section)
                    if pairNext, !result.isEmpty {
                        let key = result[result.count - 1].pairKey ?? nextPairKey
                        if result[result.count - 1].pairKey == nil { nextPairKey += 1 }
                        result[result.count - 1].pairKey = key
                        draft.pairKey = key
                        pairNext = false
                    }
                    if result.isEmpty { draft.attributes += leading; leading = [] }
                    result.append(draft)
                }
            }

            if result.isEmpty { return leading.isEmpty ? [] : [Draft(name: "", attributes: leading, section: section)] }
            // "한울/재순 페어"
            if result.count == 2, result.contains(where: { $0.attributes.contains(.pair) }), result[0].pairKey == nil {
                result[0].pairKey = nextPairKey
                result[1].pairKey = nextPairKey
                nextPairKey += 1
            }
            return result
        }

        // MARK: 마무리

        func finish() -> ParsedRoster {
            var roster = ParsedRoster(ignoredLines: ignored)
            var pairs: [Int: [UUID]] = [:]
            let guestCount = drafts.filter { $0.name == "게스트" }.count
            var guestNumber = 0

            for draft in drafts {
                var player = Player(name: draft.name)
                var percent: Int?
                var kind: AttendanceKind?
                var companions = 0
                var isExcluded = draft.section == .excluded

                switch draft.section {
                case .guest: player.isGuest = true
                case .male: player.gender = .male
                case .female: player.gender = .female
                case .normal, .excluded: break
                }
                for attribute in draft.attributes {
                    switch attribute {
                    case .gender(let g): player.gender = g
                    case .skill(let s): player.skill = s
                    case .guest: player.isGuest = true
                    case .attendance(let k): kind = k
                    case .percent(let p): percent = p
                    case .plusGuest(let n): companions = n
                    case .excluded: isExcluded = true
                    case .pair, .noise: break
                    }
                }
                if isExcluded { roster.excludedNames.append(player.name); continue }
                if kind != nil || (percent.map { $0 < 100 } ?? false) {
                    player.attendance = Attendance(kind ?? .late, percent: percent ?? 50)
                }
                if draft.name == "게스트" {
                    guestNumber += 1
                    player.isGuest = true
                    if guestCount > 1 { player.name = "게스트\(guestNumber)" }
                }

                var id = player.id
                if let same = roster.players.first(where: { $0.name == player.name }) {
                    id = same.id
                    if !roster.mergedNames.contains(player.name) { roster.mergedNames.append(player.name) }
                    roster.players.merge([player])
                } else {
                    roster.players.append(player)
                }
                if let key = draft.pairKey { pairs[key, default: []].append(id) }
                if companions > 0 {
                    for n in 1...companions {
                        let suffix = companions > 1 ? "\(n)" : ""
                        roster.players.append(Player(name: "\(player.name) 게스트\(suffix)", isGuest: true))
                    }
                }
            }
            for ids in pairs.values where ids.count == 2 { roster.players.setPair(ids[0], with: ids[1]) }
            return roster
        }
    }

    // MARK: - 작은 도구

    /// "<참석 8명>" · "[게스트]" · "불참 (2)" → 구역 이름
    fileprivate static func sectionLabel(_ text: String) -> Section? {
        let key = text.lowercased().filter { $0.isLetter }
        if let section = sectionLabels[key] { return section }
        // "참석 8명" · "남자 4명"
        if text.contains(where: \.isNumber), key.hasSuffix("명") { return sectionLabels[String(key.dropLast())] }
        return nil
    }

    fileprivate static func isTime(_ text: String, at colon: String.Index) -> Bool {
        guard colon > text.startIndex, text.index(after: colon) < text.endIndex else { return false }
        return text[text.index(before: colon)].isNumber && text[text.index(after: colon)].isNumber
    }

    /// 괄호 밖의 쉼표로만 나눈다
    fileprivate static func splitTopLevel(_ text: String) -> [String] {
        var parts = [""]
        var depth = 0
        let chars = Array(text)
        func nextIsNumber(_ i: Int) -> Bool { i + 1 < chars.count && chars[i + 1].isNumber }  // 15,000원
        for (i, c) in chars.enumerated() {
            if c == "(" || c == "[" { depth += 1 }
            if c == ")" || c == "]" { depth = max(0, depth - 1) }
            let isThousands = c == "," && parts[parts.count - 1].last?.isNumber == true && nextIsNumber(i)
            if c == ",", depth == 0, !isThousands { parts.append("") } else { parts[parts.count - 1].append(c) }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    fileprivate static func splitParentheses(_ text: String) -> [(text: String, isInside: Bool)] {
        var out: [(text: String, isInside: Bool)] = []
        var current = ""
        var inside = false
        func flush(_ list: inout [(text: String, isInside: Bool)]) {
            if !current.trimmingCharacters(in: .whitespaces).isEmpty { list.append((current, inside)) }
            current = ""
        }
        for c in text {
            if "([<{".contains(c) { flush(&out); inside = true } else if ")]>}".contains(c) { flush(&out); inside = false } else { current.append(c) }
        }
        flush(&out)
        return out
    }

    /// "한울&재순" → 한울, &, 재순 · "한울+1" → 한울, +1 · "한울+재순" → 한울, &, 재순
    fileprivate static func splitPairMark(_ word: String) -> [String] {
        var out = [""]
        let chars = Array(word)
        for (i, c) in chars.enumerated() {
            if c == "&" {
                out += ["&", ""]
            } else if c == "+", i + 1 < chars.count, chars[i + 1].isNumber {
                out.append("+")
            } else if c == "+" {
                out += ["&", ""]
            } else {
                out[out.count - 1].append(c)
            }
        }
        return out.filter { !$0.isEmpty }
    }

    /// "김 한울" → "김한울"
    fileprivate static func joinSplitSurname(_ tokens: [String]) -> [String] {
        guard tokens.count >= 2, tokens[0].count == 1, tokens[0].allSatisfy(isHangulSyllable), attributes(of: tokens[0]) == nil,
              tokens[1].count == 2, tokens[1].allSatisfy(isHangulSyllable), attributes(of: tokens[1]) == nil else { return tokens }
        return [tokens[0] + tokens[1]] + tokens.dropFirst(2)
    }

    /// 이름 앞뒤의 기호와 "님"을 뗀다
    fileprivate static func clean(_ token: String) -> String {
        var name = String(token.filter { $0.isLetter || $0.isNumber || $0 == "." })
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        for suffix in ["님"] where name.count >= 3 && name.hasSuffix(suffix) { name.removeLast(suffix.count) }
        return name
    }

    /// "한울2.5" · "박아름게스트" · "재순남3.0" → 이름과 정보
    fileprivate static func splitGluedInfo(_ token: String) -> (String, [Attribute]) {
        if token.hasSuffix("게스트"), token.count > 3 { return (String(token.dropLast(3)), [.guest]) }
        guard let digit = token.firstIndex(where: \.isNumber), digit > token.startIndex,
              let value = Double(token[digit...]), token[digit...].contains("."), Skill.range.contains(value) else {
            return (token.replacingOccurrences(of: ".", with: ""), [])
        }
        var name = String(token[..<digit])
        var info: [Attribute] = [.skill(value)]
        if name.count >= 3, let last = name.last, let gender = genderWords[String(last)] {
            name.removeLast()
            info.append(.gender(gender))
        }
        return (name, info)
    }
}
