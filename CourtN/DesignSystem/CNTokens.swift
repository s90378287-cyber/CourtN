import SwiftUI
import UIKit

/// 색은 코트(딥 그린)와 테니스공(라임) 두 가지만 강조로 쓴다.
enum CNColor {
    static let court = Color(hex: 0x1F5E43)
    static let ball = Color(hex: 0xC9E84B)
    /// 라임 위 글자
    static let onBall = Color(hex: 0x17382A)

    /// 스플래시 배경. 런치 화면 색(Assets 의 LaunchBackground)과 같게 둔다
    static let courtDeep = Color(hex: 0x1B4836)
    static let cream = Color(hex: 0xF9F6E7)
    static let softMint = Color(hex: 0x8FBF9F)

    static let accent = dynamic(light: 0x1F5E43, dark: 0x7CCBA2)
    /// `accent` · `warning` · `male` · `female` 로 꽉 채운 바탕 위 글자
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x0E1512)
    static let background = dynamic(light: 0xF5F8F3, dark: 0x0E1512)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x18221D)
    static let field = dynamic(light: 0xEFF4EC, dark: 0x223029)
    static let border = dynamic(light: 0xDFE7DB, dark: 0x2C3B33)
    static let text = dynamic(light: 0x16241D, dark: 0xF0F5F1)
    static let subtext = dynamic(light: 0x5B6B62, dark: 0xA3B3AA)
    static let warning = dynamic(light: 0xB4501E, dark: 0xF2A477)
    static let male = dynamic(light: 0x2C6699, dark: 0x8FC1EC)
    static let female = dynamic(light: 0xAD3F68, dark: 0xF0A0BF)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

enum CNSpace {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
}

enum CNRadius {
    static let chip: CGFloat = 9
    static let field: CGFloat = 12
    static let card: CGFloat = 18
}
