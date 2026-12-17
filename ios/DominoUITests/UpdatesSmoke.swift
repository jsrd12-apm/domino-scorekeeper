import XCTest

final class UpdatesSmoke: XCTestCase {
  func testUpdates() {
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    let tab = app.tabBars.buttons["Configurar"]
    XCTAssertTrue(tab.waitForExistence(timeout: 8))
    tab.tap()
    app.buttons["Acerca de / Actualizaciones"].tap()
    let installed = app.staticTexts["installedVersion"]
    XCTAssertTrue(installed.waitForExistence(timeout: 4))
    XCTAssertTrue(installed.label.hasPrefix("1.0 (9) · "))
    XCTAssertFalse(installed.label.contains("Fecha no disponible"))
    app.buttons["Buscar actualizaciones"].tap()
    XCTAssertTrue(app.staticTexts["Estás al día respecto a la última beta publicada."].waitForExistence(timeout: 4))
    XCTAssertEqual(app.staticTexts["publishedVersion"].label, "1.0 (6) · Fecha no disponible")
    XCTAssertTrue(app.buttons["Abrir TestFlight"].exists)
  }
}
