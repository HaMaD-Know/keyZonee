#!/bin/bash
# Runs the unit and UI tests on a simulator and collects logs, results and screenshots.
#
# Usage: Scripts/run_tests.sh iPhone|iPad output-directory [test bundle ...]
set -euo pipefail

family=$1 output=$2
shift 2
[ $# -gt 0 ] || set -- KeyZoneeTests KeyZoneeUITests
cd "$(dirname "$0")/.."
mkdir -p "$output"
device=$(python3 Scripts/pick_simulator.py "$family")

# Runs xcodebuild with the full log in a file and only the important lines on screen.
build() {
  local log=$1
  shift
  xcodebuild "$@" -project KeyZonee.xcodeproj -scheme KeyZonee -configuration Debug \
    -destination "platform=iOS Simulator,id=$device" -derivedDataPath build/tests \
    2>&1 | tee "$output/$log.log" | { grep -E --line-buffered \
    "error:|warning: .*KeyZonee|Test (Case|Suite).*(passed|failed)|Executed|KeyZonee:|\*\* " || true; }
  return "${PIPESTATUS[0]}"
}

# Optimised like the released app, so that speed checks mean something.
build build build-for-testing SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule

# Show the on-screen keyboard and skip the first-run tips that would cover it.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
xcrun simctl boot "$device" || true
xcrun simctl bootstatus "$device" -b > "$output/boot.log"
xcrun simctl spawn "$device" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl spawn "$device" defaults write com.apple.keyboard.preferences DidShowGestureKeyboardIntroduction -bool true

# A new simulator spends its first minutes on background work such as photo analysis and
# widgets. On a hosted runner that takes every core, and apps stall for up to a minute.
wait_until_quiet() {
  local idle quiet=0 limit=$((SECONDS + 1500))
  while [ "$quiet" -lt 3 ] && [ "$SECONDS" -lt "$limit" ]; do
    idle=$(top -l 2 -s 10 -n 0 | awk '/CPU usage/ { idle = int($7) } END { print idle + 0 }')
    echo "Waiting for the simulator to settle: $idle% of the processor is free"
    if [ "$idle" -ge 40 ]; then quiet=$((quiet + 1)); else quiet=0; sleep 10; fi
  done
}
if [ -n "${CI:-}" ]; then wait_until_quiet; fi

# A failing bundle must not stop the next one from running.
status=0
for bundle in "$@"; do
  build "$bundle" test-without-building -only-testing:"$bundle" \
    -resultBundlePath "$output/$bundle.xcresult" || status=1
  xcrun xcresulttool export attachments --path "$output/$bundle.xcresult" \
    --output-path "$output/$bundle-attachments" || true
done
# The simulator's own log shows when each touch reached the keyboard and its text the app.
xcrun simctl spawn "$device" log show --last 60m --style compact \
  --predicate 'process == "KeyboardExtension" OR process == "KeyZonee"' > "$output/simulator.log" || true
exit "$status"
