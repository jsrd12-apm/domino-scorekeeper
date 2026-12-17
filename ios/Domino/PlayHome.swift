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
      Section {
        rule("Cuadra la mesa", "El dominó dominicano se juega en pareja, dos contra dos. Tu compañero se sienta frente a ti. Ese es tu frente. Son 28 fichas, del doble blanco (0·0) al doble seis (6·6). Siete por cabeza, sin pozo ni robo.", "person.2.fill")
        rule("La salida", "¿Te tocó el burro, el 6·6? ¡Tú sales con él! Después de la primera mano, quien ganó sale con la ficha que quiera.", "flag.fill")
        rule("Pega o pasa", "La vuelta va hacia la derecha. Si hay un 5 en una punta, ahí pega cualquier ficha con un 5. ¿No tienes por dónde? Di «paso» o dale un toquecito a la mesa. Si puedes pegar, te toca jugar.", "hand.tap")
      } header: {
        Text("El ABC del juego").font(.title2.bold()).foregroundStyle(.white).textCase(nil)
      }
      Section {
        rule("Combina con tu frente", "En pareja, lo de siempre es darle juego a tu frente y taparles las fichas a los contrarios. Fíjate en los números que repite cada quien y en los que los ponen a pasar.", "person.2.fill")
        rule("Repite la salida", "Si tu frente salió con el doble cinco y te toca abrir una punta, vuelve a ponerle el 5 si puedes. Si el 5 sigue ahí, juega por la otra punta para no matarle la salida.", "repeat")
        rule("Tápale el palo al contrario", "¿El rival insiste con el 4 y ya pasó al 2? Si tienes el 4·2, le tapas el 4 y le dejas el 2. ¡A ver si vuelve a pasar!", "hand.raised")
        rule("Guarda la cabeza", "Si hay un 6 abierto y tu 2·6 es la última ficha que queda con un 6, esa punta es tuya. Guárdala hasta que te convenga moverla.", "key.fill")
        rule("¿Tranco o dejo correr?", "Cuenta las fichas que han salido y piensa qué jugadas quedan. Si trancas tú, te cuentas con el de tu derecha. Si calculas que te quedan menos tantos o que empatan, busca el tranque. Si vas pesado, deja una punta abierta y descarga primero.", "lock.fill")
      } header: {
        Text("Estrategias de juego").font(.title2.bold()).foregroundStyle(.white).textCase(nil)
      }
      Section("¿Quién se lleva la mano?") {
        rule("¡Dominó!", "Sueltas tu última ficha y tu equipo gana la mano. Ahora toca contar los tantos que quedaron.", "checkmark.circle")
        rule("Tranque", "Ya nadie puede pegar. Si tú trancaste, cuenta tus tantos y compáralos con los del jugador a tu derecha. Gana el que tenga menos. Si quedan iguales, ganas tú por haber trancado.", "lock.fill")
        rule("Saca la cuenta", "Cada puntito vale uno. Un 4·6 vale 10. Si ustedes ganan y a los rivales les quedan 13 tantos, se anotan 13 al contar solo las de los perdedores. Si cuentan todas y a ustedes les quedan 8, se anotan 21.", "sum")
        rule("La meta", "¿A cuánto vamos? En Anotar arrancas a 200 y puedes cambiar la meta. En línea elige 100, 150 o 200. En práctica juegas sin meta.", "trophy.fill")
      }
      Section("Jugadas calientes") {
        rule("Capicúa", "Las puntas son 2 y 5. Tu última ficha es el 2·5 y puedes irte por cualquiera de las dos puntas. ¡Capicúa! Las puntas tienen que ser distintas y ninguna de las dos fichas de los extremos puede ser un doble.", "arrow.left.and.right")
        rule("Chuchazo", "Te vas con la chucha, el doble blanco (0·0). ¡Eso es un chuchazo! En DominoRD no da puntos extra por sí solo.", "bolt.fill")
        rule("Pase corrido", "Pegas, los otros tres pasan y te vuelve el turno. ¡Juegas otra vez!", "arrow.triangle.2.circlepath")
        rule("Pase de salida", "Sales y el jugador a tu derecha no tiene con qué pegar. Lo pusiste a pasar de una vez.", "flag.checkered")
        rule("Los premios en Anotar", "De entrada, la capicúa y el pase corrido valen 25 puntos cada uno. El pase de salida vale 10. Toca «Reglas del juego» para cambiarlos o quitarlos. Al anotar, marca cada premio una sola vez para el equipo que se lo ganó.", "plus.circle")
      }
      Section("En DominoRD") {
        rule("Para pegar en la app", "Toca una ficha marcada en verde. Si pega por dos puntas distintas, escoge por cuál. Si son iguales, la app la coloca por ti.", "hand.tap")
        rule("Uno contra uno", "Pueden jugar con 14 fichas cada uno o con 7. Con 7, las que sobran forman el pozo. Si juegan con robo y no puedes pegar, roba hasta que puedas o se acabe el pozo. Si el 6·6 quedó en el pozo, sale el doble mayor repartido o, si no hay dobles, la ficha de más tantos.", "square.stack")
        rule("Pistas y repaso", "¿Estás jugando contra bots? Toca «Ver pista» si tienes dudas. En «Repasar» puedes comparar jugadas y compartir el análisis al terminar la mano. En línea juegas sin pistas.", "lightbulb")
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
