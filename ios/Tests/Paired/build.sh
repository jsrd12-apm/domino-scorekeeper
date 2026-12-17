#!/bin/sh
# Run from ios. Only namespace the released baseline so both engines can coexist.
set -eu
out=$1
base=6466232675d8af719410370854c860580304db3c
git show "$base:ios/Domino/Table.swift" > "$out/base.swift"
perl -pe 's/\b(DuelSize|Tile|Move|Step|PracticeScoring|PublicHistory|Table|ChainLayout|Training|DealSeed|Deals|Decision)\b/B7$1/g' "$out/base.swift" > "$out/B7.swift"
swiftc -O -D READING_LAB -module-cache-path "$out/cache" "$out/B7.swift" Domino/Table.swift Tests/Paired/main.swift -o "$out/paired"
