import XCTest

/// What is typed in a set and not saved yet, in the session and in the editor: "Adicionar série" copies it, a value
/// that is not valid stays in its field with the usual error, and the app leaving the screen keeps it as it was.
final class TypedValueUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)"

    @MainActor
    private func field(_ identifier: String, ofSet index: Int, in app: XCUIApplication) -> XCUIElement {
        app.textFields.matching(identifier: identifier).element(boundBy: index)
    }

    /// Types `text` in the field in place of what it had.
    @MainActor
    private func replace(_ field: XCUIElement, with text: String) {
        field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
        field.typeAndWait(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + text, toHold: text)
    }

    /// Whether the screen shows `field`, its text over its fill, and not a single color.
    @MainActor
    private func isDrawn(_ field: XCUIElement, in app: XCUIApplication) -> Bool {
        guard let bytes = screenPixels(of: app, in: field.frame) else { return false }
        let reds = stride(from: 0, to: bytes.count, by: 4).map { bytes[$0] }
        guard let darkest = reds.min(), let brightest = reds.max() else { return false }
        return brightest - darkest > 24
    }

    /// The app goes to the background and comes back, with the field in use ready for more.
    @MainActor
    private func leaveAndComeBack(typing field: XCUIElement, in app: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 20), "The app did not go to the background")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "The app did not come back")
        // On the screen too: already running, the simulator showed it black for 19 s, and no tap reached it
        // (run 53098251283).
        XCTAssertTrue(waitUntilTrue({ isDrawn(field, in: app) }, timeout: 20), "The screen of the app did not come back")
        // At the end of the text, where the typing goes on.
        field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
    }

    /// The load typed in the last set, not saved yet, goes to the set added after it.
    @MainActor
    func testASetAddedHasTheLoadJustTyped() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: ["workout:Push:Supino Reto (Barra)"])
        startWorkout(named: "Push", in: app)
        let last = field("session.set.weight", ofSet: 2, in: app)
        tapAboveTheTextAndWaitForFocus(of: last)
        last.typeAndWait("80")
        let add = app.buttons.matching(identifier: "session.addSet").firstMatch
        try bringIntoReach(add, in: app)
        let new = field("session.set.weight", ofSet: 3, in: app)
        tap(add, in: app, until: { new.exists }, "No set added")
        XCTAssertTrue(new.waitForValue("80"), "The new set holds \(String(describing: new.value)), \(new.placeholderValue ?? "no suggestion")")
        XCTAssertEqual(last.value as? String, "80", "The load typed left its field")
    }

    /// 0 repetitions, and then the type of the set: the usual error, the value still in its field and no sheet.
    /// With a value that is valid, the sheet opens.
    @MainActor
    func testTheTypeOfASetWaitsForAValidValueInTheSession() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        startWorkout(named: "Push", in: app)
        checkTheTypeSheetWaits(
            for: field("session.set.reps", ofSet: 0, in: app),
            type: app.buttons.matching(identifier: "session.set.type").element(boundBy: 0),
            in: app
        )
    }

    /// The same in the workout editor.
    @MainActor
    func testTheTypeOfASetWaitsForAValidValueInTheEditor() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        openWorkout(named: "Push", in: app)
        checkTheTypeSheetWaits(
            for: field("workout.set.min", ofSet: 0, in: app),
            type: app.buttons.matching(identifier: "workout.set.type").element(boundBy: 0),
            in: app
        )
    }

    @MainActor
    private func checkTheTypeSheetWaits(for reps: XCUIElement, type: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(reps.waitForExistence(timeout: 10), "Sets not shown")
        replace(reps, with: "0")
        type.tap()
        let error = app.alerts.firstMatch
        XCTAssertTrue(error.waitForExistence(timeout: 10), "No error for 0 repetitions")
        let sheet = app.buttons["setType.warmup"]
        XCTAssertFalse(sheet.exists, "The type sheet opened with a value that is not valid")
        error.buttons["OK"].tap()
        XCTAssertTrue(error.waitForNonExistence(timeout: 10), "The error did not close")
        XCTAssertEqual(reps.value as? String, "0", "The value left its field")
        XCTAssertFalse(sheet.exists, "The type sheet opened after the error")

        replace(reps, with: "5")
        tap(type, in: app, until: { sheet.exists }, "The type sheet did not open with a valid value")
        XCTAssertEqual(reps.value as? String, "5", "The value was not kept")
    }

    /// "82," typed, the app left and opened again, and then 5: 82,5, never 825.
    @MainActor
    func testALoadHalfTypedGoesOnAfterTheAppLeaves() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        startWorkout(named: "Push", in: app)
        let weight = field("session.set.weight", ofSet: 0, in: app)
        XCTAssertTrue(weight.waitForExistence(timeout: 10), "Sets not shown")
        replace(weight, with: "82,")
        leaveAndComeBack(typing: weight, in: app)
        weight.typeAndWait("5", toHold: "82,5")
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        XCTAssertEqual(weight.value as? String, "82,5")
    }

    /// In the editor, "1" of a maximum of 15 with the app left there: the minimum stays the same.
    @MainActor
    func testAMaximumHalfTypedLeavesTheMinimumWhenTheAppLeaves() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        openWorkout(named: "Push", in: app)
        let minimum = field("workout.set.min", ofSet: 0, in: app)
        let maximum = field("workout.set.max", ofSet: 0, in: app)
        XCTAssertTrue(maximum.waitForExistence(timeout: 10), "Sets not shown")
        XCTAssertEqual(minimum.value as? String, "8")
        replace(maximum, with: "1")
        leaveAndComeBack(typing: maximum, in: app)
        XCTAssertEqual(minimum.value as? String, "8", "The minimum followed a maximum half typed")
        maximum.typeAndWait("5", toHold: "15")
        // A load half typed there goes on too.
        let weight = field("workout.set.weight", ofSet: 0, in: app)
        replace(weight, with: "82,")
        leaveAndComeBack(typing: weight, in: app)
        weight.typeAndWait("5", toHold: "82,5")
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        XCTAssertEqual([minimum, maximum, weight].map { $0.value as? String }, ["8", "15", "82,5"])
    }
}
