import XCTest

/// "Atualizar o treino Push?": once a session started from a workout is saved with something done
/// differently, the sheet offers to keep it in the workout. "Atualizar o treino" writes the checked
/// changes once, even with a double tap; "Só desta vez" changes nothing; a session done as planned offers
/// nothing.
final class PlanUpdateUITests: IronFlowUITestCase {
    private let seed = ["workout:Push:Supino Reto (Barra)"]

    @MainActor
    private func weightFields(in app: XCUIApplication) -> XCUIElementQuery {
        app.textFields.matching(identifier: "session.set.weight")
    }

    /// Starts "Push", does its first set with `load` kg (none when nil) and saves the session. With the largest text, the
    /// ✓ of the set is above the field and the keyboard leaves no room for both: it is closed first, with its OK.
    @MainActor
    private func finishPushWithTheFirstSet(load: String?, closingTheKeyboard: Bool = false, in app: XCUIApplication) throws {
        openTab("Treinos", in: app)
        startWorkout(named: "Push", in: app)
        if let load {
            let weight = weightFields(in: app).element(boundBy: 0)
            tapAboveTheTextAndWaitForFocus(of: weight)
            weight.typeAndWait(load)
        }
        if closingTheKeyboard {
            let keyboard = app.keyboards.firstMatch
            tap(app.buttons["OK"], in: app, until: { !keyboard.exists }, "Keyboard still shown")
        }
        let check = app.buttons.matching(identifier: "session.set.check").element(boundBy: 0)
        try bringIntoReach(check, in: app)
        check.tap()
        saveSessionFromTheFinishSheet(in: app)
    }

    @MainActor
    func testTheLoadOfTodayUpdatesTheWorkoutOnce() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: seed, extraArguments: longToastArguments)
        try finishPushWithTheFirstSet(load: "20", in: app)

        // Over the Início, once the session screen has closed: one row, checked.
        let apply = app.buttons["planUpdate.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 10), "Atualizar o treino Push? not shown")
        XCTAssertTrue(app.staticTexts["Atualizar o treino Push?"].exists, "Sheet title")
        let row = app.buttons["planUpdate.change.0"]
        XCTAssertTrue(row.exists, "No change row")
        XCTAssertEqual(row.label, "Supino Reto (Barra): carga nova, Série 1 · — → 20 kg")
        XCTAssertTrue(row.isSelected, "The change should start checked")
        XCTAssertFalse(app.buttons["planUpdate.change.1"].exists, "Only the load was different")
        XCTAssertEqual(apply.label, "Atualizar o treino")
        XCTAssertTrue(waitUntilSettled(apply), "Sheet still moving")
        recordMeasurement("Medição: linha da mudança", "linha \(row.frame), botão \(apply.frame), tela \(app.frame)")
        attachScreenshot(named: "172-plan-update", of: app)

        // Nothing checked: the button says so and does nothing.
        row.tap()
        XCTAssertTrue(waitForLabel(of: apply, toBe: "Nada marcado"), "Button with nothing checked: \(apply.label)")
        XCTAssertFalse(row.isSelected, "The row should be unchecked")
        XCTAssertFalse(apply.isEnabled, "Nada marcado should be unavailable")
        attachScreenshot(named: "173-plan-update-none", of: app)

        // Checked again, a double tap updates the workout once.
        row.tap()
        XCTAssertTrue(waitForLabel(of: apply, toBe: "Atualizar o treino"), "Button checked again: \(apply.label)")
        apply.doubleTap()
        XCTAssertTrue(waitForToast("Push atualizado · 1 mudança", in: app), "No notice after updating")
        XCTAssertTrue(apply.waitForNonExistence(timeout: 10), "Sheet not closed")

        // The editor has the load of today in the first set only.
        openTab("Treinos", in: app)
        openWorkout(named: "Push", in: app)
        let planned = app.textFields.matching(identifier: "workout.set.weight")
        XCTAssertTrue(planned.element(boundBy: 0).waitForValue("20", timeout: 10), "Load not in the workout: \(planned.element(boundBy: 0).value ?? "nil")")
        XCTAssertNotEqual(planned.element(boundBy: 1).value as? String, "20", "Set 2 changed")

        // The next session starts from the new load and, done as planned, offers nothing.
        goBackFromEditor(in: app)
        try finishPushWithTheFirstSet(load: nil, in: app)
        XCTAssertTrue(waitForToast("Treino salvo · 1 série · 240 kg", in: app), "No notice after saving the second session")
        XCTAssertFalse(apply.waitForExistence(timeout: 3), "Offered an update with nothing different")
    }

    @MainActor
    func testOnlyThisTimeKeepsTheWorkout() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: seed, extraArguments: longToastArguments)
        try finishPushWithTheFirstSet(load: "20", in: app)

        let skip = app.buttons["planUpdate.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "Atualizar o treino Push? not shown")
        tap(skip, in: app, until: { !skip.exists }, "Sheet not closed")
        XCTAssertFalse(app.staticTexts["Push atualizado · 1 mudança"].exists, "Updated with Só desta vez")

        openTab("Treinos", in: app)
        openWorkout(named: "Push", in: app)
        let planned = app.textFields.matching(identifier: "workout.set.weight").element(boundBy: 0)
        XCTAssertTrue(planned.waitForExistence(timeout: 10), "Sets not shown")
        XCTAssertNotEqual(planned.value as? String, "20", "Só desta vez changed the workout")
    }

    @MainActor
    func testPlanUpdateWithTheLargestText() throws {
        continueAfterFailure = false
        let app = launchOnTab(
            "Treinos",
            seed: seed,
            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        )
        try finishPushWithTheFirstSet(load: "20", closingTheKeyboard: true, in: app)

        let apply = app.buttons["planUpdate.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 10), "Atualizar o treino Push? not shown")
        let row = app.buttons["planUpdate.change.0"]
        XCTAssertTrue(waitUntilSettled(apply), "Sheet still moving")
        // Everything can be reached: the row, which on the iPhone SE the sheet scrolls to, and both buttons, whole on
        // the screen.
        try bringIntoReach(row, in: app)
        XCTAssertTrue(app.frame.contains(apply.frame), "Atualizar o treino cut: \(apply.frame)")
        XCTAssertTrue(app.frame.contains(app.buttons["planUpdate.skip"].frame), "Só desta vez cut")
        attachScreenshot(named: "174-plan-update-accessibility", of: app)

        tap(apply, in: app, until: { !apply.exists }, "Sheet not closed")
        openTab("Treinos", in: app)
        openWorkout(named: "Push", in: app)
        // On the iPhone SE the first set starts below the screen.
        let planned = app.textFields.matching(identifier: "workout.set.weight").element(boundBy: 0)
        swipeUpUntilExists(planned, in: app)
        XCTAssertTrue(planned.waitForValue("20", timeout: 10), "Load not in the workout: \(planned.exists ? String(describing: planned.value) : "no field")")
    }
}
