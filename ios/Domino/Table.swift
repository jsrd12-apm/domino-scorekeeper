import CoreGraphics
import Foundation

enum DominoText {
  static let key = "domino.language"
  static var device: String {
    Locale.preferredLanguages.first?.lowercased().split(separator: "-").first == "es" ? "es" : "en"
  }
  static var language: String {
    #if os(iOS)
    switch UserDefaults.standard.string(forKey: key) {
    case "es": return "es"
    case "en": return "en"
    default: return device
    }
    #else
    // Standalone macOS rule fixtures run without an application bundle.
    return ProcessInfo.processInfo.environment["DOMINO_TEST_LANGUAGE"] == "en" ? "en" : "es"
    #endif
  }
  private static let messages: [String: [String: String]] = {
    #if os(iOS)
    let resource = Bundle.main.url(forResource: "Messages", withExtension: "json")
    #else
    let resource: URL? = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Messages.json")
    #endif
    guard let url = resource,
      let data = try? Data(contentsOf: url),
      let dictionary = try? JSONDecoder().decode([String: [String: String]].self, from: data)
      else { assertionFailure("Missing Messages.json"); return [:] }
    return dictionary
  }()
  static var locale: Locale { Locale(identifier: language == "es" ? "es_DO" : "en_US") }
  static func number(_ value: Int) -> String {
    value.formatted(.number.locale(locale))
  }
  static func balance(_ value: Double, exact: Bool) -> String {
    String(format: exact ? "%+.0f" : "%+.1f", locale: locale, value)
  }
  static func get(_ key: String, _ values: [String: String] = [:]) -> String {
    guard let text = messages[key]?[language] else { assertionFailure(key); return key }
    guard !values.isEmpty else { return text }
    // Never interpret placeholders inside a player's name.
    return text.split(separator: "{", omittingEmptySubsequences: false).enumerated().map { index, part in
      if index == 0 { return String(part) }
      guard let end = part.firstIndex(of: "}"), let value = values[String(part[..<end])]
      else { return "{" + String(part) }
      return value + String(part[part.index(after: end)...])
    }.joined()
  }
}


func tantos(_ value: Int) -> String {
  "\(value) " + (value == 1 ? "tanto" : "tantos")
}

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
extension Move {
  // Only identical exposed numbers make the two placements interchangeable.
  // With distinct numbers a tile fitting both still requires a choice.
  static func automaticEquivalentEnd(_ tile: Tile, legal: [Move], ends: [Int], lastLeft: Bool?) -> Move? {
    guard ends.count == 2, ends[0] == ends[1] else { return nil }
    let options = legal.filter { $0.tile == tile }
    guard options.contains(where: { $0.left }), options.contains(where: { !$0.left }) else { return nil }
    return options.first { $0.left == (lastLeft ?? false) }
  }
}
enum ReviewBadge: String, Codable { case matches, alternative }
struct Step: Codable {
  var seat: Int, text: String, tip: String?
  var badge: ReviewBadge?
  var tipLanguage: String?
  var move: Move?
  var forcedForCoach: Bool?
  var drawn: Tile?
  var runAward: Int?
  // The oldest save schema only recorded a Spanish draw marker.
  var wasDraw: Bool { drawn != nil || text == "Roba" }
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
  var label: String { DominoText.get(self == .all ? "settings.all" : "settings.losing") }
}
// Counts describe public opportunities, never the contents of a rack.
struct Reading: Codable, Equatable {
  // Tests/Fit, development seeds 810000..<811200. Joint buckets avoid multiplying
  // correlated observations. No policy identification or private inputs.
  static let lifts: [Double] = [
    0.992831, 1.008207, 1.000000, 1.000000, 1.000000, 1.000000,
    1.198946, 1.245414, 1.000000, 1.000000, 1.000000, 1.000000,
    1.298733, 1.394010, 1.000000, 1.000000, 1.000000, 1.000000,
    0.951799, 0.931959, 0.837727, 0.642785, 1.000000, 1.000000,
    1.117880, 1.026409, 0.972720, 0.687448, 1.000000, 1.000000,
    1.263858, 1.004762, 1.054714, 0.772083, 1.000000, 1.000000,
    0.915186, 0.823372, 0.808921, 0.614554, 0.705570, 0.367302,
    1.059857, 0.996365, 0.921214, 0.872004, 0.772459, 0.674278,
    1.228614, 0.903063, 0.996580, 0.846824, 0.728318, 0.932975,
    0.901180, 1.106550, 0.802226, 0.778712, 0.614173, 0.679509,
    0.998861, 1.000000, 0.828198, 1.094427, 0.626082, 0.912545,
    1.173410, 1.000000, 1.037936, 0.963985, 0.792788, 0.937950,
  ]
  func weight(_ j: Int) -> Double {
    let b = bucket(j)
    return b < 2 ? 1 : Self.lifts[b]
  }

  var opened = Array(repeating: 0, count: 7)
  var covered = Array(repeating: 0, count: 7)
  var skipped = Array(repeating: 0, count: 28)

  mutating func observe(_ m: Move, ends: [Int], voluntary: Bool) {
    if ends.isEmpty {
      if voluntary { for x in Set([m.tile.a,m.tile.b]) { opened[x] = 1 } }
      return
    }
    for (j,t) in Tile.all.enumerated() where t != m.tile && (t.matches(ends[0]) || t.matches(ends[1])) {
      skipped[j] = min(3, skipped[j]+1)
    }
    let old = ends[m.left ? 0 : 1], new = m.tile.other(old)
    if old != new {
      covered[old] = min(2, covered[old]+1)
      opened[new] = min(2, opened[new]+1)
    }
  }
  func bucket(_ j: Int) -> Int {
    let t = Tile.all[j], double = t.a == t.b
    func count(_ xs: [Int]) -> Int { min(2,xs[t.a] + (double ? 0 : xs[t.b])) }
    return ((skipped[j]*3 + count(opened))*3 + count(covered))*2 + (double ? 1 : 0)
  }
}

struct PublicHistory: Codable {
  var readings: [Reading]?
  var leader: Int?
  var surviving: [Bool]?
  mutating func draw(_ seat: Int) {
    drew[seat] += 1
    readings?[seat] = Reading()
  }
  mutating func observe(_ m: Move, by seat: Int, voluntary: Bool) {
    if readings == nil { readings = Array(repeating: Reading(), count: 4) }
    readings?[seat].observe(m, ends: ends, voluntary: voluntary)
    if ends.isEmpty {
      leader = seat
      surviving = [voluntary,voluntary]
    } else if m.tile.a != m.tile.b {
      surviving?[m.left ? 0 : 1] = false
    }
  }
  var first: Tile?
  var drew = [0,0,0,0]
  var highPlayed = [0,0,0,0]
  var last: Int?
  var lastLeft: Bool?
  var owners = [-1, -1]
  var opened = Array(repeating: Array(repeating: 0, count: 7), count: 4)
  var ends = [Int]()
  mutating func place(_ m: Move, by seat: Int) {
    last = seat
    lastLeft = m.left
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

// Presence is the saved scoring contract. Older point hands have no such field.
struct HandSeries: Codable, Equatable {
  enum Version: String, Codable { case hands = "hands-v1" }
  let version: Version
  let bestOf: Int
  var target: Int { bestOf / 2 + 1 }
  init(_ length: Int) {
    version = .hands
    bestOf = [3,5,7].contains(length) ? length : 3
  }
}

struct Table: Codable {
  // Absent in old matches. Never derive a hand count from point totals.
  var handsBefore: [Int]?
  var pointsBefore: [Int]?
  var matchTarget: Int?
  var handsWon: [Int]? {
    guard var counts = handsBefore else { return nil }
    if let winner { counts[winner] += 1 }
    return counts
  }
  func shoe(_ side: Int) -> Bool {
    guard let counts = handsWon else { return false }
    return counts[side] == 0 && counts[1-side] > 0
  }
  // Optional fields preserve the exact scores of older saved hands.
  var runPoints: Int?
  var runBonuses: [Int]?
  func runBonus(_ team: Int) -> Int { runBonuses?[team] ?? 0 }

  // Practice only. Probe a copy so a partial sequence never advances a turn.
  @discardableResult mutating func resolveCorrido() -> Bool {
    guard count == 4, !done, !draw, series == nil, passed == 0,
          let placement = log.last, placement.move != nil else { return false }
    var next = self
    for _ in 0..<3 {
      guard next.forcedPass else { return false }
      next.play(nil)
    }
    guard next.turn == placement.seat, !next.moves.isEmpty else { return false }
    let amount = max(0, runPoints ?? 25)
    var bonuses = runBonuses ?? [0,0]
    bonuses[placement.seat % 2] += amount
    next.runBonuses = bonuses
    next.log[next.log.count - 1].runAward = amount
    self = next
    return true
  }

  var matchScore: [Int] {
    if series != nil { return seriesScore }
    var points = pointsBefore ?? [0,0]
    for i in 0...1 { points[i] += runBonus(i) }
    if let winner { points[winner] += award }
    return points
  }
  var matchOver: Bool {
    if series != nil { return seriesOver }
    guard let winner, let matchTarget else { return false }
    return max(matchScore[winner], matchScore[1-winner]) >= matchTarget
  }
  var matchWinner: Int? {
    guard matchOver, let winner else { return nil }
    return matchScore[1-winner] > matchScore[winner] ? 1-winner : winner
  }
  var zapatera: Bool {
    guard let winner = matchWinner else { return false }
    return shoe(1-winner)
  }
  var series: HandSeries?
  var seriesBefore: [Int]?
  var seriesScore: [Int] {
    var wins = seriesBefore ?? [0,0]
    if let winner { wins[winner] += 1 }
    return wins
  }
  var seriesOver: Bool {
    guard let series, let winner else { return false }
    return seriesScore[winner] >= series.target
  }
  var handID: UUID? = UUID()
  var revision: UUID? = UUID()
  var freeLead: Bool?
  var winningSeat: Int?
  var memory: PublicHistory?
  var history: PublicHistory {
    if let memory { return memory }
    var result = PublicHistory()
    for step in log {
      if let m = step.move { result.observe(m, by: step.seat, voluntary: freeLead == true); result.place(m, by: step.seat) }
      else if step.wasDraw { result.draw(step.seat) }
    }
    if result.ends != ends { result.ends = ends }
    return result
  }
  var lostBlock: Bool {
    guard blocked, let blocker, let winner else { return false }
    return blocker % 2 != winner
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
  // Legacy saves used a full round of passes. New hands can finish on a placement.
  var blocked: Bool { done && (passed == count || !hands.contains { $0.isEmpty }) }

  private var locked: Bool {
    let e = ends
    if canDraw {
      // Do not infer stock contents. All seven tiles of each end must be on the line.
      return Set(e).allSatisfy { x in line.lazy.filter { $0.contains(x) }.count == 7 }
    }
    return !hands.contains { rack in rack.contains { $0.matches(e[0]) || $0.matches(e[1]) } }
  }
  private mutating func finishBlock(_ b: Int) {
    let n = (b+1) % count
    let seat = remaining(b) <= remaining(n) ? b : n
    done = true
    winningSeat = seat
    winner = seat % 2
  }
  var comparison: String {
    guard blocked, let b = blocker, let seat = successor else { return "" }
    let n = (b + 1) % count
    let x = remaining(b), y = remaining(n)
    let reason: String
    if x == y {
      reason = b == 0 ? "Empate en tantos; ganas tú porque trancaste." :
        "Empate en tantos; gana \(names[b]) porque trancó."
    } else {
      reason = seat == 0 ? "Ganas tú por tener menos tantos." : "Gana \(names[seat]) por tener menos tantos."
    }
    return "\(names[b]) (trancó): \(tantos(x)) · \(names[n]) (siguiente): \(tantos(y))\n" + reason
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
    // Reconstruct the chain just before the winning move, including legacy
    // saved hands: a double at either terminal disqualifies capicúa.
    let before = m.left ? Array(line.dropFirst()) : Array(line.dropLast())
    return fitsCapicua(m.tile, on: before)
  }
  var finishName: String {
    if capicua { return "Capicúa" }
    return blocked ? "Tranque" : "Dominó"
  }
  func remaining(_ seat: Int) -> Int { hands[seat].reduce(0) { $0 + $1.sum } }
  var tally: String { series == nil ? pointSummary : seriesSummary }
  // Optional so pre-Coach saves keep their original mode. Key 0 is the deal.
  var coachSeat: Int?
  var lessons: [Int:[CoachLine]]?
  var opener: Int?
  var orientation: TableOrientation { TableOrientation(opener: opener, viewer: 0, count: count) }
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
  init(_ n: Int, _ rob: Bool, duelSize: DuelSize = .seven, leader: Int? = nil,
       series: HandSeries? = nil, deck: [Tile] = Tile.all.shuffled()) {
    self.series = n == 2 && duelSize == .fourteen ? series : nil
    let handSize = n == 2 ? duelSize.rawValue : 7
    hands = (0..<n).map { Array(deck.dropFirst($0 * handSize).prefix(handSize)) }
    stock = Array(deck.dropFirst(n * handSize))
    draw = n == 2 && rob && !stock.isEmpty
    missing = Array(repeating: [], count: n)
    freeLead = self.series == nil && leader != nil
    turn = (self.series == nil ? leader : nil) ?? hands.indices.max { highest($0) < highest($1) } ?? 0
    opener = turn
  }
  func highest(_ i: Int) -> Int { hands[i].map { ($0.a == $0.b ? 100 : 0) + $0.sum }.max() ?? -1 }
  var ends: [Int] { line.isEmpty ? [] : [line.first![0], line.last![1]] }
  var moves: [Move] {
    if done { return [] }
    if line.isEmpty {
      if series != nil {
        let six = Tile(6,6)
        return hands[turn].contains(six) ? [Move(tile: six, left: false)] : []
      }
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
  var humanMoves: [Move] {
    let legal = moves
    guard !line.isEmpty, ends[0] == ends[1] else { return legal }
    return legal + legal.compactMap { m in
      let opposite = Move(tile: m.tile, left: !m.left)
      return legal.contains(opposite) ? nil : opposite
    }
  }
  var lastPlacementLeft: Bool? {
    log.reversed().compactMap(\.placedLeft).first ?? history.lastLeft
  }
  func automaticEnd(for tile: Tile) -> Move? {
    Move.automaticEquivalentEnd(tile, legal: humanMoves, ends: ends, lastLeft: line.count == 1 ? false : lastPlacementLeft)
  }
  var solePlacement: Move? {
    guard actionableHere else { return nil }
    let options = humanMoves
    return options.count == 1 ? options[0] : nil
  }
  // Preserve both historical placements for review and bot evaluation.
  // Practice has one human decision when the two ends match.
  func practiceChoice(_ tile: Tile, nearerLeft: Bool) -> Move? {
    let choices = humanMoves.filter { $0.tile == tile }
    if choices.count == 1 { return choices.first }
    guard !line.isEmpty, ends[0] == ends[1] else { return nil }
    return choices.first { $0.left == nearerLeft }
  }
  func forcedPracticeChoice(nearerLeft: Bool) -> Move? {
    guard actionableHere, let tile = humanMoves.first?.tile,
      humanMoves.allSatisfy({ $0.tile == tile }) else { return nil }
    return practiceChoice(tile, nearerLeft: nearerLeft)
  }
  var forcedPass: Bool { !done && !canDraw && moves.isEmpty }
  var actionableHere: Bool { !done && turn == 0 && !forcedPass }
  var canDraw: Bool { draw && !stock.isEmpty }
  func pips(_ side: Int) -> Int {
    hands.indices.filter { $0 % 2 == side }.flatMap { hands[$0] }.reduce(0) { $0 + $1.sum }
  }
  mutating func play(_ move: Move?, tip: String? = nil, badge: ReviewBadge? = nil, tipLanguage: String? = nil, record: Bool = true) {
    guard !done else { return }
    let who = turn
    let forced = record && coachSeat != nil && (who == 0 || who == coachSeat) && moves.count <= 1
    var text = "Paso"
    if let m = move {
      guard (moves.contains(m) || (record && humanMoves.contains(m))), let k = hands[who].firstIndex(of: m.tile) else { return }
      var h = history
      if record { h.observe(m, by: who, voluntary: freeLead == true) }
      h.place(m, by: who)
      memory = h
      if record { revision = UUID() }
      let capicua = record && hands[who].count == 1 && fitsCapicua(m.tile, on: line)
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
      } else if locked { finishBlock(who) }
    } else {
      guard moves.isEmpty else { return }
      if record { revision = UUID() }
      if canDraw {
        var h = history
        h.draw(who)
        memory = h
        hands[who].append(stock.removeLast())
        missing[who] = []
        if record { log.append(Step(seat: who, text: "Roba", tip: nil, drawn: hands[who].last)) }
        return
      }
      missing[who].formUnion(ends)
      passed += 1
      if passed == count { finishBlock(history.last ?? who) }
    }
    if record { log.append(Step(seat: who, text: text, tip: tip, badge: badge, tipLanguage: tipLanguage, move: move, forcedForCoach: forced ? true : nil)) }
    if let winner { award = series != nil ? 1 : (rule == .all ? pips(0) + pips(1) : pips(1 - winner)) }
    turn = nextSeat
  }
  // Remove private contents before a job crosses the task boundary. Only the
  // capacities of the placeholder arrays are used until a deal is sampled.
  var observation: Table {
    var view = self
    view.memory = history
    view.log = []
    view.lessons = nil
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
  private func fitsCapicua(_ tile: Tile, on chain: [[Int]]) -> Bool {
    guard chain.count > 1, let l = chain.first, let r = chain.last,
      l[0] != l[1], r[0] != r[1], l[0] != r[1] else { return false }
    return Tile(l[0], r[1]) == tile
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
    guard let finish = protectedFinish(move) else { return 0 }
    let open = after(move)
    let l = move.left ? [open[0], ends[0]] : line.first!
    let r = move.left ? line.last! : [ends[1], open[1]]
    guard fitsCapicua(finish.tile, on: [l, r]) else { return 0 }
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
  // Enable separately only after the paired validation gates pass.
  static let intermediateValidated = true
  static let readingValidated = false

  func heuristic(_ level: Int, accompanied: Bool = Table.intermediateValidated) -> Move? {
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
      let m = choices[i]
      let base = blocks[i]?.score ?? rank(m, level)
      guard accompanied, level == 1, count == 4, !line.isEmpty else { return base }
      let v = m.tile.other(ends[m.left ? 0 : 1])
      let support = hands[turn].filter { $0 != m.tile && $0.matches(v) }.count
      return base + (m.tile.a == m.tile.b ? 4 : 0) + 2 * support
    }
    return choices[scores.indices.max { scores[$0] < scores[$1] }!]
  }
  // Describe a number from public play only. A later opening isn't the lead.
  private func partnerObservation(_ x: Int, _ h: PublicHistory) -> String {
    if h.leader == (turn + 2) % 4, let first = h.first, first.matches(x) {
      return first.a == first.b ? DominoText.get("hint.partnerDouble", ["x": String(x)]) : DominoText.get("hint.partnerTile", ["first": String(first.label)])
    }
    return DominoText.get("hint.opened", ["x": String(x)])
  }

  func explain(_ m: Move) -> String {
    guard !line.isEmpty else {
      if freeLead == true {
        let x = live(m.tile.a).mine >= live(m.tile.b).mine ? m.tile.a : m.tile.b
        let length = live(x).mine
        if length > 1 && length == (0...6).map({ live($0).mine }).max() {
          return DominoText.get("hint.strong", ["length": String(length), "x": String(x)])
        }
        return DominoText.get("hint.free", ["tile": String(m.tile.label)])
      }
      return m.tile.a == m.tile.b
        ? DominoText.get("hint.highest", ["a": String(m.tile.a)])
        : DominoText.get("hint.heavy")
    }
    let side = m.left ? 0 : 1
    let v = m.tile.other(ends[side])
    // Each double counts once. Include the suggested tile only for the resulting ends.
    let played = Set(line.map { Tile($0[0], $0[1]) })
    let proposed = played.union([m.tile])
    func head(_ x: Int, in seen: Set<Tile>) -> Bool {
      seen.filter { $0.matches(x) }.count == 6
    }
    if hands[turn].count == 1 {
      let cap = fitsCapicua(m.tile, on: line)
      let win = cap ? DominoText.get("hint.cap") + " " : ""
      if let x = ends.first(where: { m.tile.matches($0) && head($0, in: played) }) {
        return win + DominoText.get("hint.headOut", ["tile": String(m.tile.label), "x": String(x)])
      }
      return cap ? DominoText.get("hint.capOut") : DominoText.get("hint.out", ["tile": String(m.tile.label)])
    }
    if let odds = blockOdds(m) {
      let left = remaining(turn) - m.tile.sum
      let detail = DominoText.get(left == 1 ? "hint.tranqueOne" : "hint.tranque", ["count": tantos(left), "name": playerLabel(nextSeat)]) + " "
      if odds.wins == odds.total { return detail + DominoText.get("hint.blockWin", ["total": String(odds.total)]) }
      if odds.losses == odds.total { return detail + DominoText.get("hint.blockLoss", ["total": String(odds.total)]) }
      return detail + DominoText.get("hint.blockSome", ["wins": String(odds.wins), "total": String(odds.total)])
    }
    if let finish = protectedFinish(m) {
      let x = finish.end
      let lead = head(x, in: proposed)
        ? DominoText.get("hint.protected", ["tile": String(finish.tile.label), "x": String(x)])
        : DominoText.get("hint.protectedDouble", ["x": String(x)])
      if othersNeedTwoTurns {
        switch capicuaSetup(m) {
        case 2:
          let doubleOut = after(m).contains { !proposed.contains(Tile($0, $0)) }
          return lead + (doubleOut ? " " + DominoText.get("hint.capIf") : " " + DominoText.get("hint.capSure"))
        case 1: return lead + " " + DominoText.get("hint.capStay")
        default: break
        }
      }
      let when = othersNeedTwoTurns ? DominoText.get("hint.next") : DominoText.get("hint.ifNext")
      return lead + " " + DominoText.get("hint.go", ["when": String(when)]) + (head(x, in: proposed) ? "." : " " + DominoText.get("hint.with", ["tile": String(finish.tile.label)]))
    }
    if let risk = vulnerableDouble(m) {
      return DominoText.get("hint.dead", ["risk": String(risk)])
    }
    for alternative in moves {
      guard let risk = vulnerableDouble(alternative), !m.tile.matches(risk) else { continue }
      let seen = Set(line.map { Tile($0[0], $0[1]) } + hands[turn])
      if let closer = Tile.all.first(where: { $0.matches(risk) && !seen.contains($0) }) {
        return DominoText.get("hint.save", ["tile": String(alternative.tile.label), "risk": String(risk), "closer": String(closer.label)])
      }
    }
    if let control = cabeza(m), head(control.end, in: proposed) {
      let x = control.end
      let action = ends.contains(x) && head(x, in: played) ? DominoText.get("hint.keep") : DominoText.get("hint.take")
      return DominoText.get("hint.head", ["tile": String(control.tile.label), "x": String(x), "action": String(action)])
    }
    let open = after(m)
    let h = history
    if missing[nextSeat].contains(v) {
      return DominoText.get("hint.passed", ["v": String(v)])
    }
    if count == 4 {
      let partner = (turn + 2) % 4
      if h.opened[partner][v] > 0 && !missing[partner].contains(v) && live(v).outside > 0 {
        let action = m.tile.a == m.tile.b ? DominoText.get("hint.leave", ["v": String(v)]) : DominoText.get("hint.repeat", ["v": String(v)])
        return partnerObservation(v, h) + " " + DominoText.get("hint.help", ["action": String(action)])
      }
      let kept = open[1-side]
      if h.owners[1-side] == partner && h.owners[side] != partner && !missing[partner].contains(kept) && live(kept).outside > 0 {
        return partnerObservation(kept, h) + " " + DominoText.get("hint.partnerOther", ["kept": String(kept)])
      }
    }
    if let x = open.first(where: { head($0, in: proposed) }) {
      return DominoText.get("hint.last", ["x": String(x)])
    }
    if h.owners[side] >= 0 && h.owners[side] % 2 != turn % 2 && ends[side] != v {
      return DominoText.get("hint.cover", ["side": String(ends[side]), "tile": String(m.tile.label)])
    }
    let support = hands[turn].filter { $0 != m.tile && $0.a != $0.b && $0.matches(v) }.count
    if support > 0 {
      return support == 1 ? DominoText.get("hint.backup", ["end": String(v)]) :
        DominoText.get("hint.backups", ["end": String(v), "count": String(support)])
    }
    if m.tile.a == m.tile.b { return DominoText.get("hint.double", ["tile": String(m.tile.label), "v": String(v)]) }
    return DominoText.get("hint.discard", ["sum": String(tantos(m.tile.sum)), "v": String(v)])
  }
}

// One unit is one square of a domino. Build the two arms from the original
// lead so adding a tile at the front never reverses the rest of the chain.
struct TableOrientation {
  let quarter: Int
  init(opener: Int?, viewer: Int, count: Int) {
    guard let opener, [2,4].contains(count), (0..<count).contains(opener) else { quarter = 0; return }
    quarter = (3 + ((viewer - opener + count) % count) * (4 / count)) % 4
  }
  func index(_ left: Bool) -> Int { (quarter + (left ? 2 : 0)) % 4 }
  func arrow(_ left: Bool) -> String { ["→","↓","←","↑"][index(left)] }
  func side(_ left: Bool) -> String {
    [DominoText.get("board.right"),DominoText.get("board.bottom"),DominoText.get("board.left"),DominoText.get("board.top")][index(left)]
  }
  func label(_ m: Move) -> String { m.tile.label + " " + arrow(m.left) }
  func rotate(_ p: CGPoint) -> CGPoint {
    var point = p
    for _ in 0..<quarter { point = CGPoint(x: -point.y, y: point.x) }
    return point
  }
}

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
  var bounds = CGRect.null
  init(_ table: Table, wide: CGFloat = 14.5, tall: CGFloat = 14.5) {
    let upright = !table.orientation.quarter.isMultiple(of: 2)
    self.init(line: table.line, leftCount: table.log.filter { $0.placedLeft == true }.count,
              length: upright ? tall : wide, depth: upright ? wide : tall)
    orient(table.orientation)
  }
  mutating func orient(_ map: TableOrientation) {
    guard map.quarter != 0 else { return }
    tips = tips.map(map.rotate)
    directions = directions.map(map.rotate)
    bounds = .null
    pieces = pieces.map { piece in
      var vertical = piece.vertical, reversed = piece.reversed
      for _ in 0..<map.quarter {
        if vertical { reversed.toggle() }
        vertical.toggle()
      }
      return Piece(index: piece.index, center: map.rotate(piece.center), vertical: vertical, reversed: reversed)
    }
    for p in pieces { bounds = bounds.union(p.bounds) }
  }

  private struct Branch {
    var pieces = [Piece](), tip = CGPoint.zero, direction = CGPoint.zero
    var bounds = CGRect.null, cost: CGFloat = 0
  }
  // Same rules and order as branch() and arms() in online/web/board.js.
  // Grow one arm away from the lead. A double lies crosswise to both of its
  // neighbours, so the line folds only between two singles, after at least two
  // tiles. `rail` limits the leading row and `back` every row after it.
  private static func branch(_ line: [[Int]], _ first: Int, _ side: Int, rail: CGFloat, back: CGFloat) -> Branch {
    func double(_ i: Int) -> Bool { line[i][0] == line[i][1] }
    let sign = CGFloat(side)
    var result = Branch()
    var dx = sign
    var x = dx * (double(first) ? 0.5 : 1)
    var y: CGFloat = 0
    var verticalRun = false
    var leg = 0
    var i = first + side
    while line.indices.contains(i) {
      let cross = double(i)
      let width: CGFloat = cross ? 1 : 2
      if leg >= 2 && !cross && !double(i - side) {
        if verticalRun {
          dx = -dx
          x += dx / 2
          y -= sign / 2
          verticalRun = false
          leg = 0
        } else {
          // Include every tile up to the next place where the line may fold.
          var end = x * dx + width
          var j = i + side
          while line.indices.contains(j) {
            if !double(j) && !double(j - side) { break }
            end += double(j) ? 1 : 2
            j += side
          }
          if end > (dx == sign ? rail : back) {
            x -= dx / 2
            y += sign / 2
            verticalRun = true
            leg = 0
          }
        }
      }
      let step = CGPoint(x: verticalRun ? 0 : dx * width, y: verticalRun ? sign * width : 0)
      let piece = Piece(
        index: i, center: CGPoint(x: x + step.x / 2, y: y + step.y / 2),
        vertical: verticalRun != cross, reversed: !verticalRun && dx != sign)
      result.pieces.append(piece)
      result.bounds = result.bounds.union(piece.bounds)
      x += step.x
      y += step.y
      leg += 1
      i += side
    }
    result.tip = CGPoint(x: x, y: y)
    result.direction = verticalRun ? CGPoint(x: 0, y: sign) : CGPoint(x: dx, y: 0)
    return result
  }

  // `length` and `depth` are the free table in tiles, along and across the
  // first row. The regular rail is used while the line fits. A long run
  // without a fold may move the rails, never the rules.
  init(line: [[Int]], leftCount: Int, length: CGFloat = 14.5, depth: CGFloat = 14.5) {
    guard !line.isEmpty else { return }
    let first = min(line.count - 1, leftCount)
    let lead = Piece(index: first, center: .zero, vertical: line[first][0] == line[first][1], reversed: false)
    let regular = max(4, floor(length - 0.5) / 2)
    func options(_ side: Int, _ steps: [CGFloat]) -> [Branch] {
      steps.flatMap { a in
        steps.map { b in
          var arm = Self.branch(line, first, side, rail: regular + a, back: regular + b)
          arm.bounds = arm.bounds.union(lead.bounds)
          arm.cost = abs(a) + abs(b)
          return arm
        }
      }
    }
    var best: (Branch, Branch)?
    var scale: CGFloat = 0, cost: CGFloat = 0
    func search(_ steps: [CGFloat]) {
      let right = options(1, steps)
      for l in options(-1, steps) {
        for r in right {
          let b = l.bounds.union(r.bounds)
          let fit = min(1, length / b.width, depth / b.height), total = l.cost + r.cost
          if best == nil || fit > scale || (fit == scale && total < cost) {
            best = (l, r); scale = fit; cost = total
          }
        }
      }
    }
    search([0])
    if scale < 1 { search([0, 1, 2, -1, -2, -3, -4]) }
    guard let best else { return }
    pieces = [lead] + best.0.pieces + best.1.pieces
    tips = [best.0.tip, best.1.tip]
    directions = [best.0.direction, best.1.direction]
    bounds = best.0.bounds.union(best.1.bounds)
  }
}

struct Training: Codable {
  var selectedSeries: HandSeries?
  var fullDuel: Bool { seats == 2 && duelSize == .fourteen }
  var bestOf: Int {
    get { selectedSeries?.bestOf ?? 3 }
    set { selectedSeries = HandSeries(newValue) }
  }
  // Policy IDs are persisted. Never translate an active game's old 0 or 2.
  static let selectablePolicies = [1, 3, 4]
  static func setupPolicy(_ id: Int) -> Int { id == 0 ? 1 : id == 2 ? 3 : id }
  var coachRequested: Bool?
  var coaching: Bool { coachRequested == true && (seats == 4 || fullDuel) }
  var seats = 4, draw = false, levels = [0, 1, 3, 1], tips = true
  // Keep the old draw field decodable. Active tables own their rules until the next deal.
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
  mutating func deal(deck: [Tile] = Tile.all.shuffled(), target: Int? = nil) {
    if table == nil {
      for i in levels.indices.dropFirst() { levels[i] = Self.setupPolicy(levels[i]) }
    }
    let continuing = fullDuel && table?.done == true && table?.series != nil && table?.seriesOver == false
    if let table, table.done {
      past.insert(table, at: 0)
      for i in 0...1 { totals[i] += table.runBonus(i) }
      if let i = table.winner { totals[i] += table.award }
    }
    previous = nil
    let fresh = table == nil || table?.matchOver == true
    let priorWins = fresh ? [0,0] : table?.handsWon
    let goal = fresh ? target : table?.matchTarget
    if fresh { totals = [0,0] }
    let leader = fresh ? nil : table.flatMap { $0.done && $0.count == seats ? $0.successor : nil }
    draw = seats == 2 && duelSize == .seven
    let series = fullDuel ? (continuing ? table?.series : HandSeries(bestOf)) : nil
    if !continuing && (fullDuel || table?.series != nil) { totals = [0,0] }
    let runRule = table?.runPoints
    table = Table(seats, draw, duelSize: duelSize, leader: leader, series: series, deck: deck)
    if seats == 4 { table?.runPoints = runRule }
    table?.handsBefore = priorWins
    table?.matchTarget = series == nil ? goal : nil
    table?.pointsBefore = totals
    if fullDuel { table?.seriesBefore = totals }
    table?.scoring = selectedRule
    if coaching {
      table?.coachSeat = seats == 4 ? 2 : 1
      let intro = table?.coachOpening() ?? []
      table?.lessons = [0: intro]
    }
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
  private let affinity: [[Double]]
  private var ways = [0: 1.0]
  private(set) var total = 0.0
  init(_ view: Table, weighted: Bool = false, expired: () -> Bool = { false }) {
    self.view = view.observation
    let seats = view.hands.indices.filter { $0 != view.turn } + (view.stock.isEmpty ? [] : [-1])
    bins = seats
    let seen = Set(view.hands[view.turn] + view.line.map { Tile($0[0], $0[1]) })
    let tiles = Tile.all.filter { !seen.contains($0) }
    pool = tiles
    if weighted, let readings = view.history.readings {
      affinity = tiles.map { tile in
        let j = Tile.all.firstIndex(of: tile)!
        return seats.map { s -> Double in
          guard s >= 0 else { return 1 }
          let w = readings[s].weight(j)
          return view.count == 2 ? sqrt(w) : w
        }
      }
    } else { affinity = [] }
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
    total = completions(start, 0, expired)
  }
  private mutating func completions(_ key: Int, _ index: Int, _ expired: () -> Bool) -> Double {
    if expired() { return .nan }
    if index == pool.count { ways[key] = 1; return 1 }
    if let n = ways[key] { return n }
    var n = 0.0
    let choices = allowed[index]
    for i in choices where (key >> (5*i)) & 31 > 0 {
      if let next = child(key, index, i) {
        let w = affinity.isEmpty ? 1 : affinity[index][i]
        n += w * completions(next, index + 1, expired)
      }
    }
    ways[key] = n
    return n
  }
  // Traverse only positive-mass completions. Count allocations, not their
  // weights, and discard the entire prefix when the sampling cap is exceeded.
  func enumerate(upTo cap: Int, expired: () -> Bool) -> [(Table,Double)]? {
    guard total.isFinite, total > 0 else { return nil }
    var world = view, out = [(Table,Double)]()
    for seat in bins where seat >= 0 { world.hands[seat] = [] }
    world.stock = []
    func walk(_ j: Int, _ key: Int, _ mass: Double) -> Bool {
      if expired() { return false }
      if j == pool.count {
        if out.count == cap { return false }
        out.append((world,mass))
        return true
      }
      for i in allowed[j] where (key >> (5*i)) & 31 > 0 {
        guard let next = child(key,j,i), (ways[next] ?? 0) > 0 else { continue }
        let seat = bins[i]
        if seat < 0 { world.stock.append(pool[j]) } else { world.hands[seat].append(pool[j]) }
        if !walk(j+1,next,mass * (affinity.isEmpty ? 1 : affinity[j][i])) { return false }
        if seat < 0 { world.stock.removeLast() } else { world.hands[seat].removeLast() }
      }
      return true
    }
    return walk(0,start,1) ? out : nil
  }
  func sample<R: RandomNumberGenerator>(using rng: inout R) -> Table? {
    guard total.isFinite, total > 0 else { return nil }
    var rank = affinity.isEmpty ? Double(Int.random(in: 0..<Int(total), using: &rng)) : 0
    var key = start, world = view
    for seat in bins where seat >= 0 { world.hands[seat] = [] }
    world.stock = []
    for (j, tile) in pool.enumerated() {
      if !affinity.isEmpty { rank = Double.random(in: 0..<ways[key]!, using: &rng) }
      var selected = false
      for i in allowed[j] where (key >> (5*i)) & 31 > 0 {
        guard let child = child(key, j, i) else { continue }
        let weight = ways[child]! * (affinity.isEmpty ? 1 : affinity[j][i])
        if rank < weight {
          selected = true
          key = child
          if bins[i] < 0 { world.stock.append(tile) }
          else { world.hands[bins[i]].append(tile) }
          break
        }
        rank -= weight
      }
      guard selected else { return nil }
    }
    world.stock.shuffle(using: &rng)
    for i in bins where i >= 0 { world.hands[i].shuffle(using: &rng) }
    return world
  }
}

// A memo belongs to one allocation with no draws. The remaining mask therefore
// determines every rack. Practice awards only the live Table.play hand points.
struct EndBudget {
  var left: Int
  let until: Double
  mutating func take() -> Bool {
    left -= 1
    return left >= 0 && (left & 63 != 0 ||
      (!Task.isCancelled && ProcessInfo.processInfo.systemUptime < until))
  }
}
extension Table {
  static let duelLimit = 14
  func solveDeal(_ options: [Move], budget: inout EndBudget,
                 scores: [Int], target: Int?) -> [Int]? {
    guard !canDraw, !line.isEmpty else { return nil }
    var memo = [Int:Int]()
    let side = turn % 2
    func bit(_ t: Tile) -> Int { 1 << (t.b * (t.b + 1) / 2 + t.a) }
    let start = hands.joined().reduce(0) { $0 | bit($1) }
    func visit(_ t: Table, _ mask: Int, _ budget: inout EndBudget) -> Int? {
      guard budget.take() else { return nil }
      if let winner = t.winner {
        if t.series != nil { return winner == side ? 1 : -1 }
        let match = target.map { scores[winner] + t.award >= $0 } ?? false
        return (winner == side ? 1 : -1) * (t.award + (match ? 10000 : 0))
      }
      let key = (mask << 12) | (t.turn << 10) | (t.passed << 7)
        | (t.line.first![0] << 3) | t.line.last![1]
      if let value = memo[key] { return value }
      let moves = t.moves
      if moves.isEmpty {
        var next = t
        next.play(nil, record: false)
        return visit(next, mask, &budget)
      }
      let maximize = t.turn % 2 == side
      var best = maximize ? Int.min : Int.max
      for m in moves {
        var next = t
        next.play(m, record: false)
        guard let value = visit(next, mask ^ bit(m.tile), &budget) else { return nil }
        best = maximize ? max(best, value) : min(best, value)
      }
      memo[key] = best
      return best
    }
    var values = [Int]()
    for m in options {
      var next = self
      next.play(m, record: false)
      guard let value = visit(next, start ^ bit(m.tile), &budget) else { return nil }
      values.append(value)
    }
    return values
  }
  // Use the online duel's existing mobility heuristic only to break exact
  // ties. Different platforms must agree even when their rollout policies differ.
  private func duelRank(_ m: Move, _ opponent: [Tile]) -> Int {
    let own = hands[turn].filter { $0 != m.tile }
    if own.isEmpty { return 1000 + m.tile.sum }
    let e = after(m)
    func playable(_ rack: [Tile]) -> Int {
      rack.filter { $0.matches(e[0]) || $0.matches(e[1]) }.count
    }
    let mine = playable(own), theirs = playable(opponent)
    if mine == 0 && theirs == 0 {
      let wins = own.reduce(0) { $0 + $1.sum } <= opponent.reduce(0) { $0 + $1.sum }
      return (wins ? 500 : -500) + m.tile.sum
    }
    return m.tile.sum + 3 * mine - 4 * theirs + (theirs == 0 ? 30 : 0)
  }
  // Search collapses equivalent ends for bots. Map only the winning tile
  // back to the physical side used by online moves, including after passes.
  private func duelPlacement(_ m: Move) -> Move {
    guard ends.count == 2, ends[0] == ends[1] else { return m }
    return Move(tile: m.tile, left: line.count > 1 && (lastPlacementLeft ?? false))
  }
  var inDuelRange: Bool {
    count == 2 && !draw && stock.isEmpty && !line.isEmpty &&
      hands[0].count + hands[1].count <= Self.duelLimit
  }
  func acceptsBotMove(_ m: Move) -> Bool {
    let legal = moves
    return legal.contains(m) || (inDuelRange && legal.contains { duelPlacement($0) == m })
  }
  func exactDuel(_ options: [Move], scores: [Int], target: Int?,
                 budget: inout EndBudget) -> Decision? {
    guard inDuelRange else { return nil }
    let seen = Set(hands[turn] + line.map { Tile($0[0], $0[1]) })
    let other = Tile.all.filter { !seen.contains($0) }
    guard seen.count == hands[turn].count + line.count, other.count == hands[nextSeat].count,
      other.allSatisfy({ allows($0, at: nextSeat) }) else { return nil }
    var world = observation
    world.hands[nextSeat] = other
    guard let values = world.solveDeal(options, budget: &budget, scores: scores, target: target) else { return nil }
    var best = 0
    for i in options.indices where values[i] > values[best] ||
        (values[i] == values[best] && duelRank(options[i], other) > duelRank(options[best], other)) {
      best = i
    }
    var result = Decision(move: duelPlacement(options[best]), exact: true)
    for i in options.indices {
      let points = Double(values[i] % 10000)
      result.points[options[i]] = points
      result.points[duelPlacement(options[i])] = points
    }
    return result
  }
}

struct Decision {
  static var estimateExplanation: String { DominoText.get("review.definition") }
  let move: Move?
  var exact = false
  var samples = 0
  var points = [Move: Double]()
  var reason: String?
  var inferior = Set<Move>()
  func forHumanPlacement(_ t: Table) -> Decision {
    guard let move, let preferred = t.automaticEnd(for: move.tile) else { return self }
    // Remove redundant opposite-side alternatives from human advice only.
    let distinct = points.filter { candidate, _ in
      (t.automaticEnd(for: candidate.tile) ?? candidate) == candidate
    }
    return Decision(move: preferred, exact: exact, samples: samples, points: distinct, reason: preferred == move ? reason : nil, inferior: inferior)
  }
  func advice(_ t: Table, alternative: Move? = nil) -> String {
    guard let move else { return DominoText.get("practice.pase") }
    if t.series != nil { return t.orientation.label(move) }
    if exact, let value = points[move] {
      var text = t.orientation.label(move) + " · " + DominoText.get("hint.exact", ["value": DominoText.balance(value, exact: true)])
      if let other = alternative, other != move, let score = points[other] {
        text += " " + DominoText.get("hint.actual", ["value": DominoText.balance(score, exact: true)])
        text += " " + DominoText.get("hint.exactGap", ["value": DominoText.balance(value - score, exact: true)])
      }
      return text
    }
    var explanation = t.explain(move)
    if let reason {
      // Keep the decision's reason intact when both passages cite the same play.
      if let stop = explanation.firstIndex(of: "."),
         reason.hasPrefix(explanation[...stop]) {
        explanation = reason
      } else {
        explanation += " " + reason
      }
    }
    var text = t.orientation.label(move) + " · " + explanation
    if let mean = points[move] {
      text += " " + DominoText.get("hint.mean", ["value": DominoText.balance(mean, exact: false)])
      if let other = alternative, other != move, let value = points[other] {
        text += " " + DominoText.get("hint.actual", ["value": DominoText.balance(value, exact: false)])
        text += " " + DominoText.get("hint.gap", ["value": DominoText.balance(mean - value, exact: false)])
      } else if let next = t.moves.filter({ $0 != move && points[$0] != nil }).max(by: { (points[$0] ?? 0) < (points[$1] ?? 0) }),
        let value = points[next] {
        text += " " + DominoText.get("hint.other", ["move": t.orientation.label(next), "value": DominoText.balance(value, exact: false)])
      }
    } else {
      text += " " + DominoText.get("hint.strategy")
    }
    return text
  }
}

extension Table {
  func reviewStepText(_ i: Int) -> String {
    let step = log[i]
    if i == log.count - 1, done, !capicua, step.text.hasPrefix("Capicúa · ") {
      return String(step.text.dropFirst("Capicúa · ".count))
    }
    return step.text
  }
}

extension Table {
  func partnerSignal(_ move: Move) -> Int? {
    guard count == 4, !line.isEmpty else { return nil }
    let h = history, ally = (turn+2)%4
    guard let r = h.readings?[ally] else { return nil }
    let open = after(move)
    for x in open where !missing[ally].contains(x) && live(x).outside > 0 {
      let original = h.leader == ally && ends.indices.contains { ends[$0] == x && h.surviving?[$0] == true }
      let ahead = hands[ally].count < hands[turn].count
      if (original && line.count <= 8) || (ahead && r.opened[x] > 0) || r.opened[x] >= 2 {
        return x
      }
    }
    return nil
  }
  func choose(_ level: Int) -> Move? {
    if level < 3 { return heuristic(level) }
    return observation.search(level, seed: 17).move
  }
  // Research-only until independently confirmed. All candidates see exactly
  // the same allocations. Never publish a partially searched expectation.
  private func compareDeals(_ deals: Deals, _ options: [Move], _ preferred: Move?,
                            _ signals: [Int?], seed: UInt64, cap: Int, scores: [Int],
                            target: Int?, budget: inout EndBudget) -> Decision? {
    let until = budget.until
    let all = deals.enumerate(upTo: cap) {
      Task.isCancelled || ProcessInfo.processInfo.systemUptime >= until
    }
    var rng = DealSeed(x: seed), total = 0.0
    var utility = Array(repeating: 0.0, count: options.count), margin = utility
    var rows = [[Int]]()
    for i in 0..<(all?.count ?? cap) {
      guard ProcessInfo.processInfo.systemUptime < until, !Task.isCancelled else { return nil }
      let world: Table, weight: Double
      if let all { (world,weight) = all[i] }
      else {
        guard let sample = deals.sample(using: &rng) else { return nil }
        world = sample
        weight = 1
      }
      guard let values = world.solveDeal(options, budget: &budget, scores: scores, target: target) else { return nil }
      for k in options.indices {
        utility[k] += Double(values[k]) * weight
        margin[k] += Double(values[k] % 10000) * weight
      }
      if all == nil && !signals.isEmpty { rows.append(values) }
      total += weight
    }
    guard total.isFinite, total > 0 else { return nil }
    var best = options.firstIndex { $0 == preferred } ?? 0
    for i in options.indices where utility[i] > utility[best] { best = i }
    if !signals.isEmpty, signals[best] == nil,
       let safe = options.indices.filter({ signals[$0] != nil }).max(by: { utility[$0] < utility[$1] }) {
      let mean = (utility[best] - utility[safe]) / total
      // Full enumeration has no sampling error. Sampled deals use the same
      // paired standard error and ahead-of-partner protection as rollouts.
      let ss = rows.reduce(0.0) { sum, row in
        let d = Double(row[best] - row[safe]) - mean
        return sum + d*d
      }
      let se = rows.count > 1 ? sqrt(ss / Double(rows.count*(rows.count-1))) : 0
      let ahead = hands[(turn+2)%4].count < hands[turn].count
      if mean <= (ahead ? 3.0 : 2.0) + 1.96*se &&
        blockOdds(options[best]) == nil && blockOdds(options[safe]) == nil { best = safe }
    }
    var result = Decision(move: options[best], samples: all == nil ? cap : 0)
    result.reason = all == nil
      ? DominoText.get("hint.sampled")
      : DominoText.get("hint.enumerated")
    for i in options.indices { result.points[options[i]] = margin[i] / total }
    return result
  }
  func search(_ level: Int, seed: UInt64, limit: Double? = nil,
              scores: [Int] = [0,0], target: Int? = nil,
              reading: Bool = Table.readingValidated, hiddenLimit: Int = 0) -> Decision {
    let deadline = limit.map { ProcessInfo.processInfo.systemUptime + $0 }
    func expired() -> Bool {
      Task.isCancelled || (deadline.map { ProcessInfo.processInfo.systemUptime >= $0 } ?? false)
    }
    let fallback = Decision(move: heuristic(min(2, level)))
    let options = moves
    if level >= 3, options.count == 1, inDuelRange {
      return Decision(move: duelPlacement(options[0]))
    }
    guard level >= 3, options.count > 1, !expired() else { return fallback }
    let now = ProcessInfo.processInfo.systemUptime
    var budget = EndBudget(left: 60000, until: min(now + 0.12, deadline ?? .infinity))
    if let exact = exactDuel(options, scores: scores, target: target, budget: &budget) {
      return exact
    }
    var deals = Deals(self, weighted: reading, expired: expired)
    if reading && !expired() && (!deals.total.isFinite || deals.total <= 0) {
      deals = Deals(self, expired: expired)
    }
    var rng = DealSeed(x: seed)
    var sums = Array(repeating: 0, count: options.count)
    var utility = sums, completed = 0
    let signals = reading && count == 4 && !line.isEmpty && hands[turn].count > 1
      ? options.map { partnerSignal($0) } : []
    if hiddenLimit > 0 && !line.isEmpty && !canDraw && (count == 4 || draw || !stock.isEmpty) &&
       hands.allSatisfy({ $0.count <= hiddenLimit }),
       let pick = compareDeals(deals, options, fallback.move, signals, seed: seed, cap: level == 3 ? 60 : 200,
                               scores: scores, target: target, budget: &budget) { return pick }
    let reviewing = coachSeat != nil && turn == 0 && count == 4
    let contested = signals.contains(nil) && signals.contains { $0 != nil }
    var paired = [[Int]]()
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
      if contested || reviewing { paired.append(values) }
      completed += 1
    }
    guard completed > 0 else { return fallback }
    var best = options.firstIndex(where: { $0 == fallback.move }) ?? 0
    let preferred = best
    for i in options.indices where utility[i] > utility[best] { best = i }
    if line.isEmpty && utility[best] - utility[preferred] <= completed { best = preferred }
    var reason: String?
    if !signals.isEmpty {
      let ally = (turn+2)%4, h = history
      let ahead = hands[ally].count < hands[turn].count
      let safe = options.indices.filter { signals[$0] != nil }
      if let protect = safe.max(by: { utility[$0] < utility[$1] }), let x = signals[protect] {
        let gap = utility[best] - utility[protect]
        let mean = Double(gap)/Double(completed)
        let ss = paired.reduce(0.0) { sum, row in
          let delta = Double(row[best] - row[protect]) - mean
          return sum + delta*delta
        }
        let error = completed > 1 ? sqrt(ss/Double(completed*(completed-1))) : Double.infinity
        if signals[best] == nil && mean <= (ahead ? 3.0 : 2.0) + 1.96*error &&
          blockOdds(options[best]) == nil && blockOdds(options[protect]) == nil {
          best = protect
        }
        if let kept = signals[best] {
          reason = partnerObservation(kept, h) + " " + DominoText.get("hint.support", ["end": String(kept)])
        } else if gap > 0 {
          reason = DominoText.get("hint.override", ["end": String(x)])
        }
      }
    }
    var result = Decision(move: options[best], samples: completed, reason: reason)
    // Only the Coach reviewer needs the paired differences. Never alter the pick.
    if reviewing && completed > 1 {
      let margin = hands[2].count < hands[0].count ? 3.0 : 2.0
      for i in options.indices where i != best {
        let mean = Double(utility[best] - utility[i]) / Double(completed)
        let ss = paired.reduce(0.0) { sum, row in
          let d = Double(row[best] - row[i]) - mean
          return sum + d*d
        }
        if mean > margin + 1.96 * sqrt(ss / Double(completed * (completed - 1))) {
          result.inferior.insert(options[i])
        }
      }
    }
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
      } else if step.wasDraw {
        sizes[step.seat] -= 1
        stockSize += 1
        if step.seat == actor {
          guard let tile = step.drawn, let i = rack.firstIndex(of: tile) else { return nil }
          rack.remove(at: i)
        }
      } else if step.placedLeft != nil { return nil }
    }
    var view = self
    view.lessons = nil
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
        h.observe(m, by: i, voluntary: freeLead == true)
        h.place(m, by: i)
        view.passed = 0
      } else if step.wasDraw {
        h.draw(i)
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

#if READING_LAB
extension Deals {
  // Forward mass through the completion DAG gives exact marginal probabilities.
  // Outcomes are joined by the lab after this calculation.
  func marginal(_ seat: Int) -> [Tile:Double] {
    precondition(total.isFinite && total > 0)
    var mass = [start:1.0], result = [Tile:Double]()
    for (j,tile) in pool.enumerated() {
      var next = [Int:Double]()
      result[tile] = 0
      for (key,p) in mass {
        for i in allowed[j] where (key >> (5*i)) & 31 > 0 {
          guard let k = child(key,j,i), let suffix = ways[k], suffix > 0 else { continue }
          let w = affinity.isEmpty ? 1 : affinity[j][i]
          let q = p*w*suffix/ways[key]!
          next[k,default:0] += q
          if bins[i] == seat { result[tile,default:0] += q }
        }
      }
      mass = next
    }
    precondition(abs(mass.values.reduce(0,+)-1) < 1e-8)
    precondition(abs(result.values.reduce(0,+)-Double(view.hands[seat].count)) < 1e-8)
    return result
  }
}
#endif

extension Table.Seat {
  var displayName: String {
    switch self {
    case .bottom: DominoText.get("series.you")
    case .right: DominoText.get("practice.right")
    case .top: DominoText.get("practice.top")
    case .left: DominoText.get("practice.left")
    case .opponent: DominoText.get("series.rival")
    }
  }
}

extension Table {
  var seriesSummary: String {
    guard let series else { return pointSummary }
    let wins = seriesScore
    let score = DominoText.get("series.score", ["a":String(wins[0]),"b":String(wins[1])])
    let length = DominoText.get("series.length", ["length":String(series.bestOf)])
    var rows = [score + " · " + length]
    if blocked, let b = blocker {
      let names = [DominoText.get("series.you"), DominoText.get("series.rival")]
      rows.append("\(names[b]) (\(DominoText.get("series.blocker"))): \(tantos(remaining(b)))")
      rows.append("\(names[1-b]) (\(DominoText.get("series.following"))): \(tantos(remaining(1-b)))")
      if remaining(b) == remaining(1-b) { rows.append(DominoText.get("series.tie")) }
    }
    return rows.joined(separator:"\n")
  }
  var seriesResult: String {
    let key = seriesOver ? (winner == 0 ? "won" : "lost") : (winner == 0 ? "handWon" : "handLost")
    return DominoText.get("series."+key) + " · " + finishLabel
  }
}

extension Decision {
  func practiceAdvice(_ t: Table, alternative: Move? = nil) -> String {
    guard t.series != nil, let move else { return advice(t, alternative: alternative) }
    guard exact, let v = points[move] else {
      if t.moves.count == 1 { return t.orientation.label(move) + " · " + DominoText.get("series.single") }
      return samples > 0 ? t.orientation.label(move) + " · " + DominoText.get("series.estimated") : t.orientation.label(move)
    }
    let missed = alternative.flatMap { points[$0] }.map { $0 < 0 && v > 0 } ?? false
    let key = missed ? "missed" : v > 0 ? "wonLine" : "lostLine"
    return t.orientation.label(move) + " · " + DominoText.get("series."+key)
  }
}

// Presentation only. Read the recorded winner and award, including in old hands.
extension Table {
  var finishLabel: String {
    DominoText.get(capicua ? "points.cap" : blocked ? "points.blocked" : "points.out")
  }
  var awardLabel: String {
    DominoText.get(award == 1 ? "points.one" : "points.many", ["count": String(award)])
  }
  var pointSummary: String {
    guard let winner else { return DominoText.get("review.zero") }
    if blocked, let b = blocker, let seat = successor {
      let n = (b + 1) % count
      let x = remaining(b), y = remaining(n)
      let first = playerLabel(b) + " (" + DominoText.get("series.blocker") + "): " + tantos(x)
      let next = playerLabel(n) + " (" + DominoText.get("series.following") + "): " + tantos(y)
      let reason: String
      if x == y {
        reason = b == 0 ? DominoText.get("review.tied") :
          DominoText.get("points.tie", ["name": playerLabel(b)])
      } else {
        reason = seat == 0 ? DominoText.get("review.fewer") :
          DominoText.get("review.light", ["name": playerLabel(seat)])
      }
      let side = seats.indices.filter { $0 % 2 == winner }.map { playerLabel($0) }
        .joined(separator: " " + DominoText.get("common.and") + " ")
      return [first + " · " + next, reason, side + ": +" + awardLabel, rule.label].joined(separator: "\n")
    }
    let recipient = count == 4
      ? DominoText.get(winner == 0 ? "review.us" : "review.them", ["award": awardLabel])
      : DominoText.get(winner == 0 ? "review.you" : "review.opponent", ["award": awardLabel])
    guard rule == .all else { return recipient }
    let sum = tantos(pips(0)) + " + " + tantos(pips(1)) + " = " + awardLabel
    return [recipient, DominoText.get("points.every"), sum].joined(separator: " · ")
  }
  func stepLabel(_ index: Int) -> String {
    let step = log[index]
    if let move = step.move {
      return index == log.count - 1 && capicua ? DominoText.get("points.cap") + " · " + orientation.label(move) : orientation.label(move)
    }
    if step.wasDraw { return DominoText.get("practice.drew") }
    if let points = step.runAward {
      let recipient = playerLabel((step.seat + 1) % count)
      return DominoText.get("practice.pase") + " · " + DominoText.get("pass.run")
        + (points > 0 ? " · " + recipient + " +\(points)" : "")
    }
    // Old saves may carry only a text label. Do not infer a decision from it.
    if let left = step.placedLeft { return String(reviewStepText(index).dropLast()) + orientation.arrow(left) }
    return DominoText.get("practice.pase")
  }
  func reviewReport(_ reviews: [Int:String]) -> String? {
    guard done, log.indices.allSatisfy({ reviews[$0] != nil }) else { return nil }
    var heading: [String]
    if series != nil {
      heading = [DominoText.get("series.name"), seriesResult, seriesSummary]
    } else {
      heading = ["DominoRD · " + DominoText.get("review.analysis"),
                 DominoText.get(count == 4 ? "series.pairs" : "series.duel"), rule.label,
                 DominoText.get("review.result") + ": " + finishLabel]
      if let winner {
        let side = count == 4 ? DominoText.get(winner == 0 ? "practice.us" : "practice.them") :
          playerLabel(winner)
        heading.append(DominoText.get("score.winner") + ": " + side + " · " + awardLabel)
      }
      heading.append(pointSummary)
    }
    let players = seats.indices.map { playerLabel($0) }
    var lines = heading + ["", DominoText.get("review.racks")]
    for i in hands.indices {
      let rack = hands[i].map(\.label).joined(separator: ", ")
      lines.append(players[i] + ": " + (rack.isEmpty ? DominoText.get("series.noTiles") : rack) + (series == nil || blocked ? " · " + tantos(remaining(i)) : ""))
    }
    lines += ["", DominoText.get("review.moves")]
    for (i, step) in log.enumerated() {
      lines.append(String(i+1) + ". " + players[step.seat] + " · " + stepLabel(i))
      if let review = reviews[i], !review.isEmpty { lines.append(review) }
    }
    if series == nil { lines += ["", Decision.estimateExplanation] }
    return lines.joined(separator: "\n")
  }
}

// Persist facts and parameters, never localized sentences or another seat's rack.
struct CoachLine: Codable, Equatable {
  enum Kind: String, Codable, CaseIterable {
    case partner
    case rival
    case risk
    case hunt
    case save
    case close
    case kill
    case dead
    case count
    case block
    case blockOdds
    case noMove
    case repeatLead
    case keep
    case cover
    case force
    case protect
    case double
    case head
    case cap
    case out
    case only
    case pass
    case sim
    case read
    case solve
    case good
    case win
    case loss
    case better
    case even
    case passed
    case lead
    case available
    case lock
    case series
    case oneLeft
    case release
    case safe
    case standoff
    case tryOther
    case single
    case shut
  }
  let kind: Kind
  var x: Int, n: Int
  var move: String
  var player: Int
  init(_ kind: Kind, _ x: Int = 0, _ n: Int = 0, move: String = "", player: Int = 0) {
    self.kind = kind
    self.x = x
    self.n = n
    self.move = move
    self.player = player
  }
  var silent: Bool { [.only, .single, .sim, .read, .solve].contains(kind) }
  var error: Bool { kind == .loss || kind == .better }
  var text: String {
    let args = ["x": String(x), "n": String(n), "m": move,
                "p": [Table.Seat.bottom,.right,.top,.left][(0..<4).contains(player) ? player : 0].displayName]
    switch kind {
    case .partner: return DominoText.get("coach.partner", args)
    case .rival: return DominoText.get("coach.rival", args)
    case .risk: return DominoText.get("coach.risk", args)
    case .hunt: return DominoText.get("coach.hunt", args)
    case .save: return DominoText.get("coach.save", args)
    case .close: return DominoText.get("coach.close", args)
    case .kill: return DominoText.get("coach.kill", args)
    case .dead: return DominoText.get("coach.dead", args)
    case .count: return DominoText.get("coach.count", args)
    case .block: return DominoText.get("coach.block", args)
    case .blockOdds: return DominoText.get("coach.blockOdds", args)
    case .noMove: return DominoText.get("coach.noMove", args)
    case .repeatLead: return DominoText.get("coach.repeat", args)
    case .keep: return DominoText.get("coach.keep", args)
    case .cover: return DominoText.get("coach.cover", args)
    case .force: return DominoText.get("coach.force", args)
    case .protect: return DominoText.get("coach.protect", args)
    case .double: return DominoText.get("coach.double", args)
    case .head: return DominoText.get("coach.head", args)
    case .cap: return DominoText.get("coach.cap", args)
    case .out: return DominoText.get("coach.out", args)
    case .only, .single, .sim, .read: return ""
    case .pass: return DominoText.get("coach.pass", args)
    case .solve: return DominoText.get("coach.solve", args)
    case .good: return DominoText.get("coach.good", args)
    case .win: return DominoText.get("coach.win", args)
    case .loss: return DominoText.get("coach.loss", args)
    case .better: return DominoText.get("coach.better", args)
    case .even: return DominoText.get("coach.even", args)
    case .passed: return DominoText.get("coach.passed", args)
    case .lead: return DominoText.get("coach.lead", args)
    case .available: return DominoText.get("coach.available", args)
    case .lock: return DominoText.get("coach.lock", args)
    case .series: return DominoText.get("coach.series", args)
    case .oneLeft: return DominoText.get("coach.oneLeft", args)
    case .release: return DominoText.get("coach.release", args)
    case .safe: return DominoText.get("coach.safe", args)
    case .standoff: return DominoText.get("coach.standoff", args)
    case .tryOther: return DominoText.get("coach.try", args)
    case .shut: return DominoText.get("coach.shut", args)
    }
  }
}

extension Table {
  func playerLabel(_ i: Int) -> String {
    coachSeat == i ? DominoText.get("coach.name") : seats[i].displayName
  }

  // The only full-deal deduction used by the Coach. The other rack contributes
  // its public size only. A malformed or partial deck licenses no claim.
  var countedOpponent: [Tile]? {
    guard count == 2, series != nil, stock.isEmpty, !draw else { return nil }
    let other = unseenTiles()
    guard other.count == hands[nextSeat].count,
          line.count + hands[turn].count + other.count == 28 else { return nil }
    return other
  }

  func coachOpening() -> [CoachLine] {
    guard let coachSeat else { return [] }
    if count == 4 { return [CoachLine(.partner)] }
    var actor = self
    actor.turn = coachSeat
    let view = actor.observation
    guard let other = view.countedOpponent else { return [] }
    var result = [CoachLine]()
    for x in 0..<6 where view.live(x).played == 0 {
      let d = Tile(x,x)
      if other.contains(d) && view.live(x).outside == 4 { result.append(CoachLine(.risk,x)) }
      if view.hands[coachSeat].contains(d) && view.live(x).mine == 4 { result.append(CoachLine(.hunt,x)) }
    }
    if result.isEmpty { result.append(CoachLine(.rival)) }
    else { result.append(CoachLine(.count)) }
    return result
  }

  // Called on the deciding actor's observation, with the move actually selected.
  func coachPlay(_ decision: Decision) -> CoachLine? {
    guard turn == coachSeat, !done else { return nil }
    guard let m = decision.move else { return forcedPass ? CoachLine(.pass) : nil }
    guard acceptsBotMove(m) else { return nil }
    let rack = hands[turn]
    if rack.count == 1 { return CoachLine(.out) }
    if line.isEmpty { return nil }
    let side = m.left ? 0 : 1
    let old = ends[side], open = after(m), new = open[side]
    if let rival = countedOpponent {
      let remaining = rack.filter { $0 != m.tile }
      let fits: (Tile) -> Bool = { $0.matches(open[0]) || $0.matches(open[1]) }
      let stuck = !rival.contains(where: fits)
      if stuck && !remaining.contains(where: fits) {
        return CoachLine(.block, remaining.reduce(0) { $0 + $1.sum }, rival.reduce(0) { $0 + $1.sum })
      }
      if old != 6 && !open.contains(old) && rival.contains(Tile(old,old)) {
        let ways = rival.filter { $0.matches(old) }.count - 1
        if live(old).played == 5 { return CoachLine(.kill,old) }
        if ways == 1 { return CoachLine(.oneLeft,old) }
        if ways > 1 { return CoachLine(.close,old,ways) }
      }
      if stuck { return CoachLine(.noMove) }
      if m.tile.a == m.tile.b && old != 6 { return CoachLine(.release,old) }
      for x in 0..<6 where live(x).played == 0 && live(x).mine == 3 &&
        rival.contains(Tile(x,x)) && !m.tile.matches(x) && moves.contains(where: { $0.tile.matches(x) }) {
        return CoachLine(.save,x)
      }
      if old != new, let tile = rival.first(where: { $0.matches(old) }), !open.contains(old) {
        return CoachLine(.shut,old,move:tile.label)
      }
    }
    if let odds = blockOdds(m) { return CoachLine(.blockOdds,odds.wins,odds.total) }
    // A forced placement explains itself. Only its effect above is worth a word.
    if moves.count == 1 { return nil }
    if count == 4 {
      if capicuaSetup(m) > 0 { return CoachLine(.cap) }
      if protectedFinish(m) != nil { return CoachLine(.protect) }
      if cabeza(m) != nil { return CoachLine(.head) }
      if vulnerableDouble(m) == nil && moves.contains(where: { vulnerableDouble($0) != nil }) {
        return CoachLine(.double)
      }
      if missing[nextSeat].contains(new) { return CoachLine(.force,new) }
      if history.leader == 0, history.first?.matches(new) == true, new != old { return CoachLine(.repeatLead,new) }
      if let x = partnerSignal(m) { return CoachLine(.keep,x) }
      if history.owners[side] >= 0 && history.owners[side] % 2 == 1 && old != new { return CoachLine(.cover,old) }
    }
    return decision.exact && inDuelRange ? CoachLine(.solve) : nil
  }

  func coachReaction(_ actual: Move, _ decision: Decision?) -> CoachLine? {
    guard turn == 0, coachSeat != nil, moves.contains(actual) else { return nil }
    if solePlacement == actual { return nil }
    // The player chose a physical end. Compare equivalent placements using
    // the same representative as forHumanPlacement, without changing the play.
    guard let d = decision, let best = d.move else { return nil }
    let evaluated = automaticEnd(for: actual.tile) ?? actual
    if series != nil, inDuelRange, d.exact, let value = d.points[evaluated], let optimum = d.points[best] {
      if value > 0 { return CoachLine(.win) }
      if value < 0 && optimum > 0 { return CoachLine(.loss, move: orientation.label(best)) }
      return CoachLine(.even)
    }
    if count == 4 && evaluated != best && d.inferior.contains(evaluated) { return CoachLine(.better, move: orientation.label(best)) }
    return CoachLine(evaluated == best ? .good : .tryOther)
  }

  func coachPrompt() -> CoachLine? {
    guard coachSeat != nil, actionableHere, !line.isEmpty else { return nil }
    if count == 4, let step = log.last, step.move == nil, !step.wasDraw {
      return CoachLine(.passed,ends[0],ends[1],player:step.seat)
    }
    let view = observation
    if let m = moves.first(where: { view.blockOdds($0) != nil }) {
      return CoachLine(.lock,move:orientation.label(m))
    }
    if let m = moves.first(where: { view.cabeza($0) != nil }) {
      return CoachLine(.available,move:orientation.label(m))
    }
    if count == 4, history.leader == coachSeat, line.count <= 3, let first = history.first,
       let x = ends.first(where: { first.matches($0) }) { return CoachLine(.lead,x) }
    return nil
  }

  // The strip follows the newest play by the Coach or the player. A silent play
  // clears it, while the other players' turns leave the sentence readable.
  func stripLesson(talk: Int) -> (index: Int, lines: [CoachLine]) {
    let after = log.lastIndex { $0.seat == 0 || $0.seat == coachSeat }.map { $0 + 1 } ?? 0
    let shown = (lessons ?? [:]).keys.filter { $0 >= after }.sorted(by: >)
    for i in shown {
      let lines = visibleLessons(at: i).filter { talk == 0 || (talk == 1 && $0.error) }
      if !lines.isEmpty { return (i, lines) }
    }
    return (after, [])
  }

  func visibleLessons(at index: Int) -> [CoachLine] {
    (lessons?[index] ?? []).filter { !$0.silent }
  }

  // Speak one recorded reaction per placement. Prompts and text filtering
  // must not replace a pending analysis or cause an old reaction to repeat.
  func audibleLesson(talk: Int) -> (index: Int, message: String)? {
    guard talk != 2, let lesson = spokenLesson else { return nil }
    if lesson.index == 0 { return talk == 0 ? lesson : nil }
    let step = log[lesson.index - 1]
    guard step.move != nil, step.forcedForCoach != true,
          let note = lessons?[lesson.index]?.first,
          !note.silent, ![.pass, .out].contains(note.kind),
          talk == 0 || note.error else { return nil }
    return lesson
  }

  var spokenLesson: (index: Int, message: String)? {
    guard let coachSeat, let lessons else { return nil }
    if log.isEmpty { return visibleLessons(at: 0).first.map { (0, $0.text) } }
    guard let i = log.lastIndex(where: { $0.seat == coachSeat || $0.seat == 0 }) else { return nil }
    let step = log[i]
    guard let notes = lessons[i+1] else { return nil }
    if step.seat == 0 {
      guard step.move != nil, let note = notes.first(where: {
        [.good,.win,.loss,.better,.even,.tryOther].contains($0.kind)
      }) else { return nil }
      return (i+1, note.text)
    }
    guard let reason = notes.first, !reason.silent,
          ![.passed, .lock, .available, .lead, .series].contains(reason.kind),
          step.move != nil || reason.kind == .pass else { return nil }
    return (i+1, reason.text)
  }

  mutating func addLesson(_ line: CoachLine?, at index: Int? = nil) {
    guard coachSeat != nil, let line, !line.silent else { return }
    if lessons == nil { lessons = [:] }
    let i = index ?? log.count
    if lessons?[i]?.last != line { lessons?[i, default: []].append(line) }
  }
}

#if DEBUG
extension Training {
  // Complete legal deals. All placements and analysis still use the real Practice path.
  static func coachProofDeck(_ duel: Bool, speech: Bool = false) -> [Tile] {
    let first = [Tile(6,6),Tile(0,6),Tile(1,6),Tile(2,6),Tile(3,6),Tile(5,6),
                 Tile(4,4),Tile(0,4),Tile(1,4),Tile(2,4),Tile(0,0),Tile(1,1),Tile(2,2),Tile(3,3)]
    let pairs = [Tile(6,6),Tile(0,6),Tile(1,6),Tile(2,6),Tile(3,6),Tile(0,0),Tile(1,1),
                 Tile(5,6),Tile(0,5),Tile(1,5),Tile(2,5),Tile(3,5),Tile(4,5),Tile(5,5),
                 Tile(4,6)]
    let prefix = duel ? first : pairs
    var deck = prefix + Tile.all.filter { !prefix.contains($0) }
    // Keep the forced opening but give the Coach a second legal tile.
    if speech { deck.swapAt(4, 15) }
    return deck
  }
}
#endif

enum DealTiming {
  static let duration = 3.0, flight = 0.45
  static func departure(_ i: Int) -> Double { 1.68 + Double(i) * 0.030 }
}

struct Shuffle: Decodable {
  let fps: Double, tracks: [[Double]]
  static let shared = try! load(Bundle.main.url(forResource: "Shuffle", withExtension: "json")!)
  static func load(_ url: URL) throws -> Shuffle {
    try JSONDecoder().decode(Shuffle.self, from: Data(contentsOf: url))
  }

  struct Frame {
    let time: Double, x: Double, y: Double, degrees: Double, progress: Double
  }

  func frames(_ i: Int) -> [Frame] {
    let track = tracks[i], leave = DealTiming.departure(i)
    func sample(_ time: Double, _ progress: Double) -> Frame {
      // Ease the whole recorded wash, keeping each track continuous at takeoff.
      let span = Double(track.count / 3 - 1)
      let t = min(time, leave) * fps / span
      let index = span * t * t * (3 - 2 * t)
      let k = Int(index) * 3, fraction = index - floor(index)
      func value(_ j: Int) -> Double {
        track[k+j] + fraction * (track[k+j+3] - track[k+j])
      }
      return Frame(time: time, x: value(0), y: value(1), degrees: value(2), progress: progress)
    }
    var result = (0..<Int(ceil(leave * fps))).map { sample(Double($0) / fps, 0) }
    for step in 0...15 {
      let t = Double(step) / 15
      result.append(sample(leave + t * DealTiming.flight, (1 - cos(t * .pi)) / 2))
    }
    return result
  }
}

// Deal order carries no faces. Negative seats designate the undealt stock.
struct DealSlot: Equatable {
  let seat: Int
  let index: Int
  static func order(_ table: Table) -> [DealSlot] {
    let n = table.count, dealt = table.hands[0].count * n
    return (0..<(dealt + table.stock.count)).map { i in
      i < dealt ? DealSlot(seat: ((table.opener ?? table.turn) + i) % n, index: i / n)
                : DealSlot(seat: -1, index: i - dealt)
    }
  }
}
