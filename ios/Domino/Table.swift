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
  var label: String { self == .all ? "Todas las fichas" : "Solo perdedores" }
}
struct PublicHistory: Codable {
  var last: Int?
  var owners = [-1, -1]
  var opened = Array(repeating: Array(repeating: 0, count: 7), count: 4)
  var ends = [Int]()
  mutating func place(_ m: Move, by seat: Int) {
    last = seat
    if ends.isEmpty {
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
    let hidden = pool.reduce(0) { $0 + $1.sum }
    let a = nextSeat, b = (turn + 2) % count, c = (turn + 3) % count
    let pairs = count == 4
    let na = hands[a].count, nb = pairs ? hands[b].count : 0
    let nc = pairs ? hands[c].count : stock.count
    guard pool.count == na + nb + nc else { return nil }
    var states = [Allocation(): 1]
    for (i, tile) in pool.enumerated() {
      func allows(_ seat: Int) -> Bool {
        !missing[seat].contains(tile.a) && !missing[seat].contains(tile.b)
      }
      var next = [Allocation: Int]()
      for (key, weight) in states {
        if key.first < na && allows(a) {
          var k = key
          k.first += 1
          if !pairs { k.points += tile.sum }
          next[k, default: 0] += weight
        }
        if key.partner < nb && allows(b) {
          var k = key
          k.partner += 1
          k.points += tile.sum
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
      let margin = pairs ? hidden - 2 * key.points - ours : key.points - ours
      if margin > 0 { odds.wins += weight }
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
    if level <= 1 || line.isEmpty { return t.sum }
    let v = t.other(ends[m.left ? 0 : 1])
    var score = t.sum + (t.a == t.b ? 5 : 0)
    score += hands[turn].filter { $0 != t && $0.a != $0.b && $0.matches(v) }.count * 3
    if let control = cabeza(m) {
      score += ends.contains(control.end) ? 12 : 16
    }
    if vulnerableDouble(m) != nil { score -= 16 }
    if missing[nextSeat].contains(v) { score += 8 }
    if count == 4 && missing[(turn + 2) % 4].contains(v) { score -= 6 }
    return score
  }
  func choose(_ level: Int) -> Move? {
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
    var scores = choices.indices.map { i in
      blocks[i]?.score ?? rank(choices[i], level)
    }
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
    if hands[turn].count == 1 {
      return fitsBoth(m.tile, ends) ? "¡Capicúa! Sales por cualquiera de las dos puntas."
        : "Con esta ficha cierras la mano."
    }
    if let odds = blockOdds(m) {
      if odds.wins == odds.total { return "Tranca por el \(after(m)[0]). Ganas por puntos en todos los repartos posibles." }
      if odds.losses == odds.total { return "Si trancas, pierdes por puntos." }
      if odds.ties == odds.total { return "El tranque termina en empate." }
      return "Tranque: ganas en \(odds.wins) de \(odds.total) repartos compatibles."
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
