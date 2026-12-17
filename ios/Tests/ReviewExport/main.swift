import Foundation

// Exercise the formatter without running the search or touching saved games.
var t = Table(4, false)
t.turn = 0
t.line = [[0, 4]]
t.hands[0] = [Tile(0,4), Tile(1,4)]
let recommended = Move(tile: Tile(0,4), left: true)
let actual = Move(tile: Tile(1,4), left: false)
let result = Decision(move: recommended, samples: 200, points: [recommended: 2.0, actual: -3.0])
let advice = result.advice(t, alternative: actual)
assert(advice.contains("+2.0 puntos") && !advice.contains("Repartos simulados:"))
assert(!advice.contains("200 repartos") && result.samples == 200)
assert(advice.contains("Jugada realizada: -3.0 puntos"))
assert(advice.contains("+5.0 puntos"))
assert(Decision(move: recommended).advice(t).contains("sin saldo simulado"))
assert(Decision.estimateExplanation.contains("equipo del jugador de turno"))
assert(Decision.estimateExplanation.contains("no un resultado garantizado"))

t.log = [
  Step(seat: 0, text: "0·4 ←", tip: nil, move: recommended),
  Step(seat: 1, text: "Paso", tip: nil),
  Step(seat: 2, text: "1·4 →", tip: nil, move: actual)
]
let reviews = [0: advice, 1: "", 2: "Última jugada analizada"]
assert(t.reviewReport(reviews) == nil) // unfinished racks must not export
t.done = true
t.winner = 0
t.award = 24
t.hands[0] = []
assert(t.reviewReport([0: advice, 1: ""]) == nil) // cannot export a partial analysis
let report = t.reviewReport(reviews)!
assert(report.contains("Ganador: Nosotros · 24 puntos"))
assert(report.contains("1. Tú · 0·4 ←"))
assert(report.contains("2. Jugador 2 · Paso"))
assert(report.contains("3. Frente · 1·4 →"))
assert(report.contains("Última jugada analizada"))
assert(report.contains("Tú: Sin fichas"))
assert(report.contains(Decision.estimateExplanation))
assert(!report.contains("200 repartos") && !report.contains("Repartos simulados:"))
print("Review export: formatting, complete chronological report, unfinished-hand privacy passed")

// Award text names the winning side, never the side whose pips were counted.
t.scoring = .losing
t.award = 13
t.winner = 0
assert(t.tally == "13 puntos para nosotros")
t.winner = 1
assert(t.tally == "13 puntos para ellos")
t.scoring = .all
assert(t.tally.hasPrefix("13 puntos para ellos · Todas las fichas"))
t.winner = 0
assert(t.tally.hasPrefix("13 puntos para nosotros · Todas las fichas"))
var duel = Table(2, false)
duel.done = true
duel.award = 13
duel.winner = 0
assert(duel.tally == "13 puntos para ti")
duel.winner = 1
assert(duel.tally == "13 puntos para el rival")
duel.award = 1
assert(duel.tally == "1 punto para el rival")
print("Award text: winner recipient, both accounting rules and duel passed")
