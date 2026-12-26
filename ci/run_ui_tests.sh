#!/bin/bash
# 사용: run_ui_tests.sh <테스트 이름>...
# UI 테스트를 하나씩, 시간 제한을 두고 돌린다. 하나가 멈춰도 단서를 남기고 다음으로 넘어가며,
# 테스트가 끝날 때마다 PUBLISH=1 이면 중간 결과를 올린다. 실패한 테스트는 한 번만 다시 돌린다.
# 필요한 환경값: SHOTS, LOGS, DD, UDID, GROUP (+ publish_shots.sh 의 값)
set -u
LIMIT=${UI_TEST_LIMIT:-1800}
HERE=$(cd "$(dirname "$0")" && pwd)
RESULTS="$SHOTS/ui-results-$GROUP.txt"
export TEST_RUNNER_UITEST_SCREENSHOT_DIR="$SHOTS"
: > "$RESULTS"

run_once() {  # <테스트> <회차>
  local log="$LOGS/ui-$1-$2.log" pid start=$SECONDS code=1
  xcodebuild test-without-building \
    -project CourtN.xcodeproj -scheme CourtNCI -destination "id=$UDID" \
    -derivedDataPath "$DD" -only-testing:"CourtNUITests/CourtNUITests/$1" \
    -resultBundlePath "$LOGS/$1-$2.xcresult" -collect-test-diagnostics never \
    CODE_SIGNING_ALLOWED=NO > "$log" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if (( SECONDS - start > LIMIT )); then
      echo "$1 #$2: ${LIMIT}초 안에 안 끝나 중단" >> "$RESULTS"
      uptime >> "$RESULTS"
      # 앱이 멈춘 것인지 보려고 실행 중인 앱의 호출 스택을 남긴다
      local app; app=$(pgrep -x CourtN | head -1)
      if [ -n "$app" ]; then sample "$app" 3 -file "$SHOTS/hang-$1-$2.txt" >/dev/null 2>&1 & sleep 30; fi
      kill "$pid" 2>/dev/null; sleep 5; kill -9 "$pid" 2>/dev/null
      xcrun simctl terminate "$UDID" com.hanwool.courtn >/dev/null 2>&1 &
      code=2
      break
    fi
    sleep 5
  done
  wait "$pid" 2>/dev/null
  echo "$1 #$2: $((SECONDS - start))초" >> "$RESULTS"
  grep -E "Test [Cc]ase|error:|\*\* TEST" "$log" >> "$RESULTS"
  # 오래 걸린 조작 5개 (다음 줄까지 걸린 초 · 시작한 때 · 조작 <- 그 앞의 조작)
  sed -nE 's/^ *t = +([0-9.]+)s +(.*)/\1 \2/p' "$log" | cut -c1-150 \
    | awk 'NR > 1 { printf "  %.0f초 @%.0f%s <-%s\n", $1 - t, t, text, before } { t = $1; $1 = ""; if (text !~ /to idle/) before = text; text = $0 }' | sort -k1 -rn | head -5 >> "$RESULTS"
  # 앱 애니메이션이 안 끝난다고 보고 60초씩 기다린 횟수와 처음 그런 때. 어느 조작부터 멈췄는지 알 수 있다.
  local stuck="App animations complete notification not received"
  if grep -q "$stuck" "$log"; then
    echo "  애니메이션 대기 초과 $(grep -c "$stuck" "$log")번, 처음:" >> "$RESULTS"
    grep -m1 -B12 "$stuck" "$log" | cut -c1-170 >> "$RESULTS"
  fi
  if grep -q "\*\* TEST EXECUTE SUCCEEDED \*\*" "$log"; then return 0; fi
  tail -60 "$log" > "$SHOTS/ui-tail-$1-$2.txt"
  return $code
}

# 느릴 때 무엇이 CPU 를 쓰는지 알 수 있게 1분마다 부하와 상위 프로세스 6개를 남긴다
LOAD="$SHOTS/ui-load-$GROUP.txt"
: > "$LOAD"
# 사진 분석 데몬(mediaanalysisd)은 테스트와 상관없이 CPU 를 100~200% 써서 화면 조회가 시간 초과되게 한다.
# 끄면 다시 켜지므로 멈춰만 둔다(SIGSTOP). 새로 켜질 수 있어 10초마다 확인한다.
while :; do
  { date +%T; uptime; ps -Aco pcpu,comm | sort -rn | head -6; pgrep -fl mediaanalysisd; } >> "$LOAD" 2>&1
  for _ in 1 2 3 4 5 6; do
    sudo -n pkill -STOP -x mediaanalysisd 2>/dev/null
    sleep 10
  done
done &
monitor=$!
trap 'kill "$monitor" 2>/dev/null' EXIT

failed=0
for test in "$@"; do
  run_once "$test" 1; code=$?
  # 시간 초과(2)는 다시 해도 같으므로 재시도하지 않는다
  if [ $code = 1 ]; then run_once "$test" 2; code=$?; fi
  [ $code = 0 ] || failed=1
  if [ "${PUBLISH:-0}" = 1 ]; then UI="진행 중" "$HERE/publish_shots.sh" || echo "중간 결과를 올리지 못함"; fi
done
cat "$RESULTS"
exit $failed
