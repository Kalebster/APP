import XCTest

/// "Descanso depois desta série", "Drop set" and "Rest-pause": chosen in the editor and in the session, and what
/// the rest bar does after each set. A new exercise enters without a timer.
final class OwnRestUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)"

    @MainActor
    private func types(_ identifier: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: identifier)
    }

    /// Opens the type sheet of the set `index` and taps `option`, then waits for the sheet to leave.
    @MainActor
    private func choose(_ option: String, ofSet index: Int, _ identifier: String, in app: XCUIApplication) {
        let button = app.buttons[option]
        tap(types(identifier, in: app).element(boundBy: index), in: app, until: { button.exists }, "The type sheet did not open")
        tap(button, in: app, until: { !button.exists }, "The type sheet did not close")
    }

    /// The seconds the rest bar shows ("Descanso, 1:24" → 84).
    @MainActor
    private func seconds(of element: XCUIElement) -> Int? {
        guard let match = element.label.firstMatch(of: /(\d+):(\d{2})/), let minutes = Int(match.1), let seconds = Int(match.2) else { return nil }
        return minutes * 60 + seconds
    }

    @MainActor
    func testRestOfOneSetInTheEditor() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push", "rest:Push:120"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let tag = app.buttons["workout.set.rest"]
        XCTAssertFalse(tag.exists, "A rest of its own before any was chosen")

        choose("setType.dropset", ofSet: 2, "workout.set.type", in: app)
        choose("setType.restpause", ofSet: 3, "workout.set.type", in: app)
        XCTAssertTrue(waitForLabel(of: types("workout.set.type", in: app).element(boundBy: 2), containing: "Drop set"), "Set 3: \(types("workout.set.type", in: app).element(boundBy: 2).label)")

        let open = app.buttons["setType.rest"]
        tap(types("workout.set.type", in: app).element(boundBy: 1), in: app, until: { open.exists }, "The type sheet did not open")
        XCTAssertEqual(open.value as? String, "padrão, 2 min")
        open.tap()
        let standard = app.buttons["ownRest.default"]
        XCTAssertTrue(standard.waitForExistence(timeout: 10), "Descanso depois da série 2 not shown")
        XCTAssertTrue(standard.isSelected, "The exercise's rest is not the one chosen")
        XCTAssertTrue(waitUntilSettled(standard), "The sheet did not stop moving")
        attachScreenshot(named: "199-set-rest", of: app)
        app.buttons["rest.option.180"].tap()
        XCTAssertTrue(waitForToast("Série 2: descanso 3:00", in: app), "No notice")
        XCTAssertTrue(tag.waitForExistence(timeout: 10), "The set does not show its rest")
        XCTAssertEqual(tag.label, "Série 2: descanso 3 min")
        XCTAssertTrue(waitForToastToLeave(in: app), "Notice still shown")
        attachScreenshot(named: "198-editor-own-rest", of: app)

        // The line answers down to the fields of the set below it, 32 tall, and opens the same choice.
        let next = app.textFields.matching(identifier: "workout.set.weight").element(boundBy: 2)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: tag.frame.midX, dy: next.frame.midY - 16 - 2)).tap()
        XCTAssertTrue(standard.waitForExistence(timeout: 10), "The space above set 3 did not open the rest of set 2")
        app.buttons["rest.option.180"].tap()
        XCTAssertTrue(standard.waitForNonExistence(timeout: 10), "The sheet did not close")

        // The exercise's rest takes the line away.
        tap(tag, in: app, until: { standard.exists }, "The line of the rest did not open")
        XCTAssertTrue(app.buttons["rest.option.180"].isSelected, "3:00 is not the one chosen")
        standard.tap()
        XCTAssertTrue(waitForToast("Série 2: descanso padrão", in: app), "No notice")
        XCTAssertTrue(tag.waitForNonExistence(timeout: 10), "The line of the rest is still there")
    }

    /// The rest after each set: its own time, none before a drop set, 15 s before a rest-pause, and none with
    /// "Sem timer".
    @MainActor
    func testRestAfterEachSetOfTheSession() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push", "rest:Push:300"])
        startWorkout(named: "Push", in: app)
        choose("setType.dropset", ofSet: 2, "session.set.type", in: app)
        choose("setType.restpause", ofSet: 3, "session.set.type", in: app)

        let open = app.buttons["setType.rest"]
        tap(types("session.set.type", in: app).element(boundBy: 0), in: app, until: { open.exists }, "The type sheet did not open")
        open.tap()
        let option = app.buttons["rest.option.180"]
        XCTAssertTrue(option.waitForExistence(timeout: 10), "Descanso depois da série 1 not shown")
        tap(option, in: app, until: { !option.exists }, "The sheet did not close")

        let checks = app.buttons.matching(identifier: "session.set.check")
        let rest = element("session.rest", in: app)
        let time = element("session.rest.time", in: app)
        checks.element(boundBy: 0).tap()
        XCTAssertTrue(time.waitForExistence(timeout: 10), "No rest after set 1")
        let own = try XCTUnwrap(seconds(of: time), "Rest: \(time.label)")
        XCTAssertTrue((100...180).contains(own), "Not the rest of set 1: \(time.label)")

        // Set 3 is a drop set: no rest after set 2, and the one running ends.
        checks.element(boundBy: 1).tap()
        XCTAssertTrue(rest.waitForNonExistence(timeout: 10), "A rest before a drop set")
        // Set 4 is a rest-pause: 15 s.
        checks.element(boundBy: 2).tap()
        XCTAssertTrue(time.waitForExistence(timeout: 10), "No rest before a rest-pause")
        let pause = try XCTUnwrap(seconds(of: time), "Rest: \(time.label)")
        XCTAssertTrue((1...15).contains(pause), "Not 15 s: \(time.label)")
    }

    /// An exercise added in the editor and one added in the session have no timer.
    @MainActor
    func testANewExerciseHasNoTimer() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: ["workout:Push"])
        openWorkout(named: "Push", in: app)
        app.buttons["workout.addExercises"].tap()
        pickExercise("Barra Fixa", in: app)
        let capsule = app.buttons["workout.rest"]
        XCTAssertTrue(capsule.waitForExistence(timeout: 10), "No exercise added")
        XCTAssertEqual(capsule.label, "Descanso entre séries: Sem timer")
        goBackFromEditor(in: app)

        startWorkout(named: "Push", in: app)
        app.buttons["session.addExercise"].tap()
        pickExercise("Supino Reto", in: app)
        let checks = app.buttons.matching(identifier: "session.set.check")
        XCTAssertTrue(waitUntilTrue({ checks.count > 3 }, timeout: 15), "The exercise did not enter the session")
        let rest = element("session.rest", in: app)
        for index in [0, 3] {
            let reps = app.textFields.matching(identifier: "session.set.reps").element(boundBy: index)
            reps.tapAndWaitForKeyboardFocus()
            reps.typeAndWait("10")
            app.buttons["OK"].tap()
            let check = checks.element(boundBy: index)
            tap(check, in: app, until: { check.isSelected }, "Set not checked")
            XCTAssertFalse(rest.waitForExistence(timeout: 2), "A rest started without a timer")
        }
    }
}
