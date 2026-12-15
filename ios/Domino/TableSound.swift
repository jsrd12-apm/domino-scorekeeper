import AVFoundation
import SwiftUI

// A local, synthesized double impact. Ambient respects Silent Mode and mixes
// with music, including during the in-settings sound preview.
@MainActor final class TableSound: ObservableObject {
  private var player: AVAudioPlayer?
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

  func strike() {
    guard enabled && volume > 0 else { return }
    if player == nil {
      guard let url = Bundle.main.url(forResource: "WoodTap", withExtension: "wav") else {
        unavailable = true
        return
      }
      do {
        try AVAudioSession.sharedInstance().setCategory(.ambient)
        player = try AVAudioPlayer(contentsOf: url)
      } catch {
        unavailable = true
        return
      }
    }
    guard let player else { return }
    player.currentTime = 0
    player.volume = Float(volume)
    unavailable = !player.play()
  }
}

struct SoundSettings: View {
  @ObservedObject var sound: TableSound
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      Form {
        Section {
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
        } header: {
          Text("Mesa de práctica")
        } footer: {
          Text("Suena al colocar una ficha en la mesa. Respeta el modo silencio del iPhone.")
        }
      }.navigationTitle("Ajustes").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Listo") { dismiss() } }
    }
  }
}
