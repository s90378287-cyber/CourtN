#if canImport(UIKit)
import SwiftUI
import XCTest
@testable import CourtN

/// 칩 글자가 바탕과 4.5:1(WCAG AA) 이상 대비되는지. 색은 앱에만 있어 시뮬레이터에서만 돈다.
final class ContrastTests: XCTestCase {
    private func luminance(_ color: Color, _ style: UIUserInterfaceStyle) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> Double { c <= 0.04045 ? Double(c) / 12.92 : pow((Double(c) + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    func testChipTextContrast() {
        let pairs: [(name: String, text: Color, fill: Color)] = [
            ("accent", CNColor.onAccent, CNColor.accent), ("warning", CNColor.onAccent, CNColor.warning),
            ("male", CNColor.onAccent, CNColor.male), ("female", CNColor.onAccent, CNColor.female),
            ("미선택", CNColor.subtext, CNColor.card),
        ]
        for style in [UIUserInterfaceStyle.light, .dark] {
            for pair in pairs {
                let a = luminance(pair.text, style), b = luminance(pair.fill, style)
                XCTAssertGreaterThanOrEqual((max(a, b) + 0.05) / (min(a, b) + 0.05), 4.5, "\(pair.name) \(style == .dark ? "다크" : "라이트")")
            }
        }
    }
}
#endif
