import SwiftUI

private struct MapPiece: Identifiable {
  let id: Tile, point: CGPoint, unit: CGFloat, piece: ChainLayout.Piece
}

// Fit both practice and online chains using the same fixed-size touch targets.
struct FittedChain {
  let unit: CGFloat, centers: [CGPoint], ends: [CGPoint]
  init(_ chain: ChainLayout, in area: CGRect) {
    let b = chain.bounds
    // Include the two touch targets in the fitted rectangle, even when the
    // current end is the tile at the bend. Leave the hit area unscaled.
    func extent(_ u: CGFloat) -> CGRect {
      var rect = b.applying(CGAffineTransform(scaleX: u, y: u))
      for i in chain.tips.indices {
        let tip = chain.tips[i]
        let dir = chain.directions[i]
        let x = tip.x * u + dir.x * 23
        let y = tip.y * u + dir.y * 23
        rect = rect.union(CGRect(x: x - 23, y: y - 23, width: 46, height: 46))
      }
      return rect
    }
    var u: CGFloat = 0
    var high: CGFloat = 36
    for _ in 0..<12 {
      let mid = (u + high) / 2
      let rect = extent(mid)
      if rect.width <= area.width && rect.height <= area.height { u = mid } else { high = mid }
    }
    u = max(1, u)
    unit = u
    let box = extent(u)
    let origin = CGPoint(x: area.midX - box.midX, y: area.midY - box.midY)
    func point(_ pos: CGPoint) -> CGPoint {
      CGPoint(x: origin.x + u * pos.x, y: origin.y + u * pos.y)
    }
    centers = chain.pieces.map { point($0.center) }
    ends = chain.tips.indices.map { i in
      let p = point(chain.tips[i])
      return CGPoint(x: p.x + chain.directions[i].x * 23, y: p.y + chain.directions[i].y * 23)
    }
  }
}

struct TableEnd: View {
  let value: Int, live: Bool, color: Color
  var body: some View {
    Text(String(value)).font(.system(size: live ? 20 : 14, weight: .bold, design: .rounded))
      .foregroundStyle(live ? MesaColor.night : .white.opacity(0.9))
      .frame(width: live ? 44 : 26, height: live ? 44 : 26)
      .background(live ? color : MesaColor.night.opacity(0.52), in: Circle())
      .overlay(Circle().strokeBorder(live ? .white : .white.opacity(0.4), lineWidth: live ? 2 : 1))
      .shadow(color: live ? color.opacity(0.55) : .clear, radius: 6)
      .frame(width: 46, height: 46).contentShape(Circle())
  }
}

// All hit targets, drag previews and tiles use the same table coordinates.
private struct BoardMap {
  let wood: CGRect, tray: CGRect, actions: CGRect
  let pieces: [MapPiece], ends: [CGPoint], columns: Int, unit: CGFloat
  init(_ t: Table, _ size: CGSize) {
    let w = size.width
    let h = size.height
    let horizontal = w > h * 1.35
    let n = max(1, t.hands[0].count)
    let cols = horizontal && n <= 8 ? 4 : 7
    columns = cols
    let rows = ceil(CGFloat(n) / CGFloat(cols))
    let side = horizontal ? min(300, w * 0.4) : w
    let actionHeight: CGFloat = 114
    let handHeight = min(horizontal ? h - actionHeight - 4 : h * 0.30, rows * 95 + 10)
    unit = max(12, min(40, (side - 24) / CGFloat(cols) - 9, (handHeight - 10) / rows / 2 - 6))
    let hand = CGRect(x: w - side, y: h - handHeight, width: side, height: handHeight)
    tray = hand
    actions = CGRect(x: hand.minX, y: hand.minY - actionHeight, width: side, height: actionHeight)
    let frame = CGRect(
      x: 6, y: 4, width: (horizontal ? w - side : w) - 12,
      height: (horizontal ? h : hand.minY - actionHeight) - 8)
    wood = frame
    let inset: CGFloat = t.count == 4 ? (frame.height < 240 ? 54 : 69) : 14
    let area = CGRect(
      x: frame.minX + inset, y: frame.minY + (frame.height < 240 ? 51 : 74),
      width: max(96, frame.width - 2 * inset),
      height: max(70, frame.height - (frame.height < 240 ? 89 : 124)))
    guard !t.line.isEmpty else {
      pieces = []
      ends = [CGPoint(x: area.midX, y: area.midY)]
      return
    }
    let radius: CGFloat = max(3.5, min(13, floor(area.width / (horizontal ? 40 : 68)) + 0.5))
    let chain = ChainLayout(t, radius: radius)
    let fit = FittedChain(chain, in: area)
    pieces = chain.pieces.enumerated().map { i, p in
      let pair = t.line[p.index]
      return MapPiece(id: Tile(pair[0], pair[1]), point: fit.centers[i], unit: fit.unit * 0.94, piece: p)
    }
    ends = fit.ends
  }
  func handPoint(_ i: Int, count: Int) -> CGPoint {
    let row = i / columns
    let col = i % columns
    let rowCount = min(columns, count - row * columns)
    let dy = CGFloat(row) - floor(CGFloat(count - 1) / CGFloat(columns)) * 0.5
    let dx = CGFloat(col) - CGFloat(rowCount - 1) * 0.5
    return CGPoint(x: tray.midX + dx * (unit + 9), y: tray.midY + dy * (2 * unit + 12))
  }
}

private struct Lift {
  let tile: Tile, point: CGPoint
}

struct PracticeBoard: View {
  let table: Table, flight: BotFlight?
  let decision: Decision?
  let holding: Bool
  private var showingSeat: Int { holding ? (table.log.last?.seat ?? table.turn) : table.turn }
  let totals: [Int], tips: Bool, canUndo: Bool, result: String
  let play: (Move?) -> Void, undo: () -> Void, deal: () -> Void
  @State private var selected: Tile?
  @State private var hint: Move?
  @GestureState private var drag: Lift?
  @Environment(\.accessibilityReduceMotion) private var reduce
  private var mine: Bool { !holding && table.turn == 0 && !table.done }
  private var legal: [Move] { mine ? table.moves : [] }
  private var focus: Tile? { drag?.tile ?? selected ?? hint?.tile }
  private var status: String {
    if holding, let step = table.log.last {
      return table.names[step.seat] + " · " + (step.move?.tile.label ?? step.text)
    }
    if table.done { return result }
    if !mine { return "Juega " + table.names[table.turn] }
    return "Tu turno"
  }
  private var guidance: String {
    if let hint, focus == hint.tile { return decision?.advice(table) ?? "" }
    if selected != nil || drag != nil {
      return table.line.isEmpty
        ? "Coloca la ficha en el centro" : "Toca un extremo o arrastra la ficha"
    }
    if mine && legal.isEmpty {
      return table.canDraw ? "Sin jugada · Roba del pozo" : "Sin jugada · Pasa el turno"
    }
    return ""
  }
  private func clear() {
    selected = nil
    hint = nil
  }
  private func choose(_ tile: Tile) {
    let moves = legal.filter { $0.tile == tile }
    guard !moves.isEmpty else { return }
    if let automatic = table.automaticEnd(for: tile) ?? (moves.count == 1 ? moves[0] : nil) {
      clear()
      play(automatic)
      return
    }
    if hint?.tile != tile { hint = nil }
    selected = selected == tile ? nil : tile
  }
  private func target(_ move: Move, _ map: BoardMap) -> CGPoint {
    map.ends[table.line.isEmpty || move.left ? 0 : 1]
  }
  private func hit(_ tile: Tile, _ point: CGPoint, _ map: BoardMap) -> Move? {
    let options = legal.filter { $0.tile == tile }
    func distance(_ m: Move) -> CGFloat {
      let p = target(m, map)
      return hypot(point.x - p.x, point.y - p.y)
    }
    guard let nearest = options.min(by: { distance($0) < distance($1) }),
      distance(nearest) <= 39
    else { return nil }
    return nearest
  }
  var body: some View {
    VStack(spacing: 0) {
      scoreboard
      GeometryReader { proxy in
        // SwiftUI can propose a zero-sized tab during navigation.
        if proxy.size.width >= 240, proxy.size.height >= 160 {
          let map = BoardMap(flight?.landing ?? table, proxy.size)
          ZStack(alignment: .topLeading) {
            Rail().frame(width: map.wood.width, height: map.wood.height)
              .position(x: map.wood.midX, y: map.wood.midY)
            seats(map)
            chain(map)
            if flight == nil && !table.done { targets(map) }
            controls.frame(width: map.actions.width, height: map.actions.height)
              .position(x: map.actions.midX, y: map.actions.midY)
            rack(map)
            if let drag {
              Bone(
                a: drag.tile.a, b: drag.tile.b, size: map.unit, vertical: true, ring: MesaColor.gold
              )
              .position(x: drag.point.x, y: drag.point.y - map.unit * 1.2)
              .allowsHitTesting(false).accessibilityHidden(true)
            }
          }.frame(width: proxy.size.width, height: proxy.size.height)
            .overlayPreferenceValue(Takeoff.self) { anchor in
              if let anchor, let flight,
                let item = map.pieces.first(where: { $0.id == flight.move.tile })
              {
                GeometryReader { geo in
                  SlidingBone(flight: flight, item: item, source: geo[anchor])
                    .id(flight.id)
                }.allowsHitTesting(false)
              }
            }
            .coordinateSpace(name: "mesa")
        }
      }
    }.foregroundStyle(.white).background(MesaColor.night.ignoresSafeArea())
      .onChange(of: table.log.count) { _, _ in clear() }
  }
  private var scoreboard: some View {
    HStack(spacing: 7) {
      Text(table.count == 4 ? "Nosotros" : "Tú").frame(maxWidth: .infinity, alignment: .trailing)
      Text("\(totals[0])").foregroundStyle(MesaColor.mint).font(.title2.bold())
      Text("Tu mano · \(table.remaining(0)) pts").font(.caption.bold())
        .padding(.horizontal, 8).padding(.vertical, 5).background(MesaColor.felt, in: Capsule())
        .accessibilityIdentifier("ownPips")
      Text("\(totals[1])").foregroundStyle(MesaColor.gold).font(.title2.bold())
      Text(table.count == 4 ? "Ellos" : "Rival").frame(maxWidth: .infinity, alignment: .leading)
    }.font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7).monospacedDigit().padding(.vertical, 4)
  }
  private func seats(_ map: BoardMap) -> some View {
    let w = map.wood
    let small = w.height < 240
    return ForEach(1..<table.count, id: \.self) { i in
      let seat = table.seats[i]
      let top = seat == .top || seat == .opponent
      let right = seat == .right
      let shift: CGFloat = small ? 33 : 42
      Rack(
        liftIndex: flight?.seat == i ? flight?.index : nil,
        revealed: table.done ? table.hands[i] : nil,
        name: table.names[i], count: table.hands[i].count, active: !holding && table.turn == i && !table.done,
        last: holding && showingSeat == i,
        width: top ? min(266, w.width - 80) : min(155, w.height - 50),
        team: i == 2 ? MesaColor.mint : MesaColor.gold
      )
      .opacity((table.done && !holding) || mine || i == showingSeat ? 1 : 0.65)
      .scaleEffect(small ? 0.76 : 1)
      .rotationEffect(.degrees(top ? 0 : right ? -90 : 90))
      .position(
        x: top ? w.midX : right ? w.maxX - shift : w.minX + shift, y: top ? w.minY + shift : w.midY
      )
      .accessibilityIdentifier("seat-\(i)")
    }
  }
  private func chain(_ map: BoardMap) -> some View {
    let display = flight?.landing ?? table
    let last = display.log.last?.placedLeft.map { $0 ? 0 : display.line.count - 1 }
    return ForEach(map.pieces.filter { $0.id != flight?.move.tile }) { item in
      let p = item.piece
      let nums = display.line[p.index]
      Bone(
        a: nums[p.reversed ? 1 : 0], b: nums[p.reversed ? 0 : 1], size: item.unit,
        vertical: p.vertical,
        ring: last == p.index && (holding || table.log.last?.seat == 0) && flight == nil && focus == nil ? MesaColor.gold : nil
      )
      .position(item.point)
      .transition(.identity)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Ficha en mesa \(nums[0]) y \(nums[1])")
    }.animation(reduce ? nil : .easeOut(duration: 0.32), value: display.line.count)
  }
  @ViewBuilder
  private func targets(_ map: BoardMap) -> some View {
    if table.line.isEmpty {
      let first = legal.first
      Button {
        if let first {
          clear()
          play(first)
        }
      } label: {
        Text("Salida").font(.headline).foregroundStyle(
          focus != nil ? MesaColor.night : .white.opacity(0.7)
        )
        .frame(width: 96, height: 54)
        .background(focus != nil ? MesaColor.gold : Color.clear, in: Capsule())
        .overlay(
          Capsule().stroke(.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
      }.disabled(first == nil || focus == nil).position(map.ends[0])
    } else {
      ForEach(0..<2, id: \.self) { i in
        let option = legal.first { $0.tile == focus && $0.left == (i == 0) }
        let preferred = option != nil && hint == option
        let hovered = drag.map { option != nil && hit($0.tile, $0.point, map) == option } ?? false
        let color = preferred || hovered ? MesaColor.gold : MesaColor.mint
        Button {
          if let option {
            clear()
            play(option)
          }
        } label: {
          TableEnd(value: table.ends[i], live: option != nil, color: color)
            .scaleEffect(hovered ? 1.1 : 1)
        }.buttonStyle(.plain).disabled(option == nil)
          .accessibilityLabel(
            "Extremo \(i+1), \(table.ends[i])" + (preferred ? ", recomendado" : "")
          )
          .accessibilityIdentifier("end-\(i)").position(map.ends[i])
      }
    }
  }
  private var lastPlay: some View {
    let step = table.log.last { $0.move != nil }
    let label =
      step.flatMap { event in event.move?.tile.placement(event.seat == 0 ? "Tú" : "Jugador \(event.seat+1)") }
      ?? "Primera jugada"
    return HStack(spacing: 6) {
      if step != nil { Circle().fill(MesaColor.gold).frame(width: 7, height: 7) }
      Text(label).bold().accessibilityIdentifier("lastMove")
      if table.draw { Text("· Pozo \(table.stock.count)") }
    }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
      .padding(.horizontal, 12).padding(.vertical, 5).background(
        .black.opacity(0.26), in: Capsule()
      )

  }
  private var controls: some View {
    VStack(spacing: 2) {
      HStack(spacing: 10) {
        if holding || (!mine && !table.done) {
          let seat = table.seats[showingSeat]
          let arrow = seat == .right ? "arrow.right.circle.fill"
            : seat == .left ? "arrow.left.circle.fill" : "arrow.up.circle.fill"
          HStack(spacing: 8) {
            Image(systemName: arrow).accessibilityHidden(true)
            Text(status).lineLimit(1).minimumScaleFactor(0.68)
          }.font(.title3.bold()).foregroundStyle(MesaColor.night)
            .padding(.horizontal, 14).frame(height: 38)
            .background(holding ? MesaColor.gold : MesaColor.mint, in: Capsule())
        } else {
          Text(status).font(.headline).lineLimit(1).minimumScaleFactor(0.66)
        }
        Spacer(minLength: 0)
        if table.done && !holding {
          Button("Siguiente mano") {
            clear()
            deal()
          }.buttonStyle(.borderedProminent).tint(MesaColor.felt)
        } else {
          if mine && legal.isEmpty {
            Button(table.canDraw ? "Robar" : "Pasar") {
              clear()
              play(nil)
            }
            .buttonStyle(.borderedProminent).tint(MesaColor.felt)
          } else if tips && mine {
            Button {
              selected = nil
              hint = hint == nil ? decision?.move : nil
            } label: {
              Label(hint == nil ? "Ver pista" : "Ocultar", systemImage: "lightbulb.fill")
                .foregroundStyle(MesaColor.night).padding(.horizontal, 11).frame(height: 38)
                .background(MesaColor.gold, in: Capsule()).frame(minHeight: 44)
            }.disabled(decision == nil).accessibilityIdentifier("hint")
          }
          if canUndo && !table.done {
            Button {
              clear()
              undo()
            } label: {
              Image(systemName: "arrow.uturn.backward").frame(width: 42, height: 42)
            }.accessibilityLabel("Deshacer")
          }
        }
      }.frame(height: 44).font(.subheadline.bold()).buttonStyle(.plain)
      lastPlay
      if table.done {
        Text(table.tally).font(.subheadline.bold())
          .foregroundStyle(table.winner == 0 ? MesaColor.mint : MesaColor.gold)
          .lineLimit(2).minimumScaleFactor(0.72).accessibilityIdentifier("tally")
      } else if !guidance.isEmpty {
        Text(guidance).font(.subheadline.weight(.medium)).foregroundStyle(
          hint == nil ? MesaColor.mint : MesaColor.gold
        )
        .frame(maxWidth: .infinity, alignment: .leading).lineLimit(2).minimumScaleFactor(0.75)
        .accessibilityIdentifier("advice")
      } else if !table.done {
        HStack(spacing: 6) {
          Circle().fill(mine ? MesaColor.mint : MesaColor.gold).frame(width: 7, height: 7)
          Text(mine ? "Toca o arrastra una ficha marcada" : "Tu mano")
          Spacer()
        }.font(.footnote).foregroundStyle(.white.opacity(0.78))
      }
    }.padding(.horizontal, 18)
  }
  private func rack(_ map: BoardMap) -> some View {
    let hand = table.hands[0]
    return ForEach(hand, id: \.self) { tile in
      let i = hand.firstIndex(of: tile) ?? 0
      let allowed = legal.contains { $0.tile == tile }
      let chosen = tile == focus
      let ring: Color? = chosen ? MesaColor.gold : allowed ? MesaColor.mint : nil
      Bone(a: tile.a, b: tile.b, size: map.unit, vertical: true, ring: ring)
        .opacity(drag?.tile == tile ? 0.25 : (mine && !allowed ? 0.64 : 1))
        .offset(y: chosen ? -7 : 0)
        .frame(width: map.unit + 9, height: map.unit * 2 + 10).contentShape(Rectangle())
        .onTapGesture { choose(tile) }
        .simultaneousGesture(dragTile(tile, map))
        .allowsHitTesting(allowed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ficha \(tile.a) y \(tile.b)")
        .accessibilityValue(chosen ? "Seleccionada" : allowed ? "Jugable" : "No jugable")
        .accessibilityIdentifier("tile-\(tile.a)-\(tile.b)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { choose(tile) }
        .position(map.handPoint(i, count: hand.count))
    }
  }
  private func dragTile(_ tile: Tile, _ map: BoardMap) -> some Gesture {
    DragGesture(minimumDistance: 8, coordinateSpace: .named("mesa"))
      .updating($drag) { value, state, _ in state = Lift(tile: tile, point: value.location) }
      .onEnded { value in
        if let m = hit(tile, value.location, map) {
          clear()
          play(m)
        } else {
          if hint?.tile != tile { hint = nil }
          selected = tile
        }
      }
  }
}

// The projected table determines the exact landing angle and position,
// including doubles, bends, and moves that rescale the rest of the chain.
struct BotFlight: Identifiable {
  static let duration = 1.25
  let id = UUID()
  let step: Int, seat: Int, index: Int, move: Move, landing: Table
  init(_ table: Table, _ move: Move) {
    step = table.log.count
    seat = table.turn
    index = table.hands[table.turn].firstIndex(of: move.tile) ?? 0
    self.move = move
    var next = table
    next.play(move)
    landing = next
  }
}

private struct SlidingBone: View {
  let flight: BotFlight, item: MapPiece, source: CGRect
  @State private var start = Date()
  private func smooth(_ value: CGFloat) -> CGFloat {
    let u = min(1, max(0, value))
    return u * u * (3 - 2 * u)
  }
  var body: some View {
    TimelineView(.animation) { clock in
      let t = CGFloat(min(1, max(0, clock.date.timeIntervalSince(start) / BotFlight.duration)))
      let pull = smooth(t / 0.32)
      let travel = smooth((t - 0.23) / 0.77)
      let arc = sin(t * .pi)
      let flip = smooth((t - 0.22) / 0.43)
      let seat = flight.landing.seats[flight.seat]
      let heading: CGFloat = seat == .right ? -90 : seat == .left ? 90 : 0
      let end: CGFloat = item.piece.vertical ? 0 : (heading == 90 ? 90 : -90)
      let angle = heading + (end - heading) * travel
      let base = min(source.width, source.height)
      let size = base + (item.unit - base) * travel + arc * 12
      let nums = flight.landing.line[item.piece.index]
      let swap = item.piece.reversed != (end == 90)
      let lift = base * 3.4 * pull * (1 - travel)
      let x = source.midX + (item.point.x - source.midX) * travel
        + (seat == .right ? -lift : seat == .left ? lift : 0)
      let y = source.midY + (item.point.y - source.midY) * travel
        + (heading == 0 ? lift : 0)
      ZStack {
        if flip < 0.5 {
          TileBack(s: size)
        } else {
          Bone(a: nums[swap ? 1 : 0], b: nums[swap ? 0 : 1], size: size, vertical: true)
        }
      }
      .rotation3DEffect(
        .degrees(Double((flip < 0.5 ? flip : flip - 1) * 180)), axis: (x: 0, y: 1, z: 0)
      )
      .rotationEffect(.degrees(Double(angle)))
      .shadow(color: .black.opacity(0.48), radius: arc * 7, y: arc * 7)
      .position(x: x, y: y)
      .accessibilityHidden(true)
    }
  }
}
