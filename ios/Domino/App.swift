import SwiftUI

final class Saved<T: Codable>: ObservableObject {
  let file: Storage<T>
  private var locked = false
  @Published var error = false
  @Published var value: T {
    didSet {
      guard !locked else {
        error = true
        return
      }
      do {
        try file.save(value)
        error = false
      } catch { self.error = true }
    }
  }
  init(_ name: String, _ initial: T) {
    file = Storage(name)
    value = initial
    do { if let stored = try file.load() { value = stored } } catch {
      locked = true
      self.error = true
    }
  }
}
@main struct DominoApp: App {
  init() {
    let control = UISegmentedControl.appearance()
    control.backgroundColor = UIColor(MesaColor.night)
    control.selectedSegmentTintColor = UIColor(MesaColor.mint)
    control.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
    control.setTitleTextAttributes([.foregroundColor: UIColor(MesaColor.night)], for: .selected)
    UITabBar.appearance().unselectedItemTintColor = UIColor.white.withAlphaComponent(0.85)
  }
  @Environment(\.scenePhase) private var phase
  @StateObject private var updates = BetaUpdates.forApp()
  @StateObject private var room = GameRoom()
  @AppStorage("domino.lastTab") private var savedTab = 1
  @State private var tab = 1
  @State private var practice = false
  @State private var atTable = false
  @StateObject var book = Saved(
    CommandLine.arguments.contains("-testDomino")
      ? "test-planilla" + (UUID(uuidString: CommandLine.arguments.last ?? "") ?? UUID()).uuidString
      : "planilla", Book())
  var body: some Scene {
    WindowGroup {
      #if DEBUG
      if CommandLine.arguments.contains("-testDomino") && CommandLine.arguments.contains("-testOnlineLayout") {
        OnlineLayoutTest()
      } else {
        appContent
      }
      #else
      appContent
      #endif
    }
  }
  private var appContent: some View {
      TabView(selection: $tab) {
        Paper(b: $book.value, configure: { tab = 2 }).tabItem { Label("Anotar", systemImage: "square.and.pencil") }.tag(0)
        PlayHome(room: room, practice: { practice = true }, score: { tab = 0 }).tabItem { Label("Jugar", systemImage: "suit.club.fill") }.tag(1)
        DefaultsScreen(updates: updates).tabItem { Label("Configurar", systemImage: "gearshape") }.badge(updates.status == .newer ? Text("•") : nil).tag(2)
        Records(b: book.value).tabItem { Label("Historial", systemImage: "clock") }.tag(3)
      }.safeAreaInset(edge: .top) {
        if book.error { Text("No se pudo guardar o leer la planilla.").foregroundStyle(.red) }
      }
      .fullScreenCover(isPresented: $practice) { Practice(atTable: $atTable) }
      .onAppear {
        let testing = CommandLine.arguments.contains("-testDomino")
        if testing {
          tab = CommandLine.arguments.contains("-scoreStart") ? 0 : 1
        } else {
          tab = book.value.draft == nil ? savedTab : 0
        }
        room.authenticate()
      }
      .onChange(of: tab) { _, selected in
        if !CommandLine.arguments.contains("-testDomino") { savedTab = selected }
      }
      .onChange(of: phase, initial: true) { _, next in
        if next == .active { Task { await updates.check() } }
      }
      .fullScreenCover(isPresented: $room.showing) { OnlineScreen(room: room) }
      .tint(MesaColor.mint)
      .preferredColorScheme(.dark)
  }
}
let ink = [MesaColor.mint, MesaColor.gold]
let paper = MesaColor.night

extension View {
  func menuSegments() -> some View {
    pickerStyle(.segmented).overlay {
      RoundedRectangle(cornerRadius: 8).stroke(MesaColor.mint, lineWidth: 1)
        .allowsHitTesting(false)
    }
  }
  func menuSurface() -> some View {
    scrollContentBackground(.hidden)
      .background(MesaColor.night.ignoresSafeArea())
      .toolbarBackground(MesaColor.night, for: .navigationBar, .tabBar)
      .toolbarBackground(.visible, for: .navigationBar, .tabBar)
      .toolbarColorScheme(.dark, for: .navigationBar, .tabBar)
      .tint(MesaColor.mint)
  }
}
struct ScoreRulesCard: View {
  let rules: Rules
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack {
        Label("Reglas de la partida", systemImage: "slider.horizontal.3").font(.subheadline.bold())
        Spacer()
        Text("Meta \(rules.target)").font(.subheadline.bold()).foregroundStyle(MesaColor.mint)
      }
      Divider().overlay(.white.opacity(0.16))
      if rules.corridoEnabled { points("Pase corrido y capicúa", rules.paso) }
      if rules.salidaEnabled { points("Pase de salida", rules.extra) }
      if !rules.hasPasses { Text("Sin bonificaciones") }
      Label(rules.countAll ? "Se cuentan todas las fichas." : "Solo se cuentan las fichas de los perdedores.",
            systemImage: "checkmark.circle.fill").foregroundStyle(MesaColor.mint)
    }.font(.subheadline).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 12)
      .background(MesaColor.felt.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
      .accessibilityIdentifier("scoreRules")
  }
  private func points(_ title: String, _ amount: Int) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text("\(amount) pts").bold().monospacedDigit().foregroundStyle(MesaColor.gold)
    }
  }
}

struct Paper: View {
  @Binding var b: Book
  let configure: () -> Void
  @State var teams = false
  @State var setup = false
  @State var entry = false
  @State var undo = false
  @State var finish = false
  @State var options = Rules()
  var g: Game { b.game }
  var body: some View {
    NavigationStack {
      VStack(spacing: 6) {
        ScoreRulesCard(rules: g.rules)
        if let r = g.rotation {
          Text("Torneo · Ronda \(r.round+1) de 3").bold()
          if r.round == 2 && g.winner != nil {
            Text(b.standings(r.id).map { "\($0.id) \($0.wins)" }.joined(separator: " · ")).font(
              .caption)
          }
        }
        if g.rules.best > 1 {
          Text(g.series).font(.title3.bold()).monospacedDigit().accessibilityIdentifier("series")
        }
        HStack(spacing: 0) {
          ForEach(0..<2, id: \.self) { i in
            VStack(spacing: 0) {
              Button {
                teams = g.rotation == nil
              } label: {
                Text(g.names[i]).font(.title3.bold()).lineLimit(1).minimumScaleFactor(0.55)
              }
              Text("\(g.score(i))").font(.system(size: 56, weight: .heavy, design: .rounded))
                .monospacedDigit()
              if g.winner == nil {
                ProgressView(value: Double(min(g.score(i), g.rules.target)), total: Double(g.rules.target))
                  .tint(ink[i]).padding(.horizontal, 14).padding(.bottom, 6)
                Text("Faltan \(max(0, g.rules.target - g.score(i)))").font(.subheadline.bold())
                  .monospacedDigit().padding(.horizontal, 12).padding(.vertical, 4)
                  .background(ink[i].opacity(0.13), in: Capsule())
              }
            }.foregroundStyle(ink[i]).frame(maxWidth: .infinity)
          }
        }
        if let winner = g.winner {
          Text(
            "\(g.names[winner]) · \(g.complete && g.rules.best>1 ? "Serie ganada":"Partida ganada")"
          ).bold().foregroundStyle(ink[winner])
          Button(
            g.rotation != nil
              ? (g.rotation?.round == 2 ? "Repetir torneo" : "Rotar parejas")
              : (g.complete ? "Revancha" : "Siguiente partida")
          ) { b.next() }.buttonStyle(
            .borderedProminent)
        }
        if g.hands.isEmpty && b.draft == nil && g.winner == nil {
          Text("Toca una columna para anotar").font(.subheadline).foregroundStyle(.white.opacity(0.9))
        }
        ledger
        if g.winner == nil {
          if let draft = b.draft {
            Button("Continuar borrador · \(g.names[draft.side])") { entry = true }.buttonStyle(
              .borderedProminent)
          } else {
            HStack {
              ForEach(0..<2, id: \.self) { i in
                Button {
                  b.begin(i)
                  entry = true
                } label: {
                  Label("Anotar", systemImage: "plus").font(.headline).frame(
                    maxWidth: .infinity, minHeight: 36)
                }.buttonStyle(.bordered).tint(ink[i]).accessibilityLabel(
                  "Anotar para " + g.names[i])
              }
            }
          }
        } else if b.draft != nil {
          Button("Continuar corrección") { entry = true }
        }
        HStack {
          Button("Nueva partida", systemImage: "plus.rectangle") {
            options = g.rules
            setup = true
          }
          if g.rotation == nil {
            Button("Equipos", systemImage: "person.2") { teams = true }
              .accessibilityLabel("Editar equipos")
          }
          Spacer()
          Button("Deshacer", systemImage: "arrow.uturn.backward") { undo = true }.disabled(
            (g.hands.isEmpty && g.forced == nil) || b.draft != nil)
        }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.76).frame(minHeight: 44)
      }.padding(.horizontal).background(paper).menuSurface().navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .topBarLeading) {
            Button(action: configure) { Label("Configurar", systemImage: "gearshape").labelStyle(.titleAndIcon) }
          }
          ToolbarItem(placement: .principal) { Text("Anotar").bold() }
          ToolbarItem(placement: .topBarTrailing) {
            Menu {
              Toggle("Acumulado", isOn: $b.cumulative)
              if !g.hands.isEmpty && g.winner == nil { Button("Terminar antes") { finish = true } }
              ShareLink(item: g.summary)
            } label: {
              Image(systemName: "ellipsis.circle")
            }.accessibilityLabel("Opciones")
          }
        }
        .sheet(isPresented: $teams) { Teams(g: $b.game) }
        .sheet(isPresented: $setup) { Setup(b: $b, r: $options) }
        .sheet(isPresented: $entry) { Entry(b: $b) }
        .confirmationDialog(
          "¿Deshacer la última acción?", isPresented: $undo, titleVisibility: .visible
        ) {
          Button(g.forced == nil ? "Quitar última jugada" : "Reabrir partida", role: .destructive) {
            if g.forced != nil {
              b.game.forced = nil
            } else if !g.hands.isEmpty {
              b.game.hands.removeLast()
            }
          }
        }
        .confirmationDialog("¿Quién ganó?", isPresented: $finish, titleVisibility: .visible) {
          ForEach(0..<2, id: \.self) { i in
            Button(g.names[i]) {
              b.game.forced = i
              b.cancel()
            }
          }
        }
    }
  }
  var ledger: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(0..<max(12, g.hands.count), id: \.self) { n in
            HStack(spacing: 0) {
              ForEach(0..<2, id: \.self) { i in
                Button {
                  if n < g.hands.count {
                    b.begin(i, n)
                    entry = true
                  } else if g.winner == nil {
                    b.begin(i)
                    entry = true
                  }
                } label: {
                  Text(cell(n, i)).font(.title2.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(ink[i]).frame(maxWidth: .infinity, minHeight: 45).contentShape(
                      Rectangle())
                }.disabled(b.draft != nil).accessibilityLabel(
                  "Fila \(n+1), \(g.names[i]) " + cell(n, i))
              }
            }.overlay {
              Rectangle().fill(.white.opacity(0.25)).frame(width: 1).allowsHitTesting(false)
            }.overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.15)).frame(height: 1) }
              .id(n)
          }
        }
      }.onChange(of: g.hands.count, initial: true) { _, n in
        if n > 0 { proxy.scrollTo(n - 1, anchor: .bottom) }
      }
    }
  }
  func cell(_ n: Int, _ i: Int) -> String {
    guard g.hands.indices.contains(n) else { return "" }
    let hand = g.hands[n]
    if b.cumulative && hand.value(i, g.rules) > 0 {
      return String(g.hands.prefix(n + 1).reduce(0) { $0 + $1.value(i, g.rules) })
    }
    return hand.label(i, g.rules)
  }
}
extension Game {
  var summary: String {
    ([
      names[0] + " " + String(score(0)) + " – " + String(score(1)) + " " + names[1],
      rules.best > 1 ? series : "",
    ] + hands.map { $0.label(0, rules) + " | " + $0.label(1, rules) }).joined(separator: "\n")
  }
}
