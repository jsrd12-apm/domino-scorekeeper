import Foundation

// -2 first legal, -1 pinned Avanzado, 0...4 current ladder.
let held = CommandLine.arguments[1] == "held"
let filter = CommandLine.arguments[2]
let pairs = held ? 10000 : 400
let base: UInt64 = held ? 0x7f13300000000000 : 0x7422000000000000
struct Pair {
  var wins = 0, net = 0
  var roles = [0,0,0,0] // blocker win/loss, counted win/loss
  var lead = [0,0,0,0] // A pass/win, B pass/win
  var latency = [Double](), samples = [Int]()
}
func run(_ label: String, _ a: Int, _ b: Int, all: Bool = false, duel: Bool = false) {
  guard filter == "all" || filter == label else { return }
  let n = duel ? 2 : 4
  var rows = [Pair]()
  let lock = NSLock()
  DispatchQueue.concurrentPerform(iterations: pairs) { i in
    let seed = base + UInt64(i)*10000
    var rng = DealSeed(x: seed)
    let deck = Tile.all.shuffled(using: &rng)
    let free = i % 2 == 1
    var start = Table(n,false,duelSize: .fourteen)
    let size = 28/n
    start.hands = (0..<n).map { Array(deck.dropFirst($0*size).prefix(size)) }
    start.freeLead = free
    start.turn = free ? (i/2)%n : start.hands.firstIndex { $0.contains(Tile(6,6)) }!
    start.scoring = all ? .all : .losing
    var row = Pair()
    for side in 0...1 {
      var t = start, ply = 0, forced = false
      let leading = start.turn % 2
      while !t.done {
        let ours = t.turn % 2 == side
        let policy = ours ? a : b
        let view = t.observation
        let before = DispatchTime.now().uptimeNanoseconds
        var gen = DealSeed(x: seed + UInt64(ply+1))
        let decision: Decision
        switch policy {
        case -2: decision = Decision(move: view.moves.first)
        case -1: decision = Decision(move: view.old_choose(2))
        case 0: decision = Decision(move: view.moves.randomElement(using: &gen))
        default: decision = view.search(policy, seed: gen.next())
        }
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - before)/1e6
        if ours && view.moves.count > 1 {
          row.latency.append(elapsed)
          row.samples.append(decision.samples)
        }
        if ply < n && t.turn % 2 != leading && decision.move == nil { forced = true }
        t.play(decision.move, record: false)
        ply += 1
        precondition(ply < 140)
      }
      let won = t.winner == side
      row.wins += won ? 1 : 0
      row.net += won ? t.award : -t.award
      if t.passed == n { row.roles[(t.blocker! % 2 == side ? 0 : 2) + (won ? 0 : 1)] += 1 }
      if free {
        let k = leading == side ? 0 : 2
        row.lead[k] += forced ? 1 : 0
        row.lead[k+1] += t.winner == leading ? 1 : 0
      }
    }
    lock.lock()
    rows.append(row)
    lock.unlock()
  }
  func interval(_ values: [Int]) -> [Double] {
    let m = Double(values.reduce(0,+))/Double(2*pairs)
    let ss = values.reduce(0.0) { $0 + pow(Double($1)/2-m,2) }
    let d = 1.96 * sqrt(ss/Double(pairs*(pairs-1)))
    return [m,m-d,m+d]
  }
  func quantiles<T: Comparable>(_ values: [T]) -> [T] {
    let v = values.sorted()
    return [v[v.count/2],v[v.count*95/100],v.last!]
  }
  let roles = (0..<4).map { k in rows.reduce(0) { $0 + $1.roles[k] } }
  let leads = (0..<4).map { k in Double(rows.reduce(0) { $0 + $1.lead[k] })/Double(pairs/2) }
  let output: [String:Any] = ["match":label, "held_out":held, "pairs":pairs,
    "win":interval(rows.map(\.wins)), "points":interval(rows.map(\.net)),
    "roles":roles,"lead":leads,"ms":quantiles(rows.flatMap(\.latency)),
    "samples":quantiles(rows.flatMap(\.samples)), "seed":String(base)]
  print(String(decoding: try! JSONSerialization.data(withJSONObject: output, options: .sortedKeys),as: UTF8.self))
  fflush(stdout)
}
run("A-old",2,-1)
run("I-P",1,0)
run("A-I",2,1)
run("E-old",3,-1)
run("M-old",4,-1)
run("E-A",3,2)
run("M-E",4,3)
run("bot-first",3,-2)
run("E-old-all",3,-1,all:true)
run("E-old-duel",3,-1,duel:true)
