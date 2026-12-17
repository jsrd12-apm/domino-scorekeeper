import Foundation

enum Format: Int, Codable, CaseIterable {
  case pairs, draw, block, full
  var size: Int { self == .pairs ? 4 : 2 }
  var title: String {
    switch self {
    case .pairs: return "2 contra 2"
    case .draw: return "1 contra 1 · 7 con robo"
    case .block: return "1 contra 1 · 7 sin robo"
    case .full: return "1 contra 1 · 14"
    }
  }
}
struct Options: Codable, Equatable {
  var format = Format.pairs
  var humans = 4
  var target = 100
  var seconds = 30
  var scoring = PracticeScoring.losing
  var friends = true
  var valid: Bool {
    (2...format.size).contains(humans) && [100, 150, 200].contains(target)
      && [15, 30, 60].contains(seconds)
  }
  // Partition automatic searches by the entire rule set and wire version.
  var group: Int {
    700000 + format.rawValue * 10000 + humans * 1000 + target * 2 + seconds
      + (scoring == .all ? 1 : 0)
  }
}
struct Stamp: Codable, Equatable {
  var match = UUID(), hand = UUID(), sequence = 0
}
enum Action: Codable {
  case ready
  case swap(Int, Int)
  case rotate, shuffle
  case configure(Options)
  case deal
  case play(Move?)
}
struct Request: Codable {
  let stamp: Stamp, action: Action
}
enum Round: String, Codable { case lobby, playing, result, finished }
struct PublicTable: Codable {
  var options: Options
  var seats: [String]
  var stamp = Stamp()
  var ready = Set<String>()
  var phase = Round.lobby
  var points = [0, 0]
  var counts = [Int]()
  var line = [[Int]]()
  var leftCount = 0
  var turn = 0
  var winningSeat: Int?
  var lastSeat: Int?
  var lastMove: Move?
  var notice = ""
  var canDraw = false
  var reveal: [[Tile]]?
  var editable: Bool { phase == .lobby || phase == .finished }
  func seat(_ local: String, offset: Int) -> Int {
    ((seats.firstIndex(of: local) ?? 0) + offset) % seats.count
  }
}
struct Snapshot: Codable {
  let state: PublicTable, recipient: String, rack: [Tile], legal: [Move], remaining: Double
  func accepts(
    local: String, from: String, host: String, humans: Set<String>, previous: PublicTable?
  ) -> Bool {
    let s = state
    let o = s.options
    guard from == host, local == recipient, o.valid, humans.contains(local), humans.contains(host),
      o.humans == humans.count, s.seats.count == o.format.size,
      Set(s.seats) == humans.union(Dealer.bots(o)), s.ready.isSubset(of: humans),
      s.points.count == 2, s.points.allSatisfy({ (0...400).contains($0) }),
      s.seats.indices.contains(s.turn), s.stamp.sequence >= 0,
      remaining >= 0, remaining <= Double(o.seconds), s.notice.count < 160,
      s.lastSeat.map({ s.seats.indices.contains($0) }) ?? true
    else { return false }
    if let p = previous {
      guard p.stamp.match == s.stamp.match, p.stamp.sequence < s.stamp.sequence,
        p.options.friends == o.friends
      else { return false }
      if !p.editable {
        guard p.options == o, p.seats == s.seats, s.phase != .lobby else { return false }
        if p.phase == .playing {
          guard p.stamp.hand == s.stamp.hand, s.line.count >= p.line.count else { return false }
        }
      }
    }
    if s.phase == .lobby {
      return rack.isEmpty && s.line.isEmpty && s.reveal == nil && legal.isEmpty && s.counts.isEmpty
    }
    guard s.counts.count == s.seats.count, s.counts.allSatisfy({ (0...28).contains($0) }),
      rack.count == s.counts[s.seat(local, offset: 0)], s.counts.reduce(0, +) + s.line.count <= 28,
      (0...s.line.count).contains(s.leftCount),
      s.line.allSatisfy({ $0.count == 2 && $0.allSatisfy { (0...6).contains($0) } }),
      zip(s.line, s.line.dropFirst()).allSatisfy({ $0[1] == $1[0] }),
      legal.allSatisfy({ rack.contains($0.tile) && s.phase == .playing && s.seats[s.turn] == local }
      )
    else { return false }
    let visibleCount = s.counts.reduce(0, +) + s.line.count
    if o.format == .pairs || o.format == .full {
      guard visibleCount == 28 else { return false }
    } else if o.format == .block {
      guard visibleCount == 14 else { return false }
    } else if visibleCount < 14 {
      return false
    }
    if let hands = s.reveal {
      guard s.phase != .playing, hands.map(\.count) == s.counts,
        hands[s.seat(local, offset: 0)] == rack
      else { return false }
    } else if s.phase != .playing {
      return false
    }
    let seen = (s.reveal?.flatMap { $0 } ?? rack) + s.line.map { Tile($0[0], $0[1]) }
    return Set(seen).count == seen.count && Set(seen).isSubset(of: Tile.all)
  }
}

// Only the dealer owns a Table. It is never encoded on the network.
struct Dealer {
  let humans: [String]
  private(set) var state: PublicTable
  private var table: Table?
  private var deadline = 0.0
  private(set) var paused = false
  static func bots(_ o: Options) -> [String] { (o.humans..<o.format.size).map { "bot-\($0+1)" } }
  init(_ ids: [String], _ o: Options) {
    humans = ids
    state = PublicTable(options: o, seats: ids + Self.bots(o))
  }
  mutating func disconnect() { paused = true }
  func snapshot(_ id: String, now: Double) -> Snapshot {
    let i = state.seat(id, offset: 0)
    return Snapshot(
      state: state, recipient: id, rack: table?.hands[i] ?? [],
      legal: state.turn == i ? table?.humanMoves ?? [] : [],
      remaining: max(0, min(Double(state.options.seconds), deadline - now)))
  }
  mutating func receive(_ request: Request, from id: String, now: Double) -> Bool {
    guard !paused, request.stamp == state.stamp, humans.contains(id) else { return false }
    switch request.action {
    case .play(let move):
      guard state.phase == .playing, now < deadline, state.seats[state.turn] == id,
        let t = table, move.map({ t.humanMoves.contains($0) }) ?? t.moves.isEmpty
      else { return false }
      advance(move, now: now, automatic: false)
      return true
    case .ready:
      guard state.phase != .playing, state.ready.insert(id).inserted else { return false }
    case .deal:
      guard id == humans.first, state.phase != .playing, state.ready == Set(humans) else {
        return false
      }
      if state.phase == .finished { state.points = [0, 0] }
      let o = state.options
      var t = Table(
        o.format.size, o.format == .draw, duelSize: o.format == .full ? .fourteen : .seven,
        leader: state.phase == .result ? table?.winningSeat : nil)
      t.scoring = o.scoring
      state.stamp.hand = UUID()
      state.ready = []
      state.notice = ""
      publish(t, now: now)
    default:
      guard id == humans.first, state.editable else { return false }
      var seats = state.seats
      var options = state.options
      switch request.action {
      case .configure(let o):
        guard o.valid, o.humans == humans.count, o.friends == options.friends else { return false }
        if o.format.size != options.format.size { seats = humans + Self.bots(o) }
        options = o
      case .swap(let i, let j):
        guard seats.indices.contains(i), seats.indices.contains(j), i != j else { return false }
        seats.swapAt(i, j)
      case .rotate:
        guard seats.count == 4 else { return false }
        seats.insert(seats.removeLast(), at: 1)
      case .shuffle: seats.shuffle()
      default: return false
      }
      let stamp = state.stamp
      state = PublicTable(options: options, seats: seats, stamp: stamp)
      table = nil
    }
    state.stamp.sequence += 1
    return true
  }
  func botTurn(now: Double) -> (Stamp, Table)? {
    guard !paused, state.phase == .playing, now >= deadline, let t = table,
      !humans.contains(state.seats[t.turn]) else { return nil }
    return (state.stamp, t.observation)
  }
  mutating func finishBot(_ move: Move?, stamp: Stamp, now: Double) -> Bool {
    guard stamp == state.stamp, let (_, view) = botTurn(now: now),
      move.map({ view.moves.contains($0) }) ?? view.moves.isEmpty else { return false }
    advance(move, now: now, automatic: true)
    return true
  }
  mutating func tick(now: Double) -> Bool {
    guard !paused, state.phase == .playing, now >= deadline, let t = table else { return false }
    guard humans.contains(state.seats[t.turn]) else { return false }
    advance(t.moves.first, now: now, automatic: true)
    return true
  }
  private mutating func advance(_ move: Move?, now: Double, automatic: Bool) {
    guard var t = table else { return }
    let seat = t.turn
    t.play(move)
    if let winner = t.winner { state.points[winner] += t.award }
    publish(t, now: now)
    state.notice =
      (automatic && humans.contains(state.seats[seat]) ? "Tiempo agotado · " : "")
      + (t.log.last?.text ?? "")
    if t.done {
      if !t.comparison.isEmpty { state.notice += " · " + t.comparison }
      state.notice += " · \(t.finishName) · " + (t.winner == nil ? "Empate" : "+\(t.award)")
    }
    state.stamp.sequence += 1
  }
  private mutating func publish(_ t: Table, now: Double) {
    let deck = t.hands.flatMap { $0 } + t.stock + t.line.map { Tile($0[0], $0[1]) }
    precondition(deck.count == 28 && Set(deck) == Set(Tile.all))
    table = t
    state.phase =
      !t.done ? .playing : (state.points.max()! >= state.options.target ? .finished : .result)
    state.counts = t.hands.map(\.count)
    state.winningSeat = t.winningSeat
    state.turn = t.turn
    state.canDraw = !t.done && t.canDraw
    state.line = t.line
    state.leftCount = t.log.filter { $0.placedLeft == true }.count
    let placement = t.log.last { $0.move != nil }
    state.lastSeat = placement?.seat
    state.lastMove = placement?.move
    state.reveal = t.done ? t.hands : nil
    deadline = now + (humans.contains(state.seats[t.turn]) ? Double(state.options.seconds) : 1.4)
  }
}

enum Phrase: String, Codable, CaseIterable {
  case hello = "¡Saludos!"
  case nice = "¡Buena jugada!"
  case thanks = "Gracias"
  case luck = "¡Suerte!"
  case again = "¿Otra partida?"
  case bye = "Hasta pronto"
}
struct Conversation {
  var muted = Set<String>()
  private(set) var messages = [(String, Phrase)]()
  private var last = [String: Double]()
  mutating func accept(
    _ phrase: Phrase, from id: String, participants: Set<String>, restricted: Bool, now: Double
  ) -> Bool {
    guard !restricted, participants.contains(id), !muted.contains(id), now - (last[id] ?? -10) >= 1
    else { return false }
    last[id] = now
    messages.append((id, phrase))
    if messages.count > 60 { messages.removeFirst() }
    return true
  }
}
// Required envelope also partitions direct invitations, which bypass playerGroup.
struct Wire7: Codable {
  let dominoRD7: Packet
}
enum Packet: Codable {
  case hello
  case state(Snapshot)
  case command(Request)
  case chat(Phrase)
  case leave
}

// Match identity is derived from the GKMatch roster and the native invitation.
// A packet cannot nominate a dealer or claim a different Game Center identity.
struct Admission {
  let host: String
  let order: [String]
  init?(local: String, others: [String], inviter: String?, options: Options) {
    let ids = ([local] + others).sorted()
    guard (2...4).contains(ids.count), Set(ids).count == ids.count,
      ids.allSatisfy({ !$0.isEmpty && !$0.hasPrefix("bot-") }),
      inviter == nil || options.friends,
      inviter != nil || (options.valid && options.humans == ids.count)
    else { return nil }
    let leader = options.friends ? (inviter ?? local) : ids[0]
    guard ids.contains(leader), inviter != local else { return nil }
    host = leader
    order = [leader] + ids.filter { $0 != leader }
  }
}
