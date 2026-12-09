#!/bin/zsh
# TC-026-D paired run. Proves the Watch shows a summary the iPhone calculated during this run.
# Usage: verification/watch_paired_ui_test.sh <paired-iphone-simulator-udid> <watch-simulator-udid>
# Precondition: the iPhone synthetic build is installed on the paired iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
phone=${1:?paired iPhone simulator UDID}
watch=${2:?Watch simulator UDID}
derived=${DERIVED_DATA:-$(mktemp -d -t stressmonitor-watch)}

xcodebuild build-for-testing -project StressMonitor.xcodeproj -scheme StressMonitorWatch \
  -destination "id=$watch" -derivedDataPath "$derived" -quiet

export TEST_RUNNER_STRESSMONITOR_TEST_PAIRED_PHONE=1
export TEST_RUNNER_STRESSMONITOR_TEST_PHONE_SINCE=$(date +%s)
xcodebuild test-without-building -project StressMonitor.xcodeproj -scheme StressMonitorWatch \
  -destination "id=$watch" -derivedDataPath "$derived" \
  -only-testing:WatchDemoUITests/WatchDemoUITests/testPairedPhoneSummary &
test_pid=$!

# Relaunch after the Watch app has produced its local result, so the iPhone summary is newer.
sleep "${PHONE_LAUNCH_DELAY:-25}"
xcrun simctl launch --terminate-running-process "$phone" com.casperch100.StressMonitor
wait "$test_pid"
