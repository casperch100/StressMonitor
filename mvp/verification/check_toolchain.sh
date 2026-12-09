#!/bin/zsh
# P2-6. The StressMonitor iPhone target embeds the Watch companion (RQ-026), so every iPhone
# build, run and archive needs the watchOS platform as well as iOS. Run before the first build.
set -uo pipefail
fail=0
report() {
  print -r -- "$1 $2"
  [[ $1 == FAIL ]] && fail=1
  return 0
}

if ! version_output=$(xcodebuild -version 2>/dev/null) || [[ -z $version_output ]]; then
  report FAIL "完整 Xcode 未啟用（xcode-select -p：$(xcode-select -p 2>/dev/null)）。安裝 Xcode 後執行 sudo xcode-select -s /Applications/Xcode.app"
  exit 1
fi
report PASS "${version_output%%$'\n'*}"

sdks=$(xcodebuild -showsdks 2>/dev/null)
runtimes=$(xcrun simctl list runtimes 2>/dev/null)

check_sdk() {
  if print -r -- "$sdks" | grep -q -- "-sdk $1"; then
    report PASS "$2 SDK"
  else
    report FAIL "缺少 $2 SDK。執行 xcodebuild -downloadPlatform $3"
  fi
}
check_runtime() {
  if print -r -- "$runtimes" | grep "^$1 " | grep -vq unavailable; then
    report PASS "$1 Simulator runtime"
  else
    report FAIL "缺少 $1 Simulator runtime。執行 xcodebuild -downloadPlatform $1"
  fi
}

check_sdk iphonesimulator "iOS Simulator" iOS
check_sdk watchsimulator "watchOS Simulator" watchOS
check_sdk iphoneos "iOS 裝置" iOS
check_sdk watchos "watchOS 裝置" watchOS
check_runtime iOS
check_runtime watchOS

if (( fail )); then
  print -r -- "iPhone 的 StressMonitor scheme 會一併建置並內嵌 StressMonitorWatch，缺少 watchOS 平台時無法建置 iPhone。"
fi
exit $fail
