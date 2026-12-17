import Foundation

struct Timing {
  var times = [Double](), samples = 0, misses = 0
  mutating func add(_ start: Double, _ n: Int) {
    let ms = (ProcessInfo.processInfo.systemUptime-start)*1000
    times.append(ms)
    samples += n
    if ms > 400 { misses += 1 }
  }
  var stats: [String:Any] {
    let t = times.sorted()
    return ["n":t.count,"ms50_95_99":[50,95,99].map { t.isEmpty ? 0 : t[(t.count-1)*$0/100] },
            "samples":samples,"over400":misses]
  }
}
func summary(_ x: [Double]) -> [Double] {
  let n = Double(x.count), m = x.reduce(0,+)/n
  let v = x.reduce(0) { $0 + ($1-m)*($1-m) }/(n-1)
  let half = 1.96*sqrt(v/n)
  return [m,m-half,m+half,v]
}
func emit(_ r: [String:Any]) {
  print(String(decoding:try! JSONSerialization.data(withJSONObject:r,options:.sortedKeys),as:UTF8.self))
  fflush(stdout)
}
// Labels 0...4 = proposed policies. Negative labels encode released level as -1-level.
func run(_ id: Int, _ pairs: Int, _ base: Int) {
  let row = [[1,-2],[3,-4],[4,-5],[3,-5],[1,0],[2,1],[3,2],[4,3],
             [3,-4],[4,-5],[3,-4],[3,-4],[3,-4],[4,-5],[4,-5],[4,-5]][id]
  let match = id == 8 || id == 9
  let mode = id < 10 ? 0 : (id-10)%3+1
  let n = mode == 0 ? 4 : 2, size = mode == 0 || mode == 3 ? (28/n) : 7
  var wins = [Double](), margins = [Double](), lengths = [Double](), points = [Double]()
  var timing = [Timing(),Timing()], seatWins = [0,0], sideHands = [0,0]
  var blocks = 0, passes = 0, caps = 0, draws = 0, protected = 0, contested = 0
  let cpu = clock()
  for i in 0..<pairs {
    var pairWins = 0, pairMargin = 0, pairLength = 0, pairPoints = 0
    for side in 0...1 {
      var scores = [0,0], leader: Int?, hand = 0
      repeat {
        var rng = DealSeed(x: UInt64(base+i)*1000000 + UInt64(hand)*1000)
        let deck = Tile.all.shuffled(using:&rng)
        if !match && i%2 == 1 { leader = (i/2)%n }
        var t = Table(n,mode == 1,duelSize:size == 14 ? .fourteen : .seven,leader:leader)
        t.hands = (0..<n).map { Array(deck.dropFirst(size*$0).prefix(size)) }
        t.stock = Array(deck.dropFirst(n*size))
        t.turn = leader ?? t.hands.indices.max { t.highest($0) < t.highest($1) }!
        t.scoring = (i/8)%2 == 0 ? .losing : .all
        var old = B7Table(n,mode == 1,duelSize:size == 14 ? .fourteen : .seven,leader:leader)
        old.hands = t.hands.map { $0.map { B7Tile($0.a,$0.b) } }
        old.stock = t.stock.map { B7Tile($0.a,$0.b) }
        old.turn = t.turn
        old.scoring = t.rule == .all ? .all : .losing
        while !t.done {
          let k = t.turn%2 == side ? 0 : 1
          let policy = row[k], level = policy < 0 ? -policy-1 : policy
          let seed = rng.next(), target: Int? = match ? 200 : nil
          let choices = t.moves
          var move: Move?
          if policy < 0 {
            let v = old.observation
            let start = ProcessInfo.processInfo.systemUptime
            let d = v.search(level,seed:seed,scores:scores,target:target)
            if choices.count > 1 { timing[k].add(start,d.samples) }
            move = d.move.map { Move(tile:Tile($0.tile.a,$0.tile.b),left:$0.left) }
          } else {
            let v = t.observation
            let start = ProcessInfo.processInfo.systemUptime
            let d: Decision
            if level == 0 { d = Decision(move:choices.randomElement(using:&rng)) }
            else if level < 3 { d = Decision(move:v.heuristic(level,accompanied:true)) }
            else { d = v.search(level,seed:seed,scores:scores,target:target,reading:true) }
            if choices.count > 1 { timing[k].add(start,d.samples) }
            move = d.move
            if level >= 3, let m = move, choices.contains(where:{ v.partnerSignal($0) != nil }),
               choices.contains(where:{ v.partnerSignal($0) == nil }) {
              contested += 1
              if v.partnerSignal(m) != nil { protected += 1 }
            }
          }
          precondition(move.map { choices.contains($0) } ?? choices.isEmpty)
          if move == nil { if t.canDraw { draws += 1 } else { passes += 1 } }
          t.play(move)
          old.play(move.map { B7Move(tile:B7Tile($0.tile.a,$0.tile.b),left:$0.left) })
        }
        while !old.done { precondition(old.moves.isEmpty && !old.canDraw); old.play(nil) }
        precondition(t.winningSeat == old.winningSeat && t.award == old.award)
        if t.blocked { blocks += 1 }
        if t.capicua { caps += 1 }
        scores[t.winner!] += t.award
        leader = t.winningSeat
        sideHands[side] += 1
        hand += 1
      } while match && scores.max()! < 200
      let net = scores[side]-scores[1-side]
      let won = match ? net > 0 : leader!%2 == side
      if won { pairWins += 1; seatWins[side] += 1 }
      pairMargin += net
      pairLength += hand
      pairPoints += scores[side]
    }
    wins.append(Double(pairWins)/2)
    margins.append(Double(pairMargin)/2)
    lengths.append(Double(pairLength)/2)
    points.append(Double(pairPoints)/2)
  }
  emit(["id":id,"pairs":pairs,"base":base,"win":summary(wins),"margin":summary(margins),
        "points":summary(points),"length":summary(lengths),"seatWins":seatWins,"hands":sideHands,
        "blocks":blocks,"passes":passes,"caps":caps,"draws":draws,"protected":protected,
        "contested":contested,"cpu":Double(clock()-cpu)/Double(CLOCKS_PER_SEC),"timing":timing.map(\.stats)])
}
let args = CommandLine.arguments
DispatchQueue.global(qos:.background).async {
  let id = Int(args[1])!, final = args[2] == "final"
  run(id,final ? 10000 : Int(args[2])!,final ? 900000+10000*id : 830000+id*500)
  exit(0)
}
dispatchMain()
