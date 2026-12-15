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
    app.buttons["Empezar partida"].tap()
    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 12))
  }
}
