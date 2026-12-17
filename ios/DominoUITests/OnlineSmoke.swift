import XCTest

final class OnlineSmoke: XCTestCase {
  func testPlayModes() {
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    for (mode, start) in [
      ("Jugar con amigos", "Invitar con Game Center"), ("Jugar en línea", "Buscar partida"),
    ] {
      app.buttons[mode].tap()
      XCTAssertTrue(app.buttons[start].waitForExistence(timeout: 5))
      XCTAssertTrue(app.staticTexts["Meta de puntos"].exists)
      XCTAssertTrue(app.staticTexts["Tiempo por turno"].exists)
      app.buttons["Salir"].tap()
    }
    app.scrollViews.buttons["Jugar contra bots"].tap()
    XCTAssertTrue(app.navigationBars["Práctica"].waitForExistence(timeout: 4))
  }

  func testLocalLayout() {
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-testOnlineLayout", UUID().uuidString]
    app.launch()
    defer { XCUIDevice.shared.orientation = .portrait }
    for i in 0..<4 {
      XCTAssertTrue(app.descendants(matching: .any)["lobby-seat-\(i)"].waitForExistence(timeout: 4))
    }
    app.buttons["Probar fichas"].tap()
    let faces = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'own-'"))
    guard faces.firstMatch.waitForExistence(timeout: 8) else { XCTFail("Own tile rack not found"); return }
    for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
      XCUIDevice.shared.orientation = orientation
      // Rotation changes UIKit's coordinate space and animates the SwiftUI layout.
      // Measure only after the orientation and every tile frame have settled.
      var frames: [CGRect] = []
      var previous: [CGRect] = []
      var previousBounds = CGRect.zero
      var settled = false
      let deadline = Date().addingTimeInterval(10)
      repeat {
        let bounds = app.frame
        let current = faces.allElementsBoundByIndex.map(\.frame)
        let correctOrientation = orientation.isLandscape
          ? bounds.width > bounds.height : bounds.height > bounds.width
        let stable = current.count == 7 && previous.count == 7
          && current == previous && bounds == previousBounds
        frames = current
        if correctOrientation && stable && current.allSatisfy({ !$0.isEmpty }) {
          settled = true
          break
        }
        previous = current
        previousBounds = bounds
        Thread.sleep(forTimeInterval: 0.6)
      } while Date() < deadline
      let screen = app.frame
      print("Online rack \(orientation.rawValue): screen=\(screen), tiles=\(frames)")
      let evidence = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
      evidence.name = orientation.isLandscape ? "Online-straight-rack-landscape" : "Online-straight-rack-portrait"
      evidence.lifetime = .keepAlways
      add(evidence)
      XCTAssertTrue(settled, "Tile layout did not stabilize after rotation")
      XCTAssertEqual(frames.count, 7)
      for (index, frame) in frames.enumerated() {
        XCTAssertTrue(screen.contains(frame), "Tile outside screen: \(frame)")
        XCTAssertEqual(frame.midY, frames[0].midY, accuracy: 2, "Tiles must be in a straight row")
        for other in frames.dropFirst(index + 1) { XCTAssertFalse(frame.intersects(other), "Overlapping tiles") }
      }
      for i in 1...3 {
        let rack = app.descendants(matching: .any)["online-seat-\(i)"]
        XCTAssertTrue(rack.label.contains("7 fichas"))
      }
      XCTAssertFalse(
        app.staticTexts.matching(NSPredicate(format: "label MATCHES '^[0-9]+( fichas)?$'"))
          .firstMatch.exists)
      for text in ["Pista", "Repasar", "Deshacer", "Consejo"] {
        XCTAssertFalse(app.buttons[text].exists)
      }
    }
  }
}
