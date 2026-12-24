#!/bin/bash
# 지금까지의 화면 캡처와 테스트 결과를 screenshots 브랜치에 올린다 (중간에 불러도 된다).
# 필요한 환경값: SHOTS, TOKEN, HEAD_SHA, UNIT, UI, DEVICE
set -euo pipefail
OUT=$(mktemp -d)
cp -R "$SHOTS"/. "$OUT"/
cd "$OUT"
{
  echo "# 코트N 화면 캡처"; echo
  echo "- 커밋: ${HEAD_SHA::7} · 기기: ${DEVICE:-없음} 시뮬레이터"
  echo "- 단위 테스트: ${UNIT:-실행 안 됨} · UI 테스트: ${UI:-실행 안 됨}"; echo
  echo "이름과 계좌는 테스트가 넣은 예시예요."; echo
  for f in *.png; do [ -f "$f" ] && printf '### %s\n<img src="%s" width="300">\n\n' "${f%.png}" "$f"; done
} > README.md
git init -q -b screenshots
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add -A
git commit -q -m "Screenshots for ${HEAD_SHA::7}"
git push -q -f "https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git" screenshots
