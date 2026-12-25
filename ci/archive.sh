#!/bin/bash
# 사용: archive.sh <버전> <빌드 번호> <팀 ID>
# 앱을 Release 로, 서명 없이 아카이브한다. TestFlight 업로드와 PR 검사가 같은 명령을 쓴다.
# 서명(Apple Distribution)은 업로드 때 내보내기 단계에서 한다. 필요한 환경값: ARCHIVE_PATH, RUNNER_TEMP
set -uo pipefail
LOG="$RUNNER_TEMP/archive.log"
xcodebuild archive \
  -project CourtN.xcodeproj \
  -scheme CourtN \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE_PATH" \
  DEVELOPMENT_TEAM="$3" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  MARKETING_VERSION="$1" \
  CURRENT_PROJECT_VERSION="$2" \
  > "$LOG" 2>&1
grep -E "error:|\*\* ARCHIVE" "$LOG"
if ! grep -q "\*\* ARCHIVE SUCCEEDED \*\*" "$LOG"; then
  echo "--- archive log (last 80 lines)"; tail -80 "$LOG"
  exit 1
fi
