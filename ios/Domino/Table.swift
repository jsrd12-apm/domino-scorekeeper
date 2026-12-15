import CoreGraphics
import Foundation

enum DuelSize: Int, Codable {
  case seven = 7
  case fourteen = 14
}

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
  var move: Move?
  // Build 1 recorded placement direction only in the move label.
  var placedLeft: Bool? {
    if let move { return move.left }
    if text.hasSuffix("←") { return true }
    if text.hasSuffix("→") { return false }
    return nil
  }
}
struct Table: Codable {
  var hands: [[Tile]], stock: [Tile], draw: Bool, turn = 0, passed = 0
  var line = [[Int]](), missing = [Set<Int>]()
  var log = [Step]()
  var done = false, winner: Int?, award = 0
  var count: Int { hands.count }
  // Viewed from the player's seat, increasing indexes run counterclockwise.
  enum Seat: String {
    case bottom = "Tú"
    case right = "Jugador 2"
    case top = "Frente"
    case left = "Jugador 4"
    case opponent = "Rival"
  }
  var seats: [Seat] { count == 2 ? [.bottom, .opponent] : [.bottom, .right, .top, .left] }
  var names: [String] { seats.map(\.rawValue) }
  var nextSeat: Int { (turn + 1) % count }
  init(_ n: Int, _ rob: Bool, duelSize: DuelSize = .seven) {
    let deck = Tile.all.shuffled()
    let handSize = n == 2 ? duelSize.rawValue : 7
    hands = (0..<n).map { Array(deck.dropFirst($0 * handSize).prefix(handSize)) }
    stock = Array(deck.dropFirst(n * handSize))
    draw = n == 2 && rob && !stock.isEmpty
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
      if (turn == 0 || e[1] != e[0]) && tile.matches(e[1]) {
        m.append(Move(tile: tile, left: false))
      }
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
    if record { log.append(Step(seat: who, text: text, tip: tip, move: move)) }
    if let winner { award = pips(1 - winner) }
    turn = nextSeat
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
  // If the last outside connector closes this end, nobody can reopen the double.
  // Use only the chain and our own tiles, even when advising a bot.
  private func vulnerableDouble(_ m: Move) -> Int? {
    guard !line.isEmpty, m.tile.a != m.tile.b else { return nil }
    let v = m.tile.other(ends[m.left ? 0 : 1])
    guard ends[m.left ? 1 : 0] != v, hands[turn].contains(Tile(v, v)),
      !hands[turn].contains(where: { $0 != m.tile && $0.a != $0.b && $0.matches(v) })
    else { return nil }
    // Six non-doubles per number. Four played plus this move leaves one.
    let used = line.filter { $0[0] != $0[1] && $0.contains(v) }.count
    return used == 4 ? v : nil
  }
  // A double can leave an end unchanged. Only an unseen non-double can turn it.
  // Check both ends after the play, using no hidden hands or stock contents.
  private func protectedFinish(_ move: Move) -> (end: Int, tile: Tile)? {
    guard hands[turn].count == 2, !line.isEmpty,
      let last = hands[turn].first(where: { $0 != move.tile })
    else { return nil }
    var open = ends
    let index = move.left ? 0 : 1
    open[index] = move.tile.other(open[index])
    let seen = Set(hands[turn] + line.map { Tile($0[0], $0[1]) })
    for end in open where last.matches(end) {
      if !Tile.all.contains(where: { $0.a != $0.b && $0.matches(end) && !seen.contains($0) }) {
        return (end, last)
      }
    }
    return nil
  }
  private var othersNeedTwoTurns: Bool {
    hands.indices.allSatisfy { $0 == turn || hands[$0].count >= 2 }
  }
  func rank(_ m: Move, _ level: Int) -> Int {
    let t = m.tile
    if level <= 1 || line.isEmpty { return t.sum }
    let v = t.other(ends[m.left ? 0 : 1])
    var score = t.sum + (t.a == t.b ? 5 : 0)
    score += hands[turn].filter { $0 != t && $0.a != $0.b && $0.matches(v) }.count * 3
    if vulnerableDouble(m) != nil { score -= 16 }
    if missing[nextSeat].contains(v) { score += 8 }
    if count == 4 && missing[(turn + 2) % 4].contains(v) { score -= 6 }
    return score
  }
  func choose(_ level: Int) -> Move? {
    let choices = moves
    guard choices.count > 1 else { return choices.first }
    if level == 0 { return choices.randomElement() }
    if level >= 2, hands[turn].count == 2, othersNeedTwoTurns,
      let finish = choices.first(where: { protectedFinish($0) != nil })
    {
      return finish
    }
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
    guard !line.isEmpty else {
      return m.tile.a == m.tile.b
        ? "Te toca abrir con el doble más alto." : "Sin dobles, abre con la ficha de más puntos."
    }
    if hands[turn].count == 1 { return "Con esta ficha cierras la mano." }
    let v = m.tile.other(ends[m.left ? 0 : 1])
    if let finish = protectedFinish(m) {
      let lead = "Nadie puede cerrar el \(finish.end)."
      if othersNeedTwoTurns {
        return lead + " En tu próximo turno sales con el \(finish.tile.label)."
      }
      return lead + " Si te vuelve el turno, sales con el \(finish.tile.label)."
    }
    if let risk = vulnerableDouble(m) {
      return "Si cierran el \(risk), el \(risk)·\(risk) queda muerto."
    }
    for alternative in moves {
      guard let risk = vulnerableDouble(alternative), !m.tile.matches(risk) else { continue }
      let seen = Set(line.map { Tile($0[0], $0[1]) } + hands[turn])
      if let closer = Tile.all.first(where: { $0.matches(risk) && !seen.contains($0) }) {
        return "Guarda el \(alternative.tile.label). Si abres el \(risk), el \(closer.label) puede matar tu \(risk)·\(risk)."
      }
    }
    if missing[nextSeat].contains(v) {
      return "El rival pasó con \(v) abierto. Déjale ese extremo."
    }
    let support = hands[turn].filter { $0 != m.tile && $0.a != $0.b && $0.matches(v) }.count
    if support > 0 {
      let rest = support == 1 ? "otra ficha" : "\(support) fichas"
      return "Abres el \(v) y conservas \(rest) con ese número."
    }
    if m.tile.a == m.tile.b { return "Sueltas un doble que solo encaja con el \(v)." }
    return "Descargas \(m.tile.sum) puntos y abres el \(v)."
  }
}

// One unit is one square of a domino. Build the two arms from the original
// lead so adding a tile at the front never reverses the rest of the chain.
struct ChainLayout {
  struct Piece {
    let index: Int, center: CGPoint, vertical: Bool, reversed: Bool
    var bounds: CGRect {
      CGRect(
        x: center.x - (vertical ? 0.5 : 1), y: center.y - (vertical ? 1 : 0.5),
        width: vertical ? 1 : 2, height: vertical ? 2 : 1)
    }
  }
  var pieces = [Piece]()
  var tips = [CGPoint]()
  var directions = [CGPoint]()
  var cornerDoubles = Set<Int>()
  var bounds = CGRect.null
  init(_ table: Table, radius: CGFloat = 5.5) {
    let line = table.line
    guard !line.isEmpty else { return }
    let first = min(line.count - 1, table.log.filter { $0.placedLeft == true }.count)
    let cross = line[first][0] == line[first][1]
    pieces.append(Piece(index: first, center: .zero, vertical: cross, reversed: false))
    for side in [-1, 1] {
      let sign = CGFloat(side)
      var dx = sign
      var x = dx * (cross ? 0.5 : 1)
      var y: CGFloat = 0
      var verticalRun = false
      var previousDouble = cross
      var i = first + side
      while line.indices.contains(i) {
        let double = line[i][0] == line[i][1]
        let width: CGFloat = double ? 1 : 2
        // An ordinary elbow is formed between two singles. A double at the
        // rail instead becomes the first tile of the outgoing branch.
        if !double && !previousDouble {
          if verticalRun {
            dx = -dx
            x += dx * 0.5
            y -= sign * 0.5
            verticalRun = false
          } else if x * dx + width > radius {
            x -= dx * 0.5
            y += sign * 0.5
            verticalRun = true
          }
        }
        let step = CGPoint(x: verticalRun ? 0 : dx * width, y: verticalRun ? sign * width : 0)
        pieces.append(
          Piece(
            index: i, center: CGPoint(x: x + step.x / 2, y: y + step.y / 2),
            vertical: verticalRun != double, reversed: !verticalRun && dx != sign))
        x += step.x
        y += step.y
        if double && !verticalRun && x * dx + 2 > radius {
          cornerDoubles.insert(i)
          x -= dx * 0.5
          y += sign
          verticalRun = true
        }
        previousDouble = double

        i += side
      }
      tips.append(CGPoint(x: x, y: y))
      directions.append(verticalRun ? CGPoint(x: 0, y: sign) : CGPoint(x: dx, y: 0))
    }
    for piece in pieces { bounds = bounds.union(piece.bounds) }
  }
}

struct Training: Codable {
  var seats = 4, draw = false, levels = [0, 1, 2, 1], tips = true
  // Absent in older practice saves. Keep the seven-tile draw preference
  // separate so it survives switching to a full deal or to partners.
  private var savedDuelSize: DuelSize?
  var duelSize: DuelSize {
    get { savedDuelSize ?? .seven }
    set { savedDuelSize = newValue }
  }
  var table: Table?, previous: Table?, past = [Table]()
  var totals = [0, 0]
  mutating func deal() {
    if let table, table.done {
      past.insert(table, at: 0)
      if let i = table.winner { totals[i] += table.award }
    }
    previous = nil
    table = Table(seats, draw, duelSize: duelSize)
  }
  mutating func leave() {
    if let table, table.done { past.insert(table, at: 0) }
    table = nil
    previous = nil
    totals = [0, 0]
  }
}
