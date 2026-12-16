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
    app.scrollViews.buttons["Práctica"].tap()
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
    XCTAssertTrue(faces.firstMatch.waitForExistence(timeout: 4))
    for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
      XCUIDevice.shared.orientation = orientation
      let frames = faces.allElementsBoundByIndex.map(\.frame)
      XCTAssertEqual(frames.count, 7)
      for (index, frame) in frames.enumerated() {
        XCTAssertTrue(app.frame.contains(frame))
        XCTAssertEqual(frame.midY, frames[0].midY, accuracy: 1)
        for other in frames.dropFirst(index + 1) { XCTAssertFalse(frame.intersects(other)) }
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
