# Dominó for iPhone

Open Domino.xcodeproj and select the Domino scheme. The simulator needs no development team. For device distribution, assign a team and registered bundle identifier, configure signing and match the App Store Connect record before archiving. This project does not modify the Pages build.

## Paper scorecard

Tap a column or Anotar to score. Names are optional. Tap a team heading to rename it and add players. Tap an existing line to correct it. The ellipsis menu includes new game, score sharing, and cumulative display. A dismissed draft resumes from the ledger. Cancel discards it. The current game counts immediately toward a series. A correction changes that contribution until the next game archives the result.

Choose Nueva partida o serie for a single game, best of 3, 5, 7 or 9, or a three-game four-person rotation. The tournament fixes the roster for its duration. Each player pairs with each other player once. Historial groups players by trimmed, case-insensitive name, so use distinct names. Standings sort by wins, point differential and name.

Nueva partida o serie has independent checkmarks for Pase de salida and Paso corrido. Unchecking either hides its value and scoring controls and excludes it from totals. Both start enabled for older scorecards. The point values and selections carry through the series.

Local JSON files are independent of the web app. There is no automatic migration, cloud sync or photo counting.

## Practice rules

In Práctica → 1 contra 1, choose 7 fichas (draw or block) or 14 fichas (all 28 tiles dealt, no stock, pass when blocked). In the full deal the double six always opens. The choice persists across hands and relaunches. 2 contra 2 always deals seven tiles to each of four players with opposite partners. The highest dealt double starts. Without doubles, use a highest pip tile. A blocked hand compares side pip totals and the lower side wins. In Práctica → Ajustes, Solo perdedores awards the winning side the losing side’s remaining pips (default). Todas las fichas awards the pips left in all hands. Both rules exclude the stock. Changing the setting after a result only affects future hands. A tie scores zero. No automatic special bonuses. Scores accumulate until leaving the table. These are practice defaults, separate from house rules on the paper ledger.

Práctica uses a top-down walnut table. Turns run counterclockwise from Tú to Jugador 2 (right), Frente (across) and Jugador 4 (left). Other seats show tile backs and counts until the hand ends. All hands then turn face up. Repasar shows larger tiles, per-seat totals and the score calculation. Bot tiles lift from their rack, flip and slide onto the chain unless Reduce Motion is enabled. Gold identifies the last play and mint shows playable tiles. Use the gear in Práctica to mute, preview or adjust the recorded wood impact sound, which randomly selects one of six original or crisp strikes on landing without immediate repeats. A mint banner points toward the active player. Their name and rack light up while the other bots dim. A one-second mint cue precedes a 1.25-second pull, flip and slide. Gold connects the bot and its newly placed tile for two seconds before control passes. Passes and draws have a silent hold. Review and inactivity pause play. Tap a playable tile to play it, or choose an illuminated end if both fit. Dragging directly to an end also works. Ver pista marks the suggested tile and end in gold and explains the move. Doubles cross the run, except that a double at a corner can start a parallel branch.

Levels use random legal moves, high pips, strategic weights, then 12 or 48 sampled deals per decision. Sampling uses the acting hand, public chain, passes and remaining counts. It is approximate and does not guarantee stronger play on each deal. Hints and reviews use strategic weights. A double cannot reopen its own number. If playing your last non-double of that number exposes it to the only remaining outside tile, the hint favors protecting the double and identifies the tile that could kill it. From Avanzado up, the strategy values making or retaining a cabeza. A certain exit takes priority over chasing a capicúa. A capicúa requires playing the last non-double on two distinct matching ends. It is identified in the result without changing the points. For a publicly provable immediate tranque the engine counts hidden allocations consistent with passes and tile counts, treating compatible deals as equally likely. It favors certain wins and avoids certain losses when possible. Repasar lists moves and alternatives. Practice saves separately, with one-step undo before the hand ends.

## Checks

From ios on macOS, run the following commands. Use an available iPhone simulator ID for the UI suite.

```sh
swiftc -O -assert-config Debug Domino/Score.swift Domino/Table.swift Tests/main.swift -o "$TMPDIR/domino-check"
"$TMPDIR/domino-check"
xcodebuild test -project Domino.xcodeproj -scheme Domino -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

Run `bash Tests/Benchmark/run.sh` to compare Avanzado against the move policy at 8eae219 using 5,000 seeded deals with sides swapped (10,000 hands) and losing-side scoring.
