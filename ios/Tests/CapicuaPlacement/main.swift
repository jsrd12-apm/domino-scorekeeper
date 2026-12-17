import Foundation

// Owner's screenshot: all 23 tiles before the final 1:3, ending in 1:1.
let chain = [[3,0],[0,0],[0,1],[1,4],[4,4],[4,0],[0,2],[2,6],[6,1],[1,5],[5,4],[4,2],
             [2,2],[2,5],[5,0],[0,6],[6,6],[6,5],[5,5],[5,3],[3,2],[2,1],[1,1]]
for mirror in [false,true] {
  var t = Table(4,false)
  t.line = mirror ? chain.reversed().map { [$0[1],$0[0]] } : chain
  t.turn = 3
  t.hands = [[Tile(4,6),Tile(3,6)],[Tile(3,3)],[Tile(3,4)],[Tile(1,3)]]
  t.stock = []
  assert(Set(t.line.map { Tile($0[0],$0[1]) } + t.hands.flatMap { $0 }).count == 28)
  let last = Move(tile: Tile(1,3), left: !mirror)
  assert(!t.explain(last).contains("Capicúa"))
  t.play(last)
  assert(t.done && t.winner == 1 && t.award == 26)
  assert(!t.capicua && t.finishName == "Dominó")
  assert(!t.log.last!.text.contains("Capicúa"))
  t.log[t.log.count-1].text = "Capicúa · " + last.label // old save
  assert(t.reviewStepText(t.log.count-1) == last.label)
}
for left in [true, false] {
  var t = Table(2,false)
  t.line = [[3,0],[0,1]]
  t.turn = 0
  t.hands[0] = [Tile(1,3)]
  let last = Move(tile: Tile(1,3), left: left)
  assert(t.explain(last).contains("Capicúa"))
  t.play(last)
  assert(t.capicua && t.finishName == "Capicúa")
}
for left in [true, false] {
  var t = Table(2,false)
  t.turn = 0
  t.line = [[6,6]]
  t.hands[0] = [Tile(2,6),Tile(0,4)]
  let opener = Move(tile:Tile(6,6),left:left)
  t.log = [Step(seat: 1, text: opener.label, tip:nil, move:opener)]
  assert(t.automaticEnd(for:Tile(2,6)) == Move(tile:Tile(2,6),left:false))
  t.line = [[6,0],[0,3],[3,6]]
  let prior = Move(tile: left ? Tile(0,6) : Tile(3,6),left:left)
  t.log = [Step(seat: 1, text: opener.label, tip:nil, move:opener),
           Step(seat: 1, text: prior.label, tip:nil, move:prior),
           Step(seat: 0, text:"Paso",tip:nil)]
  assert(t.automaticEnd(for:Tile(2,6)) == Move(tile:Tile(2,6),left:left))
  assert(t.automaticEnd(for:Tile(0,4)) == nil)
  let suggested = Move(tile:Tile(2,6),left:!left)
  let decision = Decision(move:suggested, samples:200, points:[suggested:2, Move(tile:Tile(2,6),left:left):3])
  assert(decision.forHumanPlacement(t).move?.left == left)
  assert(decision.forHumanPlacement(t).points.count == 1)
  t.line = [[2,6]]
  assert(t.automaticEnd(for:Tile(2,6)) == nil) // distinct ends: choose
}
// Non-zero online seat also has the right-hand equivalent human move even
// though rollout search keeps its old single equivalent candidate.
var peer = Table(4,false)
peer.turn = 1
peer.line = [[6,6]]
peer.hands[1] = [Tile(3,6),Tile(0,4)]
let right = Move(tile:Tile(3,6),left:false)
assert(!peer.moves.contains(right) && peer.humanMoves.contains(right))
peer.play(right)
assert(peer.line.last == [6,3] && peer.log.last?.move == right)
print("Capicúa screenshot + mirrors, ordinary 26-point win, valid capicúa, automatic equal ends, preserved distinct-end choice and nonzero human seat passed")
