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

## Jugar online · 1.0 (6) source

Use Jugar for offline Práctica, Jugar con amigos or Jugar en línea. The original Práctica tab is a shortcut. Planilla and Historial remain local. Game Center login UI is deferred until online entry. The private path uses the native invitation sheet in invite-only mode. Public search uses automatic matching with a group for each combination of rules and required human seats. Everyone must select the same options for public search. A two-person match can also use four seats with two bots. Choose the human count before searching. Bots fill the remaining places.

The invitation sender hosts private tables. Public peers elect the same host by sorted Game Center game player ID. In the lobby, the host taps a seat to swap it or choose a partner. Sortear shuffles seats. Rotar parejas cycles through all three pairings. The host can change rules and seating before the first deal or after reaching the target. A change clears confirmations and scores. Every human confirms each deal. A tap based on a superseded revision is ignored. If someone else confirmed simultaneously, tap Estoy listo again. Bot seats are always ready.

Your seat is at the bottom. Opposite seats form a team. Tap a legal face and choose an end, or draw/pass when blocked. The host enforces the turn limit using uptime. Expiry plays the first legal move, draws one tile or passes. Bots use the same actions after a short delay. Both scoring options reuse the practice rules. End-of-hand results show the remaining hands and points. Revancha starts from zero. There are no hints, undo or review in multiplayer.

### Trust and limits

- GKMatch uses reliable directed data. Only the host holds the deck, stock and complete live hands. Each peer receives its own rack and legal placements, public chain, counts and score, then all remaining hands at the end. No online saves. This is casual host authority. A modified host could inspect or alter the deal.
- A disconnect or missed heartbeats stops play. Leave and start a fresh table. No automatic takeover, migration or recovery of a partial score.
- Chat is preset-only for the whole table, in memory. Local mute hides messages. Restricted accounts cannot send or read chat. Safety actions open the player's Game Center profile on iOS 18 or later, or the local dashboard on iOS 17. Available reporting and blocking options depend on Apple. No in-app report is submitted.
- No custom URLs, codes or spectators. A matchmaking group is not a private admission token with expiry. No independent rendezvous service or spectator relay exists. Use invitation routes offered by the system sheet. There is no separate Messages integration. SharePlay would require the additional Group Activities capability.
- Apple references include [matchmaking UI and invitations](https://developer.apple.com/documentation/gamekit/gkmatchmakerviewcontroller), [real-time match delivery](https://developer.apple.com/documentation/gamekit/gkmatch), [communication restrictions](https://developer.apple.com/documentation/gamekit/gklocalplayer/ispersonalizedcommunicationrestricted) and [player profiles](https://developer.apple.com/documentation/gamekit/gkaccesspoint/trigger(player:handler:)).

### Verification

Run the existing score and practice checks above. From ios, run the additional multiplayer suite with assertions enabled.

```sh
swiftc -O -assert-config Debug Domino/Table.swift Domino/Online.swift Tests/Online/main.swift -o "$TMPDIR/domino-online-check"
"$TMPDIR/domino-online-check"
```

Run the existing xcodebuild test command on a dedicated simulator under the simulator lock. It includes OnlineSmoke. The Debug-only local layout fixture calls the real dealer and renders the lobby and racks without Game Center. It cannot verify the network.

Before distribution confirm the registered App ID, profile and signed app all authorize Game Center for T3U7HBNC96.com.jsrd12.dominoscorekeeper. Verify the internal-only App Store Connect path and owner assignment. Do not infer successful signing, upload or matchmaking from compilation.

For physical validation use distinct authenticated accounts. Cancel and accept invitations with the app open and cold. Repeat with public search, two and four humans and mixed seats. Check opposite partners, simultaneous ready taps, rule changes, both rotations, correct private views, timeout, tap audio, final reveal and rematch. Check short and long names, portrait and landscape, VoiceOver, restricted accounts, chat arrival, unread, mute and profile actions. Disconnect a guest and then the host in separate matches and confirm play stops without changing saved practice or ledger data.
