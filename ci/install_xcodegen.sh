#!/bin/bash
# XcodeGen 공식 릴리스 zip 을 받아 PATH 에 넣는다 (Intel 러너에는 Homebrew 병이 없어 소스 빌드가 가끔 실패한다).
set -euo pipefail
VERSION=2.49.1
SHA256=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
DIR="$RUNNER_TEMP/xcodegen-release"
curl -fsSL --retry 5 --retry-delay 5 -o "$RUNNER_TEMP/xcodegen.zip" \
  "https://github.com/yonaskolb/XcodeGen/releases/download/$VERSION/xcodegen.zip"
echo "$SHA256  $RUNNER_TEMP/xcodegen.zip" | shasum -a 256 -c -
rm -rf "$DIR"
unzip -q "$RUNNER_TEMP/xcodegen.zip" -d "$DIR"
"$DIR/xcodegen/bin/xcodegen" --version
echo "$DIR/xcodegen/bin" >> "$GITHUB_PATH"
