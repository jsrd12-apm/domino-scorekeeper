#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git show f161f2fac8482586ce901fd71c1b38762888f134:ios/Domino/Table.swift > "$work/prior"
python3 - "$work" <<'PY'
from pathlib import Path
import sys,re
p=Path(sys.argv[1])
s=(p/'prior').read_text()
# Pin all dependencies that influence level 2, including its old pair odds.
q=s[s.index('  private struct Allocation'):s.index('  func explain(')]
for name in ['Allocation','BlockOdds','blockOdds','othersNeedTwoTurns','rank','choose']:
    q=re.sub(r'\b'+name+r'\b','old_'+name,q)
helpers=s[s.index('  private func vulnerableDouble'):s.index('  private struct Allocation')]
current=Path('Domino/Table.swift').read_text()
assert helpers in current
(p/'Comparison.swift').write_text(current+'\nextension Table {\n'+q+'}\n')
PY
swiftc -O -whole-module-optimization -module-cache-path "$work/cache" "$work/Comparison.swift" Tests/Benchmark/main.swift -o "$work/compare"
"$work/compare" "${1:-held}" "${2:-all}"
