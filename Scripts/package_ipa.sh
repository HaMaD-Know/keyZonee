#!/bin/bash
# Packages a compiled KeyZonee.app as an IPA without any Apple signing credentials.
#
# Usage: Scripts/package_ipa.sh path/to/KeyZonee.app output-directory
#
# The bundles get an ad-hoc ("pseudo") signature. It identifies nobody and does not make the
# IPA installable. Its only purpose is to carry the App Group entitlement, which signing
# tools read to know what the app needs.
set -euo pipefail

app=${1:?path to KeyZonee.app}
output=${2:?output directory}
root=$(cd "$(dirname "$0")/.." && pwd)

[ -d "$app" ] || { echo "error: $app does not exist" >&2; exit 1; }
rm -rf "$output/Payload" "$output/KeyZonee.ipa"
mkdir -p "$output/Payload"
ditto "$app" "$output/Payload/KeyZonee.app"

# Find the extension instead of assuming its name.
shopt -s nullglob
extensions=("$output"/Payload/KeyZonee.app/PlugIns/*.appex)
[ ${#extensions[@]} -eq 1 ] || { echo "error: expected one embedded extension, found ${#extensions[@]}" >&2; exit 1; }
echo "Embedded extension: $(basename "${extensions[0]}")"

# Nested code first, then the app that contains it.
codesign --force --sign - --generate-entitlement-der \
  --entitlements "$root/KeyboardExtension/KeyboardExtension.entitlements" "${extensions[0]}"
codesign --force --sign - --generate-entitlement-der \
  --entitlements "$root/KeyZonee/KeyZonee.entitlements" "$output/Payload/KeyZonee.app"

(cd "$output" && zip -qry -X KeyZonee.ipa Payload && rm -rf Payload && shasum -a 256 KeyZonee.ipa > KeyZonee.ipa.sha256)
ls -l "$output"
cat "$output/KeyZonee.ipa.sha256"
