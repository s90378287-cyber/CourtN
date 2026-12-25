import Foundation

/// 실력 숫자를 고를 때 보는 초간단 기준. 앱에서 쉽게 풀어 쓴 것이고 공식 등급 판정이 아니다.
struct NTRPLevel: Identifiable, Equatable {
    let score: String
    let tier: String
    let summary: String
    var id: String { score }
}

enum NTRPGuide {
    static let levels: [NTRPLevel] = [
        NTRPLevel(score: "1.5", tier: "입문", summary: "라켓을 막 잡았어요. 공을 네트 너머로 넘기기 시작해요."),
        NTRPLevel(score: "2.0", tier: "초보", summary: "짧은 랠리를 해 봐요. 서브와 자리 잡기는 아직 어려워요."),
        NTRPLevel(score: "2.5", tier: "초보", summary: "느린 공은 랠리가 이어져요. 복식 게임에 참여하기 시작해요."),
        NTRPLevel(score: "3.0", tier: "중급", summary: "보통 속도로 랠리가 돼요. 복식 기본 위치를 이해해요."),
        NTRPLevel(score: "3.5", tier: "중급", summary: "방향을 조절해서 쳐요. 발리와 네트 플레이를 시도해요."),
        NTRPLevel(score: "4.0", tier: "상급", summary: "스트로크가 일관돼요. 상대에 맞춰 전략적으로 쳐요."),
        NTRPLevel(score: "4.5+", tier: "상급", summary: "힘과 회전을 조절해요. 서브와 발리로 점수를 만들어요."),
    ]
}
