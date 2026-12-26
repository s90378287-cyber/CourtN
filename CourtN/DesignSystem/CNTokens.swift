import SwiftUI
import UIKit

/// 색은 다섯 계열만 쓴다: 종이 바탕 · 딥 파인 · 틸 · 세이지 · 클레이. 주인공은 딥 파인(`court`) 하나다.
enum CNColor {
    // 바탕 · 카드
    static let paper = dynamic(light: 0xF5F4F0, dark: 0x121613)
    /// 카드 바탕. 뒤 바탕이 살짝 비치는 반투명
    static let card = dynamic(light: 0xFFFFFF, 0.73, dark: 0xFFFFFF, 0.08)
    /// 미선택 칩 · 이름표처럼 카드 위에 얹는 흰 바탕
    static let surface = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, 0.08)
    /// 떠 있는 탭 바. 뒤 내용이 비쳐도 글자가 읽혀야 해서 카드보다 덜 비친다
    static let bar = dynamic(light: 0xFFFFFF, 0.78, dark: 0x222825, 0.86)
    /// 민트: 입력칸 · 보조 버튼 · 코트 박스
    static let field = dynamic(light: 0xE4EEEA, dark: 0xFFFFFF, 0.10)
    static let border = dynamic(light: 0xE4E3DC, dark: 0xFFFFFF, 0.12)

    // 글자
    static let text = dynamic(light: 0x16241F, dark: 0xF0F5F1)
    static let subtext = dynamic(light: 0x5E6E66, dark: 0xA3B3AA)

    // 강조. 다크 모드의 `court` 는 밝은 민트라서 그 위에 얹는 색은 모두 어둡게 뒤집는다
    /// 히어로 · 주요 버튼 · 선택 칩 · 활성 탭
    static let court = dynamic(light: 0x123B36, dark: 0x7CCBA2)
    /// `court` · `clay` 위 글자
    static let onCourt = dynamic(light: 0xF5F0E1, dark: 0x0E1512)
    /// `court` 위 작은 설명 글
    static let onCourtSub = dynamic(light: 0xCFE0D6, dark: 0x1B3A2E)
    /// 정산 히어로의 총액 줄
    static let onCourtTotal = dynamic(light: 0xBFD5CB, dark: 0x1B3A2E)
    /// 링크 · 보조 강조
    static let teal = dynamic(light: 0x3E8E7E, dark: 0x86CFBF)
    /// `court` 위 라벨 · 배지 바탕
    static let sage = dynamic(light: 0xA9CDB8, dark: 0x1B4836)
    /// 게스트 · 미입금 · 경고 · 지우기에만 쓴다
    static let clay = dynamic(light: 0xB2694E, dark: 0xE3A58C)

    // 스플래시 (모드와 상관없이 같은 색). 배경은 런치 화면 색(Assets 의 LaunchBackground)과 같게 둔다
    static let courtDeep = Color(hex: 0x1B4836)
    /// 워드마크 N. 실제 그림은 Assets 의 CourtNWordmark 에 같은 색으로 칠해 두었다
    static let splashN = Color(hex: 0xB2694E)
    static let cream = Color(hex: 0xF9F6E7)
    static let softMint = Color(hex: 0x8FBF9F)

    /// 이름 아바타의 여섯 톤 (다크 모드에서도 밝은 원 그대로)
    static let avatars = [0xD6E6DC, 0xE9E3D1, 0xCFE0E2, 0xEBDCCB, 0xDFE8D9, 0xE9D7CE].map { Color(hex: $0) }
    static let onAvatar = Color(hex: 0x16241F)

    private static func dynamic(light: UInt32, _ lightOpacity: Double = 1, dark: UInt32, _ darkOpacity: Double = 1) -> Color {
        Color(uiColor: UIColor {
            $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark).opacity(darkOpacity)) : UIColor(Color(hex: light).opacity(lightOpacity))
        })
    }
}

/// Pretendard. 제목은 ExtraBold, 본문은 SemiBold, 히어로의 큰 글자만 Black. 글자 크기 설정을 따라 커진다.
enum CNFont {
    static func semi(_ size: CGFloat, _ style: Font.TextStyle = .body) -> Font { .custom("Pretendard-SemiBold", size: size, relativeTo: style) }
    static func extra(_ size: CGFloat, _ style: Font.TextStyle = .body) -> Font { .custom("Pretendard-ExtraBold", size: size, relativeTo: style) }
    static func black(_ size: CGFloat, _ style: Font.TextStyle = .title) -> Font { .custom("Pretendard-Black", size: size, relativeTo: style) }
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
    static let chip: CGFloat = 10
    static let field: CGFloat = 12
    static let card: CGFloat = 18
    static let hero: CGFloat = 24
}
