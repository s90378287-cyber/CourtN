#if canImport(UIKit)
import SwiftUI
import XCTest
@testable import CourtN

/// 글자가 바탕과 충분히 대비되는지. 색은 앱에만 있어 시뮬레이터에서만 돈다.
/// 본문 · 선택 칩은 4.5:1(WCAG AA), 디자인에서 정한 라이트 모드의 클레이 · 틸은 3:1 이상이면 된다.
final class ContrastTests: XCTestCase {
    private typealias RGB = (r: Double, g: Double, b: Double)

    /// 반투명한 색은 아래 색과 섞는다
    private func resolve(_ color: Color, _ style: UIUserInterfaceStyle, over base: RGB = (0, 0, 0)) -> RGB {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: &a)
        func mix(_ top: CGFloat, _ bottom: Double) -> Double { Double(top) * Double(a) + bottom * (1 - Double(a)) }
        return (mix(r, base.r), mix(g, base.g), mix(b, base.b))
    }

    private func luminance(_ c: RGB) -> Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    func testTextContrast() {
        let pairs: [(name: String, text: Color, fill: Color, light: Double)] = [
            ("선택 칩", CNColor.onCourt, CNColor.court, 4.5),
            ("미선택 칩", CNColor.subtext, CNColor.surface, 4.5),
            ("카드 글자", CNColor.text, CNColor.card, 4.5),
            ("카드 설명", CNColor.subtext, CNColor.card, 4.5),
            ("입력칸 설명", CNColor.subtext, CNColor.field, 4.5),
            ("보조 버튼", CNColor.court, CNColor.field, 4.5),
            ("탭 바", CNColor.subtext, CNColor.bar, 4.5),
            ("히어로 라벨", CNColor.sage, CNColor.court, 4.5),
            ("히어로 정보", CNColor.onCourtSub, CNColor.court, 4.5),
            ("히어로 총액", CNColor.onCourtTotal, CNColor.court, 4.5),
            ("게스트 칩", CNColor.onCourt, CNColor.clay, 3),
            ("경고 글자", CNColor.clay, CNColor.card, 3),
            ("링크", CNColor.teal, CNColor.card, 3),
            ("코트 라벨", CNColor.teal, CNColor.field, 3),
        ]
        for style in [UIUserInterfaceStyle.light, .dark] {
            let paper = resolve(CNColor.paper, style), card = resolve(CNColor.card, style, over: paper)
            for pair in pairs {
                let fill = resolve(pair.fill, style, over: pair.name.hasPrefix("카드") || pair.name == "탭 바" ? paper : card)
                let a = luminance(resolve(pair.text, style, over: fill)), b = luminance(fill)
                let ratio = (max(a, b) + 0.05) / (min(a, b) + 0.05)
                XCTAssertGreaterThanOrEqual(ratio, style == .dark ? 4.5 : pair.light, "\(pair.name) \(style == .dark ? "다크" : "라이트")")
            }
        }
    }
}
#endif
