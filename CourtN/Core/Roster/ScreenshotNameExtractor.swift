import Foundation

/// 사진에서 읽은 글자 한 줄
public struct OCRLine: Sendable, Equatable {
    public let text: String
    /// Vision 정규화 좌표 (0...1, 왼쪽 아래가 원점)
    public let boundingBox: CGRect

    public init(text: String, boundingBox: CGRect) {
        self.text = text
        self.boundingBox = boundingBox
    }
}

/// 대화상대 목록 스크린샷에서 읽은 줄 가운데 사람 이름만 고른다. 좌표와 글만 보는 순수 함수라 기기 없이 검사할 수 있다.
public enum ScreenshotNameExtractor {
    /// 사진 순서대로, 화면 위에서 아래로 훑어 같은 이름은 한 번만 담는다
    public static func extractNames(from pages: [[OCRLine]]) -> [String] {
        uniqueNames(pages.flatMap(candidates).compactMap(name))
    }

    /// 공백을 정리하고 빈 이름과 겹치는 이름을 뺀다 (순서 유지)
    public static func uniqueNames(_ names: [String]) -> [String] {
        var seen: Set<String> = []
        return names.map(tidy).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    // MARK: - 좌표로 거르기

    /// 상태바와 '대화상대' 제목 위쪽 메뉴를 빼고 위 → 아래로 세운다
    private static func candidates(_ page: [OCRLine]) -> [OCRLine] {
        let body = page.filter { $0.boundingBox.maxY <= 0.94 }
        // 제목 아래에 '대화상대 초대하기' 같은 줄이 또 있을 수 있어 가장 위의 것을 제목으로 본다
        let headerBottom = body.filter { isHeader($0.text) }
            .max { $0.boundingBox.midY < $1.boundingBox.midY }?.boundingBox.minY ?? .infinity
        return body.filter { $0.boundingBox.midY < headerBottom }.sorted {
            ($0.boundingBox.midY, $1.boundingBox.minX) > ($1.boundingBox.midY, $0.boundingBox.minX)
        }
    }

    private static func isHeader(_ text: String) -> Bool { tidy(text).filter { $0 != " " }.contains("대화상대") }

    // MARK: - 글자로 거르기

    /// 줄 전체가 이 말(과 숫자 · 기호)로만 되어 있으면 버튼이나 메뉴로 본다. '공지영'처럼 이름에 들어 있는 것은 남긴다.
    private static let noiseWords: Set<String> = [
        "일정", "톡보드", "공지", "투표", "통화", "챗봇", "초대", "초대하기", "친구", "추가", "추가하기", "검색", "닫기", "완료", "확인", "취소",
        "나가기", "설정", "멤버", "편집", "선택", "전체", "더보기", "뒤로", "오전", "오후", "am", "pm",
    ]
    private static let bullets = CharacterSet(charactersIn: "•·∙●○◦°・+*-–—_|.,:;<>~")

    /// 이름이 아니면 nil
    private static func name(_ line: OCRLine) -> String? {
        let text = tidy(line.text)
        if isHeader(text) || isNoise(text) { return nil }
        let name = removingBadges(text)
        guard (2...20).contains(name.count), name.unicodeScalars.contains(where: isNameLetter), !isNoise(name) else { return nil }
        return name
    }

    private static func isNoise(_ text: String) -> Bool {
        text.split(separator: " ").allSatisfy { word in
            let letters = word.filter(\.isLetter).lowercased()
            return letters.isEmpty || noiseWords.contains(letters)
        } || noiseWords.contains(text.filter(\.isLetter))
    }

    /// 이름 앞의 '나' 표시와 기호 조각을 뗀다. 동그란 '나' 표시는 L · U 로 잘못 읽히기도 한다.
    private static func removingBadges(_ text: String) -> String {
        var rest = text
        while true {
            rest = rest.trimmingCharacters(in: bullets.union(.whitespaces))
            guard let space = rest.firstIndex(of: " ") else { return rest }
            let word = rest[..<space].filter { $0.isLetter || $0.isNumber }
            let next = String(rest[space...].dropFirst())
            let isMark = word.isEmpty || word == "나"
            // 'U Thant' 같은 영문 이름은 건드리지 않게, 뒤가 한글일 때만 뗀다
            let isMisread = ["L", "l", "U", "u"].contains(word) && next.unicodeScalars.contains(where: isHangul)
            guard isMark || isMisread else { return rest }
            rest = next
        }
    }

    private static func tidy(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func isHangul(_ scalar: Unicode.Scalar) -> Bool {
        (0xAC00...0xD7A3).contains(scalar.value) || (0x3131...0x318E).contains(scalar.value)
    }

    private static func isNameLetter(_ scalar: Unicode.Scalar) -> Bool {
        isHangul(scalar) || (scalar.isASCII && scalar.properties.isAlphabetic)
    }
}
