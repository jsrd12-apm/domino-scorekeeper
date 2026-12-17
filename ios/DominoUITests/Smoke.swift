import XCTest

final class Smoke: XCTestCase {
  func testScorecardCustomization() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-scoreStart", UUID().uuidString]
    app.launch()
    let home = app.buttons["Nueva partida"]
    XCTAssertTrue(home.waitForExistence(timeout: 6))
    XCTAssertGreaterThanOrEqual(home.frame.height, 48)
    XCTAssertGreaterThanOrEqual(app.buttons["Editar equipos"].frame.height, 48)
    func capture(_ title: String) {
      let shot = XCTAttachment(screenshot: app.screenshot())
      shot.name = title
      shot.lifetime = .keepAlways
      add(shot)
    }
    capture("Anotar-logo")
    app.buttons["editTeam-0"].tap()
    app.buttons["team-0-Celeste"].tap()
    capture("Anotar-colores")
    app.buttons["Listo"].tap()
    app.buttons["editScoreRules"].tap()
    app.buttons["150"].tap()
    app.buttons["Guardar"].tap()
    XCTAssertTrue(app.buttons["editScoreRules"].label.contains("150"))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.buttons["editTeam-0"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["editTeam-0"].label.contains("Celeste"))
    XCTAssertTrue(app.buttons["editScoreRules"].label.contains("150"))
    capture("Anotar-personalizado")
  }

  func testWelcomeAndEntry() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    XCTAssertTrue(app.buttons["Jugar contra bots"].waitForExistence(timeout: 6))
    XCTAssertTrue(app.descendants(matching: .any)["dominoBrand"].firstMatch.exists)
    let home = XCTAttachment(screenshot: app.screenshot())
    home.name = "Jugar"
    home.lifetime = .keepAlways
    add(home)
    app.buttons["Guía rápida"].tap()
    XCTAssertTrue(app.staticTexts["El ABC del juego"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Cuadra la mesa"].exists)
    XCTAssertFalse(app.staticTexts["Ojo de mesa"].exists)
    for title in ["Estrategias de juego", "Repite la salida", "¿Tranco o dejo correr?",
                  "Tranque", "Capicúa", "Pase de salida", "Pistas y repaso"] {
      let section = app.staticTexts[title]
      for _ in 0..<5 {
        if section.exists && section.isHittable { break }
        app.swipeUp(velocity: .slow)
      }
      XCTAssertTrue(section.exists, "Missing guide entry \(title)")
    }
    app.buttons["Listo"].tap()
    app.buttons["Anotar una partida real"].tap()
    app.buttons["Anotar para Nosotros"].firstMatch.tap()
    let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Guardar'")).firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 4))
    XCTAssertFalse(save.isEnabled)
    app.buttons["Anotar 25 puntos"].tap()
    XCTAssertTrue(save.isEnabled)
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '→ 25'")).firstMatch.exists)
    save.tap()
    XCTAssertTrue(app.staticTexts["25"].firstMatch.waitForExistence(timeout: 4))
  }

  func testPlay() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-scoreStart", UUID().uuidString]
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
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    app.buttons["1 contra 1"].tap()
    app.buttons["Empezar partida"].tap()

    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 12))
  }

  func testPracticeEnds() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-bothEnds", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    let seats = app.descendants(matching: .any)
    let rightSeat = seats["seat-1"].firstMatch
    let across = seats["seat-2"].firstMatch
    let leftSeat = seats["seat-3"].firstMatch
    XCTAssertTrue(rightSeat.waitForExistence(timeout: 5))
    XCTAssertTrue(
      rightSeat.label.contains("Jugador 2") && across.label.contains("Frente")
        && leftSeat.label.contains("Jugador 4"))
    XCTAssertGreaterThan(rightSeat.frame.midX, across.frame.midX)
    XCTAssertLessThan(leftSeat.frame.midX, across.frame.midX)
    XCTAssertLessThan(across.frame.midY, rightSeat.frame.midY)
    let tile = app.buttons["tile-2-5"]
    XCTAssertTrue(tile.waitForExistence(timeout: 6))
    let left = app.buttons["end-0"]
    let right = app.buttons["end-1"]
    XCTAssertFalse(left.isEnabled)
    let hint = app.buttons["hint"]
    let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: hint)
    XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 4), .completed)
    hint.tap()
    XCTAssertTrue(app.staticTexts["advice"].waitForExistence(timeout: 3))
    XCTAssertTrue(app.staticTexts["advice"].label.contains("·"))
    XCTAssertTrue(left.label.contains("recomendado") || right.label.contains("recomendado"))
    tile.tap()
    XCTAssertTrue(left.isEnabled && right.isEnabled)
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

    XCTAssertTrue(app.staticTexts["Juega Jugador 2"].waitForExistence(timeout: 2))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Última jugada: Tú · 2:5"))
    app.buttons["Deshacer"].tap()
    XCTAssertTrue(tile.waitForExistence(timeout: 3))
    tile.tap()
    XCTAssertTrue(left.isEnabled && right.isEnabled)
    tile.press(forDuration: 0.15, thenDragTo: left)
    XCTAssertTrue(app.staticTexts["Juega Jugador 2"].waitForExistence(timeout: 2))
    XCTAssertTrue(rightSeat.label.contains("juega"))
    XCTAssertTrue(rightSeat.wait(for: \.label, toEqual: "Jugador 2, 4 fichas, última jugada", timeout: 4))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Jugador 2"))
    XCTAssertTrue(app.staticTexts["Juega Frente"].waitForExistence(timeout: 5))
    XCTAssertTrue(across.label.contains("juega"))
    XCTAssertTrue(across.wait(for: \.label, toEqual: "Frente, 4 fichas, última jugada", timeout: 4))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Jugador 3"))
    XCTAssertTrue(rightSeat.label.contains("4 fichas"))
    XCTAssertTrue(app.staticTexts["Juega Jugador 4"].waitForExistence(timeout: 5))
    XCTAssertTrue(leftSeat.label.contains("juega"))
    XCTAssertTrue(leftSeat.wait(for: \.label, toEqual: "Jugador 4, 4 fichas, última jugada", timeout: 4))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Jugador 4"))
    XCTAssertTrue(across.label.contains("4 fichas"))
    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 5))
    XCTAssertTrue(leftSeat.label.contains("4 fichas"))
  }
  func testEquivalentOpeningPlacesRight() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-equalOpening", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    app.scrollViews.buttons["Jugar contra bots"].tap()
    let tile = app.buttons["tile-3-6"]
    XCTAssertTrue(tile.waitForExistence(timeout: 6))
    tile.tap()
    let end = app.buttons["end-1"]
    XCTAssertTrue(end.label.contains("Extremo 2, 3"))
    XCTAssertTrue(app.staticTexts["lastMove"].label.contains("Última jugada: Tú · 3:6"))
  }
  func testPasses() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-scoreStart", UUID().uuidString]
    app.launch()
    app.buttons["Nueva partida"].tap()
    for title in ["Pase de salida", "Pase corrido y capicúa"] {
      let rule = app.switches[title].firstMatch
      XCTAssertTrue(rule.waitForExistence(timeout: 4))
      rule.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
      XCTAssertEqual(rule.value as? String, "0")
    }
    app.buttons["Empezar"].tap()
    XCTAssertTrue(app.buttons["Anotar para Nosotros"].waitForExistence(timeout: 4))
    XCTAssertFalse(app.buttons["Pases"].exists)
    app.buttons["Anotar para Nosotros"].tap()
    XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 4))
    XCTAssertEqual(app.steppers.count, 0)
  }

  func testFourteenTiles() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    XCTAssertFalse(app.buttons["14 fichas"].exists)
    app.buttons["1 contra 1"].tap()
    let draw = app.switches["Robar hasta poder jugar"].firstMatch
    XCTAssertTrue(draw.waitForExistence(timeout: 4))
    draw.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    XCTAssertEqual(draw.value as? String, "1")
    app.buttons["14 fichas"].tap()
    XCTAssertFalse(draw.exists)
    XCTAssertTrue(app.staticTexts["14 fichas por jugador · Sin pozo"].exists)
    app.buttons["Empezar partida"].tap()
    let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tile-'"))
    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 10))
    XCTAssertEqual(tiles.count, 14)
    XCTAssertFalse(app.buttons["Robar"].exists)
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = "Duel14"
    shot.lifetime = .keepAlways
    add(shot)
    app.terminate()
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    XCTAssertTrue(app.staticTexts["Tu turno"].waitForExistence(timeout: 6))
    XCTAssertEqual(tiles.count, 14)
    app.buttons["Salir"].tap()
    // The toolbar and the confirmation dialog both contain a Salir button.
    let prompt = app.staticTexts["¿Salir de la mesa y reiniciar el marcador?"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5))
    let confirm = try XCTUnwrap(app.buttons.matching(identifier: "Salir").allElementsBoundByIndex
      .first(where: { $0.isHittable }))
    confirm.tap()
    let home = app.scrollViews.buttons["Jugar contra bots"]
    XCTAssertTrue(home.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Empezar partida"].exists)
    home.tap()
    XCTAssertTrue(app.staticTexts["14 fichas por jugador · Sin pozo"].waitForExistence(timeout: 5))
    app.buttons["7 fichas"].tap()
    XCTAssertTrue(draw.waitForExistence(timeout: 4))
    XCTAssertEqual(draw.value as? String, "1")
  }
  func testCompletedPracticeExitAfterSettings() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-finish", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    let home = app.scrollViews.buttons["Jugar contra bots"]
    home.tap()
    app.navigationBars["Práctica"].buttons["Configurar"].tap()
    app.buttons["Listo"].tap()
    app.buttons["tile-2-5"].tap()
    app.buttons["end-0"].tap()
    XCTAssertTrue(app.buttons["Siguiente mano"].waitForExistence(timeout: 4))
    app.buttons["Salir"].tap()
    XCTAssertTrue(app.staticTexts["¿Salir de la mesa y reiniciar el marcador?"].waitForExistence(timeout: 4))
    try XCTUnwrap(app.buttons.matching(identifier: "Salir").allElementsBoundByIndex
      .first(where: { $0.isHittable })).tap()
    XCTAssertTrue(home.waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Empezar partida"].exists)
  }
  func testFinishReveal() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", "-finish", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    let seat = app.descendants(matching: .any)["seat-2"].firstMatch
    XCTAssertTrue(seat.waitForExistence(timeout: 6))
    XCTAssertFalse(seat.label.contains("·"))
    app.navigationBars["Práctica"].buttons["Configurar"].tap()
    app.buttons["Contar todas las fichas"].tap()
    app.buttons["Listo"].tap()
    app.buttons["tile-2-5"].tap()
    app.buttons["end-0"].tap()
    XCTAssertTrue(app.buttons["Siguiente mano"].waitForExistence(timeout: 4))
    for i in 1...3 {
      let label = app.descendants(matching: .any)["seat-\(i)"].firstMatch.label
      XCTAssertTrue(label.contains("·") && label.contains("puntos"))
    }
    XCTAssertTrue(app.staticTexts["tally"].label.contains("puntos para nosotros"))
    XCTAssertTrue(app.staticTexts["tally"].label.contains("Todas las fichas"))
    XCTAssertFalse(app.buttons["Deshacer"].exists)
    app.buttons["Repasar"].tap()
    let copy = app.buttons["copyAnalysis"]
    XCTAssertTrue(copy.waitForExistence(timeout: 25))
    XCTAssertTrue(app.buttons["shareAnalysis"].exists)
    copy.tap()
    XCTAssertTrue(app.staticTexts["analysisCopied"].waitForExistence(timeout: 4))
    XCTAssertTrue(app.staticTexts["Sin fichas"].waitForExistence(timeout: 4))
    let back = app.buttons["reviewBack"]
    XCTAssertTrue(back.waitForExistence(timeout: 4))
    back.tap()
    XCTAssertTrue(app.buttons["Siguiente mano"].waitForExistence(timeout: 4))
    app.buttons["Siguiente mano"].tap()
    app.buttons["Repasar"].tap()
    let last = app.buttons["Repasar última mano"]
    XCTAssertTrue(last.waitForExistence(timeout: 4))
    last.tap()
    XCTAssertTrue(copy.waitForExistence(timeout: 25))
  }
  func testTableSoundSettings() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-testDomino", UUID().uuidString]
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    app.navigationBars["Práctica"].buttons["Configurar"].tap()
    let toggle = app.switches["Sonido de fichas"].firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    app.buttons["Probar sonido"].tap()
    XCTAssertFalse(app.staticTexts["No se pudo reproducir el sonido."].exists)
    let volume = app.sliders.firstMatch
    volume.adjust(toNormalizedSliderPosition: 0.35)
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    XCTAssertFalse(volume.exists)
    app.terminate()
    app.launch()
    app.tabBars.buttons["Jugar"].tap()
    XCTAssertFalse(app.tabBars.buttons["Práctica"].exists)
    app.scrollViews.buttons["Jugar contra bots"].tap()
    app.navigationBars["Práctica"].buttons["Configurar"].tap()
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    XCTAssertEqual(toggle.value as? String, "0")
    XCTAssertFalse(app.buttons["Probar sonido"].exists)
  }
}
