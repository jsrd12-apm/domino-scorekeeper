#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for config in Debug Release; do
  settings=$(xcodebuild -project Domino.xcodeproj -target Domino -configuration "$config" -showBuildSettings)
  for expected in 'DEVELOPMENT_TEAM = T3U7HBNC96' 'INFOPLIST_KEY_CFBundleDisplayName = DominoRD' 'PRODUCT_BUNDLE_IDENTIFIER = com.jsrd12.dominoscorekeeper'; do
    echo "$settings" | grep -Fx "    $expected" || exit 1
  done
done
