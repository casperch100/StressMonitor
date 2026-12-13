#!/bin/zsh
# TC-026-D paired runs on an iPhone + Watch simulator pair.
#   testPairedPhoneSummary    the Watch shows a summary the iPhone calculated during this run (P1-1).
#   testPairedPhoneRetraction the Watch drops that summary when the iPhone leaves the synthetic demo,
#                             also after a Watch relaunch (P3-7).
# The tests print STRESSMONITOR_MARK lines; this script relaunches the iPhone app when it sees them.
# Usage: verification/watch_paired_ui_test.sh <paired-iphone-simulator-udid> <watch-simulator-udid>
# Precondition: the iPhone Debug build is installed on the paired iPhone simulator.
# The iPhone app is relaunched in the synthetic demo at the end, so the pair is left as it started.
set -euo pipefail
cd "$(dirname "$0")/.."
phone=${1:?paired iPhone simulator UDID}
watch=${2:?Watch simulator UDID}
derived=${DERIVED_DATA:-$(mktemp -d -t stressmonitor-watch)}
logs=$(mktemp -d -t stressmonitor-paired)
bundle=com.casperch100.StressMonitor
suite=WatchDemoUITests/WatchDemoUITests

launch_phone() {
  xcrun simctl launch --terminate-running-process "$phone" "$bundle" "$@" >/dev/null
}

# wait_mark <log> <mark> <pid>: fails if the test ends or MARK_TIMEOUT passes first.
wait_mark() {
  local deadline=$((SECONDS + ${MARK_TIMEOUT:-240}))
  until grep -q "STRESSMONITOR_MARK $2" "$1"; do
    kill -0 "$3" 2>/dev/null || return 1
    (( SECONDS < deadline )) || return 1
    sleep 1
  done
}

# run_test <name> <step>...: a step is "<mark>" (relaunch synthetic) or "<mark>:<launch argument>".
run_test() {
  local name=$1 step mark arg rc=0
  shift
  local log="$logs/$name.log"
  export TEST_RUNNER_STRESSMONITOR_TEST_PAIRED_PHONE=1
  export TEST_RUNNER_STRESSMONITOR_TEST_PHONE_SINCE=$(date +%s)
  xcodebuild test-without-building -project StressMonitor.xcodeproj -scheme StressMonitorWatch \
    -destination "id=$watch" -derivedDataPath "$derived" -only-testing:"$suite/$name" >"$log" 2>&1 &
  local pid=$!
  for step in "$@"; do
    mark=${step%%:*}
    arg=${step#*:}
    [[ $arg == "$step" ]] && arg=""
    if ! wait_mark "$log" "$mark" "$pid"; then
      echo "$name: mark '$mark' not reached"
      break
    fi
    # ADR-012. The iPhone defaults to Apple Health; Debug tests ask for synthetic data explicitly.
    if [[ -n $arg ]]; then launch_phone "$arg"; else launch_phone -uiTestResetDemo; fi
  done
  wait "$pid" || rc=$?
  grep -E "Test Case .*(passed|failed)|error: -\[" "$log" || true
  echo "$name: exit $rc (log: $log)"
  return $rc
}

xcodebuild build-for-testing -project StressMonitor.xcodeproj -scheme StressMonitorWatch \
  -destination "id=$watch" -derivedDataPath "$derived" -quiet

result=0
run_test testPairedPhoneSummary local-ready || result=1
run_test testPairedPhoneRetraction local-ready phone-shown:-uiTestAppleHealthMode || result=1
launch_phone -uiTestResetDemo
exit $result
