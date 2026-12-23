import Foundation

for n in [2,4] {
  for rule in [PracticeScoring.all, .losing] {
    var t = Table(n,n == 2,leader: n-2)
    t.scoring = rule
    t.line = [[4,0],[0,1],[1,4],[4,2],[2,3],[3,4],[4,5],[5,6],[6,4]]
    t.hands = n == 4 ? [[Tile(1,1)],[Tile(3,3)],[Tile(4,4),Tile(0,0)],[Tile(2,2)]] :
      [[Tile(4,4),Tile(0,0)],[Tile(1,1)]]
    t.stock = n == 2 ? [Tile(6,6)] : []
    var out = t
    out.hands[n-2].removeLast()
    out.play(out.moves.first)
    precondition(out.finishName == "Dominó")
    t.play(t.moves.first)
    precondition(t.done && t.finishName == "Tranque" && t.passed == 0 && t.log.count == 1,
                 "Final four must block immediately")
    precondition(t.successor == n-2 && t.comparison != "" && t.award == t.pips(1) + (rule == .all ? t.pips(0) : 0))
    let data = try JSONEncoder().encode(t)
    let saved = try JSONDecoder().decode(Table.self, from: data)
    precondition(saved.finishName == "Tranque" && saved.successor == t.successor)
  }
}
print("Immediate tranque and domino priority passed")

var opening = Table(4,false,leader: 2)
opening.hands[0] = [Tile(0,3),Tile(1,5),Tile(0,6),Tile(1,2),Tile(2,2),Tile(1,1),Tile(2,4)]
let lead = Tile(4,5), cover = Tile(0,4)
let pool = Tile.all.filter { !(opening.hands[0]+[lead,cover]).contains($0) }
opening.hands[1] = Array(pool.prefix(7))
opening.hands[2] = [lead]+Array(pool[7..<13])
opening.hands[3] = [cover]+Array(pool.suffix(6))
opening.play(Move(tile: lead,left: false),tip: "private")
opening.play(Move(tile: cover,left: true))
precondition(opening.ends == [0,5] && opening.history.surviving == [false,true])
for m in opening.moves { precondition((opening.partnerSignal(m) == 5) == m.tile.matches(0)) }
let view = opening.observation
precondition(view.log.isEmpty && view.history.readings![3].covered[4] == 1)
let hint = view.search(3,seed: 32,reading: true)
print("Opening",hint.advice(view))
precondition(hint.samples == 60 && hint.move!.tile.matches(0), "scores \(hint.points)")
swapHidden(&opening)
func swapHidden(_ t: inout Table) {
  let a = t.hands[1][0]
  t.hands[1][0] = t.hands[3][0]
  t.hands[3][0] = a
}
let repeated = opening.observation.search(3,seed: 32,reading: true)
precondition(repeated.points == hint.points && repeated.move == hint.move)
precondition(view.search(4,seed: 32,limit: 0,reading: true).samples == 0)
let cancelled = Deals(view,weighted: true,expired: { true })
var rng = DealSeed(x: 123)
precondition(cancelled.sample(using: &rng) == nil)
let replay = opening.before(1)!
precondition(replay.history.readings![2].opened[5] == 1 && replay.log.isEmpty)
var h = PublicHistory()
let forced = Move(tile: Tile(6,6),left: false)
h.observe(forced,by: 2,voluntary: false)
h.place(forced,by: 2)
precondition(h.readings![2] == Reading() && h.surviving == [false,false])
h.observe(Move(tile: Tile(6,6),left: true),by: 3,voluntary: false)
precondition(h.readings![3].opened[6] == 0 && h.readings![3].covered[6] == 0)
h.draw(3)
precondition(h.readings![3] == Reading())
var late = view
late.line = [[4,3],[3,5],[5,0]]
late.hands[0] = [Tile(2,4),Tile(0,6)]
late.hands[2] = [Tile(0,0)]
late.memory!.ends = [4,0]
late.memory!.surviving = [false,false]
late.memory!.readings![2].opened[4] = 2
precondition(late.partnerSignal(Move(tile: Tile(0,6),left:false)) == 4)
late.missing[2] = [4]
precondition(late.partnerSignal(Move(tile: Tile(0,6),left:false)) == nil)
late.hands[0] = [Tile(2,4)]
precondition(late.search(3,seed:1,reading:true).move?.tile == Tile(2,4))

var tiny = Table(4,false,leader:0)
tiny.hands = [[Tile(6,6)],[Tile(0,0)],[Tile(1,1)],[Tile(2,2)]]
tiny.line = Tile.all.filter { !tiny.hands.flatMap { $0 }.contains($0) }.map { [$0.a,$0.b] }
tiny.memory = PublicHistory()
tiny.memory!.readings = Array(repeating: Reading(),count:4)
precondition(Deals(tiny,weighted:true).total == 6)
tiny.memory!.readings![1].opened[0] = 1
let w = Reading.lifts[7], d = Deals(tiny,weighted:true)
precondition(abs(d.total - (2*w+4)) < 1e-9)
var hits = 0
for _ in 0..<10000 {
  if d.sample(using:&rng)!.hands[1][0] == Tile(0,0) { hits += 1 }
}
precondition(abs(Double(hits)/10000 - w/(w+2)) < 0.02)
tiny.missing[1] = [0,1,2]
precondition(Deals(tiny,weighted:true).total == 0)
for size in [DuelSize.seven,.fourteen] {
  var duel = Table(2,true,duelSize:size)
  duel.play(duel.moves.first)
  let deals = Deals(duel,weighted:true)
  precondition(deals.total.isFinite && deals.total > 0)
  let world = deals.sample(using:&rng)!
  precondition(world.hands.map(\.count) == duel.hands.map(\.count) && world.stock.count == duel.stock.count)
}
print("Reading privacy, normalization, capacity, sampling and partner checks passed",hits)

var draw = Table(2,true,leader:0)
draw.line = [[1,4]]
draw.hands = [[Tile(0,0)],[Tile(2,2)]]
draw.stock = [Tile(1,3)]
draw.memory = h
draw.memory!.ends = [1,4]
draw.memory!.readings![0].covered[1] = 2
draw.play(nil)
precondition(!draw.done && draw.turn == 0 && draw.moves.first?.tile == Tile(1,3))
precondition(draw.history.readings![0] == Reading() && draw.observation.log.isEmpty)

var actual = Table(2,true,leader:0)
actual.line = [[1,4]]
actual.hands = [[Tile(0,1),Tile(5,5)],[Tile(2,2)]]
actual.stock = [Tile(4,6)]
actual.play(actual.moves.first)
precondition(!actual.done && actual.canDraw)
actual.play(nil)
precondition(!actual.done && actual.moves.first?.tile == Tile(4,6))

let stop = DispatchSemaphore(value:0)
Task.detached { [view] in
  withUnsafeCurrentTask { $0?.cancel() }
  precondition(view.search(4,seed:77,reading:true).samples == 0)
  stop.signal()
}
precondition(stop.wait(timeout:.now()+2) == .success)
print("Stock, stale evidence and cancelled task passed")

// Six placements in turn order. Frente has five left and we have six.
var leadAgain = Table(4,false,leader:2)
let sequence = [Move(tile:Tile(4,5),left:false),Move(tile:Tile(4,6),left:true),
                Move(tile:Tile(1,6),left:true),Move(tile:Tile(1,3),left:true),
                Move(tile:Tile(3,4),left:true),Move(tile:Tile(0,5),left:false)]
leadAgain.hands = [[Tile(2,4),Tile(0,6),Tile(1,1),Tile(2,2),Tile(1,2),Tile(3,3)],[],[],[]]
for (i,m) in sequence.enumerated() { leadAgain.hands[(i+2)%4].append(m.tile) }
var rest = Tile.all.filter { !leadAgain.hands.joined().contains($0) }
for i in 1...3 {
  while leadAgain.hands[i].count < 7 { leadAgain.hands[i].append(rest.removeLast()) }
}
for m in sequence { leadAgain.play(m) }
precondition(leadAgain.ends == [4,0] && leadAgain.moves.count == 2)
let repeatHint = leadAgain.observation.search(3,seed:32,reading:true)
precondition(repeatHint.move?.tile == Tile(0,6), "repeated four: \(repeatHint.points)")
precondition(leadAgain.history.readings![2].opened[4] == 2)
var selfLed = leadAgain
selfLed.memory!.leader = 0
selfLed.memory!.readings![2].opened[4] = 1
selfLed.hands[0].removeLast(2)
precondition(selfLed.partnerSignal(Move(tile:Tile(0,6),left:false)) == nil)

var middle = Table(4,false,leader:0)
middle.line = [[2,6]]
middle.hands[0] = [Tile(2,2),Tile(0,6),Tile(1,2)]
precondition(middle.heuristic(1,accompanied:false)?.tile == Tile(0,6))
precondition(middle.heuristic(1)?.tile == Tile(2,2))
middle.line = []
precondition(middle.heuristic(1)?.tile == Tile(0,6))
print("Reopened four, self-led and accompanied-double scope passed")

for n in [2, 4] {
  for all in [true, false] {
    for (x, y) in [(18, 14), (14, 18), (14, 14)] {
      var game = Table(n, false, duelSize: .fourteen, leader: 0)
      game.scoring = all ? .all : .losing
      game.line = [[6, 6]]
      game.hands = [[Tile(0,6), Tile(5,5), x == 18 ? Tile(4,4) : Tile(1,3)],
                    y == 14 ? [Tile(4,5), Tile(2,3)] : [Tile(4,5), Tile(3,3), Tile(1,2)]]
      if n == 4 { game.hands += [[Tile(3,5),Tile(2,4),Tile(1,1)], [Tile(2,5),Tile(1,4),Tile(2,2)]] }
      game.play(game.moves.first)
      let seat = x <= y ? 0 : 1
      let points = all ? x + y + (n == 4 ? 32 : 0) : max(x,y) + (n == 4 ? 16 : 0)
      precondition(game.blocked && game.successor == seat && game.award == points)
      precondition(game.tally.contains("Tú (trancó): \(x) tantos"))
      precondition(game.tally.contains("\(game.names[1]) (siguiente): \(y) tantos"))
      precondition(game.tally.contains("+\(points) puntos"))
      precondition(game.tally.contains("Empate en tantos") == (x == y))
      precondition(game.reviewReport([0:""])?.contains(game.comparison) == true)
    }
  }
}
print("12 named block comparisons, awards and reports passed")
