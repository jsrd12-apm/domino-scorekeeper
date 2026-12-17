import SwiftUI
import UIKit

struct Practice: View {
  @Environment(\.dismiss) private var dismiss
  @Binding var atTable: Bool
  @StateObject var saved = Saved(
    CommandLine.arguments.contains("-testDomino")
      ? "test-practica" + (UUID(uuidString: CommandLine.arguments.last ?? "") ?? UUID()).uuidString
      : "practica", Self.initialTraining())
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var cached: (String, Decision)?
  private func key(_ t: Table) -> String {
    "\(t.handID?.uuidString ?? "legacy")-\(t.revision?.uuidString ?? "legacy")-\(t.turn)-\(t.log.count)-\(t.rule.rawValue)"
  }
  @State private var landedStep: Int?
  @State private var flight: BotFlight?
  @StateObject private var sound = TableSound()
  @State private var settings = false
  @State var exit = false
  @State var review = false
  @State private var visible = false
  let levels = ["Principiante", "Intermedio", "Avanzado", "Experto", "Maestro"]
  var playing: Bool { visible && !settings && !review && !exit && phase == .active }
  var body: some View {
    NavigationStack {
      Group {
        if let t = saved.value.table {
          PracticeBoard(
            table: t, flight: playing && flight?.step == t.log.count ? flight : nil,
            decision: cached?.0 == key(t) ? cached?.1 : nil, holding: landedStep == t.log.count,
            totals: [total(0, t), total(1, t)], tips: saved.value.tips,
            canUndo: saved.value.previous != nil, result: result(t), play: { play(t, $0) },
            undo: {
              landedStep = nil
              saved.value.table = saved.value.previous
              saved.value.previous = nil
            },
            deal: { landedStep = nil; saved.value.deal() }
          )
          .onAppear { atTable = true }.onDisappear { atTable = false }
          .toolbarBackground(MesaColor.night, for: .navigationBar)
          .toolbarBackground(.visible, for: .navigationBar)
          .toolbarColorScheme(.dark, for: .navigationBar)
          .task(id: playing ? key(t) : "") {
            flight = nil
            guard playing else { return }
            if landedStep == t.log.count {
              do { try await Task.sleep(for: .seconds(2)) } catch { return }
              guard !Task.isCancelled, playing, saved.value.table.map(key) == key(t) else { return }
              landedStep = nil
            }
            guard !t.done else { return }
            if t.turn == 0 {
              guard saved.value.tips, cached?.0 != key(t) else { return }
              let result = await t.background(4)
              if !Task.isCancelled, playing, saved.value.table.map(key) == key(t) {
                cached = (key(t), result.forHumanPlacement(t))
              }
              return
            }
            let level = saved.value.levels[t.turn]
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard !Task.isCancelled else { return }
            let move = await t.background(level).move
            guard !Task.isCancelled, playing, saved.value.table.map(key) == key(t),
              saved.value.table?.turn == t.turn
            else { return }
            // Keep the current seat active until the tile lands. Cancellation
            // during review, undo, or backgrounding must not advance the hand.
            if let move, !reduce {
              let animation = BotFlight(t, move)
              flight = animation
              do { try await Task.sleep(for: .seconds(BotFlight.duration)) } catch { return }
              guard !Task.isCancelled, playing, flight?.id == animation.id,
                saved.value.table.map(key) == key(t),
                saved.value.table?.turn == t.turn
              else { return }
              flight = nil
            }
            landedStep = t.log.count + 1
            saved.value.table?.play(move)
            if move != nil { sound.strike() }
          }
          .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Salir") { exit = true } }
            ToolbarItem(placement: .topBarTrailing) { Button("Repasar") { review = true } }
          }
          .sheet(isPresented: $review) {
            NavigationStack {
              Review(table: t, previous: t.done ? nil : saved.value.past.first)
                .toolbar {
                  ToolbarItem(placement: .topBarLeading) {
                    Button {
                      review = false
                    } label: {
                      Image(systemName: "chevron.left").font(.headline)
                        .frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel("Volver").accessibilityIdentifier("reviewBack")
                  }
                }
            }
          }
          .confirmationDialog(
            "¿Salir de la mesa y reiniciar el marcador?", isPresented: $exit,
            titleVisibility: .visible
          ) {
            Button("Salir", role: .destructive) { landedStep = nil; saved.value.leave(); dismiss() }
          }
        } else {
          config.toolbar { ToolbarItem(placement: .topBarLeading) { Button("Jugar") { dismiss() } } }
            .onAppear {
              guard let defaults = Options.stored else { return }
              saved.value.seats = defaults.format.size
              saved.value.duelSize = defaults.format == .full ? .fourteen : .seven
              if defaults.format == .draw || defaults.format == .block { saved.value.draw = defaults.format == .draw }
              saved.value.rule = defaults.scoring
            }
        }
      }.toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            settings = true
          } label: {
            Label("Configurar", systemImage: "gearshape").labelStyle(.titleAndIcon)
          }.accessibilityLabel("Configurar")
        }
      }
      .sheet(isPresented: $settings) {
        SoundSettings(sound: sound, rule: Binding(get: { saved.value.rule }, set: {
          saved.value.rule = $0
          var options = Options.stored ?? Options()
          options.scoring = $0
          options.persist()
        }), completed: saved.value.table?.done == true)
          .presentationDetents([.medium, .large])
      }
      .navigationTitle("Práctica").navigationBarTitleDisplayMode(.inline)
      .onAppear { visible = true }.onDisappear { visible = false }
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
        }.menuSegments()
        if saved.value.seats == 2 {
          Picker("Fichas por jugador", selection: $saved.value.duelSize) {
            Text("7 fichas").tag(DuelSize.seven)
            Text("14 fichas").tag(DuelSize.fourteen)
          }.menuSegments()
          if saved.value.duelSize == .seven {
            Toggle("Robar hasta poder jugar", isOn: $saved.value.draw)
          } else {
            Text("14 fichas por jugador · Sin pozo").font(.subheadline).foregroundStyle(.secondary)
          }
        }
      }
      Section("Posiciones") {
        VStack(spacing: 6) {
          if saved.value.seats == 4 {
            Text("Frente · Tu pareja").foregroundStyle(MesaColor.mint)
            HStack {
              Text("Jugador 4")
              Spacer()
              Bone(a: 6, b: 6, size: 18, vertical: true)
              Spacer()
              Text("Jugador 2")
            }.foregroundStyle(MesaColor.gold)
          } else {
            Text("Rival").foregroundStyle(MesaColor.gold)
            Bone(a: 6, b: 6, size: 18, vertical: true)
          }
          Text("Tú").foregroundStyle(MesaColor.mint)
        }.font(.subheadline.bold()).frame(maxWidth: .infinity).padding(8)
          .background(MesaColor.felt, in: RoundedRectangle(cornerRadius: 14))
      }
      Section("Dificultad") {
        if saved.value.seats == 4 {
          level(Table.Seat.right.rawValue, 1)
          level(Table.Seat.top.rawValue, 2)
          level(Table.Seat.left.rawValue, 3)
        } else {
          level("Rival", 1)
        }
        DisclosureGroup("Cómo juega cada nivel") {
          Text("Principiante elige al azar.")
          Text("Intermedio descarga puntos y busca dobles con apoyo.")
          Text("Avanzado busca la cabeza y el tranque.")
          Text("Experto compara jugadas simulando la mano.")
          Text("Maestro estudia más repartos posibles.")
        }.font(.subheadline)
        Toggle("Pistas", isOn: $saved.value.tips)
      }
      Section("Reglas") {
        Label("Abre el 6·6. Si quedó en el pozo, sale el doble mayor repartido o la ficha de más puntos si no hay dobles.", systemImage: "flag.fill")
        Label("Después, quien ganó sale con cualquier ficha.", systemImage: "arrow.right.circle")
        Label("En tranque se cuentan quien trancó y el siguiente. Gana el de menos puntos. El empate favorece a quien trancó.", systemImage: "stop.circle")
      }.font(.subheadline)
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
    }.menuSurface()
      .safeAreaInset(edge: .bottom) {
        Button("Empezar partida") {
          var options = Options.stored ?? Options()
          options.format = saved.value.seats == 4 ? .pairs :
            saved.value.duelSize == .fourteen ? .full : saved.value.draw ? .draw : .block
          options.humans = min(options.humans, options.format.size)
          options.scoring = saved.value.rule
          options.persist()
          saved.value.deal()
        }.font(.headline).buttonStyle(.borderedProminent).tint(MesaColor.mint)
          .foregroundStyle(MesaColor.night).controlSize(.large)
          .frame(maxWidth: .infinity).padding(.vertical, 6).background(MesaColor.night)
      }
  }
  func level(_ name: String, _ i: Int) -> some View {
    Picker(name, selection: $saved.value.levels[i]) {
      ForEach(levels.indices, id: \.self) { n in Text(levels[n]).tag(n) }
    }
  }
  func result(_ t: Table) -> String {
    if let i = t.winner {
      return (i == 0 ? "Victoria" : "Derrota") + " · " + t.finishName + " · \(t.award)"
    }
    return "Empate"
  }
  func total(_ i: Int, _ t: Table) -> Int { saved.value.totals[i] + (t.winner == i ? t.award : 0) }
  func play(_ t: Table, _ chosen: Move?) {
    guard t.turn == 0, !t.done, saved.value.table.map(key) == key(t) else { return }
    let m = chosen.map { t.automaticEnd(for: $0.tile) ?? $0 }
    saved.value.previous = t
    var tip: String?
    if let m, t.moves.count > 1, cached?.0 == key(t), let decision = cached?.1, let pick = decision.move {
      tip = (pick == m ? "Coincide · " : "Alternativa · ") + decision.advice(t, alternative: m)
    }
    saved.value.table?.play(m, tip: tip)
    if m != nil { sound.strike() }
  }
}
struct Review: View {
  let table: Table
  var previous: Table? = nil
  @State private var reviews = [Int:String]()
  @State private var copied = false
  var report: String? { table.reviewReport(reviews) }
  private var summary: some View {
    let decisions = table.log.indices.filter { i in
      table.log[i].seat == 0 && (reviews[i]?.hasPrefix("Coincide · ") == true ||
                                 reviews[i]?.hasPrefix("Alternativa · ") == true)
    }
    let others = decisions.filter { reviews[$0]?.hasPrefix("Alternativa · ") == true }
    return VStack(alignment: .leading, spacing: 8) {
      if table.done {
        Text(table.winner.map { $0 == 0 ? "Victoria" : "Derrota" } ?? "Empate")
          .font(.title2.bold()).foregroundStyle(table.winner == 0 ? MesaColor.mint : MesaColor.gold)
        Text(table.finishName + " · " + table.tally).font(.headline)
      }
      if reviews.count < table.log.count {
        ProgressView(value: Double(reviews.count), total: Double(table.log.count)) {
          Text("Analizando \(reviews.count) de \(table.log.count)").monospacedDigit()
        }.tint(MesaColor.mint)
      } else if !decisions.isEmpty {
        Text("Tus decisiones coinciden con la recomendación en \(decisions.count - others.count) de \(decisions.count) casos.")
        if let i = others.first {
          Text("Revisa la jugada \(i+1) para comparar otra opción.").foregroundStyle(MesaColor.gold)
        }
      } else if !table.done {
        Text("Aún no hay decisiones tuyas para comparar.")
      }
    }.accessibilityIdentifier("reviewSummary")
  }
  @ViewBuilder private func detail(_ tip: String) -> some View {
    let badge = ["Coincide", "Alternativa"].first { tip.hasPrefix($0 + " · ") }
    if let badge {
      let color = badge == "Coincide" ? MesaColor.mint : MesaColor.gold
      Text(badge).font(.caption.bold()).foregroundStyle(MesaColor.night)
        .padding(.horizontal, 9).padding(.vertical, 4).background(color, in: Capsule())
      Text(String(tip.dropFirst(badge.count + 3))).font(.callout)
    } else {
      Text(tip).font(.callout).foregroundStyle(.secondary)
    }
  }
  var body: some View {
    List {
      if let previous {
        Section {
          NavigationLink("Repasar última mano") { Review(table: previous) }
        }
      }
      Section { summary }
      if table.done {
        Section {
          if let report {
            ShareLink(item: report) {
              Label("Compartir análisis", systemImage: "square.and.arrow.up")
            }.accessibilityIdentifier("shareAnalysis")
            Button {
              UIPasteboard.general.string = report
              copied = true
            } label: {
              Label("Copiar análisis", systemImage: "doc.on.doc")
            }.accessibilityIdentifier("copyAnalysis")
            if copied {
              Text("Análisis copiado").font(.caption)
                .accessibilityIdentifier("analysisCopied")
            }
          }
        }
        Section(table.finishName) {
          ForEach(table.hands.indices, id: \.self) { i in
            VStack(alignment: .leading, spacing: 8) {
              HStack {
                Text(table.names[i]).bold()
                Spacer()
                Text("\(table.remaining(i)) puntos").monospacedDigit()
              }
              if table.hands[i].isEmpty {
                Text("Sin fichas").font(.caption).foregroundStyle(.secondary)
              } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 34))], alignment: .leading) {
                  ForEach(table.hands[i], id: \.self) { tile in
                    Bone(a: tile.a, b: tile.b, size: 29, vertical: true)
                      .accessibilityElement(children: .ignore).accessibilityLabel(tile.label)
                  }
                }
              }
            }.padding(.vertical, 4)
          }
        }
      }
      Section {
        DisclosureGroup("¿Qué significa el saldo esperado?") {
          Text(Decision.estimateExplanation).font(.callout)
        }
      }
      Section("Jugadas") {
        ForEach(table.log.indices, id: \.self) { i in
          let step = table.log[i]
          VStack(alignment: .leading) {
            HStack(spacing: 10) {
              if let tile = step.move?.tile {
                Bone(a: tile.a, b: tile.b, size: 21, vertical: false).accessibilityHidden(true)
              }
              Text("\(i+1). \(table.names[step.seat]) · \(table.reviewStepText(i))").bold()
            }
            if let tip = reviews[i], !tip.isEmpty { detail(tip) }
          }
        }
      }
    }.menuSurface()
      .navigationTitle(table.done ? "Análisis de la mano" : "Repasar")
      .navigationBarTitleDisplayMode(.inline)
      // A single sequential background analysis covers every row, even those
      // outside the List viewport; cancellation resumes only missing rows.
      .task(id: table.revision) {
        for i in table.log.indices where reviews[i] == nil {
          guard !Task.isCancelled else { return }
          let step = table.log[i]
          guard let actual = step.move else {
            reviews[i] = step.placedLeft == nil ? "" : "Análisis no disponible para esta jugada guardada."
            continue
          }
          // Preserve the exact decision shown during play. Recompute older
          // analyses that still include the removed simulation-count label.
          if step.seat == 0, let tip = step.tip,
            tip.hasPrefix("Coincide · ") || tip.hasPrefix("Alternativa · "),
            !tip.contains(" repartos)"), !tip.contains("Repartos simulados") {
            reviews[i] = tip
            continue
          }
          guard let view = table.before(i), view.humanMoves.contains(actual) else {
            reviews[i] = "No se pudo reconstruir esta posición."
            continue
          }
          guard view.moves.count > 1 else {
            reviews[i] = "Única jugada legal."
            continue
          }
          let pick = await view.background(4)
          guard !Task.isCancelled else { return }
          let evaluated = step.seat == 0 ? view.automaticEnd(for: actual.tile) ?? actual : actual
          let recommendation = step.seat == 0 ? pick.forHumanPlacement(view) : pick
          reviews[i] = (recommendation.move == evaluated ? "Coincide · " : "Alternativa · ") +
            recommendation.advice(view, alternative: evaluated)
        }
      }
  }
}

extension Practice {
  static func initialTraining() -> Training {
    #if DEBUG
      if CommandLine.arguments.contains("-testDomino") && CommandLine.arguments.contains("-equalOpening") {
        var game = Training()
        var t = Table(4, false)
        let own = [Tile(3,6)] + Array(Tile.all.filter { !$0.matches(6) }.prefix(6))
        let rest = Tile.all.filter { !own.contains($0) && $0 != Tile(6,6) }
        t.hands = [Array(own), Array(rest.prefix(7)), Array(rest.dropFirst(7).prefix(7)),
                   Array(rest.dropFirst(14)) + [Tile(6,6)]]
        t.turn = 3
        t.play(Move(tile: Tile(6,6), left: false))
        game.table = t
        return game
      }
      if CommandLine.arguments.contains("-testDomino") && CommandLine.arguments.contains("-finish") {
        var game = Training.fixture()
        game.table!.hands[0] = [Tile(2,5)]
        return game
      }
      if CommandLine.arguments.contains("-testDomino")
        && CommandLine.arguments.contains("-bothEnds")
      {
        return Training.fixture()
      }
    #endif
    return Training()
  }
}
#if DEBUG
  // Stable two-end position for the UI tests. Reconstruct a legal eight-move
  // opening through the engine, keeping the same tile counts as an actual game.
  extension Training {
    static func fixture() -> Training {
      var game = Training()
      var t = Table(4, false)
      let moves = [
        Move(tile: Tile(6, 6), left: false), Move(tile: Tile(3, 6), left: true),
        Move(tile: Tile(2, 3), left: true), Move(tile: Tile(4, 6), left: false),
        Move(tile: Tile(4, 4), left: false), Move(tile: Tile(1, 4), left: false),
        Move(tile: Tile(1, 5), left: false), Move(tile: Tile(5, 5), left: false),
      ]
      let hand = [Tile(0, 2), Tile(1, 1), Tile(2, 5), Tile(0, 3), Tile(3, 4)]
      var rest = Tile.all.filter { !hand.contains($0) && !moves.map(\.tile).contains($0) }
      // Give Frente the 0–6 so each bot can play after the left 2–5.
      rest.swapAt(4, 5)
      t.hands = [hand] + (0..<3).map { Array(rest.dropFirst(5 * $0).prefix(5)) }
      for (i, m) in moves.enumerated() { t.hands[i % 4].append(m.tile) }
      t.turn = 0
      for m in moves { t.play(m) }
      game.table = t
      game.totals = [48, 32]
      return game
    }
  }
#endif
