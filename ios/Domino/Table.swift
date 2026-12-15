import Foundation

struct Tile: Codable, Hashable {
  let a: Int, b: Int
  init(_ x: Int, _ y: Int) {
    a = min(x, y)
    b = max(x, y)
  }
  var sum: Int { a + b }
  var label: String { "\(a)·\(b)" }
  func matches(_ x: Int) -> Bool { a == x || b == x }
  func other(_ x: Int) -> Int { a == x ? b : a }
  static let all = (0...6).flatMap { i in (i...6).map { Tile(i, $0) } }
}
struct Move: Codable, Equatable {
  var tile: Tile, left: Bool
  var label: String { tile.label + (left ? " ←" : " →") }
}
struct Step: Codable {
  var seat: Int, text: String, tip: String?
}
struct Table: Codable {
  var hands: [[Tile]], stock: [Tile], draw: Bool, turn = 0, passed = 0
  var line = [[Int]](), missing = [Set<Int>]()
  var log = [Step]()
  var done = false, winner: Int?, award = 0
  var count: Int { hands.count }
  var names: [String] { count == 2 ? ["Tú", "Rival"] : ["Tú", "Rival 1", "Compañero", "Rival 2"] }
  init(_ n: Int, _ rob: Bool) {
    let deck = Tile.all.shuffled()
    hands = (0..<n).map { Array(deck.dropFirst($0 * 7).prefix(7)) }
    stock = Array(deck.dropFirst(n * 7))
    draw = n == 2 && rob
    missing = Array(repeating: [], count: n)
    turn = hands.indices.max { highest($0) < highest($1) } ?? 0
  }
  func highest(_ i: Int) -> Int { hands[i].map { ($0.a == $0.b ? 100 : 0) + $0.sum }.max() ?? -1 }
  var ends: [Int] { line.isEmpty ? [] : [line.first![0], line.last![1]] }
  var moves: [Move] {
    if done { return [] }
    if line.isEmpty {
      let rank = highest(turn)
      return hands[turn].filter { ($0.a == $0.b ? 100 : 0) + $0.sum == rank }.map {
        Move(tile: $0, left: false)
      }
    }
    let e = ends
    return hands[turn].flatMap { tile -> [Move] in
      var m = [Move]()
      if tile.matches(e[0]) { m.append(Move(tile: tile, left: true)) }
      if e[1] != e[0] && tile.matches(e[1]) { m.append(Move(tile: tile, left: false)) }
      return m
    }
  }
  var canDraw: Bool { draw && !stock.isEmpty }
  func pips(_ side: Int) -> Int {
    hands.indices.filter { $0 % 2 == side }.flatMap { hands[$0] }.reduce(0) { $0 + $1.sum }
  }
  mutating func play(_ move: Move?, tip: String? = nil, record: Bool = true) {
    guard !done else { return }
    let who = turn
    var text = "Paso"
    if let m = move {
      guard moves.contains(m), let k = hands[who].firstIndex(of: m.tile) else { return }
      let t = hands[who].remove(at: k)
      if line.isEmpty {
        line = [[t.a, t.b]]
      } else if m.left {
        let v = ends[0]
        line.insert([t.other(v), v], at: 0)
      } else {
        let v = ends[1]
        line.append([v, t.other(v)])
      }
      text = m.label
      passed = 0
      if hands[who].isEmpty {
        done = true
        winner = who % 2
      }
    } else {
      guard moves.isEmpty else { return }
      if canDraw {
        hands[who].append(stock.removeLast())
        missing[who] = []
        if record { log.append(Step(seat: who, text: "Roba", tip: nil)) }
        return
      }
      missing[who].formUnion(ends)
      passed += 1
      if passed == count {
        done = true
        let a = pips(0)
        let b = pips(1)
        winner = a == b ? nil : (a < b ? 0 : 1)
      }
    }
    if record { log.append(Step(seat: who, text: text, tip: tip)) }
    if let winner { award = pips(1 - winner) }
    turn = (turn + 1) % count
  }
  // Sample unseen tiles from public information and this player's own hand only.
  func sample() -> Table? {
    let visible = Set(hands[turn] + line.map { Tile($0[0], $0[1]) })
    var pool = Tile.all.filter { !visible.contains($0) }.shuffled()
    var world = self
    let seats = hands.indices.filter { $0 != turn }.sorted { missing[$0].count > missing[$1].count }
    for seat in seats {
      world.hands[seat] = []
      for _ in 0..<hands[seat].count {
        guard
          let i = pool.firstIndex(where: {
            !missing[seat].contains($0.a) && !missing[seat].contains($0.b)
          })
        else { return nil }
        world.hands[seat].append(pool.remove(at: i))
      }
    }
    world.stock = pool
    return world
  }
  func rank(_ m: Move, _ level: Int) -> Int {
    let t = m.tile
    if level <= 1 { return t.sum }
    let v = t.other(ends[m.left ? 0 : 1])
    var score = t.sum + (t.a == t.b ? 5 : 0)
    score += hands[turn].filter { $0 != t && $0.matches(v) }.count * 3
    if missing[(turn + 1) % count].contains(v) { score += 8 }
    if count == 4 && missing[(turn + 2) % 4].contains(v) { score -= 6 }
    return score
  }
  func choose(_ level: Int) -> Move? {
    let choices = moves
    guard choices.count > 1 else { return choices.first }
    if level == 0 { return choices.randomElement() }
    var scores = choices.map { rank($0, level) }
    if level >= 3 {
      for _ in 0..<(level == 3 ? 12 : 48) {
        guard let world = sample() else { continue }
        for i in choices.indices {
          var w = world
          w.play(choices[i], record: false)
          while !w.done { w.play(w.moves.randomElement(), record: false) }
          if let winner = w.winner {
            scores[i] += (winner == turn % 2 ? 1 : -1) * (10 + w.award / 4)
          }
        }
      }
    }
    return choices[scores.indices.max { scores[$0] < scores[$1] }!]
  }
  func explain(_ m: Move) -> String {
    guard !line.isEmpty else { return "Salida con la ficha de mayor prioridad." }
    let v = m.tile.other(ends[m.left ? 0 : 1])
    if missing[(turn + 1) % count].contains(v) {
      return "El rival pasó con \(v) abierto. Déjale ese extremo."
    }
    let support = hands[turn].filter { $0 != m.tile && $0.matches(v) }.count
    if support > 0 { return "Conservas \(support) ficha(s) con \(v) para volver a jugar." }
    return "Descargas \(m.tile.sum) puntos y abres el \(v)."
  }
}
