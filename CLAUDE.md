# CLAUDE.md — 코트N (CourtN)

테니스 모임 총무용 iOS 앱 (SwiftUI, iOS 17+, 번들 ID `com.hanwool.courtn`). 서버 · 로그인 · 외부 SDK 없음.

## 구조
- `CourtN/Core/` — Foundation 만 쓰는 계산 코드. SwiftUI · UIKit 을 import 하지 않는다 (Linux 에서 `swift test` 로 검사).
  - `Roster/RosterParser` 명단 글 읽기 · `Roster/ScreenshotNameExtractor` 스크린샷에서 읽은 줄 중 이름 고르기 · `Bracket/BracketGenerator` 대진(벌점 최소화, 씨앗 고정 가능) · `Settlement/Settlement` N빵(정수 분수 계산)
- `CourtN/Data/CourtStore` — 화면이 쓰는 유일한 저장소. `Documents/courtn.json` 하나에 저장.
- `CourtN/Features/` 탭별 화면 · `DesignSystem/` 색 · 간격 토큰(`CNColor`, `CNSpace`, `CNRadius`)과 공통 부품(접두사 CN)
- `project.yml` XcodeGen 설정 · `Package.swift` 는 Core 테스트 전용 (앱을 만들지 않는다)

## 규칙
1. 실제 근거(Actions 결과, `swift test`) 없이 "빌드 성공", "동작 확인"이라고 쓰지 않는다. 결과는 `docs/VERIFICATION.md` 에 적는다.
2. 앱에 가짜 기록을 넣지 않는다. 예시 이름은 테스트와 입력 안내 글에만 쓴다.
3. `Core/Models` 의 속성 이름은 저장 파일에 들어간다. 바꾸거나 더하려면 예전 파일을 읽는 방법(`AppData.formatVersion`)을 먼저 정한다. 새 속성은 `BracketOptions.usesSkill` 처럼 키가 없으면 기본값으로 읽게 한다.
4. 읽지 못한 저장 파일을 덮어쓰지 않는다 (`AppDataFile.load` 가 옮겨 둔다).
5. 무료/Pro 차이는 `FeatureLimits` 에만 둔다.
6. 정산은 걷는 돈 − 돌려줄 돈 ≥ 함께 걷을 비용(`Meeting.totalCost`)이어야 한다. 개인 지출은 총액에 더하고 낸 사람 몫에서 뺀다. 게스트 추가금은 회원 몫을 줄이는 데 쓰인다.
7. 파서 · 대진 · 정산을 고치면 단위 테스트를 함께 고친다. UI 테스트가 찾는 accessibilityIdentifier 를 지우지 않는다.
8. 화면 문구는 한국어 해요체. 비밀 값은 커밋하지 않는다. `testflight.yml` 에 push · PR 트리거를 붙이지 않는다.
