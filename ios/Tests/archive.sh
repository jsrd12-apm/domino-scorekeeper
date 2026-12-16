#!/bin/bash
# Local production archive only. Never export, upload or publish.
set -euo pipefail
cd "$(dirname "$0")/.."
archive=${1:?Pass an absolute path ending in .xcarchive}
[[ "$archive" == /*.xcarchive && ! -e "$archive" ]] || exit 1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
started=$(date -u +%s)
xcodebuild -project Domino.xcodeproj -scheme Domino -configuration Release \
  -derivedDataPath "$work" -destination 'generic/platform=iOS' -archivePath "$archive" archive
app="$archive/Products/Applications/Domino.app"
codesign --verify --strict --verbose=2 "$app"
stamp=$(cat "$app/BuildDate.txt")
format='%Y-%m-%dT%H:%M:%SZ'
epoch=$(date -ju -f "$format" "$stamp" +%s)
[[ "$(date -ur "$epoch" "+$format")" == "$stamp" ]]
[[ "$epoch" -ge "$started" && "$epoch" -le "$(date -u +%s)" ]]
read_key() { plutil -extract "$1" raw -o - "$app/Info.plist"; }
[[ "$(read_key CFBundleIdentifier)" == com.jsrd12.dominoscorekeeper ]]
printf 'Verified signed archive %s (%s) buildDate=%s\n' \
  "$(read_key CFBundleShortVersionString)" "$(read_key CFBundleVersion)" "$stamp"
