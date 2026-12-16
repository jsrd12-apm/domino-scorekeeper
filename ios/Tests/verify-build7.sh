#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ulimit -c 0
for suite in Tests Tests/Online; do
  swiftc -module-cache-path "$work/cache" -O -assert-config Debug Domino/{Score,Table,Online}.swift "$suite/main.swift" -o "$work/check"
  "$work/check"
done
