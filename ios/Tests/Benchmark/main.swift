import Foundation
struct Seed: RandomNumberGenerator {
 var x: UInt64 = 20261215
 mutating func next() -> UInt64 {
   x = x &+ 0x9e3779b97f4a7c15
   var z = x
   z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
   z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
   return z ^ (z >> 31)
 }
}
var rng = Seed()
var won = [0,0,0], points = [0,0], caps = [0,0], locks = [0,0]
for _ in 0..<5000 {
 var t = Table(4,false)
 let deck = Tile.all.shuffled(using: &rng)
 t.hands = (0..<4).map { Array(deck.dropFirst(7 * $0).prefix(7)) }
 t.turn = t.hands.indices.max { t.highest($0) < t.highest($1) }!
 for team in 0...1 {
   var g = t
   while !g.done {
     let move = g.turn % 2 == team ? g.choose(2) : g.oldChoose(2)
     g.play(move)
     precondition(g.log.count < 140)
   }
   if let w = g.winner {
     let i = w == team ? 0 : 1
     won[i] += 1; points[i] += g.award
     if g.capicua { caps[i] += 1 }
     if g.passed == 4 { locks[i] += 1 }
   } else { won[2] += 1 }
 }
}
print("New / previous / ties",won,"Points",points,"Caps",caps,"Locks won",locks)
