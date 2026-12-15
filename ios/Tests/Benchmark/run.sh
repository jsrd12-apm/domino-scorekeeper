#!/bin/bash
# Compare the level-2 policies on the same deals and engine, swapping sides.
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git show 8eae219f97695fb7cdf1dac897d83d55d88de4ea:ios/Domino/Table.swift > "$work/prior"
# Keep the prior ranking and move selection in a test-only extension so both
# sides have identical rules, deals, turn order and scoring.
python3 - "$work" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = (p/'prior').read_text()
q = s[s.index('  func rank('):s.index('  func explain(')]
q = q.replace('rank(', 'oldRank(').replace('choose(', 'oldChoose(')
(p/'Comparison.swift').write_text(Path('Domino/Table.swift').read_text()+'\nextension Table {\n'+q+'}\n')
PY
swiftc -O "$work/Comparison.swift" Tests/Benchmark/main.swift -o "$work/compare"
"$work/compare"
