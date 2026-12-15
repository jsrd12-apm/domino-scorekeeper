import Foundation

struct Rules: Codable, Equatable {
  var target = 200, best = 1, paso = 25, extra = 10
  var strict = true
  var required: Int { best / 2 + 1 }
}
struct Hand: Codable, Equatable {
  var side = 0, points = "", pasos = [0, 0], extras = [0, 0]
  func bonus(_ i: Int, _ r: Rules) -> Int { pasos[i] * r.paso + extras[i] * r.extra }
  func base(_ i: Int) -> Int { i == side ? Int(points) ?? 0 : 0 }
  func value(_ i: Int, _ r: Rules) -> Int { base(i) + bonus(i, r) }
  func label(_ i: Int, _ r: Rules) -> String {
    [base(i), bonus(i, r)].filter { $0 > 0 }.map { String($0) }.joined(separator: " + ")
  }
}
struct Game: Codable, Identifiable {
  var id = UUID(), date = Date(), names = ["Nosotros", "Ellos"], players = ["", "", "", ""],
    rules = Rules(), prior = [0, 0], hands = [Hand]()
  var forced: Int?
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
        return "El bono supera la meta de \(game.names[i])"
      }
    }
    if h.value(0, game.rules) + h.value(1, game.rules) == 0 { return "Anota puntos o un bono" }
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
    game = Game(names: current.names, players: current.players, rules: rules ?? current.rules)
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
