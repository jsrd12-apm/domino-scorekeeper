import XCTest

final class Smoke: XCTestCase {
  func testPlay() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    let add = app.buttons["Anotar para Nosotros"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 8))
    add.tap()
    let f = app.textFields.firstMatch
    XCTAssertTrue(f.waitForExistence(timeout: 4))
    f.tap()
    f.typeText("42")
    let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Guardar"))
      .firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 4))
    save.tap()
    XCTAssertTrue(app.staticTexts["42"].firstMatch.waitForExistence(timeout: 4))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts["42"].firstMatch.waitForExistence(timeout: 5))
    app.tabBars.buttons["Práctica"].tap()
    app.buttons["1 contra 1"].tap()
    app.buttons["Empezar partida"].tap()

    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 12))
  }

  func testPracticeEnds() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-bothEnds", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Práctica"].tap()
    let tile = app.buttons["tile-2-5"]
    XCTAssertTrue(tile.waitForExistence(timeout: 6))
    let left = app.buttons["end-0"]
    let right = app.buttons["end-1"]
    XCTAssertFalse(left.isEnabled)
    app.buttons["hint"].tap()
    XCTAssertTrue(app.staticTexts["advice"].waitForExistence(timeout: 3))
    XCTAssertTrue(app.staticTexts["advice"].label.contains("2·5"))
    XCTAssertTrue(left.isEnabled && right.isEnabled)
    XCTAssertTrue(right.label.contains("recomendado"))
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = "Hint"
    screenshot.lifetime = .keepAlways
    add(screenshot)
    XCUIDevice.shared.orientation = .landscapeLeft
    defer { XCUIDevice.shared.orientation = .portrait }
    XCTAssertTrue(left.isHittable && right.isHittable)
    Thread.sleep(forTimeInterval: 0.8)
    let wide = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    wide.name = "HintWide"
    wide.lifetime = .keepAlways
    add(wide)
    XCUIDevice.shared.orientation = .portrait
    Thread.sleep(forTimeInterval: 0.6)
    right.tap()

    XCTAssertTrue(app.staticTexts["Juega Rival 1"].waitForExistence(timeout: 2))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("2·5"))
    app.buttons["Deshacer"].tap()
    XCTAssertTrue(tile.waitForExistence(timeout: 3))
    tile.tap()
    XCTAssertTrue(left.isEnabled && right.isEnabled)
    tile.press(forDuration: 0.15, thenDragTo: left)
    XCTAssertTrue(app.staticTexts["Juega Rival 1"].waitForExistence(timeout: 2))
    XCTAssertTrue(app.staticTexts["Juega Compañero"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Rival 1"))
    XCTAssertTrue(app.staticTexts["Juega Rival 2"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 5))
  }
  func testPasses() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    app.buttons["Opciones"].tap()
    app.buttons["Nueva partida o serie"].tap()
    for title in ["Pase de salida", "Paso corrido"] {
      let rule = app.buttons[title]
      XCTAssertTrue(rule.waitForExistence(timeout: 4))
      rule.tap()
      XCTAssertEqual(rule.value as? String, "No")
    }
    app.buttons["Empezar"].tap()
    XCTAssertTrue(app.buttons["Anotar para Nosotros"].waitForExistence(timeout: 4))
    XCTAssertFalse(app.buttons["Pases"].exists)
    app.buttons["Anotar para Nosotros"].tap()
    XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 4))
    XCTAssertEqual(app.steppers.count, 0)
  }

}
