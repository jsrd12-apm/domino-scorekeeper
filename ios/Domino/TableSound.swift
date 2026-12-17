import AVFoundation
import SwiftUI

// Six recorded wood strikes (original and crisp). Ambient respects Silent Mode and mixes
// with music, including during the in-settings sound preview.
@MainActor final class TableSound: ObservableObject {
  private var players = [AVAudioPlayer]()
  private var lastIndex: Int?
  private let defaults: UserDefaults
  @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "practice.tapEnabled") } }
  @Published var volume: Double { didSet { defaults.set(volume, forKey: "practice.tapVolume") } }
  init() {
    let store =
      CommandLine.arguments.contains("-testDomino")
      ? UserDefaults(suiteName: "tests." + (CommandLine.arguments.last ?? "practice"))! : .standard
    defaults = store
    enabled = store.object(forKey: "practice.tapEnabled") as? Bool ?? true
    volume = store.object(forKey: "practice.tapVolume") as? Double ?? 0.70
  }
  @Published private(set) var unavailable = false

  func reload() {
    enabled = defaults.object(forKey: "practice.tapEnabled") as? Bool ?? true
    volume = defaults.object(forKey: "practice.tapVolume") as? Double ?? 0.70
  }
  func strike() {
    guard enabled && volume > 0 else { return }
    if players.isEmpty {
      do {
        try AVAudioSession.sharedInstance().setCategory(.ambient)
        players = try ["domino_reference_1", "domino_reference_2", "domino_reference_3",
                       "domino_crisp_1", "domino_crisp_2", "domino_crisp_3"].map { name in
          guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
            throw CocoaError(.fileNoSuchFile)
          }
          let tap = try AVAudioPlayer(contentsOf: url)
          tap.prepareToPlay()
          return tap
        }
      } catch {
        unavailable = true
        return
      }
    }
    guard let index = players.indices.filter({ $0 != lastIndex }).randomElement() else { return }
    lastIndex = index
    let player = players[index]
    player.currentTime = 0
    player.volume = Float(volume)
    unavailable = !player.play()
  }
}

struct SoundSettings: View {
  @ObservedObject var sound: TableSound
  @Binding var rule: PracticeScoring
  let completed: Bool
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      Form {
        Section {
          SoundControls(sound: sound)
        } header: {
          Text("Mesa de práctica")
        } footer: {
          Text("Suena al colocar una ficha en la mesa. Respeta el modo silencio del iPhone.")
        }
        Section {
          Conteo(selection: $rule)
        } header: {
          Text(completed ? "Conteo · Próxima mano" : "Conteo")
        }
      }.menuSurface().navigationTitle("Sonido y conteo").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Listo") { dismiss() } }
    }
  }
}

struct SoundControls: View {
  @ObservedObject var sound: TableSound
  var body: some View {
    Group {
          Toggle("Sonido de fichas", isOn: $sound.enabled)
          if sound.enabled {
            HStack {
              Image(systemName: "speaker.fill")
              Slider(value: $sound.volume, in: 0...1, step: 0.05)
                .accessibilityLabel("Volumen")
              Image(systemName: "speaker.wave.3.fill")
            }
            Button("Probar sonido") { sound.strike() }.disabled(sound.volume == 0)
            if sound.unavailable {
              Text("No se pudo reproducir el sonido.").foregroundStyle(.secondary)
            }
          }
    }
  }
}
