import SwiftUI

extension BetaUpdates {
  static func forApp() -> BetaUpdates {
    #if DEBUG
    if CommandLine.arguments.contains("-testDomino") {
      let defaults = UserDefaults(suiteName: "DominoUpdateTests")!
      defaults.removePersistentDomain(forName: "DominoUpdateTests")
      return BetaUpdates(defaults: defaults) {
        Data(#"{"schema":1,"bundleId":"com.jsrd12.dominoscorekeeper","version":"1.0","build":6}"#.utf8)
      }
    }
    #endif
    return BetaUpdates()
  }
}

struct UpdatesScreen: View {
  @ObservedObject var updates: BetaUpdates
  @Environment(\.openURL) private var openURL

  var body: some View {
    Form {
      Section("Versión instalada") {
        Text(updates.installed?.label ?? "Versión no disponible")
          .accessibilityIdentifier("installedVersion")
      }
      Section("Última beta publicada") {
        if let beta = updates.latest {
          Text(beta.label).accessibilityIdentifier("publishedVersion")
        }
        switch updates.status {
        case .idle: Text("Sin comprobar")
        case .checking: ProgressView("Buscando actualizaciones…")
        case .current: Text("Estás al día respecto a la última beta publicada.")
        case .newer: Text("Hay una versión beta más reciente. Comprueba si está disponible para tu cuenta en TestFlight.")
        case .unavailable: Text("No se pudo comprobar la versión. Revisa tu conexión e inténtalo de nuevo.")
        }
        Button("Buscar actualizaciones") {
          Task { await updates.check(manual: true) }
        }.disabled(updates.status == .checking)
      }
      Section {
        Button("Abrir TestFlight") {
          openURL(URL(string: "itms-beta://")!) { accepted in
            if !accepted { openURL(URL(string: "https://apps.apple.com/app/id899247664")!) }
          }
        }
      } footer: {
        Text("TestFlight gestiona la instalación y las actualizaciones automáticas.")
      }
    }.menuSurface().navigationTitle("Actualizaciones").navigationBarTitleDisplayMode(.inline)
  }
}
