import XCTest

/// A tap on the tab already open in the middle of "Corrigir treino", from each of the three places it opens: with
/// something changed it asks before anything is lost, and without a change it goes straight to the first screen of
/// the tab. On an in-memory store with the prototype's history, at the prototype's today.
final class OpenTabTapUITests: IronFlowUITestCase {
    private let history = ["own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack", "prototype-history-list"]

    @MainActor
    private func startCorrection(in app: XCUIApplication) {
        let correct = app.buttons["history.detail.correct"]
        tap(app.buttons["history.detail.menu"], in: app, until: { correct.exists }, "The ⋯ did not open")
        correct.tap()
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
    }

    /// Changes the load of the second set of the correction to 105, and closes the keyboard, which covers the tabs.
    @MainActor
    private func changeALoad(in app: XCUIApplication) -> XCUIElement {
        let weight = app.textFields.matching(identifier: "history.correct.weight").element(boundBy: 1)
        XCTAssertTrue(weight.waitForExistence(timeout: 10), "No set")
        weight.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
        weight.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        weight.typeAndWait("105")
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "The keyboard did not close")
        return weight
    }

    /// Taps the open tab `label` and answers the question with "Cancelar" and then, tapped again, with "Descartar".
    /// `screenshot` names the picture of the question, taken in one of the tests only.
    @MainActor
    private func expectTheOpenTabToAsk(_ label: String, keeping weight: XCUIElement, screenshot: String? = nil, in app: XCUIApplication) {
        let tab = app.tabBars.buttons[label]
        XCTAssertTrue(waitUntilSettled(tab), "The tab \(label) is not within reach")
        tab.tap()
        let discard = confirmationButton("Descartar", title: "Descartar as correções?", in: app)
        if let screenshot {
            attachScreenshot(named: screenshot, of: app)
        }
        // Without a "Cancelar" of its own, the question closes with a touch outside it; the one of the bar is not it.
        let keepOn = app.sheets.buttons["Cancelar"]
        if keepOn.exists {
            keepOn.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        }
        XCTAssertTrue(discard.waitForNonExistence(timeout: 10), "Question not closed")
        XCTAssertTrue(element("history.correct", in: app).exists, "The correction left with Cancelar")
        XCTAssertEqual(weight.value as? String, "105", "What was typed was lost")

        XCTAssertTrue(waitUntilSettled(tab), "The tab \(label) is not within reach")
        tab.tap()
        confirm("Descartar", title: "Descartar as correções?", in: app)
        XCTAssertTrue(element("history.correct", in: app).waitForNonExistence(timeout: 10), "The correction stayed after Descartar")
    }

    @MainActor
    func testTheHistoricoTabAsksBeforeLosingACorrection() throws {
        continueAfterFailure = false
        let app = launchOnTab("Histórico", seed: history, extraArguments: prototypeNowArguments)
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in October")
        let before = session.label
        let filter = app.buttons["history.filter"]

        // Nothing changed: straight to the list, without a question.
        session.tap()
        startCorrection(in: app)
        app.tabBars.buttons["Histórico"].tap()
        XCTAssertTrue(waitUntilTrue({ filter.exists && filter.isHittable }, timeout: 10), "Not back to the list")
        XCTAssertFalse(app.buttons["Descartar"].exists, "Asked to discard nothing")

        // Something changed: the other tabs keep it, and only its own asks.
        XCTAssertTrue(waitUntilSettled(session), "The list is still moving")
        session.tap()
        startCorrection(in: app)
        let weight = changeALoad(in: app)
        openTab("Ajustes", in: app)
        XCTAssertFalse(app.buttons["Descartar"].exists, "Another tab asked")
        // The tab open there is another one: its own tap is not held.
        app.tabBars.buttons["Ajustes"].tap()
        // One tap: on a slow machine `openTab` makes another, and the tab, open by then, asks (run 53098251283).
        let historyTab = app.tabBars.buttons["Histórico"]
        historyTab.tap()
        XCTAssertTrue(waitUntilSelected(historyTab, timeout: 30), "The tab Histórico did not open")
        XCTAssertFalse(app.buttons["Descartar"].exists, "Coming back asked")
        XCTAssertEqual(weight.value as? String, "105", "Another tab lost what was typed")
        expectTheOpenTabToAsk("Histórico", keeping: weight, screenshot: "202-history-correct-tab-question", in: app)
        XCTAssertTrue(waitUntilTrue({ filter.exists && filter.isHittable }, timeout: 10), "Descartar did not go on to the list")
        XCTAssertEqual(session.label, before, "Something was saved")

        // Without a correction the tab works as always.
        session.tap()
        XCTAssertTrue(app.buttons["history.detail.menu"].waitForExistence(timeout: 10), "The detail did not open")
        app.tabBars.buttons["Histórico"].tap()
        XCTAssertTrue(waitUntilTrue({ filter.exists && filter.isHittable }, timeout: 10), "The tab no longer goes back to the list")
    }

    @MainActor
    func testTheTabOfAnExerciseAsksToo() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios", seed: history, extraArguments: prototypeNowArguments)
        let field = app.textFields["exercises.search"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No search field")
        field.tapAndWaitForKeyboardFocus()
        field.typeAndWait("puxada articulada")
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "The keyboard did not close")
        let card = app.descendants(matching: .any).matching(identifier: "exercises.card").firstMatch
        XCTAssertTrue(card.label.hasPrefix("Puxada na Máquina Articulada"), "First card: \(card.label)")
        card.tap()
        let row = app.buttons.matching(identifier: "exercise.history.session").firstMatch
        XCTAssertTrue(app.buttons["exercise.addToWorkout"].waitForExistence(timeout: 20), "The exercise did not open")
        // The list is lazy: its sessions are there once the end of the screen comes into sight.
        for _ in 0..<6 where !row.exists {
            app.swipeUp()
        }
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No session in the exercise")
        try bringIntoReach(row, in: app)
        row.tap()
        startCorrection(in: app)
        let weight = changeALoad(in: app)
        expectTheOpenTabToAsk("Exercícios", keeping: weight, in: app)
        // The first screen of the tab, as the tap does, and not the exercise.
        let new = app.buttons["exercises.new"]
        XCTAssertTrue(waitUntilTrue({ new.exists && new.isHittable }, timeout: 10), "Not back to the list of exercises")
        XCTAssertFalse(app.buttons["exercise.addToWorkout"].exists, "The exercise is still open")
    }

    @MainActor
    func testTheTreinosTabAsksToo() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: history, extraArguments: prototypeNowArguments)
        let recent = app.buttons["workouts.recent"].firstMatch
        XCTAssertTrue(recent.waitForExistence(timeout: 10), "No recent session")
        try bringIntoReach(recent, in: app)
        recent.tap()
        startCorrection(in: app)
        let weight = changeALoad(in: app)
        expectTheOpenTabToAsk("Treinos", keeping: weight, in: app)
        XCTAssertTrue(waitUntilTrue({ app.buttons["workouts.add"].isHittable }, timeout: 10), "Not back to Treinos")
    }
}
