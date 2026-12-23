import Foundation

// Generate a legal prefix, rather than inserting invented late-game racks.
// Euler trail on the six non-5 numbers, leaving two off-suit tiles in reserve.
let double = Tile(5,5)
let reserve = [Tile(0,1),Tile(2,3)]
var edges = Tile.all.filter { !$0.matches(5) && !reserve.contains($0) && $0 != Tile(6,6) }
var trail = [Tile]()
func walk(_ x: Int) {
  while let i = edges.firstIndex(where: { $0.matches(x) }) {
    let edge = edges.remove(at:i)
    walk(edge.other(x))
    trail.append(edge)
  }
}
walk(6)
let prefix = [Tile(6,6)] + trail.reversed()
precondition(prefix.count == 19)
let connectors = Tile.all.filter { $0.matches(5) && $0 != double }
func position(_ holder: [Tile]) -> Table {
  let start = holder.count == 4 ? 0 : 1
  var hands = [holder, Tile.all.filter { !prefix.contains($0) && !holder.contains($0) }]
  for (i,tile) in prefix.enumerated() { hands[(start+i)%2].append(tile) }
  precondition(hands.map(\.count) == [14,14])
  var t = Table(2,false,duelSize:.fourteen,series:HandSeries(3),deck:hands.flatMap { $0 })
  for tile in prefix {
    let m = Move(tile:tile,left:false)
    precondition(t.moves.contains(m) || (t.ends.first == t.ends.last && t.moves.contains { $0.tile == tile }))
    t.play(m)
  }
  precondition(t.ends == [6,4] && t.line.count == 19 && Set(t.hands[0]) == Set(holder))
  return t
}

// Separate minimax goals: winning the hand, getting the double down,
// and killing it by using all six connectors before it can be placed.
enum Goal { case win, release, kill }
func force(_ t: Table, _ goal: Goal) -> Bool {
  let held = t.hands[0].contains(double)
  if goal == .release && !held { return true }
  if goal == .kill {
    if !held { return false }
    if t.line.filter({ $0.contains(5) }).count == 6 { return true }
  }
  if t.done { return goal == .win && t.winner == 0 }
  let mine = t.turn == (goal == .kill ? 1 : 0)
  let moves: [Move?] = t.moves.isEmpty ? [nil] : t.moves.map(Optional.some)
  for m in moves {
    var next = t
    next.play(m,record:false)
    if force(next,goal) == mine { return mine }
  }
  return !mine
}
var rows = [String:[Int]](), choices = 0, openings = 0
for mask in 0..<64 where (2...4).contains(mask.nonzeroBitCount) {
  let suit = [double] + connectors.indices.filter { mask & (1 << $0) != 0 }.map { connectors[$0] }
  for size in [4,5] where (0...2).contains(size-suit.count) {
    let t = position(suit + reserve.prefix(size-suit.count))
    let win = force(t,.win), release = force(t,.release), kill = force(t,.kill)
    let k = "holder=\(suit.count) next=\(t.turn == 0 ? "holder" : "closer")"
    let bits = [1, win ? 1:0, release ? 1:0, kill ? 1:0]
    rows[k] = zip(rows[k] ?? [0,0,0,0],bits).map(+)
    precondition(!(kill && release))
    if suit.count != 4 { precondition(!kill) }
    if t.turn == 1 && !t.moves.isEmpty {
      precondition(t.moves.allSatisfy { $0.tile.matches(5) } && release)
      openings += 1
    }
    if t.moves.isEmpty { continue }
    let v = t.observation
    precondition(Set(v.countedOpponent!) == Set(t.hands[t.nextSeat]))
    var budget = EndBudget(left:120000,until:.infinity)
    let d = v.exactDuel(v.moves,scores:[0,0],target:nil,budget:&budget)!
    for m in t.moves {
      var n = t
      n.play(m)
      let wins = force(n,.win) == (t.turn == 0)
      precondition(d.points[m] == (wins ? 1 : -1))
    }
    for level in [3,4] {
      let action = v.search(level,seed:17).move!
      precondition(d.points[action] == d.points.values.max())
      choices += 1
    }
  }
}
print("columns: positions, holder forces hand win, holder forces double down, rival forces dead double")
for k in rows.keys.sorted() { print(k,rows[k]!) }
print("forced rival openings", openings, "optimal level 3/4 choices",choices)
// Pin the distinction between connector arithmetic and the outcome of the hand.
precondition(rows["holder=4 next=closer"] == [20,2,16,4])
precondition(rows["holder=4 next=holder"] == [20,0,4,4])
precondition(rows["holder=5 next=holder"] == [15,0,1,0])
precondition(rows["holder=3 next=holder"] == [15,3,7,0])
precondition(rows["holder=3 next=closer"] == [15,13,14,0])
precondition(openings == 30 && choices == 138)
