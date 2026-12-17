import CoreGraphics
import Foundation

func checkBook() throws {
  var b = Book()
  b.game.rules.best = 3
  b.game.names = ["Azul", "Rojo"]
  b.begin(0)
  b.draft?.points = "42"
  b.commit()
  b.begin(1)
  b.draft?.points = "38"
  b.commit()
  b.begin(0)
  b.draft?.points = "17"
  b.draft?.pasos[0] = 1
  let data = try JSONEncoder().encode(b)
  b = try JSONDecoder().decode(Book.self, from: data)
  assert(b.game.score(0) == 42 && b.game.score(1) == 38)
  b.commit()
  assert(b.game.score(0) == 84)
  b.begin(1)
  b.draft?.points = "165"
  b.commit()
  assert(b.game.wins(1) == 1)
  b.begin(0, 3)
  b.draft?.points = "12"
  b.commit()
  assert(b.game.wins(1) == 0)
  b.begin(0)
  b.draft?.points = "110"
  b.commit()
  b.begin(0)
  b.draft?.extras[0] = 1
  b.commit()
  assert(b.draft != nil)
  b.draft?.extras[0] = 0
  b.draft?.points = "9"
  b.commit()
  assert(b.game.wins(0) == 1)
  b.next()
  assert(b.game.prior == [1, 0] && b.history.count == 1)
  b.game.forced = 1
  b.next()
  assert(b.game.prior == [1, 1])
  b.game.forced = 0
  assert(b.game.complete)
  b.next()
  assert(b.game.prior == [0, 0] && b.history.count == 3 && b.game.names[0] == "Azul")
  for best in [1, 3, 5, 7, 9] {
    b.next(Rules(best: best))
    for k in 1...b.game.rules.required {
      b.game.forced = 1
      assert(b.game.complete == (k == best / 2 + 1))
      b.next()
    }
    assert(b.game.prior == [0, 0])
  }
  print("Score, recovery, bonuses, correction, history and series passed")
}
try checkBook()
for mode in 0...3 {
  for trial in 0..<40 {
    var t = Table(mode == 0 ? 4 : 2, mode >= 2, duelSize: mode == 3 ? .fourteen : .seven)
    if mode == 3 {
      assert(t.hands.map(\.count) == [14, 14] && !t.draw && t.stock.isEmpty)
      assert(t.moves.map(\.tile) == [Tile(6, 6)])
      assert(Set(t.hands.flatMap { $0 }) == Set(Tile.all))
    }
    var steps = 0
    while !t.done {
      let m = t.choose(trial < 5 ? trial : trial % 3)
      assert(m == nil ? t.moves.isEmpty : t.moves.contains(m!))
      let before = t.turn
      t.play(m)
      if mode == 3 {
        assert(!t.canDraw && t.stock.isEmpty && t.turn == 1 - before)
        assert(t.log.last?.text != "Roba")
        if m == nil { assert(t.log.last?.text == "Paso") }
      }
      steps += 1
      assert(steps < 150)
      let tiles = t.hands.flatMap { $0 } + t.stock + t.line.map { Tile($0[0], $0[1]) }
      assert(tiles.count == 28 && Set(tiles).count == 28)
      for k in 1..<t.line.count { assert(t.line[k - 1][1] == t.line[k][0]) }
    }
    assert(t.blocked || t.hands.contains(where: { $0.isEmpty }))
    if let side = t.winner { assert(t.award == t.pips(1 - side)) }
  }
}
print("160 practice deals passed")
var cup = Book()
let r = Rotation(roster: ["A", "B", "C", "D"])
cup.rotate(r)
for partner in ["B", "C", "D"] {
  assert(cup.game.players[1] == partner)
  cup.game.forced = 0
  cup.next()
}
assert(cup.standings(r.id).first?.wins == 3 && cup.game.rotation?.id != r.id)
print("Three pairings and rankings passed")

func checkPasses() throws {
  let old = Data(#"{"target":200,"best":3,"paso":25,"extra":10,"strict":true}"#.utf8)
  let original = try JSONDecoder().decode(Rules.self, from: old)
  assert(original.countAll)
  var manual = Book()
  assert(manual.game.rules.paso == 25 && manual.game.rules.extra == 10)
  manual.game.rules.countAll = false
  manual.draft = Hand(points: "13", pasos: [1, 0], extras: [1, 0])
  manual.commit()
  manual = try JSONDecoder().decode(Book.self, from: JSONEncoder().encode(manual))
  assert(!manual.game.rules.countAll && manual.game.score(0) == 48)
  manual.game.forced = 0
  manual.next()
  assert(!manual.game.rules.countAll && !manual.history[0].rules.countAll)
  print("Manual counting mode, bonus amounts, persistence and rematch passed")
  let h = Hand(points: "9", pasos: [1, 2], extras: [2, 1])
  assert(h.value(0, original) == 54 && h.value(1, original) == 60)
  for salida in [false, true] {
    for corrido in [false, true] {
      var b = Book()
      b.game.rules = original
      b.game.rules.salidaEnabled = salida
      b.game.rules.corridoEnabled = corrido
      b.draft = h
      b.commit()
      b = try JSONDecoder().decode(Book.self, from: JSONEncoder().encode(b))
      assert(b.game.score(0) == 9 + (salida ? 20 : 0) + (corrido ? 25 : 0))
      assert(b.game.score(1) == (salida ? 10 : 0) + (corrido ? 50 : 0))
      b.game.forced = 0
      b.next()
      assert(b.game.rules.salidaEnabled == salida && b.game.rules.corridoEnabled == corrido)
      assert(b.game.rules.hasPasses == (salida || corrido))
      assert((b.issue(Hand(extras: [1, 0])) == nil) == salida)
      assert((b.issue(Hand(pasos: [1, 0])) == nil) == corrido)
    }
  }
  print("Legacy scores and all four pass settings passed")
}
try checkPasses()

func checkTeamColors() throws {
  var book = Book()
  let legacy = try JSONEncoder().encode(book)
  assert(!String(decoding: legacy, as: UTF8.self).contains("teamColors"))
  book = try JSONDecoder().decode(Book.self, from: legacy)
  assert(book.game.colors == [.mint, .gold])
  book.game.chooseColor(.gold, for: 0)
  assert(book.game.colors == [.gold, .mint])
  book.game.chooseColor(.sky, for: 1)
  book.game.hands = [Hand(side: 1, points: "42")]
  book.game.forced = 1
  book.next()
  book = try JSONDecoder().decode(Book.self, from: JSONEncoder().encode(book))
  assert(book.game.colors == [.gold, .sky])
  book.game.chooseColor(.pink, for: 0)
  assert(book.history[0].colors == [.gold, .sky] && book.history[0].score(1) == 42)
  print("Legacy colors, team color swap, rematch and historical scores passed")
}
try checkTeamColors()

func checkLayout(_ t: Table) {
  for radius: CGFloat in [3.5, 4.5, 5.5, 7.5, 10.5] {
    let l = ChainLayout(t, radius: radius)
    assert(l.pieces.count == t.line.count)
    let ordered = l.pieces.sorted { $0.index < $1.index }
    for (i, p) in ordered.enumerated() {
      if t.line[i][0] == t.line[i][1] {
        for j in [i - 1, i + 1] where ordered.indices.contains(j) {
          let lead = t.log.filter { $0.placedLeft == true }.count
          let outgoing = abs(j - lead) > abs(i - lead)
          let parallel = outgoing && l.cornerDoubles.contains(i)
          assert((ordered[j].vertical == p.vertical) == parallel)

        }
        if i == t.log.filter({ $0.placedLeft == true }).count { assert(p.vertical) }
      }

      if i > 0 { assert(ordered[i - 1].bounds.insetBy(dx: -0.01, dy: -0.01).intersects(p.bounds)) }
      for q in ordered.prefix(i) {
        let overlap = p.bounds.intersection(q.bounds)
        assert(overlap.isEmpty)
      }
    }
  }
}
var dual = Table(2, false)
dual.turn = 0
dual.hands = [[Tile(2, 5), Tile(3, 3)], [Tile(4, 5)]]
dual.line = [[2, 2]]
assert(dual.moves.count == 2)
for left in [true, false] {
  var t = dual
  t.play(Move(tile: Tile(2, 5), left: left))
  assert(t.ends == (left ? [5, 2] : [2, 5]))
  assert(t.log.last?.placedLeft == left)
}
dual.line = [[2, 2], [2, 4], [4, 5]]
assert(dual.moves.map(\.left) == [true, false])
assert(dual.moves.allSatisfy { !dual.explain($0).isEmpty })
for _ in 0..<80 {
  var t = Table(4, false)
  while !t.done {
    t.play(t.moves.randomElement())
    checkLayout(t)
  }
}
print("Dual ends, bends, crosswise doubles and collision checks passed")

// A crosswise double at either rail can feed a parallel run-off.
for side in [true, false] {
  var t = Table(2, false)
  t.turn = 1
  t.hands = [[Tile(3, 6), Tile(2, 3), Tile(1, 1)], [Tile(6, 6), Tile(3, 3), Tile(0, 0)]]
  for tile in [Tile(6, 6), Tile(3, 6), Tile(3, 3)] {
    t.play(Move(tile: tile, left: !t.line.isEmpty && side))
  }
  let corner = ChainLayout(t, radius: 3.5)
  let edge = side ? 0 : 1
  assert(corner.cornerDoubles.count == 1)
  assert(corner.directions[edge].y == (side ? -1 : 1))
  t.play(Move(tile: Tile(2, 3), left: side))
  let extended = ChainLayout(t, radius: 3.5)
  assert(extended.pieces.count == 4 && extended.pieces.last?.vertical == true)
  assert(extended.pieces.last?.center.x == corner.tips[edge].x)
  checkLayout(t)
}
print("Parallel run-offs from end doubles passed on both branches")

func checkDuelSize() throws {
  let old = Data(
    #"{"seats":2,"draw":true,"levels":[0,1,2,1],"tips":true,"past":[],"totals":[0,0]}"#.utf8)
  var training = try JSONDecoder().decode(Training.self, from: old)
  assert(training.duelSize == .seven)
  training.deal()
  assert(training.table!.stock.count == 14 && training.table!.draw)
  training.leave()
  training.duelSize = .fourteen
  training.deal()
  let initial = training.table!.hands
  training = try JSONDecoder().decode(Training.self, from: JSONEncoder().encode(training))
  assert(training.duelSize == .fourteen && training.table!.hands == initial)
  assert(!training.table!.canDraw && !training.table!.draw)
  var game = training.table!
  while !game.done { game.play(game.choose(1)) }
  training.table = game
  training.deal()
  assert(training.table!.hands.map(\.count) == [14, 14] && training.past.count == 1)
  assert(training.totals.reduce(0, +) == game.award)
  training.leave()
  training.seats = 4
  training.deal()
  assert(training.table!.hands.map(\.count) == [7, 7, 7, 7] && !training.table!.draw)
  training.leave()
  training.seats = 2
  training.duelSize = .seven
  training.deal()
  assert(training.table!.canDraw && training.table!.hands.map(\.count) == [7, 7])
  print("Seven and fourteen tiles, old saves, resume, redeal, rotation and draw preference passed")
}
try checkDuelSize()

func checkTurnOrder() {
  var t = Table(4, false)
  assert(t.seats == [.bottom, .right, .top, .left])
  assert(t.names == ["Tú", "Jugador 2", "Frente", "Jugador 4"])
  t.turn = 0
  t.line = [[6, 6]]
  t.hands = [
    [Tile(1, 1)], [Tile(1, 6), Tile(2, 3)], [Tile(0, 1), Tile(2, 4)], [Tile(0, 3), Tile(4, 5)],
  ]
  t.play(nil)
  assert(t.seats[t.turn] == .right)
  for tile in [Tile(1, 6), Tile(0, 1), Tile(0, 3)] {
    t.play(Move(tile: tile, left: true))
  }
  assert(t.seats[t.turn] == .bottom && t.log.map { $0.seat } == [0, 1, 2, 3])
  assert(Table(2, false).seats == [.bottom, .opponent])
  print("Counterclockwise turns through a pass and three plays passed")
}
checkTurnOrder()

func checkDobleMuerto() {
  var t = Table(4, false)
  t.turn = 0
  t.line = [[1,4],[4,5],[5,1],[1,6],[6,5],[5,3],[3,6],[6,6],[6,2],[2,3],[3,4],[4,4],[4,2]]
  t.hands[0] = [Tile(5,5), Tile(0,1), Tile(0,6), Tile(2,5)]
  let safe = Move(tile: Tile(0,1), left: true)
  let exposed = Move(tile: Tile(2,5), left: false)
  assert(t.moves.count == 2 && t.choose(2) == safe)
  assert(t.explain(safe).contains("5·5") && t.explain(exposed).contains("muerto"))
  assert(t.explain(safe).contains("2·5") && t.explain(safe).contains("0·5"))
  t.hands[0].append(Tile(0,5))
  assert(!t.explain(exposed).contains("muerto"))
  t.hands[0].removeLast()
  t.line = t.line.reversed().map { [$0[1], $0[0]] }
  assert(t.choose(2) == Move(tile: Tile(0,1), left: false))
  print("Doble muerto, saved connector and mirrored ends passed")
}
checkDobleMuerto()

func checkProtectedFinish() {
  var t = Table(4, false)
  t.turn = 0
  t.line = [
    [5,5],[5,0],[0,1],[1,4],[4,5],[5,1],[1,6],[6,5],[5,3],[3,6],
    [6,6],[6,2],[2,3],[3,4],[4,4],[4,2],[2,1],[1,3],[3,3],[3,0],
  ]
  t.hands[0] = [Tile(0,6), Tile(2,5)]
  let safe = Move(tile: Tile(0,6), left: false)
  let risky = Move(tile: Tile(2,5), left: true)
  let unseen = Tile.all.filter { tile in
    !t.hands[0].contains(tile) && !t.line.contains { Tile($0[0], $0[1]) == tile }
  }
  assert(unseen.count == 6 && t.ends == [5,0])
  var deals = 0, finishes = 0, passes = 0, playable = 0
  func replies(_ state: Table, _ guaranteed: Bool) {
    if state.done {
      // A risky branch can now strand the last tile before the turn returns.
      assert(!guaranteed && state.blocked && state.passed == 0)
      assert(state.hands.joined().allSatisfy { tile in !state.ends.contains(where: tile.matches) })
      passes += 1
      return
    }
    if state.turn == 0 {
      if guaranteed {
        assert(state.ends.contains(5) && state.moves.first?.tile == Tile(2,5))
        var won = state
        won.play(state.moves.first)
        assert(won.done && won.winner == 0)
        finishes += 1
      } else if state.moves.isEmpty { passes += 1 } else { playable += 1 }
      return
    }
    let choices: [Move?] = state.moves.isEmpty ? [nil] : state.moves.map { Optional($0) }
    for move in choices {
      var next = state
      next.play(move)
      replies(next, guaranteed)
    }
  }
  func deal(_ seat: Int, _ pool: [Tile]) {
    if seat == 3 {
      t.hands[seat] = pool
      deals += 1
      for level in 2...4 { assert(t.choose(level) == safe) }
      for move in [safe, risky] {
        var next = t
        next.play(move)
        replies(next, move == safe)
      }
      return
    }
    for a in pool.indices {
      for b in pool.indices where b > a {
        t.hands[seat] = [pool[a], pool[b]]
        deal(seat + 1, pool.indices.filter { $0 != a && $0 != b }.map { pool[$0] })
      }
    }
  }
  deal(1, unseen)
  assert(deals == 90 && finishes >= deals && passes > 0 && playable > 0)
  assert(t.explain(safe).contains("cerrar el 5") && t.explain(safe).contains("2·5"))
  t.line = t.line.reversed().map { [$0[1],$0[0]] }
  assert(t.choose(2) == Move(tile: safe.tile, left: true))
  t.hands[1].removeLast()
  assert(t.explain(Move(tile: safe.tile, left: true)).contains("Si te vuelve"))
  print("Protected finish passed:", deals, "deals,", finishes, "winning branches. Alternative:", passes, "passes,", playable, "playable")
}
checkProtectedFinish()

// Construct the public chain from the complement of the supplied hands.
// Euler's trail keeps every test position connected and free of duplicate tiles.
func tacticsPosition(_ start: Int, _ own: [Tile], _ outside: [Tile]) -> Table {
  var t = Table(4, false)
  t.turn = 0
  assert(outside.count == 6 && Set(own + outside).count == own.count + 6)
  t.hands = [own, Array(outside[0...1]), Array(outside[2...3]), Array(outside[4...5])]
  var left = Tile.all.filter { !(own + outside).contains($0) }
  var stack = [start], path = [Int]()
  while let x = stack.last {
    if let i = left.firstIndex(where: { $0.matches(x) }) {
      stack.append(left.remove(at: i).other(x))
    } else {
      path.append(stack.removeLast())
    }
  }
  assert(left.isEmpty)
  let route = Array(path.reversed())
  t.line = zip(route,route.dropFirst()).map { [$0.0,$0.1] }
  assert(Set(t.line.map { Tile($0[0],$0[1]) } + own + outside).count == 28)
  return t
}

func checkTactics() {
  let lead = Move(tile: Tile(1,2), left: true)
  let outside = [Tile(1,4),Tile(4,5),Tile(1,5),Tile(0,0),Tile(4,4),Tile(6,6)]
  let head = tacticsPosition(1, [Tile(1,2),Tile(2,3),Tile(3,3)], outside)
  assert(head.ends == [1,3])
  assert(head.explain(lead).contains("cabeza del 2"))
  assert(head.explain(head.choose(2)!).contains("cabeza"))
  var cap = tacticsPosition(1, [Tile(1,2),Tile(2,3)], outside)
  for level in 2...4 { assert(cap.choose(level) == lead) }
  assert(cap.explain(lead).contains("Capicúa segura"))
  cap.play(lead)
  for _ in 0..<3 { assert(cap.moves.isEmpty); cap.play(nil) }
  let exit = cap.moves[0]
  assert(cap.explain(exit).contains("Capicúa"))
  cap.play(exit)
  assert(cap.done && cap.winner == 0 && cap.log.last!.text.contains("Capicúa"))
  assert(cap.award == cap.pips(1))
  var possible = tacticsPosition(1, [Tile(1,2),Tile(2,3)],
    [Tile(3,4),Tile(4,5),Tile(3,5),Tile(0,0),Tile(4,4),Tile(6,6)])
  assert(possible.line.last == [3,3])
  assert(!possible.explain(lead).contains("capicúa"))
  let doubled = possible.line.removeLast()
  let inner = possible.line.firstIndex { $0[1] == 3 }!
  possible.line.insert(doubled, at: inner+1)
  assert(possible.explain(lead).contains("Si no cambian"))
  var equal = Table(2,false)
  equal.turn = 0
  equal.line = [[2,2]]
  equal.hands[0] = [Tile(2,3)]
  equal.play(equal.moves.first)
  assert(!equal.log.last!.text.contains("Capicúa"))

  let lock = Move(tile: Tile(1,2), left: false)
  var good = tacticsPosition(1, [Tile(1,2),Tile(0,0)],
    [Tile(2,3),Tile(3,4),Tile(2,4),Tile(5,5),Tile(6,6),Tile(4,4)])
  assert(good.ends == [1,2])
  for level in 2...4 { assert(good.choose(level) == lock) }
  assert(good.explain(lock).contains("todos los repartos"))
  good.play(lock)
  for _ in 0..<4 { assert(good.moves.isEmpty); good.play(nil) }
  assert(good.done && good.winner == 0)
  let bad = tacticsPosition(1, [Tile(1,2),Tile(6,6),Tile(5,5)],
    [Tile(0,2),Tile(0,3),Tile(2,3),Tile(0,0),Tile(2,2),Tile(3,3)])
  for level in 2...4 { assert(bad.choose(level) == lead) }
  assert(bad.explain(lock).contains("pierdes"))
  var mixed = tacticsPosition(1, [Tile(1,2),Tile(6,6)],
    [Tile(0,2),Tile(0,3),Tile(2,3),Tile(0,0),Tile(2,2),Tile(3,3)])
  let advice = mixed.explain(lock)
  assert(advice.contains("de 90"))
  mixed.hands.swapAt(1,2)
  assert(mixed.explain(lock) == advice)
  mixed.missing[2] = [0]
  assert(mixed.explain(lock).contains("pierdes"))
  print("Cabeza, capicúa and tranque checks passed:",advice)
}
checkTactics()

func checkPracticePoints() throws {
  var g = Training()
  var t = tacticsPosition(1, [Tile(1,2),Tile(2,3)],
    [Tile(1,4),Tile(4,5),Tile(1,5),Tile(0,0),Tile(4,4),Tile(6,6)])
  t.play(Move(tile: Tile(1,2), left: true))
  for _ in 0..<3 { t.play(nil) }
  g.table = t
  g.previous = t
  assert(g.rule == .losing && t.rule == .losing)
  t.play(t.moves.first)
  assert(t.capicua && t.award == 34)
  g.rule = .all
  g = try JSONDecoder().decode(Training.self, from: JSONEncoder().encode(g))
  assert(g.previous?.rule == .all && g.rule == .all)
  let last = g.table!.moves.first
  g.table!.play(last)
  assert(g.table!.award == 40 && g.table!.winner == 0)
  g.rule = .losing
  assert(g.table!.award == 40 && g.table!.rule == .all)
  g.deal()
  assert(g.past.first?.award == 40 && g.totals == [40,0] && g.table!.rule == .losing)
  for rule in [PracticeScoring.losing, .all] {
    for tied in [true,false] {
      var b = Table(2,false)
      b.turn = 1
      b.line = [[6,6]]
      b.hands = [[Tile(0,4)], [Tile(1,tied ? 3 : 2)]]
      b.scoring = rule
      b.play(nil)
      b.play(nil)
      assert(b.finishName == "Tranque" && b.done && !b.stock.isEmpty)
      assert(tied ? (b.winningSeat == 0 && b.award == (rule == .all ? 8 : 4)) : (b.winner == 1 && b.award == (rule == .all ? 7 : 4)))
    }
  }
  print("Practice scoring, completed-hand integrity, persistence, ties and stock exclusion passed")
}
try checkPracticePoints()

for rack in [[Tile(0,1)], [Tile(0,3)], [Tile(2,3)]] {
  var t = Table(4,false)
  assert(t.moves.map(\.tile) == [Tile(6,6)])
  t.turn = 3
  t.hands = [[Tile(1,2)], [Tile(0,0)], [Tile(5,5)], [Tile(6,6)] + rack]
  t.play(t.moves.first, record: false)
  assert(t.blocker == 3 && t.history.opened[3][6] == 1)
  for _ in 0..<4 { t.play(nil, record: false) }
  let seat = rack[0].sum <= 3 ? 3 : 0
  assert(t.winningSeat == seat && t.winner == seat % 2)
  var game = Training()
  game.table = t
  game.deal()
  assert(game.table!.turn == seat && game.table!.moves.count == 7)
  game.leave()
  game.deal()
  assert(game.table!.moves.map(\.tile) == [Tile(6,6)])
}

func checkDeals() {
  var seed = DealSeed(x: 702)
  var t = Table(4,false,leader: 0)
  let own = [Tile(0,5),Tile(1,5),Tile(2,5),Tile(3,5),Tile(6,6),Tile(0,0),Tile(2,4)]
  let pool = Tile.all.filter { !own.contains($0) }
  t.hands = [own] + [0,7,14].map { Array(pool[$0..<($0+7)]) }
  assert(t.choose(2)!.tile.matches(5))
  assert(Deals(t.observation).total == 399072960)
  let pick = t.observation.search(3, seed: 32)
  t.hands.swapAt(1,3)
  let again = t.observation.search(3, seed: 32)
  assert(pick.samples == 60 && pick.move == again.move && pick.points == again.points)
  let fallback = t.observation.search(4, seed: 11, limit: 0)
  assert(fallback.samples == 0 && fallback.move == t.choose(2))
  let unknown = [Tile(0,0),Tile(1,1),Tile(2,2)]
  t.hands = [[Tile(6,6)]] + unknown.map { [$0] }
  t.line = Tile.all.filter { !(unknown + t.hands[0]).contains($0) }.map { [$0.a,$0.b] }
  t.missing[1] = [2]
  t.missing[2] = [0]
  let deals = Deals(t.observation)
  assert(deals.total == 3)
  var freq = [Tile:Int]()
  for _ in 0..<3000 {
    let world = deals.sample(using: &seed)!
    assert(Set(world.hands.flatMap { $0 } + world.line.map { Tile($0[0],$0[1]) }) == Set(Tile.all))
    assert(world.hands[1] != [Tile(2,2)] && world.hands[2] != [Tile(0,0)])
    freq[world.hands[1][0],default: 0] += 1
  }
  assert(abs(freq[Tile(0,0)]! - 2000) < 120)
  t.missing[3] = [1,2]
  assert(Deals(t.observation).total == 1)
  var duel = Table(2,true)
  duel.turn = 0
  duel.hands = [[Tile(5,5)] + Array(Tile.all.prefix(6)), Array(Tile.all.dropFirst(6).prefix(7))]
  duel.stock = Tile.all.filter { !duel.hands.flatMap { $0 }.contains($0) }
  duel.play(duel.moves.first)
  let stockDeals = Deals(duel.observation)
  for _ in 0..<50 {
    let world = stockDeals.sample(using: &seed)!
    assert(world.stock.contains(Tile(6,6)) && world.stock.count == 14)
  }
  print("Allocation counts, conditioned stock, privacy, free lead and deadline passed")
}
checkDeals()

var replay = Table(4,false)
for _ in 0..<12 {
  let prior = replay.observation
  let m = replay.moves.first
  replay.play(m)
  if m != nil {
    let view = replay.before(replay.log.count-1)!
    assert(view.line == prior.line && view.turn == prior.turn && view.missing == prior.missing)
    assert(Set(view.hands[view.turn]) == Set(prior.hands[prior.turn]))
    assert(view.hands.map(\.count) == prior.hands.map(\.count))
    assert(view.log.isEmpty && view.history.opened == prior.history.opened)
  }
}
replay.memory = nil
assert(replay.history.last == replay.log.last(where: { $0.move != nil })?.seat)

// Both exposed numbers are exhausted outside. Keep the last connector,
// force three passes and then close on the following turn.
var forcedLock = tacticsPosition(1, [Tile(1,2),Tile(2,3),Tile(0,0)],
  [Tile(4,4),Tile(5,5),Tile(0,4),Tile(4,5),Tile(0,5),Tile(6,6)])
assert(forcedLock.ends == [1,3])
let headMove = forcedLock.choose(4)!
assert(forcedLock.explain(headMove).contains("cabeza"))
forcedLock.play(headMove)
for _ in 0..<3 { assert(forcedLock.moves.isEmpty); forcedLock.play(nil) }
forcedLock.play(forcedLock.choose(4))
for _ in 0..<4 { forcedLock.play(nil) }
assert(forcedLock.winningSeat == 0 && forcedLock.finishName == "Tranque")
var partner = Table(4,false)
partner.turn = 0
partner.line = [[1,1]]
partner.hands[0] = [Tile(1,2),Tile(1,3),Tile(4,5)]
var info = PublicHistory()
info.ends = [1,1]
info.opened[2][2] = 1
partner.memory = info
assert(partner.choose(2)?.tile == Tile(1,2))
assert(Tile(3,2).placement("Jugador 3") == "Última jugada: Jugador 3 · 2:3")
