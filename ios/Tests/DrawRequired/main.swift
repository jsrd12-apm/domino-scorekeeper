import Foundation

// Legacy settings affect fresh deals only. A saved, already dealt block hand
// cannot change in place, including after a relaunch.
var legacy = Training()
legacy.seats = 2
legacy.draw = false
legacy.table = Table(2, false)
let saved = try JSONEncoder().encode(legacy)
var training = try JSONDecoder().decode(Training.self, from: saved)
precondition(training.table?.draw == false && training.table?.hands == legacy.table?.hands)
training.leave()
for _ in 0..<2 {
  training.deal()
  precondition(training.table!.draw && training.table!.stock.count == 14)
  training = try JSONDecoder().decode(Training.self, from: JSONEncoder().encode(training))
  while !training.table!.done { training.table!.play(training.table!.moves.first) }
}
for actor in [0,1] {
  var t = Table(2,true)
  t.turn = actor
  t.line = [[6,6]]
  t.hands = [[Tile(2,2)],[Tile(1,1)]]
  t.stock = [Tile(0,6),Tile(0,3),Tile(0,5)]
  for left in [2,1,0] {
    precondition(!t.forcedPass && t.moves.isEmpty)
    t.play(nil)
    precondition(t.stock.count == left && t.turn == actor && t.passed == 0)
  }
  precondition(!t.forcedPass && t.moves.first?.tile == Tile(0,6))
  let revision = t.revision
  t.play(nil)
  precondition(t.revision == revision && t.turn == actor)
  t.play(t.moves.first)
  precondition(t.turn != actor && t.forcedPass)
  t.play(nil)
  precondition(t.turn == actor && !t.moves.isEmpty)

  var blocked = Table(2,true)
  blocked.turn = actor
  blocked.line = [[6,6]]
  blocked.hands = [[Tile(2,2)],[Tile(1,1)]]
  blocked.stock = [Tile(0,3)]
  blocked.play(nil)
  precondition(blocked.forcedPass && blocked.turn == actor)
  blocked.play(nil)
  blocked.play(nil)
  precondition(blocked.done && blocked.blocked && blocked.winner != nil)
}
precondition(!Table(2,false).draw) // developer comparison remains available
print("Mandatory stock, relaunch, last draw, passes and true block passed")
