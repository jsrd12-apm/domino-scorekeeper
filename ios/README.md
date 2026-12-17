# Dominó for iPhone

Open Domino.xcodeproj and select the Domino scheme. The simulator needs no development team. For device distribution, assign a team and registered bundle identifier, configure signing and match the App Store Connect record before archiving. This project does not modify the Pages build.

## Jugar and Anotar

Jugar opens with the DominoRD name and Dominican flag. Four equal cards lead to bots, friends, online matchmaking and Anotar una partida real. Guía rápida explains the table and scoring. The last tab is restored on launch, with priority given to an unfinished entry. Configurar includes new-table settings, sound controls, the guide and updates.

## Paper scorecard

Tap a column or Anotar to score. Names are optional. Tap a team heading to rename it and add players. Tap an existing line to correct it. Nueva partida and Equipos are visible below the ledger. The ellipsis menu includes score sharing and cumulative display. The entry form has quick scores, a live preview and a visible Guardar button that stays disabled until the entry is valid. A dismissed draft resumes from the ledger. Cancel discards it. The current game counts immediately toward a series. A correction changes that contribution until the next game archives the result.

Choose Nueva partida for a single game, best of 3, 5, 7 or 9, or a three-game four-person rotation. The tournament fixes the roster for its duration. Each player pairs with each other player once. Historial groups players by trimmed, case-insensitive name, so use distinct names. Standings sort by wins, point differential and name.

Tap Reglas del juego to edit the current target, enabled bonuses or counting rule. Changing a bonus that affects recorded scores requires confirmation. Tap either team name or Equipos to change the team colors. Choosing the other team's color swaps the two. New games inherit the selected colors and earlier games retain their own colors. Nueva partida configures Pase de salida (10 by default) and the shared Pase corrido y capicúa rate (25 by default). Record each occurrence once for the team that earned it. Turning a bonus off hides it and excludes it from totals. Anotar records the points entered by the scorer. The counting rule reminds players which tiles to total by hand. By default all tiles count, including on scorecards saved before this option existed. Previously recorded scores are unchanged. The point values and selections carry through the series.

Local JSON files are independent of the web app. There is no automatic migration, cloud sync or photo counting.

## Practice rules

Jugar → Jugar contra bots (no necesita internet) offers four-player partnerships or duels with seven tiles (draw or block) or fourteen (no stock). Double six opens a match or rematch. If it is in the stock, the highest dealt double opens, then highest pips if no double was dealt. The previous winning player leads freely thereafter. In a tranque compare the last placer with the next counterclockwise seat. Lower pips win, with ties to the placer. Conteo awards the winner either all remaining hand pips or only the losing side’s pips. Stock never counts. Finished scores stay fixed. Leaving resets the match. Manual scoring remains independent.

Práctica uses a top-down walnut table. Turns run counterclockwise from Tú to Jugador 2 (right), Frente (across) and Jugador 4 (left). Other seats show tile backs until the hand ends. Your score strip includes your remaining pips. Practice has no target. All hands then turn face up. Repasar shows analysis progress, decision matches, per-seat totals and the score calculation. It reuses recorded current-format advice when available. Once the hand is complete, it analyzes every recorded move without requiring scrolling; Compartir análisis opens the native iOS share sheet and Copiar análisis copies the same full plain-text report, including the outcome, final racks and estimated alternatives. After the next deal, Repasar links to the previous completed hand. Completed hands remain accessible from practice history. Bot tiles lift from their rack, flip and slide onto the chain unless Reduce Motion is enabled. Gold identifies the last play and mint shows playable tiles. Use the gear in Práctica to mute, preview or adjust the recorded wood impact sound, which randomly selects one of six original or crisp strikes on landing without immediate repeats. A mint banner points toward the active player. Their name and rack light up while the other bots dim. A one-second mint cue precedes a 1.25-second pull, flip and slide. Gold connects the bot and its newly placed tile for two seconds before control passes. Passes and draws have a silent hold. Review and inactivity pause play. Tap a playable tile to play it. If both exposed numbers are the same, the tile is placed automatically on the right after the opening double, otherwise on the most recent placement side; choose an illuminated end only when the ends differ and both fit. Dragging directly to an end also works. Ver pista marks the suggested tile and end in gold and explains the move. Doubles cross the run, except that a double at a corner can start a parallel branch.

Principiante chooses randomly and Intermedio favors pips and supported doubles. Avanzado considers passes, control, partner leads, protected exits, doubles and lock odds. Experto and Maestro compare common compatible deals with strategic playouts (up to 60 and 200, with a 400 ms runtime budget). Ver pista and Repasar estimate signed net points from the acting player’s team perspective using the acting hand and public state. The review explains that a positive estimate favors that team, a negative estimate favors the opponent, and an estimate is not a guaranteed result. The engine keeps completed sample counts internally, but move advice and exported reports omit them. Legacy moves without enough history cannot be reconstructed. Undo restores the prior human decision before the hand ends. Capicúa requires different exposed numbers and non-double terminal tiles before the winning tile fits both ends; it carries no automatic bonus.

## Checks

From ios on macOS, run the following commands. Use an available iPhone simulator ID for the UI suite.

```sh
swiftc -O -assert-config Debug Domino/Score.swift Domino/Table.swift Tests/main.swift -o "$TMPDIR/domino-check"
"$TMPDIR/domino-check"
xcodebuild test -project Domino.xcodeproj -scheme Domino -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

Run `Tests/verify-build7.sh` for all command-line checks. Run `bash Tests/Benchmark/run.sh held` for the fixed-work paired ladder against f161f2f. Use `tune` for separate development seeds.

## Jugar online · 1.0 (7) source

Use Jugar for offline Jugar contra bots, Jugar con amigos or Jugar en línea. Tabs are Anotar, Jugar, Configurar and Historial. Configurar saves new-table defaults. Practice is available only in Jugar. Build 7 uses a new group and packet envelope, including invitations. Game Center login UI is deferred until online entry. The private path uses the native invitation sheet in invite-only mode. Public search uses automatic matching with a group for each combination of rules and required human seats. Everyone must select the same options for public search. A two-person match can also use four seats with two bots. Choose the human count before searching. Bots fill the remaining places.

The invitation sender hosts private tables. Public peers elect the same host by sorted Game Center game player ID. In the lobby, the host taps a seat to swap it or choose a partner. Sortear shuffles seats. Rotar parejas cycles through all three pairings. The host can change rules and seating before the first deal or after reaching the target. A change clears confirmations and scores. Every human confirms each deal. A tap based on a superseded revision is ignored. If someone else confirmed simultaneously, tap Estoy listo again. Bot seats are always ready.

Your seat is at the bottom. Opposite seats form a team. Tap a legal face. If two different ends are possible, tap the numbered end you want. A single choice is automatic. Equal ends follow the last placement and default to the right on the opening double. Draw or pass when blocked. The lobby counts ready humans and the turn timer shows seconds and a shrinking bar. The host enforces the turn limit using uptime. Expiry plays the first legal move, draws one tile or passes. Bots run Experto from public information and their own hand, accounting for the match target. Both scoring options reuse the practice rules. End-of-hand results show the remaining hands and points. Revancha starts from zero. There are no hints, undo or review in multiplayer.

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

## Beta updates and production archive

Configurar → Acerca de / Actualizaciones shows the installed version and the latest published beta. The app checks on foreground at most once every eight hours, including after failure or relaunch. Buscar actualizaciones forces a fresh request. The public request carries no player data, account details or identifiers. TestFlight decides individual availability and handles installation and automatic updates.

From ios/, run `Tests/Updates/run.sh` for offline fixtures and the simulator command above for UI verification. The Debug UI suite uses a local manifest. For production run `Tests/archive.sh /absolute/path/Domino-7.xcarchive` with a new path on the signing Mac. The Domino build phase writes BuildDate.txt in UTC before signing. The script verifies the app signature, identifier and timestamp against the archive run and prints the signed version, build and buildDate. Stop on failure. Keep that archive and its verification output with the release evidence. The script never uploads.

Only the release coordinator updates [domino-ios.json](https://raw.githubusercontent.com/jsrd12-apm/domino-scorekeeper/domino-testflight-updates/domino-ios.json) on the separate domino-testflight-updates branch. Keep the last confirmed beta until Apple reports VALID, standard distribution and assignment to the intended group for the exact new version and build. A commit or upload alone is insufficient.

For the confirmed legacy beta, schema 1 permits `{"schema":1,"bundleId":"com.jsrd12.dominoscorekeeper","version":"1.0","build":6}` without a date. For each newly verified release, copy version and integer build from the signed archive output and include the exact buildDate string in UTC (`YYYY-MM-DDTHH:mm:ssZ`). Never infer a missing timestamp. Keep the file under 4096 bytes and include only those metadata fields. After publication read back the raw URL and compare all values to the verified archive.
