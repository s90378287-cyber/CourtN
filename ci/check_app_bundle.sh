#!/bin/bash
# 사용: check_app_bundle.sh <CourtN.app> <기대 버전> <기대 빌드 번호>
# App Store 제출 조건을 만든 앱 번들에서 직접 확인한다. TestFlight 업로드 전과 PR 검사에서 같이 쓴다.
# 서명은 보지 않는다: 아카이브는 일부러 서명 없이 만들고, 서명은 내보내기 단계에서 한다.
set -uo pipefail
APP="$1"
PLIST="$APP/Info.plist"
FAIL=0
[ -f "$PLIST" ] || { echo "::error::앱 번들이 없어요: $APP"; exit 1; }

read_key() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST" 2>/dev/null || echo "(none)"; }
expect() {  # <이름> <실제 값> <기대 값>
  echo "$1: $2"
  [ "$2" = "$3" ] || { echo "::error::$1 이(가) $3 이어야 하는데 $2 예요"; FAIL=1; }
}

ICON=$(read_key CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)
[ "$ICON" != "(none)" ] || ICON=$(read_key CFBundleIconName)

expect CFBundleIdentifier "$(read_key CFBundleIdentifier)" com.hanwool.courtn
expect CFBundleShortVersionString "$(read_key CFBundleShortVersionString)" "$2"
expect CFBundleVersion "$(read_key CFBundleVersion)" "$3"
expect ITSAppUsesNonExemptEncryption "$(read_key ITSAppUsesNonExemptEncryption)" false
expect UIDeviceFamily "$(plutil -extract UIDeviceFamily json -o - "$PLIST" 2>/dev/null | tr -d '[:space:]')" "[1]"
expect CFBundleIconName "$ICON" AppIcon
expect UILaunchScreen "$(read_key UILaunchScreen:UIColorName)" LaunchBackground
expect UIAppFonts "$(plutil -extract UIAppFonts json -o - "$PLIST" 2>/dev/null | tr -d '[:space:]')" '["Pretendard-SemiBold.otf","Pretendard-ExtraBold.otf","Pretendard-Black.otf","Poppins-Medium.ttf"]'
for file in Assets.car AppIcon60x60@2x.png Pretendard-SemiBold.otf Pretendard-ExtraBold.otf Pretendard-Black.otf Poppins-Medium.ttf; do
  [ -f "$APP/$file" ] || { echo "::error::$file 이 앱 번들에 없어요"; FAIL=1; }
done

PRIVACY="$APP/PrivacyInfo.xcprivacy"
if [ -f "$PRIVACY" ] && plutil -lint "$PRIVACY"; then
  expect "PrivacyInfo API" "$(plutil -extract NSPrivacyAccessedAPITypes.0.NSPrivacyAccessedAPIType raw -o - "$PRIVACY" 2>/dev/null)" NSPrivacyAccessedAPICategoryUserDefaults
  expect "PrivacyInfo reason" "$(plutil -extract NSPrivacyAccessedAPITypes.0.NSPrivacyAccessedAPITypeReasons.0 raw -o - "$PRIVACY" 2>/dev/null)" CA92.1
else
  echo "::error::PrivacyInfo.xcprivacy 가 앱 번들에 없거나 잘못됐어요"; FAIL=1
fi
exit $FAIL
