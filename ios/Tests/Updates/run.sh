#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ulimit -c 0
swiftc -module-cache-path "$work/cache" Domino/BetaUpdates.swift Tests/Updates/Checks.swift -o "$work/check"
TZ=America/Los_Angeles "$work/check"
