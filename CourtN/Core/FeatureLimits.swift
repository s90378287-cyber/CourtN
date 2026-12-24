import Foundation

/// 무료 / Pro(일회성 평생) 차이를 한곳에 모은 값. 1차 MVP 에는 결제가 없다.
///
/// 결제를 붙일 때는 `current` 의 `isProUnlocked` 를 구매 여부로 바꾸고 `mvpForcesWatermark` 를 false 로 바꾸면 된다.
struct FeatureLimits: Equatable {
    /// 1차 MVP: 모든 기능 개방
    var isProUnlocked = true
    /// 1차 MVP 는 모두 개방이지만 공유 이미지에는 작은 이름 표시를 넣는다. 결제를 붙이면 false → Pro 는 워터마크 OFF.
    var mvpForcesWatermark = true

    static let freeMaxPlayers = 8
    static let freeMaxSavedRosters = 1

    static var current = FeatureLimits()

    /// nil = 제한 없음
    var maxPlayers: Int? { isProUnlocked ? nil : Self.freeMaxPlayers }
    var maxSavedRosters: Int? { isProUnlocked ? nil : Self.freeMaxSavedRosters }
    var showsWatermark: Bool { !isProUnlocked || mvpForcesWatermark }

    func allowsPlayers(count: Int) -> Bool { maxPlayers.map { count <= $0 } ?? true }
    func allowsSavingRoster(existingCount: Int) -> Bool { maxSavedRosters.map { existingCount < $0 } ?? true }
}
