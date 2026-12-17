import SwiftUI

struct Entry: View {
  @Binding var b: Book
  @Environment(\.dismiss) var close
  @FocusState var focused: Bool
  var body: some View {
    NavigationStack {
      if let original = b.draft {
        let h = Binding<Hand>(
          get: { b.draft ?? original }, set: { if b.draft != nil { b.draft = $0 } })
        Form {
          Section {
            Picker("Equipo", selection: h.side) {
              ForEach(0..<2, id: \.self) { i in Text(b.game.names[i]).tag(i) }
            }.menuSegments()
            TextField("Puntos", text: h.points).keyboardType(.numberPad).focused($focused).font(
              .largeTitle.bold()
            ).multilineTextAlignment(.center)
          }
          if b.game.rules.hasPasses {
            ForEach(0..<2, id: \.self) { i in
              Section(b.game.names[i]) {
                if b.game.rules.salidaEnabled {
                  Stepper(
                    "Pase de salida +\(b.game.rules.extra) × \(h.wrappedValue.extras[i])",
                    value: h.extras[i], in: 0...20)
                }
                if b.game.rules.corridoEnabled {
                  Stepper(
                    "Paso corrido +\(b.game.rules.paso) × \(h.wrappedValue.pasos[i])",
                    value: h.pasos[i], in: 0...20)
                }
              }.foregroundStyle(ink[i])
            }
          }
          if b.editing != nil {
            Button("Eliminar jugada", role: .destructive) {
              if let i = b.editing { b.game.hands.remove(at: i) }
              b.cancel()
              close()
            }
          }
        }.menuSurface().scrollDismissesKeyboard(.interactively)
          .safeAreaInset(edge: .bottom) {
            if let issue = b.issue(h.wrappedValue) {
              Text(issue).foregroundStyle(.secondary).padding(6)
            } else {
              Button {
                b.commit()
                close()
              } label: {
                Text(action(h.wrappedValue)).bold().frame(maxWidth: .infinity, minHeight: 32)
              }.buttonStyle(.borderedProminent).padding(.horizontal)
            }
          }.navigationTitle(b.editing == nil ? "Anotar" : "Corregir").navigationBarTitleDisplayMode(
            .inline
          )
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button("Cancelar") {
                b.cancel()
                close()
              }
            }
          }
          .onAppear { focused = true }
      }
    }
  }
  func action(_ h: Hand) -> String {
    let r = b.game.rules
    return "Guardar · "
      + (0...1).filter { h.value($0, r) > 0 }.map { "\(b.game.names[$0]) +\(h.value($0,r))" }
      .joined(separator: " / ")
  }
}
struct Teams: View {
  @Binding var g: Game
  @Environment(\.dismiss) var close
  var body: some View {
    NavigationStack {
      Form {
        ForEach(0..<2, id: \.self) { i in
          Section("Equipo \(i+1)") {
            TextField("Equipo", text: $g.names[i]).bold().foregroundStyle(ink[i])
            ForEach(0..<2, id: \.self) { j in
              TextField("Jugador \(j+1) (opcional)", text: $g.players[2 * i + j])
            }
          }
        }
      }.menuSurface().navigationTitle("Equipos").toolbar { Button("Listo") { close() } }.onDisappear {
        for i in 0...1 where g.names[i].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          g.names[i] = i == 0 ? "Nosotros" : "Ellos"
        }
      }
    }
  }
}
struct Setup: View {
  @Binding var b: Book
  @Binding var r: Rules
  @Environment(\.dismiss) var close
  @State var confirm = false
  @State var rotating = false
  @State var roster = ["", "", "", ""]
  var clean: [String] { roster.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
  var body: some View {
    NavigationStack {
      Form {
        Picker("Meta rápida", selection: $r.target) {
          ForEach([100, 150, 200, 250], id: \.self) { Text(String($0)).tag($0) }
          if ![100, 150, 200, 250].contains(r.target) { Text(String(r.target)).tag(r.target) }
        }.menuSegments()
        Toggle("Torneo · rotar parejas", isOn: $rotating)
        if rotating {
          Section("Cuatro jugadores · tres partidas") {
            ForEach(0..<4, id: \.self) { i in TextField("Jugador \(i+1)", text: $roster[i]) }
          }
        }
        Stepper("Meta · \(r.target)", value: $r.target, in: 50...500)
        if !rotating {
          Picker("Formato", selection: $r.best) {
            Text("Única").tag(1)
            ForEach([3, 5, 7, 9], id: \.self) { Text("Mejor de \($0)").tag($0) }
          }
        }
        Section("Pases permitidos") {
          passRule("Pase de salida", $r.salidaEnabled, $r.extra, 1...50)
          passRule("Paso corrido", $r.corridoEnabled, $r.paso, 5...100)
          if r.hasPasses { Toggle("Limitar los pases a la meta", isOn: $r.strict) }
        }
        Button("Empezar") {
          if b.game.rotation != nil || (!b.game.hands.isEmpty && b.game.winner == nil)
            || b.draft != nil
            || (b.game.prior != [0, 0] && !b.game.complete)
            || (b.game.winner != nil && !b.game.complete)
          {
            confirm = true
          } else {
            start()
          }
        }
        .disabled(rotating && (clean.contains("") || Set(clean.map { $0.lowercased() }).count < 4))
      }.menuSurface().navigationTitle("Nueva partida").toolbar { Button("Cancelar") { close() } }
        .confirmationDialog(
          "Se perderán la partida sin terminar y el progreso de la serie.", isPresented: $confirm,
          titleVisibility: .visible
        ) { Button("Empezar de nuevo", role: .destructive) { start() } }
    }
  }
  @ViewBuilder
  func passRule(
    _ title: String, _ enabled: Binding<Bool>, _ points: Binding<Int>, _ range: ClosedRange<Int>
  ) -> some View {
    Button {
      enabled.wrappedValue.toggle()
    } label: {
      HStack {
        Image(systemName: enabled.wrappedValue ? "checkmark.square.fill" : "square")
          .font(.title2).foregroundStyle(enabled.wrappedValue ? Color.accentColor : .secondary)
        Text(title).foregroundStyle(.primary)
        Spacer()
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel(title)
      .accessibilityValue(enabled.wrappedValue ? "Sí" : "No")
    if enabled.wrappedValue {
      Stepper("\(points.wrappedValue) puntos", value: points, in: range)
        .padding(.leading, 32).accessibilityLabel("Puntos de " + title)
    }
  }
  func start() {
    if rotating { r.best = 1 }
    b.next(r)
    if rotating { b.rotate(Rotation(roster: clean)) }
    close()
  }
}
struct Records: View {
  let b: Book
  var body: some View {
    NavigationStack {
      List {
        if let id = b.game.rotation?.id { ranking("Torneo actual", b.standings(id)) }
        if !b.standings().isEmpty { ranking("Jugadores", b.standings()) }
        Section("Actual") { row(b.game) }
        Section("Anteriores") { ForEach(b.history) { row($0) } }
      }.menuSurface().navigationTitle("Historial")
    }
  }
  func ranking(_ title: String, _ rows: [Standing]) -> some View {
    Section(title + " · Victorias / partidas · Diferencia") {
      ForEach(rows) { row in
        HStack {
          Text(row.id)
          Spacer()
          Text("\(row.wins) / \(row.games)    ·    \(row.difference)").monospacedDigit()
        }
      }
    }
  }
  func row(_ g: Game) -> some View {
    DisclosureGroup {
      Text(g.summary)
      Text(g.players.filter { !$0.isEmpty }.joined(separator: " · "))
      ShareLink(item: g.summary)
    } label: {
      VStack(alignment: .leading) {
        Text("\(g.names[0]) \(g.score(0)) – \(g.score(1)) \(g.names[1])").bold()
        if g.rules.best > 1 { Text(g.series) }
        Text(g.date.formatted()).font(.caption)
      }
    }
  }
}
