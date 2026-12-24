#!/bin/bash
# 지금까지의 화면 캡처와 테스트 결과를 screenshots 브랜치에 올린다 (중간에 불러도 된다).
# 나눠 도는 두 작업이 같은 브랜치를 쓰므로, 같은 커밋의 캡처가 이미 있으면 합치고 아니면 새로 시작한다.
# 필요한 환경값: SHOTS, TOKEN, HEAD_SHA, UNIT, UI, DEVICE, GROUP
set -euo pipefail
REMOTE=${PUBLISH_REMOTE:-"https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git"}

publish() {
  local out old=""
  out=$(mktemp -d)
  cd "$out"
  git init -q -b screenshots
  git config user.name "github-actions[bot]"
  git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  if git fetch -q --depth 1 "$REMOTE" screenshots 2>/dev/null; then
    old=$(git rev-parse FETCH_HEAD)
    if [ "$(git show FETCH_HEAD:commit.txt 2>/dev/null)" = "$HEAD_SHA" ]; then git archive FETCH_HEAD | tar x; fi
  fi
  cp -R "$SHOTS"/. .
  echo "$HEAD_SHA" > commit.txt
  echo "- 묶음 $GROUP: 단위 테스트 ${UNIT:-실행 안 됨} · UI 테스트 ${UI:-실행 안 됨} · ${DEVICE:-기기 없음} 시뮬레이터" > "status-$GROUP.txt"
  {
    echo "# 코트N 화면 캡처"; echo
    echo "- 커밋: ${HEAD_SHA::7}"
    cat status-*.txt; echo
    echo "이름과 계좌는 테스트가 넣은 예시예요."; echo
    for f in *.png; do [ -f "$f" ] && printf '### %s\n<img src="%s" width="300">\n\n' "${f%.png}" "$f"; done
  } > README.md
  git add -A
  git commit -q -m "Screenshots for ${HEAD_SHA::7}"
  # 그사이 다른 작업이 올렸으면 거절되고, 다시 받아 합친다
  git push -q --force-with-lease="screenshots:$old" "$REMOTE" screenshots
}

for try in 1 2 3 4; do
  if (publish); then exit 0; fi
  sleep $((RANDOM % 5 + 2))
done
exit 1
