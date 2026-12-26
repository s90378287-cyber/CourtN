# 코트N (CourtN)

테니스 모임 총무용 iOS 앱. 선수를 넣으면 복식 대진표와 정산 공지가 나온다.
서버 없음 · 로그인 없음 · 모든 기록은 기기 안에만 저장. SwiftUI, iOS 17+.

| 탭 | 하는 일 |
|---|---|
| 오늘 모임 | 선수 추가(이름만 적고 나머지는 터치), 명단 복붙 · 대화상대 스크린샷에서 이름 읽기(기기 안에서만) · 저장된 명단 불러오기, 모임 정보, 모임 보관함 |
| 대진표 | NTRP 사용 켜기/끄기, 밸런스 · 랜덤 · 혼복 · 남복/여복 자동 생성, 눌러서/끌어서 맞교체, 점수, 이미지 · 텍스트 공유 |
| 정산 | N빵, 올림, 게스트 추가금, 개인 지출 공제, 입금 체크, 공지 문구 수정 · 복사 |

## 검사

```bash
swift test                      # 계산 코드 (Linux · Windows · Mac, Xcode 필요 없음)
xcodegen generate               # Mac: CourtN.xcodeproj 만들기
```

앱 빌드 · UI 테스트는 GitHub Actions `iOS build check` 가 하고, 화면은 `screenshots` 브랜치에 올라간다.

## TestFlight

Actions → `TestFlight upload` → Run workflow. 처음 한 번 필요한 준비:

1. App Store Connect 에 번들 ID `com.hanwool.courtn` 으로 앱 만들기
2. 이 저장소 Secrets 에 `APP_STORE_CONNECT_API_KEY_ID` · `APP_STORE_CONNECT_API_KEY_ISSUER_ID` · `APP_STORE_CONNECT_API_KEY_P8` 넣기.
   DAYCUT · ThreeCheers 와 같은 이름(`ASC_KEY_ID` · `ASC_ISSUER_ID` · `ASC_KEY_P8`)이어도 된다. `TEAM_ID` 는 없으면 기본 팀을 쓴다

버전은 실행할 때 `marketing_version`(기본 1.0), 빌드 번호는 실행 번호. 올리기 전에 `ci/check_app_bundle.sh` 가 개인정보 매니페스트 · iPhone 전용 · 버전 · 아이콘을 확인하고, 같은 검사를 PR 에서도 한다

## 앱 이름 바꾸기

`CourtN/Core/AppBrand.swift` 의 `displayName` 한 줄. 홈 화면 이름은 `project.yml` 의 `APP_DISPLAY_NAME` 도 함께 (단위 테스트가 둘이 같은지 본다).
