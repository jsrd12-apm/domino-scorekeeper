import GameKit
import SwiftUI

struct DominoBrand: View {
  var compact = false
  var body: some View {
    HStack(spacing: compact ? 6 : 11) {
      HStack(spacing: compact ? 2 : 4) {
        Bone(a: 6, b: 6, size: compact ? 14 : 25, vertical: true).rotationEffect(.degrees(-9)).offset(y: 2)
        Bone(a: 5, b: 4, size: compact ? 14 : 25, vertical: true).rotationEffect(.degrees(6)).offset(y: -2)
      }.padding(.horizontal, 4)
      Text("Domino\(Text("RD").foregroundStyle(MesaColor.gold))")
        .font(.system(size: compact ? 23 : 38, weight: .heavy, design: .rounded))
        .foregroundStyle(Color(red: 1, green: 0.98, blue: 0.91))
        .lineLimit(1).minimumScaleFactor(0.62)
        .shadow(color: .black.opacity(0.4), radius: 2, y: 2)
      Text("🇩🇴").font(.system(size: compact ? 22 : 35)).fixedSize()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("DominoRD, República Dominicana")
    .accessibilityIdentifier("dominoBrand")
  }
}

// Measure with the actual width and Dynamic Type size. Every card takes
// the tallest label's height, even if the menu needs to scroll.
private struct ModeCards: Layout {
  let spacing: CGFloat = 14
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 320
    let height = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }.max() ?? 0
    return CGSize(width: width, height: CGFloat(subviews.count) * height + CGFloat(max(0, subviews.count - 1)) * spacing)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    guard !subviews.isEmpty else { return }
    let height = (bounds.height + spacing) / CGFloat(subviews.count) - spacing
    for (index, view) in subviews.enumerated() {
      view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + CGFloat(index) * (height + spacing)),
                 anchor: .topLeading, proposal: .init(width: bounds.width, height: height))
    }
  }
}

struct PlayHome: View {
  @ObservedObject var room: GameRoom
  let practice: () -> Void
  let score: () -> Void
  @State private var guide = false
  var body: some View {
    ScrollView {
      VStack(spacing: 18) {
        DominoBrand().padding(.vertical, 12)
        ModeCards {
          option("Jugar contra bots", "(no necesita internet)\nCon pistas y repaso.", "gamecontroller", practice)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(MesaColor.gold, lineWidth: 2))
          option("Jugar con amigos", "Invitación privada por Game Center", "person.2.fill") { room.enter(true) }
          option("Jugar en línea", "Busca una mesa automáticamente", "globe") { room.enter(false) }
          option("Anotar una partida real", "Seleccionas los miembros y las reglas del juego.", "square.and.pencil", score)
        }
      }.padding(22).frame(maxWidth: 550).background(Rail()).padding()
      VStack(spacing: 8) {
        Button { guide = true } label: { Label("Guía rápida", systemImage: "questionmark.circle") }
      }.font(.headline).buttonStyle(.bordered).controlSize(.large)
    }.frame(maxWidth: .infinity).menuSurface()
      .sheet(isPresented: $guide) {
        NavigationStack {
          QuickGuide().toolbar { Button("Listo") { guide = false } }
        }
      }
  }
  private func option(
    _ title: String, _ detail: String, _ icon: String, _ action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: icon).font(.title2).frame(width: 30).foregroundStyle(MesaColor.mint)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).font(.headline)
          Text(detail).font(.subheadline).foregroundStyle(.white.opacity(0.94)).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        Image(systemName: "chevron.right")
      }.foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(
        MesaColor.felt, in: RoundedRectangle(cornerRadius: 16))
    }.buttonStyle(.plain).multilineTextAlignment(.leading).accessibilityLabel(title).accessibilityHint(detail)
  }
}

struct QuickGuide: View {
  var body: some View {
    List {
      Section("En la mesa") {
        rule("Salida", "Abre el 6·6. Si está en el pozo, sale el doble mayor repartido o, si no hay dobles, la ficha con más puntos. En las demás manos, el ganador sale con cualquier ficha.", "flag.fill")
        rule("Tu turno", "Toca una ficha en menta. Si encaja en dos puntas distintas, elige una. Con puntas iguales se coloca sola.", "hand.tap")
        rule("Cabeza", "Si guardas la última ficha que encaja en una punta, nadie más puede cambiarla. Puedes reservarla para salir.", "lock.fill")
        rule("Tranque", "Cuando nadie puede jugar, se comparan los puntos de quien trancó con los del siguiente jugador. Gana quien tenga menos. Si empatan, gana quien trancó.", "stop.circle")
        rule("Pozo", "Son las fichas sin repartir. En la modalidad con robo, roba hasta poder jugar o agotar el pozo. Si sigues sin jugada, pasa.", "square.stack")
      }
      Section("Práctica") {
        rule("Pistas y repaso", "Activa las pistas al jugar contra bots. En Repasar puedes comparar jugadas y compartir el análisis al terminar la mano.", "lightbulb")
      }
      Section("Anotar una partida real") {
        rule("Pases", "El pase de salida, el pase corrido y la capicúa son bonificaciones opcionales. El pase corrido y la capicúa valen lo mismo. Acuerden su valor al crear la partida y registren cada pase a favor del equipo que lo gana.", "plus.circle")
      }
    }.menuSurface().navigationTitle("Guía rápida").navigationBarTitleDisplayMode(.inline)
  }
  private func rule(_ title: String, _ detail: String, _ icon: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Label(title, systemImage: icon).font(.headline).foregroundStyle(MesaColor.mint)
      Text(detail).font(.body).fixedSize(horizontal: false, vertical: true)
    }.padding(.vertical, 4)
  }
}

struct RuleEditor: View {
  @Binding var options: Options
  var fixed = false
  var body: some View {
    VStack(spacing: 12) {
      LabeledContent("Modalidad") {
        Picker("Modalidad", selection: $options.format) {
          ForEach(Format.allCases.filter { !fixed || $0.size >= options.humans }, id: \.self) {
            Text($0.title).tag($0)
          }
        }.labelsHidden().onChange(of: options.format) { _, format in
          if !fixed { options.humans = format.size }
        }
      }
      if !fixed && options.format == .pairs {
        Picker("Jugadores", selection: $options.humans) {
          Text("2 + 2 bots").tag(2)
          Text("3 + bot").tag(3)
          Text("4 personas").tag(4)
        }.menuSegments()
      }
      Text("Meta de puntos")
      Picker("Meta", selection: $options.target) {
        ForEach([100, 150, 200], id: \.self) { Text("\($0)").tag($0) }
      }.menuSegments()
      Text("Tiempo por turno")
      Picker("Tiempo", selection: $options.seconds) {
        ForEach([15, 30, 60], id: \.self) { Text("\($0) s").tag($0) }
      }.menuSegments()
      Conteo(selection: $options.scoring)
      Text("Al vencer el tiempo se juega una ficha válida, se roba o se pasa automáticamente.")
        .font(.footnote)
    }.padding().background(MesaColor.felt, in: RoundedRectangle(cornerRadius: 18))
  }
}

struct OnlineScreen: View {
  @ObservedObject var room: GameRoom
  @StateObject private var sound = TableSound()
  @State private var editing = false
  @State private var draft = Options()
  @State private var leaving = false
  @State private var revealedHand: UUID?
  @Environment(\.accessibilityReduceMotion) private var reduce
  var body: some View {
    VStack(spacing: 4) {
      HStack {
        Button("Salir") {
          if room.view == nil || room.stopped { room.leave() } else { leaving = true }
        }
        Spacer()
        if let s = room.view?.state {
          Button {
            draft = s.options
            editing = true
          } label: { Label("Reglas de la mesa", systemImage: "gearshape").labelStyle(.iconOnly) }
          let mine = s.seat(room.local, offset: 0) % 2
          Text("Nosotros \(s.points[mine])").foregroundStyle(MesaColor.mint)
          Text("Rival \(s.points[1-mine])").foregroundStyle(MesaColor.gold)
          Text("/ \(s.options.target)").foregroundStyle(.white)
          Spacer()
          Button {
            room.unread = false
            room.chatting = true
          } label: {
            Image(systemName: room.unread ? "message.badge.fill" : "message.fill")
          }.accessibilityLabel(room.unread ? "Chat sin leer" : "Chat")
        } else {
          Text(room.options.friends ? "Jugar con amigos" : "Jugar en línea").bold()
        }
      }.font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.72).padding(.horizontal).frame(
        minHeight: 40)
      if room.stopped {
        Text(room.status).foregroundStyle(MesaColor.gold).padding()
        Spacer()
      } else if let snap = room.view {
        if snap.state.phase == .playing
          || (snap.state.reveal != nil && revealedHand != snap.state.stamp.hand)
        {
          LiveBoard(snap: snap, name: room.name, seconds: room.remaining, act: room.act)
            .task(id: snap.state.phase) {
              guard snap.state.reveal != nil else { return }
              do { try await Task.sleep(for: .seconds(1.3)) } catch { return }
              revealedHand = snap.state.stamp.hand
            }
        } else {
          ScrollView {
            VStack(spacing: 12) {
              if snap.state.phase != .lobby {
                Text(snap.state.notice).foregroundStyle(MesaColor.gold)
                if snap.state.phase == .finished {
                  let mine = snap.state.seat(room.local, offset: 0) % 2
                  Text(
                    snap.state.points[mine] >= snap.state.options.target
                      ? "¡Ganamos!" : "Ganó el rival"
                  ).font(.title.bold())
                }
              }
              Seating(
                s: snap.state, local: room.local, host: room.host, name: room.name,
                photos: room.photos, act: room.act)
              controls(snap.state)
            }.padding().frame(maxWidth: 600)
          }
        }
      } else {
        ScrollView {
          VStack(spacing: 16) {
            Text(room.status).font(.callout)
            if room.searching {
              ProgressView()
              Button("Cancelar") { room.leave() }
            } else {
              Text("Reglas de la nueva mesa").font(.headline)
              RuleEditor(options: $room.options)
              Button(room.options.friends ? "Invitar con Game Center" : "Buscar partida") {
                room.search()
              }.buttonStyle(.borderedProminent)
              Text("Chat con frases para toda la mesa").font(.footnote)
            }
          }.padding(24).background(Rail()).padding().frame(maxWidth: 600)
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .background(MesaColor.night.ignoresSafeArea()).foregroundStyle(.white)
      .tint(MesaColor.mint).preferredColorScheme(.dark)
      .onAppear { sound.reload(); room.checkLogin() }
      .onChange(of: room.stopped) { _, stopped in
        if stopped {
          editing = false
          room.chatting = false
        }
      }
      .onChange(of: room.placement) { _, _ in
        if reduce {
          sound.strike()
        } else {
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if room.view != nil { sound.strike() }
          }
        }
      }
      .confirmationDialog("¿Salir y cerrar la mesa para todos?", isPresented: $leaving) {
        Button("Salir de la mesa", role: .destructive) { room.leave() }
      }
      .sheet(isPresented: $room.chatting) { TableChat(room: room) }
      .sheet(isPresented: $editing) {
        ScrollView {
          Text("Reglas de la mesa").font(.title2.bold())
          if room.owner && room.view?.state.editable == true {
          RuleEditor(options: $draft, fixed: true)
          Button("Aplicar y confirmar de nuevo") {
            draft.persist()
            room.act(.configure(draft))
            editing = false
          }
          } else if let o = room.view?.state.options {
            Text(o.format.title)
            Text("Meta \(o.target) · \(o.seconds) s")
            Text(o.scoring.label)
            Text("Solo el anfitrión puede cambiar las reglas antes de la partida o tras la final.")
            Button("Listo") { editing = false }
          }
        }.padding()
      }
  }
  @ViewBuilder private func controls(_ s: PublicTable) -> some View {
    Text("\(s.options.format.title) · Meta \(s.options.target) · \(s.options.seconds) s")
      .font(.subheadline.bold()).padding(.horizontal, 14).padding(.vertical, 8)
      .background(MesaColor.felt, in: Capsule())
    Text("\(s.ready.count) de \(s.options.humans) personas listas")
      .monospacedDigit().accessibilityIdentifier("readyCount")
    if room.owner && s.editable {
      HStack {
        Button("Cambiar reglas") { draft = s.options; editing = true }
        if s.seats.count == 4 {
          Button("Sortear") { room.act(.shuffle) }
          Button("Rotar parejas") { room.act(.rotate) }
        }
      }.buttonStyle(.bordered)
      Text(
        "Toca un asiento para cambiarlo. Cualquier cambio reinicia los puntos y las confirmaciones."
      ).font(.caption)
    }
    if !s.ready.contains(room.local) {
      Button("Estoy listo") { room.act(.ready) }.buttonStyle(.borderedProminent)
    } else if room.owner && s.ready.count == s.options.humans {
      Button(s.phase == .result ? "Siguiente mano" : s.phase == .finished ? "Revancha" : "Comenzar")
      { room.act(.deal) }.buttonStyle(.borderedProminent)
    } else {
      Text(s.ready.count == s.options.humans ? "Esperando al anfitrión…" : "Falta la confirmación de otros jugadores.")
    }
  }
}

struct Seating: View {
  let s: PublicTable, local: String, host: String, name: (String) -> String,
    photos: [String: UIImage], act: (Action) -> Void
  var body: some View {
    VStack(spacing: 12) {
      seat(s.seats.count / 2)
      HStack {
        if s.seats.count == 4 {
          seat(3)
          Spacer()
          seat(1)
        } else {
          Image(systemName: "suit.club.fill").font(.title)
        }
      }
      seat(0)
    }.padding(18).background(MesaColor.felt, in: RoundedRectangle(cornerRadius: 18)).padding(14)
      .background(Rail())
  }
  private func seat(_ offset: Int) -> some View {
    let i = s.seat(local, offset: offset)
    let id = s.seats[i]
    let bot = id.hasPrefix("bot-")
    let color = offset % 2 == 0 ? MesaColor.mint : MesaColor.gold
    return Menu {
      if s.seats.count == 4 && offset % 2 != 0 {
        Button("Elegir de pareja") { act(.swap(i, s.seat(local, offset: 2))) }
      }
      ForEach(s.seats.indices.filter { $0 != i }, id: \.self) { j in
        Button("Cambiar con \(name(s.seats[j]))") { act(.swap(i, j)) }
      }
    } label: {
      VStack(spacing: 4) {
        if let photo = photos[id] {
          Image(uiImage: photo).resizable().frame(width: 36, height: 36).clipShape(Circle())
        } else {
          Image(systemName: bot ? "cpu" : "person.crop.circle.fill").font(.title)
        }
        if offset == 0 || (s.seats.count == 4 && offset == 2) {
          Text(offset == 0 ? "Tú" : "Tu pareja").font(.caption.bold())
        }
        Text(name(id)).bold().lineLimit(1).minimumScaleFactor(0.65)
        Text(
          (id == host ? "Anfitrión · " : "") + (bot || s.ready.contains(id) ? "Listo" : "Pendiente")
        ).font(.caption)
        if let tiles = s.reveal?[i] {
          LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(12), spacing: 2), count: 7), spacing: 4
          ) {
            ForEach(tiles, id: \.self) { tile in
              Bone(a: tile.a, b: tile.b, size: s.seats.count == 4 ? 12 : 10, vertical: true)
                .accessibilityLabel(tile.label)
            }
          }
          Text("\(tiles.reduce(0){$0+$1.sum}) puntos").font(.caption)
        }
      }.foregroundStyle(color)
    }.disabled(host != local || !s.editable).accessibilityIdentifier("lobby-seat-\(offset)")
  }
}

struct TableChat: View {
  @ObservedObject var room: GameRoom
  @State private var report = false
  @State private var reported = ""
  var body: some View {
    NavigationStack {
      List {
        Section("Toda la mesa") {
          if room.restricted {
            Text("Comunicación restringida por Game Center.")
          } else {
            ForEach(room.conversation.messages.indices, id: \.self) { i in
              let entry = room.conversation.messages[i]
              if !room.conversation.muted.contains(entry.0) {
                Text("\(room.name(entry.0)) · \(entry.1.rawValue)")
              }
            }
          }
        }
        if !room.restricted {
          Section("Enviar una frase") {
            ForEach(Phrase.allCases, id: \.self) { phrase in
              Button(phrase.rawValue) { room.say(phrase) }.disabled(room.stopped)
            }
          }
        }
        Section("Jugadores") {
          ForEach(room.participants.sorted().filter { $0 != room.local }, id: \.self) { id in
            Button(
              (room.conversation.muted.contains(id) ? "Escuchar a " : "Silenciar a ")
                + room.name(id)
            ) {
              if !room.conversation.muted.insert(id).inserted { room.conversation.muted.remove(id) }
            }
            Button("Denunciar o bloquear a " + room.name(id)) {
              reported = id
              report = true
            }
          }
          Button("Salir de la mesa", role: .destructive) { room.leave() }
        }
      }.menuSurface().navigationTitle("Chat").toolbar { Button("Cerrar") { room.chatting = false } }
        .alert("Seguridad", isPresented: $report) {
          Button("Abrir Game Center") { room.profile(reported) }
          Button("Cancelar", role: .cancel) {}
        } message: {
          Text(
            "Usa las opciones de seguridad del perfil en Game Center. En iOS 17 busca al jugador entre los recientes. Silenciar solo afecta a esta mesa."
          )
        }
    }
  }
}

extension Options {
  private static var key: String {
    CommandLine.arguments.contains("-testDomino") ? "test.defaults." + (CommandLine.arguments.last ?? "") : "game.defaults"
  }
  static var stored: Options? {
    guard let data = UserDefaults.standard.data(forKey: key),
      let value = try? JSONDecoder().decode(Options.self, from: data), value.valid else { return nil }
    return value
  }
  func persist() {
    if valid { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key) }
  }
}

struct DefaultsScreen: View {
  @ObservedObject var updates: BetaUpdates
  @State private var options = Options.stored ?? Options()
  @StateObject private var sound = TableSound()
  var body: some View {
    NavigationStack {
      List {
        Section("Partidas") {
          NavigationLink {
            ScrollView {
              VStack(alignment: .leading, spacing: 14) {
                Text("Se aplica a las nuevas mesas. La meta y el tiempo solo se usan en línea.")
                RuleEditor(options: $options)
              }.padding()
            }.menuSurface().navigationTitle("Reglas por defecto").navigationBarTitleDisplayMode(.inline)
          } label: {
            VStack(alignment: .leading, spacing: 5) {
              Label("Reglas por defecto", systemImage: "slider.horizontal.3")
              Text("\(options.format.title) · En línea: \(options.target) puntos, \(options.seconds) s")
                .font(.subheadline).foregroundStyle(.secondary)
            }
          }
        }
        Section("Mesa y sonido") { SoundControls(sound: sound) }
        Section("Ayuda y actualizaciones") {
          NavigationLink { QuickGuide() } label: { Label("Guía rápida", systemImage: "questionmark.circle") }
          NavigationLink { UpdatesScreen(updates: updates) } label: {
            Label("Acerca de / Actualizaciones", systemImage: "info.circle")
          }
        }
      }.menuSurface().navigationTitle("Configurar")
        .onAppear { options = Options.stored ?? Options(); sound.reload() }
        .onChange(of: options) { _, o in o.persist() }
    }
  }
}

struct Conteo: View {
  @Binding var selection: PracticeScoring
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Conteo").bold()
      ForEach([PracticeScoring.all, .losing], id: \.self) { rule in
        Button { selection = rule } label: {
          Label(rule.label, systemImage: selection == rule ? "checkmark.circle.fill" : "circle")
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }.buttonStyle(.plain).accessibilityAddTraits(selection == rule ? .isSelected : [])
      }
      Text("Al terminar cada mano se suman los puntos de las fichas indicadas y se otorgan al ganador. Las fichas del pozo no cuentan.").font(.footnote)
    }
  }
}
