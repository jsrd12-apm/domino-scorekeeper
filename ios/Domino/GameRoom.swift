import GameKit
import SwiftUI

@MainActor
final class GameRoom: NSObject, ObservableObject, @preconcurrency GKLocalPlayerListener,
  @preconcurrency GKMatchmakerViewControllerDelegate, GKMatchDelegate
{
  @Published var options = Options()
  @Published var showing = false
  @Published var status = ""
  @Published private(set) var view: Snapshot?
  @Published private(set) var stopped = false
  @Published private(set) var searching = false
  @Published var conversation = Conversation()
  @Published var unread = false
  @Published var chatting = false
  @Published var remaining = 0
  @Published var placement = 0
  @Published var photos = [String: UIImage]()
  private var match: GKMatch?
  private var dealer: Dealer?
  private var peers = [String: GKPlayer]()
  private var invitedBy: String?
  private var generation = UUID()
  private var thinking: Task<Void, Never>?
  private var ticker: Task<Void, Never>?
  private var expiry = 0.0
  private var heard = [String: Double]()
  private var nextPulse = 0.0
  private var listener = false
  private var installed = false
  private var login: UIViewController?
  private var pending: GKInvite?
  private var recipients = [GKPlayer]()
  private let player = GKLocalPlayer.local
  private(set) var local = ""
  private(set) var host = ""
  var owner: Bool { local == host && !local.isEmpty }
  var restricted: Bool { !player.isAuthenticated || player.isPersonalizedCommunicationRestricted }
  var participants: Set<String> { Set(peers.keys).union([local]) }
  private var now: Double { ProcessInfo.processInfo.systemUptime }
  func name(_ id: String) -> String {
    if id == local { return "Tú" }
    return peers[id]?.displayName ?? "Bot \(id.suffix(1))"
  }
  private var presenter: UIViewController? {
    var top =
      (UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive }
      as? UIWindowScene)?.keyWindow?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }
  func authenticate() {
    guard !installed, !CommandLine.arguments.contains("-testDomino") else { return }
    installed = true
    player.authenticateHandler = { [weak self] controller, _ in
      Task { @MainActor in
        guard let self else { return }
        self.login = controller
        if self.player.isAuthenticated && !self.player.isMultiplayerGamingRestricted {
          if !self.listener {
            self.player.register(self)
            self.listener = true
          }
          if self.match != nil && self.local != self.player.gamePlayerID {
            self.pause()
            return
          }
          if !self.searching && self.match == nil {
            self.status = "Game Center · " + self.player.displayName
          }
        } else if self.match != nil {
          self.pause()
        } else if self.showing {
          self.checkLogin()
        }
      }
    }
  }
  func enter(_ friends: Bool) {
    options = Options.stored ?? Options()
    options.friends = friends
    showing = true
    authenticate()
  }
  func checkLogin() {
    if let login, let presenter {
      self.login = nil
      presenter.present(login, animated: true)
    } else if !player.isAuthenticated {
      status = "Inicia sesión en Game Center desde Ajustes. La práctica sigue disponible."
    } else if player.isMultiplayerGamingRestricted {
      status = "Esta cuenta no permite partidas en línea."
    } else if let invite = pending {
      pending = nil
      present(GKMatchmakerViewController(invite: invite))
    } else if !searching && match == nil {
      status = "Game Center · " + player.displayName
    }
  }
  func player(_ player: GKPlayer, didAccept invite: GKInvite) {
    guard match == nil, !searching, !invite.isHosted else { return }
    options.friends = true
    invitedBy = invite.sender.gamePlayerID
    pending = invite
    if showing { checkLogin() } else { showing = true }
  }
  func player(_ player: GKPlayer, didRequestMatchWithRecipients recipients: [GKPlayer]) {
    guard !searching, match == nil, (1...3).contains(recipients.count) else { return }
    self.recipients = recipients
    options = Options.stored ?? Options()
    options.friends = true
    options.humans = recipients.count + 1
    if options.humans > 2 { options.format = .pairs }
    showing = true
  }
  func search() {
    guard !searching, match == nil, options.valid else { return }
    guard player.isAuthenticated, !player.isMultiplayerGamingRestricted else {
      checkLogin()
      return
    }
    invitedBy = nil
    let r = GKMatchRequest()
    r.minPlayers = options.humans
    r.maxPlayers = options.humans
    r.defaultNumberOfPlayers = options.humans
    options.persist()
    r.playerGroup = options.group
    if options.friends {
      if recipients.count == options.humans - 1 { r.recipients = recipients }
      let vc = GKMatchmakerViewController(matchRequest: r)
      vc?.matchmakingMode = .inviteOnly
      present(vc)
    } else {
      searching = true
      status = "Buscando jugadores…"
      let token = generation
      GKMatchmaker.shared().findMatch(for: r) { [weak self] game, _ in
        Task { @MainActor in
          guard let self, self.generation == token else {
            game?.disconnect()
            return
          }
          self.found(game)
        }
      }
    }
  }
  private weak var picker: GKMatchmakerViewController?
  private func present(_ vc: GKMatchmakerViewController?) {
    guard let vc, let presenter else {
      status = "No se pudo abrir la invitación."
      return
    }
    searching = true
    picker = vc
    vc.matchmakerDelegate = self
    presenter.present(vc, animated: true)
  }
  func matchmakerViewControllerWasCancelled(_ vc: GKMatchmakerViewController) {
    guard vc === picker else { return }
    vc.dismiss(animated: true)
    searching = false
    status = "Invitación cancelada."
  }
  func matchmakerViewController(_ vc: GKMatchmakerViewController, didFailWithError error: Error) {
    matchmakerViewControllerWasCancelled(vc)
    status = "Game Center no pudo reunir la mesa."
  }
  func matchmakerViewController(_ vc: GKMatchmakerViewController, didFind game: GKMatch) {
    guard vc === picker else {
      game.disconnect()
      return
    }
    vc.dismiss(animated: true)
    found(game)
  }
  private func found(_ game: GKMatch?) {
    guard let game else {
      searching = false
      status = "No se encontró partida. Inténtalo de nuevo."
      return
    }
    match = game
    game.delegate = self
    status = "Esperando a todos los jugadores…"
    connect(game)
  }
  private func connect(_ game: GKMatch) {
    guard game.expectedPlayerCount == 0, peers.isEmpty, !stopped else { return }
    local = player.gamePlayerID
    for peer in game.players {
      let id = peer.gamePlayerID
      guard id != local, peers[id] == nil, !id.hasPrefix("bot-") else {
        pause()
        return
      }
      peers[id] = peer
    }
    guard
      let admission = Admission(
        local: local, others: Array(peers.keys), inviter: invitedBy, options: options)
    else {
      pause()
      return
    }
    host = admission.host
    for p in game.players + [player] {
      let id = p.gamePlayerID
      let token = generation
      p.loadPhoto(for: .small) { [weak self] image, _ in
        Task { @MainActor in if self?.generation == token { self?.photos[id] = image } }
      }
    }
    for id in peers.keys { heard[id] = now }
    nextPulse = 0
    if owner {
      dealer = Dealer(admission.order, options)
      broadcast()
    }
    ticker = Task { [weak self] in
      while !Task.isCancelled {
        self?.tick()
        do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
      }
    }
  }
  nonisolated func match(
    _ game: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState
  ) {
    let token = ObjectIdentifier(game)
    let id = player.gamePlayerID
    DispatchQueue.main.async { [weak self] in
      guard let game = self?.match, ObjectIdentifier(game) == token else { return }
      self?.connection(game, id: id, state: state)
    }
  }
  private func connection(_ game: GKMatch, id: String, state: GKPlayerConnectionState) {
    guard game === match else { return }
    if state == .disconnected { pause() }
    if state == .connected {
      if !peers.isEmpty && peers[id] == nil {
        pause()
        return
      }
      connect(game)
    }
  }
  nonisolated func match(_ game: GKMatch, didFailWithError error: Error?) {
    let token = ObjectIdentifier(game)
    DispatchQueue.main.async { [weak self] in
      guard let game = self?.match, ObjectIdentifier(game) == token else { return }
      self?.pause()
    }
  }
  private func tick() {
    guard !stopped else { return }
    if restricted && !conversation.messages.isEmpty {
      conversation = Conversation()
      unread = false
    }
    if !player.isAuthenticated || player.isMultiplayerGamingRestricted
      || player.gamePlayerID != local || heard.values.contains(where: { now - $0 > 12 })
    {
      pause()
      return
    }
    if now >= nextPulse {
      nextPulse = now + 3
      send(.hello, to: Array(peers.values))
    }
    if dealer?.tick(now: now) == true { broadcast() }
    if thinking == nil, let (stamp, view) = dealer?.botTurn(now: now), let state = dealer?.state {
      thinking = Task { [weak self] in
        let decision = await view.background(3, scores: state.points, target: state.options.target)
        guard !Task.isCancelled, let self else { return }
        self.thinking = nil
        let time = self.now
        if self.dealer?.finishBot(decision.move, stamp: stamp, now: time) == true { self.broadcast() }
      }
    }
    let n = max(0, Int(ceil(expiry - now)))
    if remaining != n { remaining = n }
  }
  private func send(_ packet: Packet, to players: [GKPlayer]) {
    guard !stopped, let match, !players.isEmpty else { return }
    do { try match.send(JSONEncoder().encode(Wire7(dominoRD7: packet)), to: players, dataMode: .reliable) } catch {
      pause()
    }
  }
  nonisolated func match(_ game: GKMatch, didReceive data: Data, fromRemotePlayer sender: GKPlayer)
  {
    guard data.count <= 16384 else { return }
    let token = ObjectIdentifier(game)
    let id = sender.gamePlayerID
    DispatchQueue.main.async { [weak self] in
      guard let game = self?.match, ObjectIdentifier(game) == token else { return }
      self?.receive(data: data, id: id)
    }
  }
  private func receive(data: Data, id: String) {
    guard !stopped, let sender = peers[id],
      let packet = try? JSONDecoder().decode(Wire7.self, from: data).dominoRD7
    else { return }
    switch packet {
    case .hello:
      heard[id] = now
      if owner, let dealer { send(.state(dealer.snapshot(id, now: now)), to: [sender]) }
    case .state(let snapshot):
      if !owner { apply(snapshot, from: id) }
    case .command(let request):
      if dealer?.receive(request, from: id, now: now) == true { broadcast() }
    case .chat(let phrase):
      if conversation.accept(
        phrase, from: id, participants: participants, restricted: restricted, now: now)
      {
        unread = !chatting
      }
    case .leave: pause()
    }
  }
  func profile(_ id: String) {
    guard let peer = peers[id] else { return }
    if #available(iOS 18.0, *) {
      GKAccessPoint.shared.trigger(player: peer) {}
    } else {
      GKAccessPoint.shared.trigger(state: .localPlayerProfile) {}
    }
  }
  func say(_ phrase: Phrase) {
    guard !stopped, view != nil,
      conversation.accept(
        phrase, from: local, participants: participants, restricted: restricted, now: now)
    else { return }
    send(.chat(phrase), to: Array(peers.values))
  }
  func act(_ action: Action) {
    guard let view, !stopped, player.isAuthenticated, !player.isMultiplayerGamingRestricted,
      player.gamePlayerID == local
    else { return }
    let r = Request(stamp: view.state.stamp, action: action)
    if owner {
      if dealer?.receive(r, from: local, now: now) == true { broadcast() }
    } else if let p = peers[host] {
      send(.command(r), to: [p])
    }
  }
  private func broadcast() {
    guard let dealer, !stopped else { return }
    apply(dealer.snapshot(local, now: now), from: local)
    for (id, peer) in peers { send(.state(dealer.snapshot(id, now: now)), to: [peer]) }
  }
  private func apply(_ next: Snapshot, from id: String) {
    guard
      next.accepts(local: local, from: id, host: host, humans: participants, previous: view?.state)
    else { return }
    if view == nil
      && (next.state.options.friends != options.friends
        || (!options.friends && next.state.options != options))
    {
      pause()
      return
    }
    if let old = view?.state, old.stamp.hand == next.state.stamp.hand,
      next.state.line.count == old.line.count + 1
    {
      placement += 1
    }
    view = next
    searching = false
    expiry = now + next.remaining
    remaining = Int(ceil(next.remaining))
  }
  private func pause() {
    stopped = true
    searching = false
    dealer?.disconnect()
    thinking?.cancel()
    thinking = nil
    ticker?.cancel()
    match?.delegate = nil
    match?.disconnect()
    status = "Mesa en pausa · Se perdió la conexión. Sal y crea otra partida."
  }
  func leave() {
    if match != nil {
      send(.leave, to: Array(peers.values))
    } else if searching {
      GKMatchmaker.shared().cancel()
    }
    generation = UUID()
    thinking?.cancel()
    thinking = nil
    ticker?.cancel()
    match?.delegate = nil
    match?.disconnect()
    match = nil
    picker = nil
    pending = nil
    invitedBy = nil
    recipients = []
    peers = [:]
    photos = [:]
    heard = [:]
    nextPulse = 0
    dealer = nil
    view = nil
    conversation = Conversation()
    unread = false
    chatting = false
    searching = false
    stopped = false
    showing = false
    status = ""
  }
}
