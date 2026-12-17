import Foundation

struct Rules: Codable, Equatable {
  var target = 200, best = 1, paso = 25, extra = 10
  // Anotar is a manual ledger. This records which tiles to total at the table.
  var countAll = true
  var strict = true
  var corridoEnabled = true, salidaEnabled = true
  var hasPasses: Bool { corridoEnabled || salidaEnabled }
  var required: Int { best / 2 + 1 }
}
// Build 1 saved both awards as mandatory. Keep those scores unchanged.
extension Rules {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    target = try c.decode(Int.self, forKey: .target)
    best = try c.decode(Int.self, forKey: .best)
    paso = try c.decode(Int.self, forKey: .paso)
    extra = try c.decode(Int.self, forKey: .extra)
    countAll = try c.decodeIfPresent(Bool.self, forKey: .countAll) ?? true
    strict = try c.decode(Bool.self, forKey: .strict)
    corridoEnabled = try c.decodeIfPresent(Bool.self, forKey: .corridoEnabled) ?? true
    salidaEnabled = try c.decodeIfPresent(Bool.self, forKey: .salidaEnabled) ?? true
  }
}
struct Hand: Codable, Equatable {
  var side = 0, points = "", pasos = [0, 0], extras = [0, 0]
  func bonus(_ i: Int, _ r: Rules) -> Int {
    (r.corridoEnabled ? pasos[i] * r.paso : 0) + (r.salidaEnabled ? extras[i] * r.extra : 0)
  }
  func base(_ i: Int) -> Int { i == side ? Int(points) ?? 0 : 0 }
  func value(_ i: Int, _ r: Rules) -> Int { base(i) + bonus(i, r) }
  func label(_ i: Int, _ r: Rules) -> String {
    [base(i), bonus(i, r)].filter { $0 > 0 }.map { String($0) }.joined(separator: " + ")
  }
}
enum TeamColor: String, Codable, CaseIterable {
  case mint = "Menta", gold = "Oro", sky = "Celeste", coral = "Coral"
  case lavender = "Lavanda", lime = "Lima", pink = "Rosa", ivory = "Marfil"
}

struct Game: Codable, Identifiable {
  var teamColors: [TeamColor]?
  var colors: [TeamColor] {
    guard let teamColors, teamColors.count == 2 else { return [.mint, .gold] }
    return teamColors
  }
  mutating func chooseColor(_ color: TeamColor, for side: Int) {
    var pair = colors
    if pair[1 - side] == color { pair[1 - side] = pair[side] }
    pair[side] = color
    teamColors = pair
  }
  var id = UUID(), date = Date(), names = ["Nosotros", "Ellos"], players = ["", "", "", ""],
    rules = Rules(), prior = [0, 0], hands = [Hand]()
  var forced: Int?
  var rotation: Rotation?
  func score(_ i: Int) -> Int { hands.reduce(0) { $0 + $1.value(i, rules) } }
  var winner: Int? {
    if let forced { return forced }
    let a = score(0)
    let b = score(1)
    return max(a, b) >= rules.target && a != b ? (a > b ? 0 : 1) : nil
  }
  func wins(_ i: Int) -> Int { prior[i] + (winner == i ? 1 : 0) }
  var complete: Bool { max(wins(0), wins(1)) >= rules.required }
  var series: String { "Mejor de \(rules.best)  ·  \(wins(0)) – \(wins(1))" }
}
struct Book: Codable {
  var game = Game(), history = [Game](), draft: Hand?, editing: Int?, cumulative = false
  mutating func begin(_ side: Int, _ index: Int? = nil) {
    editing = index
    draft = index.map { game.hands[$0] } ?? Hand(side: side)
  }
  func issue(_ h: Hand) -> String? {
    if let index = editing, !game.hands.indices.contains(index) { return "Jugada inválida" }
    if !(0...1).contains(h.side) || (!h.points.isEmpty && !(0...999).contains(Int(h.points) ?? -1))
    {
      return "Revisa los puntos"
    }
    for i in 0...1 where editing == nil && game.rules.strict && h.bonus(i, game.rules) > 0 {
      if game.score(i) + h.bonus(i, game.rules) > game.rules.target {
        return "El pase supera la meta de \(game.names[i])"
      }
    }
    if h.value(0, game.rules) + h.value(1, game.rules) == 0 {
      return "Anota puntos" + (game.rules.hasPasses ? " o un pase" : "")
    }
    return nil
  }
  mutating func commit() {
    guard let h = draft, issue(h) == nil else { return }
    if let editing { game.hands[editing] = h } else if game.winner == nil { game.hands.append(h) }
    cancel()
  }
  mutating func cancel() {
    draft = nil
    editing = nil
  }
  mutating func next(_ rules: Rules? = nil) {
    let current = game
    if current.winner != nil { history.insert(current, at: 0) }
    game = Game(teamColors: current.teamColors, names: current.names, players: current.players, rules: rules ?? current.rules)
    if rules == nil, var r = current.rotation {
      if r.round < 2 { r.round += 1 } else { r = Rotation(roster: r.roster) }
      rotate(r)
    }
    if rules == nil && !current.complete { game.prior = [current.wins(0), current.wins(1)] }
    cancel()
  }
}
struct Storage<T: Codable> {
  let url: URL
  init(_ name: String) { url = URL.documentsDirectory.appending(path: name + ".json") }
  func load() throws -> T? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
  }
  func save(_ value: T) throws { try JSONEncoder().encode(value).write(to: url, options: .atomic) }
}
struct Rotation: Codable {
  var id = UUID()
  var roster: [String]
  var round = 0
  init(roster: [String]) { self.roster = roster }
  var players: [String] { [[0, 1, 2, 3], [0, 2, 1, 3], [0, 3, 1, 2]][round].map { roster[$0] } }
}
struct Standing: Identifiable {
  var id: String, wins = 0, games = 0, difference = 0
}
extension Book {
  func standings(_ tournament: UUID? = nil) -> [Standing] {
    var rows = [String: Standing]()
    for g in [game] + history {
      guard let w = g.winner, tournament == nil || tournament == g.rotation?.id else { continue }
      for i in 0..<4 {
        let name = g.players[i].trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { continue }
        let key = name.lowercased()
        var row = rows[key] ?? Standing(id: name)
        row.games += 1
        if w == i / 2 { row.wins += 1 }
        row.difference += g.score(i / 2) - g.score(1 - i / 2)
        rows[key] = row
      }
    }
    return rows.values.sorted { a, b in
      if a.wins != b.wins { return a.wins > b.wins }
      if a.difference != b.difference { return a.difference > b.difference }
      return a.id < b.id
    }
  }
  mutating func rotate(_ r: Rotation) {
    game.rotation = r
    game.players = r.players
    game.names = [r.players[0] + " y " + r.players[1], r.players[2] + " y " + r.players[3]]
  }
}
