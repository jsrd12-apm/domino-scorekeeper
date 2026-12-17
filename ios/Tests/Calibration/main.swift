import Foundation
struct Metrics {
  var brier = 0.0, loss = 0.0, count = 0
  var bins = Array(repeating:[0.0,0.0,0.0],count:10)
  mutating func add(_ p: Double, _ y: Double) {
    let b = max(0,min(9,Int(10*p)))
    bins[b][0] += 1
    bins[b][1] += p
    bins[b][2] += y
    count += 1
    brier += (p-y)*(p-y)
    loss -= log(max(1e-15,y == 1 ? p : 1-p))
  }
  var report: [String:Any] {
    ["n":count,"brier":brier/Double(count),"logLoss":loss/Double(count),"bins_n_sumP_sumY":bins]
  }
}
func audit(_ base: Int, _ count: Int, _ policy: Int) {
  var metrics = [Metrics(),Metrics()]
  for i in 0..<count {
    var rng = DealSeed(x:UInt64(base+i))
    let n = i%4 == 0 ? 2 : 4
    let deck = Tile.all.shuffled(using:&rng)
    var t = Table(n,n == 2,leader:i%3 == 0 ? nil : i%n)
    t.hands = (0..<n).map { Array(deck.dropFirst(7*$0).prefix(7)) }
    t.stock = Array(deck.dropFirst(7*n))
    if t.freeLead != true { t.turn = t.hands.indices.max { t.highest($0) < t.highest($1) }! }
    while !t.done {
      let v = t.observation
      if v.moves.count > 1 && !v.line.isEmpty {
        for k in 0...1 {
          let deals = Deals(v,weighted:k == 1)
          for seat in v.hands.indices where seat != v.turn {
            for (tile,p) in deals.marginal(seat) {
              metrics[k].add(p,t.hands[seat].contains(tile) ? 1 : 0)
            }
          }
        }
      }
      let level = policy == 1 ? (i+t.turn)%3 : policy
      if level == 0 { t.play(v.moves.randomElement(using:&rng)) }
      else if level == 3 { t.play(v.search(3,seed:rng.next(),reading:false).move) }
      else { t.play(v.heuristic(level)) }
    }
  }
  let result: [String:Any] = ["base":base,"deals":count,"policy":policy,
    "uniform":metrics[0].report,"weighted":metrics[1].report]
  print(String(decoding:try! JSONSerialization.data(withJSONObject:result,options:.sortedKeys),as:UTF8.self))
}
DispatchQueue.global(qos:.background).async {
  for policy in 0...3 { audit(1200000+1000*policy,policy == 3 ? 4 : 100,policy) }
  fflush(stdout)
  exit(0)
}
dispatchMain()
