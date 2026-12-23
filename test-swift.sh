#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
for suite in Series DrawRequired DoubleSplit Policies Reading; do
  echo "== $suite =="
  swiftc -O "$PWD/ios/Domino/Table.swift" "$PWD/ios/Tests/$suite/main.swift" -o "$out/$suite"
  "$out/$suite"
done
