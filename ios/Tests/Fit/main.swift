import Foundation

var hits = Array(repeating: 0.0, count: 72), expected = hits
for i in 0..<1200 {
  var rng = DealSeed(x: UInt64(810000+i))
  let deck = Tile.all.shuffled(using: &rng)
  var t = Table(4,false,leader: i%2 == 0 ? nil : (i/2)%4)
  t.hands = (0..<4).map { Array(deck.dropFirst(7*$0).prefix(7)) }
  if t.freeLead != true { t.turn = t.hands.firstIndex { $0.contains(Tile(6,6)) }! }
  while !t.done {
    if t.moves.count > 1, let readings = t.history.readings {
      let seen = Set(t.hands[t.turn] + t.line.map { Tile($0[0],$0[1]) })
      for (j,tile) in Tile.all.enumerated() where !seen.contains(tile) {
        let seats = t.hands.indices.filter { $0 != t.turn && t.allows(tile,at: $0) }
        guard seats.count > 1 else { continue }
        let capacity = seats.reduce(0) { $0+t.hands[$1].count }
        for s in seats {
          let b = readings[s].bucket(j)
          expected[b] += Double(t.hands[s].count)/Double(capacity)
          if t.hands[s].contains(tile) { hits[b] += 1 }
        }
      }
    }
    let policy = (i+t.turn)%10
    let move = policy == 0 ? t.moves.randomElement(using: &rng) : t.observation.heuristic(policy < 3 ? 1 : 2)
    t.play(move)
  }
}
for b in hits.indices {
  let w = pow((hits[b]+24)/(expected[b]+24),0.65)
  print(String(format: "%.6f",min(2,max(0.25,w))))
}
