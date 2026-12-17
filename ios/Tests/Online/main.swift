import Foundation

func wire<T: Codable>(_ value: T) -> T {
  try! JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
}
let ids = ["a", "b", "c", "d"]
let now = 100.0
var host = Dealer(ids, Options())
func submit(_ id: String, _ action: Action, _ time: Double = now) -> Bool {
  let packet = Request(stamp: host.state.stamp, action: action)
  return host.receive(wire(packet), from: id, now: time)
}
assert(!submit("b", .swap(0, 1)))
assert(submit("a", .ready))
assert(submit("a", .swap(1, 2)))
assert(host.state.ready.isEmpty && host.state.seats == ["a", "c", "b", "d"])
assert(!submit("a", .deal))
assert(!submit("x", .ready))
assert(!submit("a", .swap(0, 99)))
for id in ids { assert(submit(id, .ready)) }
assert(submit("a", .deal))
assert(!submit("a", .rotate))
assert(!submit("a", .deal))
let initial = host.state.stamp
let actorID = host.state.seats[host.state.turn]
let move = host.snapshot(actorID, now: now).legal.first!
let request = Request(stamp: initial, action: .play(move))
assert(!host.receive(request, from: ids.first { $0 != actorID }!, now: now))
assert(!submit(actorID, .play(nil)))
assert(!submit(actorID, .play(Move(tile: Tile(42, 42), left: false))))
assert(host.receive(wire(request), from: actorID, now: now))
assert(!host.receive(request, from: actorID, now: now))
assert(!host.tick(now: now + 1))
assert(host.tick(now: now + 61))
host.disconnect()
assert(!host.tick(now: now + 200))
assert(!submit("a", .ready))
print("Authority, readiness, stale commands, timeout and disconnect passed")

var played = 0
var games = 0
var hands = 0
for format in Format.allCases {
  for count in 2...format.size {
    for rule in [PracticeScoring.all, .losing] {
      let people = Array(ids.prefix(count))
      let opts = Options(
        format: format, humans: count, target: rule == .all ? 150 : 100, seconds: 15, scoring: rule,
        friends: false)
      var d = Dealer(people, opts)
      var clients = [String: Snapshot]()
      var clock = 100.0
      func sync() {
        for id in people {
          let old = clients[id]?.state
          let frame = d.snapshot(id, now: clock)
          guard case .state(let copy) = wire(Packet.state(frame)) else { fatalError() }
          assert(copy.accepts(local: id, from: "a", host: "a", humans: Set(people), previous: old))
          assert(!copy.accepts(local: id, from: "b", host: "a", humans: Set(people), previous: old))
          assert(
            !copy.accepts(
              local: id, from: "a", host: "a", humans: Set(people), previous: copy.state))
          assert(
            !copy.accepts(local: "other", from: "a", host: "a", humans: Set(people), previous: nil))
          if d.state.phase == .playing {
            assert(
              copy.state.reveal == nil && copy.legal.allSatisfy { copy.rack.contains($0.tile) })
            if id != d.state.seats[d.state.turn] { assert(copy.legal.isEmpty) }
            let data = String(decoding: try! JSONEncoder().encode(copy), as: UTF8.self)
            for key in ["stock", "hands", "tip", "missing", "log", "readings", "drawn", "memory"] {
              assert(!data.contains("\"\(key)\""))
            }
          }
          clients[id] = copy
        }
        let tiles = clients.values.flatMap { $0.rack }
        assert(Set(tiles).count == tiles.count)
      }
      func command(_ id: String, _ action: Action) {
        let r = Request(stamp: clients[id]!.state.stamp, action: action)
        guard case .command(let request) = wire(Packet.command(r)) else { fatalError() }
        assert(d.receive(request, from: id, now: clock))
        assert(!d.receive(request, from: id, now: clock))
        sync()
      }
      sync()
      while d.state.phase != .finished {
        for id in people { command(id, .ready) }
        let previous = d.state.points
        let hand = d.state.stamp.hand
        let lead = d.state.phase == .result ? d.state.winningSeat : nil
        command("a", .deal)
        if let lead { assert(d.state.turn == lead) }
        assert(d.state.stamp.hand != hand)
        assert(d.state.counts == Array(repeating: format == .full ? 14 : 7, count: format.size))
        while d.state.phase == .playing {
          let actor = d.state.seats[d.state.turn]
          if let client = clients[actor], played % 5 != 0 {
            command(actor, .play(client.legal.first))
          } else {
            clock += 16
            if let (stamp, view) = d.botTurn(now: clock) {
              assert(!d.tick(now: clock))
              let pick = view.search(3, seed: 7, scores: d.state.points, target: opts.target)
              assert(d.finishBot(pick.move, stamp: stamp, now: clock))
              assert(!d.finishBot(pick.move, stamp: stamp, now: clock))
            } else { assert(d.tick(now: clock)) }
            sync()
          }
          played += 1
          assert(played < 100000)
        }
        let reveal = d.state.reveal!
        let pips = (0...1).map { side in
          reveal.indices.filter { $0 % 2 == side }.flatMap { reveal[$0] }.reduce(0) { $0 + $1.sum }
        }
        let b = d.state.lastSeat!, n = (b + 1) % format.size
        let seat = reveal.firstIndex(where: { $0.isEmpty }) ??
          (reveal[b].map(\.sum).reduce(0,+) <= reveal[n].map(\.sum).reduce(0,+) ? b : n)
        assert(d.state.winningSeat == seat)
        let winner = seat % 2
        var expected = previous
        if winner >= 0 { expected[winner] += rule == .all ? pips.reduce(0, +) : pips[1 - winner] }
        assert(d.state.points == expected)
        hands += 1
      }
      assert(d.state.points.max()! >= opts.target)
      if format == .pairs {
        let original = d.state.seats
        command("a", .rotate)
        assert(d.state.seats[2] == original[1] && d.state.ready.isEmpty)
        command("a", .rotate)
        assert(d.state.seats[2] == original[3])
        command("a", .rotate)
        assert(d.state.seats == original)
      }
      for id in people { command(id, .ready) }
      command("a", .deal)
      assert(d.state.points == [0, 0])
      games += 1
    }
  }
}
print("\(games) simulated games, \(hands) hands, \(played) actions passed")
var chat = Conversation()
let before = host.state.stamp
guard case .chat(let phrase) = wire(Packet.chat(.nice)) else { fatalError() }
assert(!chat.accept(phrase, from: "b", participants: Set(ids), restricted: true, now: now))
assert(!chat.accept(phrase, from: "x", participants: Set(ids), restricted: false, now: now))
assert(chat.accept(phrase, from: "b", participants: Set(ids), restricted: false, now: now))
assert(!chat.accept(phrase, from: "b", participants: Set(ids), restricted: false, now: now))
chat.muted.insert("b")
assert(!chat.accept(phrase, from: "b", participants: Set(ids), restricted: false, now: now + 10))
assert(chat.messages.count == 1 && host.state.stamp == before)
print("Preset chat, restrictions, mute, rate and state isolation passed")

for local in ids {
  let others = ids.filter { $0 != local }.reversed()
  let search = Admission(
    local: local, others: Array(others), inviter: nil, options: Options(friends: false))
  assert(search?.order == ids)
  let invited = Admission(
    local: local, others: Array(others), inviter: local == "c" ? nil : "c", options: Options())
  assert(invited?.order == ["c", "a", "b", "d"])
}
assert(Admission(local: "a", others: ["b"], inviter: "b", options: Options())?.host == "b")
assert(Admission(local: "a", others: ["b"], inviter: "x", options: Options()) == nil)
assert(Admission(local: "a", others: ["b"], inviter: nil, options: Options()) == nil)
assert(Admission(local: "a", others: ["a"], inviter: nil, options: Options(humans: 2)) == nil)
assert(
  Admission(local: "a", others: ["b"], inviter: "b", options: Options(humans: 2, friends: false))
    == nil)
var lobby = Dealer(["a", "b"], Options(format: .draw, humans: 2))
let mixed = Options(humans: 2, target: 200, seconds: 60, scoring: .all)
let original = lobby.state.stamp
assert(lobby.receive(Request(stamp: original, action: .configure(mixed)), from: "a", now: now))
assert(lobby.state.seats == ["a", "b", "bot-3", "bot-4"])
assert(!lobby.receive(Request(stamp: original, action: .ready), from: "b", now: now))
for wrongKey in [
  Stamp(match: UUID(), hand: original.hand, sequence: 1),
  Stamp(match: original.match, hand: UUID(), sequence: 1),
] {
  assert(!lobby.receive(Request(stamp: wrongKey, action: .ready), from: "b", now: now))
}
for i in 0..<4 {
  let id = lobby.state.seats[i]
  assert(lobby.state.seat(id, offset: 2) == (i + 2) % 4)
}
print(
  "Native invitation roster policy, public election, invalid IDs, settings and seat mapping passed")
let oldHello = try! JSONEncoder().encode(Packet.hello)
let newHello = try! JSONEncoder().encode(Wire7(dominoRD7: .hello))
assert((try? JSONDecoder().decode(Wire7.self, from: oldHello)) == nil)
assert((try? JSONDecoder().decode(Packet.self, from: newHello)) == nil)
assert(Options().group >= 700000)

// A placement can finish the hand with all four racks nonempty and no pass.
do {
  var s = PublicTable(options: Options(),seats: ids)
  s.phase = .result
  s.line = [[4,4],[4,0],[0,1],[1,4],[4,2],[2,3],[3,4],[4,5],[5,6],[6,4]]
  let rest = Tile.all.filter { t in !s.line.contains { Tile($0[0],$0[1]) == t } }
  let reveal = [Array(rest[1..<7]),Array(rest[7..<13]),[rest[0]],Array(rest[13...])]
  s.counts = reveal.map(\.count)
  s.reveal = reveal
  s.lastSeat = 2
  s.lastMove = Move(tile:Tile(4,4),left:true)
  s.turn = 3
  s.winningSeat = 2
  s.notice = "Tranque"
  let packet = Snapshot(state:s,recipient:"a",rack:reveal[0],legal:[],remaining:0)
  assert(wire(packet).accepts(local:"a",from:"a",host:"a",humans:Set(ids),previous:nil))
}
