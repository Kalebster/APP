import XCTest

/// The keyboard opened and closed 9 times in a row on the three screens whose keyboard has an OK (the session, the
/// workout editor and "Corrigir treino"), each time in a field at another height around the end of what the keyboard
/// leaves in sight. The OK never reaches the field: from the third time on, iOS 27.2 left it up to 38 points behind
/// the OK when the system drew it (`KeyboardMargin`). At the default text size and at the largest. And with the list
/// at its end, closing the keyboard leaves it there. On the iPhone 17 only (`KeyboardUITests` runs on every size).
final class KeyboardRepeatUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    /// The prototype's exercise of the user's own, in its last 6 "Pull".
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"
    private let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    private let times = 9

    /// Where the keyboard starts on the iPhone 17, with the OK's 48 above it.
    private func topOfTheOK(on screen: CGRect) -> CGFloat {
        screen.maxY - 302 - 48
    }

    /// Moves the list by `distance`, down when positive, from its left margin, and holds it so that it stops there.
    /// The first 10 points only start the drag.
    @MainActor
    private func dragList(by distance: CGFloat, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        let start = window.frame.midY + 20
        let origin = window.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: 8, dy: start)).press(
            forDuration: 0.05,
            thenDragTo: origin.withOffset(CGVector(dx: 8, dy: start + distance + (distance > 0 ? 10 : -10))),
            withVelocity: .slow,
            thenHoldForDuration: 0.3
        )
    }

    /// The field whose end is nearest to `height`, brought there if it is not within 3 points yet.
    @MainActor
    private func field(of fields: XCUIElementQuery, endingAt height: CGFloat, in app: XCUIApplication) -> XCUIElement? {
        var nearest: XCUIElement?
        for _ in 0..<5 {
            let inSight = fields.allElementsBoundByIndex.filter { $0.frame.height > 0 }
            guard let near = inSight.min(by: { abs($0.frame.maxY - height) < abs($1.frame.maxY - height) }) else { return nil }
            nearest = near
            let away = height - near.frame.maxY
            if abs(away) <= 3 { break }
            dragList(by: away, in: app)
        }
        return nearest
    }

    @MainActor
    private func openAndClose(_ name: String, _ fields: XCUIElementQuery, in app: XCUIApplication) {
        continueAfterFailure = true
        let keyboard = app.keyboards.firstMatch
        let ok = app.buttons["OK"]
        let focused = app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        app.windows.firstMatch.swipeUp(velocity: .slow)
        var measures: [String] = []
        for time in 1...times {
            // From 28 above the OK to 28 below its top: in sight, half covered and behind it.
            let height = topOfTheOK(on: app.windows.firstMatch.frame) + CGFloat(time - 5) * 7
            guard let target = field(of: fields, endingAt: height, in: app) else {
                XCTFail("\(name), \(time)ª vez: no field in sight")
                return
            }
            let before = target.frame
            target.tap()
            guard keyboard.waitForExistence(timeout: 10), focused.waitForExistence(timeout: 10), waitUntilSettled(focused, timeout: 5) else {
                XCTFail("\(name), \(time)ª vez: no field in use in sight with the keyboard open")
                measures.append("\(time)ª: antes \(before.maxY), campo fora do alcance")
                if ok.exists {
                    ok.tap()
                }
                _ = keyboard.waitForNonExistence(timeout: 10)
                continue
            }
            let opened = focused.frame
            focused.typeText("8")
            _ = waitUntilSettled(focused, timeout: 5)
            let typed = focused.frame
            let top = ok.frame.minY
            focused.typeText(XCUIKeyboardKey.delete.rawValue)
            measures.append("\(time)ª: antes \(before.maxY), folga \(top - opened.maxY) e \(top - typed.maxY), OK em \(ok.frame), teclado em \(keyboard.frame.minY)")
            XCTAssertLessThanOrEqual(opened.maxY, top, "\(name), \(time)ª vez: the OK covers the field as the keyboard opens")
            XCTAssertLessThanOrEqual(typed.maxY, top, "\(name), \(time)ª vez: the OK covers the field after a number")
            ok.tap()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "\(name), \(time)ª vez: keyboard still shown")
        }
        recordMeasurement("Medição: \(times) aberturas do teclado, \(name)", measures.joined(separator: "\n"))
    }

    /// With the list at its end, `end` is where it was once the keyboard has closed, 3 times in a row.
    @MainActor
    private func closeAtTheEnd(_ name: String, _ fields: XCUIElementQuery, end: XCUIElement, in app: XCUIApplication) throws {
        continueAfterFailure = true
        let keyboard = app.keyboards.firstMatch
        var measures: [String] = []
        for _ in 0..<4 {
            app.windows.firstMatch.swipeUp()
        }
        for time in 1...3 {
            XCTAssertTrue(waitUntilSettled(end), "\(name): the end is not in sight")
            let before = end.frame
            let target = try XCTUnwrap(fields.allElementsBoundByIndex.last(where: \.isHittable), "\(name): no field at the end")
            tap(target, in: app, until: { keyboard.exists }, "\(name): the field did not open the keyboard")
            XCTAssertTrue(waitUntilSettled(app.buttons["OK"]), "\(name): no OK above the keyboard")
            app.buttons["OK"].tap()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "\(name): keyboard still shown")
            XCTAssertTrue(waitUntilSettled(end), "\(name): the end is no longer in sight")
            let after = end.frame
            measures.append("\(time)ª: de \(before.minY) para \(after.minY)")
            XCTAssertEqual(after.minY, before.minY, accuracy: 1, "\(name), \(time)ª vez: closing the keyboard moved the list")
        }
        recordMeasurement("Medição: a lista no fim ao fechar o teclado, \(name)", measures.joined(separator: "\n"))
    }

    @MainActor
    private func openTheSession(_ textSize: [String] = []) -> XCUIApplication {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: textSize)
        startWorkout(named: "Push", in: app)
        return app
    }

    @MainActor
    private func openTheEditor(_ textSize: [String] = []) -> XCUIApplication {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: textSize)
        openWorkout(named: "Push", in: app)
        return app
    }

    @MainActor
    private func openCorrigir(_ textSize: [String] = []) -> XCUIApplication {
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + textSize)
        let menu = app.buttons["history.detail.menu"]
        tap(app.buttons.matching(identifier: "history.session").firstMatch, in: app, until: { menu.exists }, "The session did not open")
        let correct = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { correct.exists }, "The ⋯ did not open")
        correct.tap()
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
        return app
    }

    @MainActor
    func testNineTimesInTheSession() {
        let app = openTheSession()
        openAndClose("treino", app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    func testNineTimesInTheSessionWithTheLargestText() {
        let app = openTheSession(largestText)
        openAndClose("treino, letra maior", app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    func testNineTimesInTheEditor() {
        let app = openTheEditor()
        openAndClose("editor", app.textFields.matching(identifier: "workout.set.max"), in: app)
    }

    @MainActor
    func testNineTimesInTheEditorWithTheLargestText() {
        let app = openTheEditor(largestText)
        openAndClose("editor, letra maior", app.textFields.matching(identifier: "workout.set.max"), in: app)
    }

    @MainActor
    func testNineTimesInCorrigir() {
        let app = openCorrigir()
        openAndClose("Corrigir treino", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }

    @MainActor
    func testNineTimesInCorrigirWithTheLargestText() {
        let app = openCorrigir(largestText)
        openAndClose("Corrigir treino, letra maior", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }

    @MainActor
    func testClosingAtTheEndLeavesTheListThere() throws {
        let session = openTheSession()
        try closeAtTheEnd("treino", session.textFields.matching(identifier: "session.set.reps"), end: session.buttons["session.addExercise"], in: session)
        session.terminate()
        let editor = openTheEditor()
        try closeAtTheEnd("editor", editor.textFields.matching(identifier: "workout.set.max"), end: editor.buttons["workout.start"], in: editor)
        editor.terminate()
        let correction = openCorrigir()
        try closeAtTheEnd(
            "Corrigir treino",
            correction.textFields.matching(identifier: "history.correct.reps"),
            end: correction.buttons.matching(identifier: "history.correct.addSet").element(boundBy: correction.buttons.matching(identifier: "history.correct.addSet").count - 1),
            in: correction
        )
    }
}
