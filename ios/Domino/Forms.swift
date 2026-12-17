import SwiftUI

struct Entry: View {
  private var ink: [Color] { b.game.ink }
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
            ScrollView(.horizontal, showsIndicators: false) {
              HStack(spacing: 8) {
                ForEach([25, 50, 75, 85, 100, 125], id: \.self) { value in
                  Button(String(value)) { h.wrappedValue.points = String(value) }
                    .buttonStyle(.bordered).tint(ink[h.wrappedValue.side]).frame(minHeight: 44)
                    .accessibilityLabel("Anotar \(value) puntos")
                }
              }
            }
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
                    "Pase corrido o capicúa +\(b.game.rules.paso) × \(h.wrappedValue.pasos[i])",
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
            let issue = b.issue(h.wrappedValue)
            VStack(spacing: 5) {
              if issue == nil {
                ForEach(0..<2, id: \.self) { i in
                  let old = b.editing.map { b.game.hands[$0].value(i, b.game.rules) } ?? 0
                  let change = h.wrappedValue.value(i, b.game.rules) - old
                  if change != 0 {
                    let score = b.game.score(i)
                    Text("\(b.game.names[i])  \(score) \(change > 0 ? "+" : "−") \(abs(change)) → \(score + change)")
                      .font(.subheadline.bold()).monospacedDigit().foregroundStyle(ink[i])
                  }
                }
              }
              Button {
                guard b.issue(h.wrappedValue) == nil else { return }
                b.commit()
                close()
              } label: {
                Text(issue == nil ? action(h.wrappedValue) : "Guardar").bold()
                  .frame(maxWidth: .infinity, minHeight: 34)
              }.buttonStyle(.borderedProminent).disabled(issue != nil)
              if let issue { Text(issue).font(.subheadline).foregroundStyle(MesaColor.gold) }
            }.padding(.horizontal).padding(.vertical, 6).background(MesaColor.night)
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
            TextField("Equipo", text: $g.names[i]).bold().foregroundStyle(g.ink[i])
              .disabled(g.rotation != nil)
            ForEach(0..<2, id: \.self) { j in
              TextField("Jugador \(j+1) (opcional)", text: $g.players[2 * i + j])
                .disabled(g.rotation != nil)
            }
            VStack(alignment: .leading, spacing: 6) {
              Text("Color · \(g.colors[i].rawValue)").font(.subheadline.bold()).foregroundStyle(g.ink[i])
              LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 5)], spacing: 5) {
                ForEach(TeamColor.allCases, id: \.self) { choice in
                  Button { g.chooseColor(choice, for: i) } label: {
                    Circle().fill(choice.color).frame(width: 34, height: 34)
                      .overlay {
                        if g.colors[i] == choice {
                          Image(systemName: "checkmark").bold().foregroundStyle(MesaColor.night)
                        }
                      }.frame(width: 44, height: 44).contentShape(Rectangle())
                  }.buttonStyle(.plain).accessibilityLabel(choice.rawValue)
                    .accessibilityIdentifier("team-\(i)-\(choice.rawValue)")
                    .accessibilityAddTraits(g.colors[i] == choice ? .isSelected : [])
                }
              }
            }
          }
        }
        Text("Si eliges el color del otro equipo, se intercambian los colores.").font(.footnote)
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
  var current = false
  @Environment(\.dismiss) var close
  @State var confirm = false
  @State var rotating = false
  @State private var custom = false
  @State var roster = ["", "", "", ""]
  var clean: [String] { roster.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
  var body: some View {
    NavigationStack {
      Form {
        Section("Meta de puntos") {
          Picker("Meta", selection: Binding(get: {
            custom || ![100,150,200,250].contains(r.target) ? 0 : r.target
          }, set: { value in
            custom = value == 0
            if value > 0 { r.target = value }
          })) {
            ForEach([100, 150, 200, 250], id: \.self) { Text(String($0)).tag($0) }
            Text("Otra").tag(0)
          }.menuSegments()
          if custom || ![100,150,200,250].contains(r.target) {
            Stepper("Meta · \(r.target)", value: $r.target, in: 50...500)
          }
        }
        if !current {
          Toggle("Torneo · rotar parejas", isOn: $rotating)
          if rotating {
            Section("Cuatro jugadores · tres partidas") {
              ForEach(0..<4, id: \.self) { i in TextField("Jugador \(i+1)", text: $roster[i]) }
            }
          }
          if !rotating {
            Picker("Formato", selection: $r.best) {
              Text("Única").tag(1)
              ForEach([3, 5, 7, 9], id: \.self) { Text("Mejor de \($0)").tag($0) }
            }
          }
        }
        Section("Conteo") {
          Picker("Fichas que se cuentan", selection: $r.countAll) {
            Text("Todas las fichas").tag(true)
            Text("Solo las de los perdedores").tag(false)
          }.pickerStyle(.inline)
        }
        Section("Bonificaciones") {
          passRule("Pase de salida", $r.salidaEnabled, $r.extra, 1...50)
          passRule("Pase corrido y capicúa", $r.corridoEnabled, $r.paso, 5...100)
          if r.hasPasses { Toggle("Limitar los pases a la meta", isOn: $r.strict) }
        }
        if current {
          if !b.game.hands.isEmpty {
            Text("Al guardar, se recalculan las bonificaciones de esta partida. Los puntos anotados a mano se conservan.")
              .font(.footnote)
          }
        } else {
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
        }
      }.menuSurface().navigationTitle(current ? "Reglas del juego" : "Nueva partida")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { close() } }
          if current {
            ToolbarItem(placement: .confirmationAction) {
              Button("Guardar") {
                var updated = b.game
                updated.rules = r
                if (0...1).contains(where: { updated.score($0) != b.game.score($0) }) {
                  confirm = true
                } else { start() }
              }
            }
          }
        }
        .confirmationDialog(
          current ? "¿Aplicar las nuevas reglas y recalcular las bonificaciones ya anotadas?" : "Se perderán la partida sin terminar y el progreso de la serie.", isPresented: $confirm,
          titleVisibility: .visible
        ) {
          if current {
            Button("Aplicar reglas") { start() }
          } else {
            Button("Empezar de nuevo", role: .destructive) { start() }
          }
        }
    }
  }
  @ViewBuilder
  func passRule(
    _ title: String, _ enabled: Binding<Bool>, _ points: Binding<Int>, _ range: ClosedRange<Int>
  ) -> some View {
    Toggle(title, isOn: enabled)
    if enabled.wrappedValue {
      Stepper("\(points.wrappedValue) puntos", value: points, in: range)
        .padding(.leading, 32).accessibilityLabel("Puntos de " + title)
    }
  }
  func start() {
    if current {
      b.game.rules = r
      close()
      return
    }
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
    Section(title) {
      Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 12) {
        GridRow {
          Text("Jugador").frame(maxWidth: .infinity, alignment: .leading)
          Text("Gan.").accessibilityLabel("Ganadas")
          Text("Jug.").accessibilityLabel("Jugadas")
          Text("Dif.").accessibilityLabel("Diferencia")
        }.font(.caption.bold()).foregroundStyle(.secondary)
        ForEach(rows) { row in
          GridRow {
            Text(row.id).frame(maxWidth: .infinity, alignment: .leading)
            Text(String(row.wins))
            Text(String(row.games))
            Text(String(format: "%+d", row.difference))
          }.monospacedDigit().accessibilityElement(children: .combine)
        }
      }
    }
  }
  func row(_ g: Game) -> some View {
    let ink = g.ink
    return DisclosureGroup {
      Text(g.summary)
      Text(g.players.filter { !$0.isEmpty }.joined(separator: " · "))
      ShareLink(item: g.summary)
    } label: {
      VStack(alignment: .leading) {
        ForEach(0..<2, id: \.self) { i in
          HStack {
            if g.winner == i { Image(systemName: "trophy.fill").accessibilityLabel("Ganador") }
            Text(g.names[i]).lineLimit(2)
            Spacer()
            Text(String(g.score(i))).monospacedDigit()
          }.font(.headline).foregroundStyle(ink[i])
          ProgressView(value: Double(min(g.rules.target, g.score(i))), total: Double(g.rules.target))
            .tint(ink[i]).padding(.bottom, 4)
        }
        if g.rules.best > 1 { Text(g.series) }
        Text(g.date.formatted()).font(.caption)
      }
    }
  }
}
