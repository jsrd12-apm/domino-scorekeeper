import SwiftUI

struct Training: Codable {
  var seats = 4, draw = false, levels = [0, 1, 2, 1], tips = true
  var table: Table?, previous: Table?, past = [Table]()
  var totals = [0, 0]
  mutating func deal() {
    if let table, table.done {
      past.insert(table, at: 0)
      if let i = table.winner { totals[i] += table.award }
    }
    previous = nil
    table = Table(seats, draw)
  }
  mutating func leave() {
    if let table, table.done { past.insert(table, at: 0) }
    table = nil
    previous = nil
    totals = [0, 0]
  }
}
struct Practice: View {
  @StateObject var saved = Saved(
    CommandLine.arguments.contains("-testDomino")
      ? "test-practica" + (UUID(uuidString: CommandLine.arguments.last ?? "") ?? UUID()).uuidString
      : "practica", Training())
  @State var hint = ""
  @State var exit = false
  @State var review = false
  @State var sideTile: Tile?
  let levels = ["Principiante", "Intermedio", "Avanzado", "Experto", "Maestro"]
  var body: some View {
    NavigationStack {
      Group {
        if let t = saved.value.table {
          board(t)
            .task(id: t.log.count) {
              guard t.turn != 0 && !t.done else { return }
              let level = saved.value.levels[t.turn]
              try? await Task.sleep(for: .milliseconds(500))
              guard !Task.isCancelled else { return }
              let move = await Task.detached { t.choose(level) }.value
              guard !Task.isCancelled, saved.value.table?.log.count == t.log.count else { return }
              saved.value.table?.play(move)
            }
            .toolbar {
              ToolbarItem(placement: .topBarLeading) { Button("Salir") { exit = true } }
              ToolbarItem(placement: .topBarTrailing) { Button("Repasar") { review = true } }
            }
            .sheet(isPresented: $review) { Review(table: t) }
            .confirmationDialog(
              "¿Salir de la mesa y reiniciar el marcador?", isPresented: $exit,
              titleVisibility: .visible
            ) {
              Button("Salir", role: .destructive) {
                hint = ""
                saved.value.leave()
              }
            }
            .confirmationDialog(
              "Elige extremo",
              isPresented: Binding(get: { sideTile != nil }, set: { if !$0 { sideTile = nil } }),
              titleVisibility: .visible
            ) {
              ForEach(t.moves.filter { $0.tile == sideTile }, id: \.left) { m in
                Button(m.left ? "Izquierda" : "Derecha") { play(t, m) }
              }
            }
        } else {
          config
        }
      }.navigationTitle("Práctica").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top) {
          if saved.error { Text("Error de almacenamiento").foregroundStyle(.red) }
        }
    }
  }
  var config: some View {
    Form {
      Section("Mesa") {
        Picker("Jugadores", selection: $saved.value.seats) {
          Text("1 contra 1").tag(2)
          Text("2 contra 2").tag(4)
        }.pickerStyle(.segmented)
        if saved.value.seats == 2 { Toggle("Robar hasta poder jugar", isOn: $saved.value.draw) }
      }
      Section("Dificultad") {
        if saved.value.seats == 4 {
          level("Mi compañero", 2)
          level("Rival 1", 1)
          level("Rival 2", 3)
        } else {
          level("Rival", 1)
        }
        Toggle("Pistas", isOn: $saved.value.tips)
      }
      Section {
        Button("Empezar partida") { saved.value.deal() }.font(.headline)
      } footer: {
        Text(
          "Siete fichas por jugador. Sale el doble mayor o, si no hay dobles, la ficha de mayor valor. En tranca gana el equipo con menos puntos. Se anotan los puntos del rival."
        )
      }
      if !saved.value.past.isEmpty {
        Section("Entrenamiento · \(saved.value.past.count) manos") {
          Text(
            "Ganadas: \(saved.value.past.filter{$0.winner==0}.count) · Empates: \(saved.value.past.filter{$0.winner==nil}.count)"
          )
          ForEach(saved.value.past.indices.prefix(20), id: \.self) { i in
            let t = saved.value.past[i]
            NavigationLink(result(t)) { Review(table: t) }
          }
        }
      }
    }
  }
  func level(_ name: String, _ i: Int) -> some View {
    Picker(name, selection: $saved.value.levels[i]) {
      ForEach(levels.indices, id: \.self) { n in Text(levels[n]).tag(n) }
    }
  }
  func result(_ t: Table) -> String {
    if let i = t.winner { return (i == 0 ? "Victoria" : "Derrota") + " · \(t.award) puntos" }
    return "Empate"
  }
  func total(_ i: Int, _ t: Table) -> Int { saved.value.totals[i] + (t.winner == i ? t.award : 0) }
  func board(_ t: Table) -> some View {
    ScrollView {
      VStack(spacing: 14) {
        Text("Nosotros  \(total(0,t))     ·     \(total(1,t))  Ellos").font(.title3.bold())
        HStack {
          ForEach(1..<t.count, id: \.self) { i in
            VStack {
              Text(t.names[i])
              Text("\(t.hands[i].count) fichas").bold()
            }.font(.subheadline).frame(maxWidth: .infinity).padding(.vertical, 8).background(
              t.turn == i && !t.done ? .white.opacity(0.25) : .clear,
              in: RoundedRectangle(cornerRadius: 10))
          }
        }
        if t.line.isEmpty {
          Text("Salida").frame(height: 90)
        } else {
          Text("← \(t.ends[0])   Extremos   \(t.ends[1]) →").bold()
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 61), spacing: 2)], spacing: 5) {
            ForEach(t.line.indices, id: \.self) { i in
              Bone(a: t.line[i][0], b: t.line[i][1], size: 29)
            }
          }
        }
        if t.draw { Text("Pozo · \(t.stock.count)").font(.caption) }
        if let last = t.log.last { Text(t.names[last.seat] + " · " + last.text).font(.callout) }
        Text(t.done ? result(t) : (t.turn == 0 ? "Tu turno" : "Juega " + t.names[t.turn])).font(
          .title2.bold())
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 45), spacing: 5)]) {
          ForEach(t.hands[0], id: \.self) { tile in
            let choices = t.turn == 0 ? t.moves.filter { $0.tile == tile } : []
            Button {
              if choices.count == 2 { sideTile = tile } else if let m = choices.first { play(t, m) }
            } label: {
              Bone(a: tile.a, b: tile.b, size: 39, vertical: true)
            }
            .accessibilityLabel("Ficha \(tile.a) y \(tile.b)")
            .disabled(choices.isEmpty).opacity(choices.isEmpty && !t.done ? 0.55 : 1)
          }
        }
        if t.done {
          Button("Siguiente mano") {
            hint = ""
            saved.value.deal()
          }.buttonStyle(.borderedProminent)
        } else {
          if !hint.isEmpty { Text(hint).font(.callout.bold()).foregroundStyle(.yellow) }
          HStack {
            if t.turn == 0 && t.moves.isEmpty {
              Button(t.canDraw ? "Robar" : "Pasar") { play(t, nil) }.buttonStyle(.borderedProminent)
            }
            if saved.value.tips && t.turn == 0 && !t.moves.isEmpty {
              Button("Ver pista") {
                if let m = t.choose(2) { hint = m.label + " · " + t.explain(m) }
              }
            }
            if saved.value.previous != nil {
              Button("Deshacer") {
                saved.value.table = saved.value.previous
                saved.value.previous = nil
                hint = ""
              }
            }
          }.buttonStyle(.bordered).tint(.white)
        }
      }.padding().frame(maxWidth: .infinity)
    }.foregroundStyle(.white).background(Color(red: 0.025, green: 0.29, blue: 0.21))
  }
  func play(_ t: Table, _ m: Move?) {
    guard t.turn == 0 else { return }
    saved.value.previous = t
    var tip: String?
    if let m, t.moves.count > 1, let pick = t.choose(2) {
      tip = (pick == m ? "Coincide · " : "Alternativa · ") + pick.label + " " + t.explain(pick)
    }
    saved.value.table?.play(m, tip: tip)
    hint = ""
  }
}
struct Bone: View {
  let a: Int, b: Int, size: CGFloat
  var vertical = false
  var body: some View {
    let layout =
      vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
    layout {
      half(a)
      Rectangle().fill(.brown).frame(width: vertical ? size : 1, height: vertical ? 1 : size)
      half(b)
    }.background(paper, in: RoundedRectangle(cornerRadius: 5)).shadow(radius: 2, y: 1)
  }
  func half(_ n: Int) -> some View {
    let dots = [
      [Int](), [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8],
    ]
    return ZStack {
      ForEach(dots[n], id: \.self) { k in
        Circle().fill(.black).frame(width: size * 0.18, height: size * 0.18).offset(
          x: CGFloat(k % 3 - 1) * size * 0.28, y: CGFloat(k / 3 - 1) * size * 0.28)
      }
    }.frame(width: size, height: size)
  }
}
struct Review: View {
  let table: Table
  var body: some View {
    List {
      if table.done {
        Section("Puntos restantes") { Text("Nosotros \(table.pips(0)) · Ellos \(table.pips(1))") }
      }
      Section("Jugadas") {
        ForEach(table.log.indices, id: \.self) { i in
          let step = table.log[i]
          VStack(alignment: .leading) {
            Text("\(i+1). \(table.names[step.seat]) · \(step.text)").bold()
            if let tip = step.tip { Text(tip).font(.callout).foregroundStyle(.secondary) }
          }
        }
      }
    }
  }
}
