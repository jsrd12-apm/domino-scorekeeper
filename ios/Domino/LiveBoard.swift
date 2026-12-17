import SwiftUI

struct LiveBoard: View {
  let snap: Snapshot, name: (String) -> String, seconds: Int, act: (Action) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var selected: Tile?
  private var s: PublicTable { snap.state }
  private var mine: Int { s.seat(snap.recipient, offset: 0) }
  private var myTurn: Bool { s.turn == mine }
  var body: some View {
    GeometryReader { g in
      let wide = g.size.width > g.size.height
      if wide {
        HStack(spacing: 6) {
          surface
          controls.frame(width: min(320, g.size.width * 0.4))
        }
      } else {
        VStack(spacing: 6) {
          surface
          controls.frame(height: min(300, g.size.height * 0.46))
        }
      }
    }.padding(.horizontal, 6).onChange(of: s.stamp) { selected = nil }
  }
  private var surface: some View {
    GeometryReader { g in
      let side: CGFloat = s.seats.count == 4 ? 64 : 14
      let top = s.seats.count / 2
      ZStack {
        Rail()
        RoundedRectangle(cornerRadius: 16).fill(MesaColor.felt).padding(12)
        VStack(spacing: 6) {
          rack(top, width: max(100, g.size.width - 2 * side))
          HStack(spacing: 0) {
            if top == 2 { edge(3, height: g.size.height) }
            chain
            if top == 2 { edge(1, height: g.size.height) }
          }
        }.padding(.vertical, 17).padding(.horizontal, 14)
      }
    }
  }
  private func edge(_ i: Int, height: CGFloat) -> some View {
    rack(i, width: max(68, height - 104)).rotationEffect(.degrees(i == 1 ? -90 : 90)).frame(
      width: 56)
  }
  private func rack(_ offset: Int, width: CGFloat) -> some View {
    let seat = s.seat(snap.recipient, offset: offset)
    return Rack(
      liftIndex: nil, revealed: nil, name: name(s.seats[seat]), count: s.counts[seat],
      active: s.phase == .playing && s.turn == seat, last: s.lastSeat == seat, width: width,
      team: offset % 2 == 0 ? MesaColor.mint : MesaColor.gold
    )
    .lineLimit(1).accessibilityIdentifier("online-seat-\(offset)")
  }
  private var chain: some View {
    GeometryReader { g in
      let map = ChainLayout(line: s.line, leftCount: s.leftCount)
      let factor = max(
        1,
        min(
          34, (g.size.width - 8) / max(1, map.bounds.width),
          (g.size.height - 10) / max(1, map.bounds.height)))
      let latest = s.lastMove?.left == true ? 0 : s.line.count - 1
      let from = ((s.lastSeat ?? mine) - mine + s.seats.count) % s.seats.count
      let x: CGFloat =
        s.seats.count == 4 && from % 2 == 1 ? (from == 1 ? g.size.width : -g.size.width) : 0
      let y: CGFloat = x == 0 ? (from == 0 ? g.size.height : -g.size.height) : 0
      ZStack {
        ForEach(map.pieces, id: \.centerKey) { p in
          let v = s.line[p.index]
          Bone(
            a: v[p.reversed ? 1 : 0], b: v[p.reversed ? 0 : 1], size: factor, vertical: p.vertical,
            ring: p.index == latest ? MesaColor.gold : nil
          )
          .accessibilityLabel("Ficha en mesa \(v[0]) y \(v[1])")
          .position(
            x: g.size.width / 2 + (p.center.x - map.bounds.midX) * factor,
            y: g.size.height / 2 + (p.center.y - map.bounds.midY) * factor
          )
          .transition(reduce ? .identity : .offset(x: x, y: y))
        }
      }.frame(width: g.size.width, height: g.size.height)
        .animation(reduce ? nil : .easeOut(duration: 0.3), value: s.line.count)
    }
  }
  private var controls: some View {
    VStack(spacing: 4) {
      HStack {
        if s.phase == .playing {
          Text(myTurn ? "Tu turno" : name(s.seats[s.turn])).bold().lineLimit(1)
          Text("· \(seconds) s").monospacedDigit()
        } else {
          Text("Fin de la mano")
        }
        if let l = s.line.first, let r = s.line.last {
          Text("◀ \(l[0])  \(r[1]) ▶").foregroundStyle(.white)
        }
      }.foregroundStyle(MesaColor.mint)
      if let i = s.lastSeat, let tile = s.lastMove?.tile {
        Text(tile.placement(i == mine ? "Tú" : name(s.seats[i])))
          .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7).accessibilityIdentifier("lastMove")
      }
      Text(s.notice.isEmpty ? "Salida" : s.notice).foregroundStyle(MesaColor.gold).font(.caption)
        .lineLimit(1)
      GeometryReader { g in
        let columns = min(7, max(1, snap.rack.count))
        let rows = max(1, (snap.rack.count + columns - 1) / columns)
        let unit = max(
          5,
          min(
            40, (g.size.width - 4) / CGFloat(columns) - 6, (g.size.height / CGFloat(rows) - 8) / 2))
        VStack(spacing: 8) {
          ForEach(0..<rows, id: \.self) { row in
            HStack(spacing: 6) {
              ForEach(Array(snap.rack.dropFirst(row * columns).prefix(columns)), id: \.self) {
                tile in
                let legal = snap.legal.contains { $0.tile == tile }
                Button {
                  let ends = s.line.isEmpty ? [] : [s.line.first![0], s.line.last![1]]
                  if let move = Move.automaticEquivalentEnd(tile, legal: snap.legal, ends: ends, lastLeft: s.line.count == 1 ? false : s.lastMove?.left) {
                    selected = nil
                    act(.play(move))
                  } else {
                    selected = tile
                  }
                } label: {
                  Bone(
                    a: tile.a, b: tile.b, size: unit, vertical: true,
                    ring: selected == tile ? MesaColor.gold : legal ? MesaColor.mint : nil)
                  .frame(width: unit, height: unit * 2)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: unit, height: unit * 2, alignment: .center)
                .contentShape(Rectangle())
                .disabled(!legal)
                .accessibilityLabel(tile.label)
                .accessibilityIdentifier("own-\(tile.a)-\(tile.b)")
              }
            }
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
          .transaction { $0.animation = nil }
      }
      HStack {
        if s.phase != .playing {
          Text("Mostrando las fichas…")
        } else if myTurn {
          if snap.legal.isEmpty {
            Button(s.canDraw ? "Robar" : "Pasar") { act(.play(nil)) }
          } else if let selected {
            ForEach(snap.legal.filter { $0.tile == selected }, id: \.left) { m in
              Button(
                s.line.isEmpty ? "Salir con \(m.tile.label)" : m.left ? "Izquierda" : "Derecha"
              ) { act(.play(m)) }
            }
          } else {
            Text("Elige una ficha")
          }
        } else {
          Text("Al vencer el tiempo se juega automáticamente.")
        }
      }.font(.footnote).buttonStyle(.bordered).frame(minHeight: 40)
    }
  }
}
extension ChainLayout.Piece {
  fileprivate var centerKey: String { "\(center.x),\(center.y)" }
}

#if DEBUG
  // Local UI test only. No Game Center state or transport is substituted.
  struct OnlineLayoutTest: View {
    @State private var dealer = Dealer(["owner", "guest"], Options(humans: 2))
    var body: some View {
      VStack {
        Text("Prueba local")
        if dealer.state.phase == .lobby {
          Seating(
            s: dealer.state, local: "owner", host: "owner", name: { $0 }, photos: [:], act: { _ in }
          )
          Button("Probar fichas") {
            for id in dealer.humans {
              _ = dealer.receive(
                Request(stamp: dealer.state.stamp, action: .ready), from: id, now: 0)
            }
            _ = dealer.receive(
              Request(stamp: dealer.state.stamp, action: .deal), from: "owner", now: 0)
          }
        } else {
          LiveBoard(
            snap: dealer.snapshot("owner", now: 0), name: { $0 }, seconds: 30, act: { _ in })
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity).background(MesaColor.night)
    }
  }
#endif
