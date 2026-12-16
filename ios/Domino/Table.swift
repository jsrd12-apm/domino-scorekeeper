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
struct Move: Codable, Hashable {
  var tile: Tile, left: Bool
  var label: String { tile.label + (left ? " ←" : " →") }
}
struct Step: Codable {
  var seat: Int, text: String, tip: String?
  var move: Move?
  var drawn: Tile?
  // Build 1 recorded placement direction only in the move label.
  var placedLeft: Bool? {
    if let move { return move.left }
    if text.hasSuffix("←") { return true }
    if text.hasSuffix("→") { return false }
    return nil
  }
}
enum PracticeScoring: String, Codable {
  case losing, all
  var label: String { self == .all ? "Contar todas las fichas" : "Contar solo las fichas de los perdedores" }
}
struct PublicHistory: Codable {
  var first: Tile?
  var drew = [0,0,0,0]
  var highPlayed = [0,0,0,0]
  var last: Int?
  var owners = [-1, -1]
  var opened = Array(repeating: Array(repeating: 0, count: 7), count: 4)
  var ends = [Int]()
  mutating func place(_ m: Move, by seat: Int) {
    last = seat
    if let first, m.tile.openRank > first.openRank { highPlayed[seat] += 1 }
    if ends.isEmpty {
      first = m.tile
      ends = [m.tile.a, m.tile.b]
      owners = [seat, seat]
      for x in Set(ends) { opened[seat][x] += 1 }
    } else {
      let i = m.left ? 0 : 1
      ends[i] = m.tile.other(ends[i])
      owners[i] = seat
      opened[seat][ends[i]] += 1
    }
  }
}

struct Table: Codable {
  var handID: UUID? = UUID()
  var revision: UUID? = UUID()
  var freeLead: Bool?
  var winningSeat: Int?
  var memory: PublicHistory?
  var history: PublicHistory {
    if let memory { return memory }
    var result = PublicHistory()
    for step in log {
      if let m = step.move { result.place(m, by: step.seat) }
      else if step.drawn != nil || step.text == "Roba" { result.drew[step.seat] += 1 }
    }
    if result.ends != ends { result.ends = ends }
    return result
  }
  var blocker: Int? {
    guard !line.isEmpty else { return nil }
    return history.last ?? (turn + count - 1 - passed + count) % count
  }
  var successor: Int? {
    if let winningSeat { return winningSeat }
    guard done, let winner else { return nil }
    if let out = hands.firstIndex(where: { $0.isEmpty }) { return out }
    guard let b = blocker else { return nil }
    return b % 2 == winner ? b : (b + 1) % count
  }
  var comparison: String {
    guard done, passed == count, winningSeat != nil, let b = blocker else { return "" }
    let n = (b + 1) % count
    return "Jugador \(b+1): \(remaining(b)) vs. Jugador \(n+1): \(remaining(n))" +
      (remaining(b) == remaining(n) ? " · Empate, gana quien trancó" : "")
  }
  func live(_ x: Int) -> (played: Int, mine: Int, outside: Int) {
    let played = line.filter { $0.contains(x) }.count
    let mine = hands[turn].filter { $0.matches(x) }.count
    return (played, mine, 7 - played - mine)
  }
  // Optional for saves from builds 1–4.
  var scoring: PracticeScoring?
  var rule: PracticeScoring { scoring ?? .losing }
  var capicua: Bool {
    guard done, let last = log.last, let m = last.move, hands[last.seat].isEmpty,
      line.count > 1, m.tile.a != m.tile.b else { return false }
    // Matching both distinct ends leaves two equal ends after going out.
    return ends[0] == ends[1]
  }
  var finishName: String {
    if capicua { return "Capicúa" }
    return passed == count ? "Tranque" : "Dominó"
  }
  func remaining(_ seat: Int) -> Int { hands[seat].reduce(0) { $0 + $1.sum } }
  var tally: String {
    let sides = count == 4 ? ["Nosotros", "Ellos"] : ["Tú", "Rival"]
    guard let winner else { return "Empate · 0 puntos" }
    let detail = comparison.isEmpty ? "" : comparison + " · "
    if rule == .all { return detail + "Todas las fichas · \(pips(0)) + \(pips(1)) = \(award)" }
    return detail + "\(sides[1 - winner]) · \(award) puntos"
  }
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
  init(_ n: Int, _ rob: Bool, duelSize: DuelSize = .seven, leader: Int? = nil) {
    let deck = Tile.all.shuffled()
    let handSize = n == 2 ? duelSize.rawValue : 7
    hands = (0..<n).map { Array(deck.dropFirst($0 * handSize).prefix(handSize)) }
    stock = Array(deck.dropFirst(n * handSize))
    draw = n == 2 && rob && !stock.isEmpty
    missing = Array(repeating: [], count: n)
    freeLead = leader != nil
    turn = leader ?? hands.indices.max { highest($0) < highest($1) } ?? 0
  }
  func highest(_ i: Int) -> Int { hands[i].map { ($0.a == $0.b ? 100 : 0) + $0.sum }.max() ?? -1 }
  var ends: [Int] { line.isEmpty ? [] : [line.first![0], line.last![1]] }
  var moves: [Move] {
    if done { return [] }
    if line.isEmpty {
      if freeLead == true { return hands[turn].map { Move(tile: $0, left: false) } }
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
      var h = history
      h.place(m, by: who)
      memory = h
      if record { revision = UUID() }
      let capicua = record && hands[who].count == 1 && fitsBoth(m.tile, ends)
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
      text = capicua ? "Capicúa · " + m.label : m.label
      passed = 0
      if hands[who].isEmpty {
        done = true
        winningSeat = who
        winner = who % 2
      }
    } else {
      guard moves.isEmpty else { return }
      if record { revision = UUID() }
      if canDraw {
        var h = history
        h.drew[who] += 1
        memory = h
        hands[who].append(stock.removeLast())
        missing[who] = []
        if record { log.append(Step(seat: who, text: "Roba", tip: nil, drawn: hands[who].last)) }
        return
      }
      missing[who].formUnion(ends)
      passed += 1
      if passed == count {
        done = true
        let b = history.last ?? who
        let n = (b + 1) % count
        let seat = remaining(b) <= remaining(n) ? b : n
        winningSeat = seat
        winner = seat % 2
      }
    }
    if record { log.append(Step(seat: who, text: text, tip: tip, move: move)) }
    if let winner { award = rule == .all ? pips(0) + pips(1) : pips(1 - winner) }
    turn = nextSeat
  }
  // Remove private contents before a job crosses the task boundary. Only the
  // capacities of the placeholder arrays are used until a deal is sampled.
  var observation: Table {
    var view = self
    view.memory = history
    view.log = []
    for i in hands.indices where i != turn {
      view.hands[i] = Array(repeating: Tile(0,0), count: hands[i].count)
    }
    view.stock = Array(repeating: Tile(0,0), count: stock.count)
    return view
  }
  func allows(_ t: Tile, at seat: Int) -> Bool {
    guard !missing[seat].contains(t.a), !missing[seat].contains(t.b) else { return false }
    guard count == 2, freeLead != true, history.drew[seat] <= history.highPlayed[seat],
      let first = history.first else { return true }
    return t.openRank <= first.openRank
  }
  func sample() -> Table? {
    var rng = SystemRandomNumberGenerator()
    return Deals(observation).sample(using: &rng)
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
  private func after(_ move: Move) -> [Int] {
    var open = ends
    let index = move.left ? 0 : 1
    open[index] = move.tile.other(open[index])
    return open
  }
  private func fitsBoth(_ tile: Tile, _ open: [Int]) -> Bool {
    open.count == 2 && open[0] != open[1] && Tile(open[0], open[1]) == tile
  }
  private func unseenTiles() -> [Tile] {
    let seen = Set(hands[turn] + line.map { Tile($0[0], $0[1]) })
    return Tile.all.filter { !seen.contains($0) }
  }
  // The last matching tile belongs to us. This includes making a new cabeza
  // by opening a number and retaining its seventh tile for a later turn.
  private func cabeza(_ move: Move) -> (end: Int, tile: Tile)? {
    guard hands[turn].count > 1, !line.isEmpty else { return nil }
    let outside = unseenTiles()
    for end in after(move) where !outside.contains(where: { $0.matches(end) }) {
      let own = hands[turn].filter { $0 != move.tile && $0.matches(end) }
      if own.count == 1 { return (end, own[0]) }
    }
    return nil
  }
  // A double can be played without changing an end.
  private func protectedFinish(_ move: Move) -> (end: Int, tile: Tile)? {
    guard hands[turn].count == 2, !line.isEmpty,
      let last = hands[turn].first(where: { $0 != move.tile })
    else { return nil }
    let outside = unseenTiles()
    for end in after(move) where last.matches(end) {
      if !outside.contains(where: { $0.a != $0.b && $0.matches(end) }) {
        return (end, last)
      }
    }
    return nil
  }
  // Only pursue a bonus on an already protected exit. Rank a locked pair
  // above a possible capicúa whose second end could still be changed.
  private func capicuaSetup(_ move: Move) -> Int {
    guard let finish = protectedFinish(move), fitsBoth(finish.tile, after(move)) else { return 0 }
    return unseenTiles().contains { tile in
      tile.a != tile.b && (tile.matches(finish.tile.a) || tile.matches(finish.tile.b))
    } ? 1 : 2
  }
  private struct Allocation: Hashable {
    var first = 0, partner = 0, points = 0
  }
  private struct BlockOdds {
    var wins = 0, losses = 0, ties = 0
    var total: Int { wins + losses + ties }
    var score: Int { 40 * (wins - losses) / total }
  }
  // Count compatible deals without inspecting hidden tiles. Only a public
  // lock qualifies: no tile outside the chain can play on either end.
  private func blockOdds(_ move: Move) -> BlockOdds? {
    guard hands[turn].count > 1, !line.isEmpty, !canDraw else { return nil }
    let open = after(move)
    guard open[0] == open[1] else { return nil }
    let end = open[0]
    guard line.filter({ $0.contains(end) }).count == 6 else { return nil }
    let pool = unseenTiles()
    let ours = hands[turn].reduce(0) { $0 + $1.sum } - move.tile.sum
    let a = nextSeat, b = (turn + 2) % count, c = (turn + 3) % count
    let pairs = count == 4
    let na = hands[a].count, nb = pairs ? hands[b].count : 0
    let nc = pairs ? hands[c].count : stock.count
    guard pool.count == na + nb + nc else { return nil }
    var states = [Allocation(): 1]
    for (i, tile) in pool.enumerated() {
      func allows(_ seat: Int) -> Bool {
        self.allows(tile, at: seat)
      }
      var next = [Allocation: Int]()
      for (key, weight) in states {
        if key.first < na && allows(a) {
          var k = key
          k.first += 1
          k.points += tile.sum
          next[k, default: 0] += weight
        }
        if key.partner < nb && allows(b) {
          var k = key
          k.partner += 1
          next[k, default: 0] += weight
        }
        if i - key.first - key.partner < nc && (!pairs || allows(c)) {
          next[key, default: 0] += weight
        }
      }
      states = next
    }
    var odds = BlockOdds()
    for (key, weight) in states {
      let margin = key.points - ours
      if margin >= 0 { odds.wins += weight }
      else if margin < 0 { odds.losses += weight }
      else { odds.ties += weight }
    }
    return odds.total > 0 ? odds : nil
  }
  private var othersNeedTwoTurns: Bool {
    hands.indices.allSatisfy { $0 == turn || hands[$0].count >= 2 }
  }
  func rank(_ m: Move, _ level: Int) -> Int {
    let t = m.tile
    if level <= 1 { return t.sum }
    let rack = hands[turn]
    if line.isEmpty {
      let a = live(t.a).mine, b = live(t.b).mine
      return 100 * max(a,b) + (t.a == t.b ? 90 : 10 * min(a,b)) + t.sum
    }
    let side = m.left ? 0 : 1
    let covered = ends[side], v = t.other(covered), other = ends[1-side]
    let h = history, previous = (turn + count - 1) % count
    let late = hands.indices.contains { $0 % 2 != turn % 2 && hands[$0].count <= 2 }
    let danger = ends.contains { live($0).played >= 5 && live($0).outside == 1 }
    let support = live(v).mine - 1, outside = live(v).outside
    var score = (danger ? 2*t.sum : late ? t.sum : t.sum/2) + (t.a == t.b ? 6 : 0)
    score += 3 * rack.filter { $0 != t && $0.a != $0.b && $0.matches(v) }.count
    score += 3 * max(-2, min(3, support - outside))
    if v == other && v != covered { score += support > 0 ? 2*(support-outside) : -3 }
    if t.a != t.b && rack.contains(Tile(v,v)) { score += 4 }
    if h.opened[turn][v] > 0 && support > 0 { score += 3 }
    if h.owners[side] >= 0 && h.owners[side] % 2 != turn % 2 && covered != v { score += 3 }
    if count == 4 {
      let partner = (turn + 2) % 4
      if h.owners[side] == partner && covered != other && covered != v { score -= 5 }
      if h.opened[partner][v] > 0 && !missing[partner].contains(v) { score += 5 }
      if missing[partner].contains(v) && missing[partner].contains(other) { score -= 6 }
      if missing[previous].contains(v) { score += 4 }
      if h.owners[side] == partner && live(covered).played >= 5 && outside > 1 { score -= 4 }
    }
    if let control = cabeza(m) {
      score += ends.contains(control.end) ? 12 : 16
    }
    if vulnerableDouble(m) != nil { score -= 16 }
    if missing[nextSeat].contains(v) { score += 8 }
    if count == 4 && missing[(turn + 2) % 4].contains(v) { score -= 6 }
    return score
  }
  func heuristic(_ level: Int) -> Move? {
    var choices = moves
    guard choices.count > 1 else { return choices.first }
    if level == 0 { return choices.randomElement() }
    var blocks = [BlockOdds?](repeating: nil, count: choices.count)
    if level >= 2, !line.isEmpty {
      if hands[turn].count == 2 && othersNeedTwoTurns {
        let exits = choices.filter { protectedFinish($0) != nil }
        if !exits.isEmpty {
          return exits.max { capicuaSetup($0) < capicuaSetup($1) }
        }
      }
      blocks = choices.map { blockOdds($0) }
      if let win = blocks.firstIndex(where: { $0 != nil && $0?.wins == $0?.total }) {
        return choices[win]
      }
      let viable = choices.indices.filter { i in
        guard let odds = blocks[i] else { return true }
        return odds.losses != odds.total
      }
      if !viable.isEmpty {
        choices = viable.map { choices[$0] }
        blocks = viable.map { blocks[$0] }
      }
    }
    let scores = choices.indices.map { i in
      blocks[i]?.score ?? rank(choices[i], level)
    }
    return choices[scores.indices.max { scores[$0] < scores[$1] }!]
  }
  func explain(_ m: Move) -> String {
    guard !line.isEmpty else {
      if freeLead == true {
        let length = max(live(m.tile.a).mine, live(m.tile.b).mine)
        let longest = (0...6).map { live($0).mine }.max()!
        return length == longest ? "Salida por tu número más largo (\(length) fichas)." : "Salida alternativa según el saldo estimado."
      }
      return m.tile.a == m.tile.b
        ? "Te toca abrir con el doble más alto." : "Sin dobles, abre con la ficha de más puntos."
    }
    if hands[turn].count == 1 {
      return fitsBoth(m.tile, ends) ? "¡Capicúa! Sales por cualquiera de las dos puntas."
        : "Con esta ficha cierras la mano."
    }
    if let odds = blockOdds(m) {
      let detail = "Tranque: te quedan \(remaining(turn)-m.tile.sum) contra \(names[nextSeat]). "
      if odds.wins == odds.total { return detail + "Ganas en todos los repartos (\(odds.total) de \(odds.total)), incluso en empate." }
      if odds.losses == odds.total { return detail + "Si trancas, pierdes (0 de \(odds.total))." }
      return detail + "Ganas en \(odds.wins) de \(odds.total) repartos compatibles."
    }
    let v = m.tile.other(ends[m.left ? 0 : 1])
    if let finish = protectedFinish(m) {
      if othersNeedTwoTurns {
        switch capicuaSetup(m) {
        case 2: return "Capicúa segura con el \(finish.tile.label). Nadie puede cambiar las puntas."
        case 1: return "Sales por el \(finish.end). Si no cambian la otra punta, haces capicúa."
        default: break
        }
      }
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
    if let control = cabeza(m) {
      let action = ends.contains(control.end) ? "Conservas" : "Te haces con"
      return "\(action) la cabeza del \(control.end). Solo queda tu \(control.tile.label)."
    }
    if missing[nextSeat].contains(v) {
      return "El rival pasó con \(v) abierto. Déjale ese extremo."
    }
    let side = m.left ? 0 : 1
    if count == 4 {
      let partner = (turn + 2) % 4
      if history.opened[partner][v] > 0 && !missing[partner].contains(v) {
        return "Repites el \(v) que abrió tu compañero."
      }
      if history.owners[1-side] == partner && history.owners[side] != partner {
        return "Dejas abierta la punta de tu compañero."
      }
    }
    if history.owners[side] >= 0 && history.owners[side] % 2 != turn % 2 && ends[side] != v {
      return "Tapas el \(ends[side]) del rival y abres el \(v)."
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
    self.init(line: table.line, leftCount: table.log.filter { $0.placedLeft == true }.count, radius: radius)
  }
  init(line: [[Int]], leftCount: Int, radius: CGFloat = 5.5) {
    guard !line.isEmpty else { return }
    let first = min(line.count - 1, leftCount)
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
  private var selectedRule: PracticeScoring?
  var rule: PracticeScoring {
    get { selectedRule ?? .losing }
    set {
      selectedRule = newValue
      if table?.done == false {
        table?.revision = UUID()
        table?.scoring = newValue
        previous?.scoring = newValue
      }
    }
  }
  mutating func deal() {
    if let table, table.done {
      past.insert(table, at: 0)
      if let i = table.winner { totals[i] += table.award }
    }
    previous = nil
    let leader = table.flatMap { $0.done && $0.count == seats ? $0.successor : nil }
    table = Table(seats, draw, duelSize: duelSize, leader: leader)
    table?.scoring = selectedRule
  }
  mutating func leave() {
    if let table, table.done { past.insert(table, at: 0) }
    table = nil
    previous = nil
    totals = [0, 0]
  }
}

extension Tile {
  var openRank: Int { (a == b ? 100 : 0) + sum }
}
struct DealSeed: RandomNumberGenerator {
  var x: UInt64
  mutating func next() -> UInt64 {
    x &+= 0x9e3779b97f4a7c15
    var z = x
    z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
    z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
    return z ^ (z >> 31)
  }
}

// Each path assigns each distinct unseen tile once. Five bits per bin
// encode remaining capacities, whose sum also determines the next tile.
struct Deals {
  private let view: Table
  private let bins: [Int]
  private let pool: [Tile]
  private let allowed: [[Int]]
  private var ceiling: Int?
  private var start = 0
  // In stock duels any tile above the forced opener must have been
  // drawn. Deduct already exposed such tiles from the draw allowance.
  private func child(_ key: Int, _ index: Int, _ bin: Int) -> Int? {
    var next = key - (1 << (5*bin))
    if let ceiling, bins[bin] >= 0, pool[index].openRank > ceiling {
      guard key >> 15 > 0 else { return nil }
      next -= 1 << 15
    }
    return next
  }
  private var ways = [0: 1]
  private(set) var total = 0
  init(_ view: Table) {
    self.view = view
    let seats = view.hands.indices.filter { $0 != view.turn } + (view.stock.isEmpty ? [] : [-1])
    bins = seats
    let seen = Set(view.hands[view.turn] + view.line.map { Tile($0[0], $0[1]) })
    let tiles = Tile.all.filter { !seen.contains($0) }
    pool = tiles
    allowed = tiles.map { tile in
      seats.indices.filter { seats[$0] == -1 || view.allows(tile, at: seats[$0]) }
    }
    let sizes = seats.map { $0 == -1 ? view.stock.count : view.hands[$0].count }
    guard sizes.reduce(0,+) == tiles.count else { return }
    for i in sizes.indices { start |= sizes[i] << (5 * i) }
    if view.count == 2, view.freeLead != true, let first = view.history.first {
      ceiling = first.openRank
      let seat = view.nextSeat
      start |= max(0, view.history.drew[seat] - view.history.highPlayed[seat]) << 15
    }
    total = completions(start, 0)
  }
  private mutating func completions(_ key: Int, _ index: Int) -> Int {
    if index == pool.count { ways[key] = 1; return 1 }
    if let n = ways[key] { return n }
    var n = 0
    let choices = allowed[index]
    for i in choices where (key >> (5*i)) & 31 > 0 {
      if let next = child(key, index, i) { n += completions(next, index + 1) }
    }
    ways[key] = n
    return n
  }
  func sample<R: RandomNumberGenerator>(using rng: inout R) -> Table? {
    guard total > 0 else { return nil }
    var rank = Int.random(in: 0..<total, using: &rng)
    var key = start, world = view
    for seat in bins where seat >= 0 { world.hands[seat] = [] }
    world.stock = []
    for (j, tile) in pool.enumerated() {
      for i in allowed[j] where (key >> (5*i)) & 31 > 0 {
        guard let child = child(key, j, i) else { continue }
        let weight = ways[child]!
        if rank < weight {
          key = child
          if bins[i] < 0 { world.stock.append(tile) }
          else { world.hands[bins[i]].append(tile) }
          break
        }
        rank -= weight
      }
    }
    world.stock.shuffle(using: &rng)
    for i in bins where i >= 0 { world.hands[i].shuffle(using: &rng) }
    return world
  }
}

struct Decision {
  let move: Move?
  var samples = 0
  var points = [Move: Double]()
  func advice(_ t: Table, alternative: Move? = nil) -> String {
    guard let move else { return "Paso" }
    var text = move.label + " · " + t.explain(move)
    if let mean = points[move] {
      text += String(format: " Saldo estimado %+.1f puntos (%d repartos).", mean, samples)
      if let other = alternative, other != move, let value = points[other] {
        text += String(format: " Tu jugada %+.1f. Diferencia %+.1f puntos.", value, mean - value)
      } else if let next = t.moves.filter({ $0 != move }).max(by: { (points[$0] ?? 0) < (points[$1] ?? 0) }),
        let value = points[next] {
        text += next.label + String(format: " estima %+.1f.", value)
      }
    }
    return text
  }
}

extension Table {
  func choose(_ level: Int) -> Move? {
    if level < 3 { return heuristic(level) }
    return observation.search(level, seed: 17).move
  }
  func search(_ level: Int, seed: UInt64, limit: Double? = nil,
              scores: [Int] = [0,0], target: Int? = nil) -> Decision {
    let deadline = limit.map { ProcessInfo.processInfo.systemUptime + $0 }
    func expired() -> Bool {
      Task.isCancelled || (deadline.map { ProcessInfo.processInfo.systemUptime >= $0 } ?? false)
    }
    let fallback = Decision(move: heuristic(min(2, level)))
    let options = moves
    guard level >= 3, options.count > 1, !expired() else { return fallback }
    let deals = Deals(self)
    var rng = DealSeed(x: seed)
    var sums = Array(repeating: 0, count: options.count)
    var utility = sums, completed = 0
    trials: for _ in 0..<(level == 3 ? 60 : 200) {
      guard !expired(), let deal = deals.sample(using: &rng) else { break }
      var batch = [Int](), values = [Int]()
      for m in options {
        var w = deal
        w.play(m, record: false)
        while !w.done {
          if expired() { break trials }
          w.play(w.heuristic(2), record: false)
        }
        guard let side = w.winner else { return fallback }
        let sign = side == turn % 2 ? 1 : -1
        batch.append(sign * w.award)
        let finishes = target.map { scores[side] + w.award >= $0 } ?? false
        values.append(sign * (finishes ? 1000 : w.award))
      }
      if expired() { break }
      for i in options.indices { sums[i] += batch[i]; utility[i] += values[i] }
      completed += 1
    }
    guard completed > 0 else { return fallback }
    var best = options.firstIndex(where: { $0 == fallback.move }) ?? 0
    let preferred = best
    for i in options.indices where utility[i] > utility[best] { best = i }
    if line.isEmpty && utility[best] - utility[preferred] <= completed { best = preferred }
    var result = Decision(move: options[best], samples: completed)
    for i in options.indices { result.points[options[i]] = Double(sums[i]) / Double(completed) }
    return result
  }
  func background(_ level: Int, scores: [Int] = [0,0], target: Int? = nil) async -> Decision {
    let view = observation
    let job = Task.detached(priority: .userInitiated) {
      view.search(level, seed: .random(in: .min ... .max), limit: 0.4, scores: scores, target: target)
    }
    return await withTaskCancellationHandler(operation: { await job.value }, onCancel: { job.cancel() })
  }
}

extension Table {
  // Rebuild only the actor's rack and earlier public events. A legacy draw
  // without the drawn tile cannot be reversed safely for that player.
  func before(_ index: Int) -> Table? {
    guard log.indices.contains(index), log[index].move != nil else { return nil }
    let actor = log[index].seat
    var rack = hands[actor], sizes = hands.map(\.count), stockSize = stock.count
    for step in log[index...].reversed() {
      if let move = step.move {
        sizes[step.seat] += 1
        if step.seat == actor { rack.append(move.tile) }
      } else if step.drawn != nil || step.text == "Roba" {
        sizes[step.seat] -= 1
        stockSize += 1
        if step.seat == actor {
          guard let tile = step.drawn, let i = rack.firstIndex(of: tile) else { return nil }
          rack.remove(at: i)
        }
      } else if step.placedLeft != nil { return nil }
    }
    var view = self
    view.turn = actor
    view.line = []
    view.hands = sizes.map { Array(repeating: Tile(0,0), count: $0) }
    view.hands[actor] = rack
    view.stock = Array(repeating: Tile(0,0), count: stockSize)
    view.done = false
    view.winner = nil
    view.winningSeat = nil
    view.award = 0
    view.passed = 0
    view.log = []
    view.missing = Array(repeating: [], count: count)
    var h = PublicHistory()
    for step in log.prefix(index) {
      let i = step.seat
      if let m = step.move {
        if h.ends.isEmpty { view.line = [[m.tile.a,m.tile.b]] }
        else if m.left { view.line.insert([m.tile.other(h.ends[0]),h.ends[0]], at: 0) }
        else { view.line.append([h.ends[1],m.tile.other(h.ends[1])]) }
        h.place(m, by: i)
        view.passed = 0
      } else if step.drawn != nil || step.text == "Roba" {
        h.drew[i] += 1
        view.missing[i] = []
      } else if step.placedLeft != nil { return nil }
      else { view.missing[i].formUnion(h.ends); view.passed += 1 }
    }
    view.memory = h
    return view
  }
}

extension Tile {
  func placement(_ player: String) -> String { "Última jugada: \(player) · \(a):\(b)" }
}
