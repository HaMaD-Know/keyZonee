#!/bin/bash
# Signs an unsigned KeyZonee.ipa with a certificate that is already in a keychain.
#
# Usage: Scripts/sign_ipa.sh KeyZonee.ipa "Apple Distribution: Name (TEAMID)" \
#          app.mobileprovision keyboard.mobileprovision KeyZonee-signed.ipa
#
# Both profiles must come from the same team. They should contain the same App Group;
# without one the keyboard works but cannot see settings made in the app. The bundle
# identifiers are changed to match the profiles, so any identifiers you own will do, as long
# as the keyboard's identifier starts with the app's.
set -euo pipefail

input=$1 identity=$2 app_profile=$3 keyboard_profile=$4 output=$5
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unzip -q "$input" -d "$work"
app="$work/Payload/KeyZonee.app"
shopt -s nullglob
extensions=("$app"/PlugIns/*.appex)
[ ${#extensions[@]} -eq 1 ] || { echo "error: expected one extension" >&2; exit 1; }

sign() {
  local bundle=$1 profile=$2 name=$3
  local plist="$work/$name.plist" entitlements="$work/$name.entitlements"
  security cms -D -i "$profile" > "$plist"
  plutil -extract Entitlements xml1 -o "$entitlements" "$plist"
  local application team identifier
  application=$(/usr/libexec/PlistBuddy -c "Print :application-identifier" "$entitlements")
  team=$(/usr/libexec/PlistBuddy -c "Print :com.apple.developer.team-identifier" "$entitlements")
  identifier=${application#*.}
  if [[ $identifier == *"*"* ]]; then
    # A wildcard profile: keep KeyZonee's own identifier.
    identifier=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$bundle/Info.plist")
    /usr/libexec/PlistBuddy -c "Set :application-identifier $team.$identifier" "$entitlements"
  fi
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $identifier" "$bundle/Info.plist"

  # Tell the app which App Groups it was given; see Shared/Settings/AppGroup.swift.
  /usr/libexec/PlistBuddy -c "Delete :ALTAppGroups" "$bundle/Info.plist" 2>/dev/null || true
  local groups
  groups=$(/usr/libexec/PlistBuddy -c "Print :com.apple.security.application-groups" "$entitlements" 2>/dev/null \
    | sed -n 's/^ *\(group\..*\)$/\1/p' || true)
  if [ -n "$groups" ]; then
    /usr/libexec/PlistBuddy -c "Add :ALTAppGroups array" "$bundle/Info.plist"
    while read -r group; do
      /usr/libexec/PlistBuddy -c "Add :ALTAppGroups: string $group" "$bundle/Info.plist"
    done <<< "$groups"
  else
    echo "warning: the $name profile has no App Group, so app and keyboard settings stay separate" >&2
  fi

  cp "$profile" "$bundle/embedded.mobileprovision"
  codesign --force --sign "$identity" --generate-entitlement-der --entitlements "$entitlements" "$bundle"
  echo "Signed $name as $identifier"
}

sign "${extensions[0]}" "$keyboard_profile" keyboard
sign "$app" "$app_profile" app
codesign --verify --deep --strict --verbose=2 "$app"

mkdir -p "$(dirname "$output")"
output=$(cd "$(dirname "$output")" && pwd)/$(basename "$output")
rm -f "$output"
(cd "$work" && zip -qry -X "$output" Payload)
echo "Wrote $output"
