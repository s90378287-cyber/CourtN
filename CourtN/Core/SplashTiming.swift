import Foundation

/// 스플래시가 떠 있는 시간(초)과 건너뛰는 조건
enum SplashTiming {
    static let skipArgument = "-skipSplash"
    /// 글자가 나타나고 화면이 사라질 때 각각 걸리는 시간
    static let fade = 0.25
    /// 화면이 뜬 뒤 사라지기 시작할 때까지 (나타나는 시간 포함)
    static let visible = 1.1

    /// 완전히 사라질 때까지. 동작 줄이기를 켜면 페이드 없이 바로 바뀐다.
    static func total(reduceMotion: Bool) -> Double {
        reduceMotion ? visible : visible + fade
    }

    static func isSkipped(arguments: [String]) -> Bool {
        arguments.contains(skipArgument)
    }
}
