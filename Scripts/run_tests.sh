#!/bin/bash
# Runs one test bundle on a simulator and collects its log, results and screenshots.
#
# Usage: Scripts/run_tests.sh iPhone|iPad KeyZoneeTests|KeyZoneeUITests output-directory
set -euo pipefail

family=$1 bundle=$2 output=$3
cd "$(dirname "$0")/.."
mkdir -p "$output"
device=$(python3 Scripts/pick_simulator.py "$family")

# Show the on-screen keyboard and skip the first-run tips that would cover it.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
xcrun simctl boot "$device" || true
xcrun simctl bootstatus "$device" -b
xcrun simctl spawn "$device" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl spawn "$device" defaults write com.apple.keyboard.preferences DidShowGestureKeyboardIntroduction -bool true

status=0
xcodebuild test -project KeyZonee.xcodeproj -scheme KeyZonee -configuration Debug \
  -destination "platform=iOS Simulator,id=$device" -derivedDataPath build/tests \
  -only-testing:"$bundle" -resultBundlePath "$output/$bundle.xcresult" \
  2>&1 | tee "$output/$bundle.log" | grep -E --line-buffered \
  "error:|warning: .*KeyZonee|Test (Case|Suite).*(passed|failed)|Executed|KeyZonee:|\*\* " || status=${PIPESTATUS[0]}

xcrun xcresulttool export attachments --path "$output/$bundle.xcresult" --output-path "$output/attachments" || true
exit "$status"
