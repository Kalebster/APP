import XCTest

/// "Ordenar segurando" in the workout editor: half a second on the top of an exercise lifts it and shows
/// the exercises as in "Ordenar exercícios"; dragging and releasing puts it in its new place, kept after
/// leaving. Moving the finger first scrolls the screen and changes nothing. The drags are slow and held a
/// moment over the new place, so the screen follows them on a busy machine too.
final class EditorHoldUITests: IronFlowUITestCase {
    private let seed = ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)"]

    @MainActor
    private func headers(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "workout.exercise")
    }

    /// The header of the exercise named `name`, among those the list has made.
    @MainActor
    private func header(_ name: String, in app: XCUIApplication) -> XCUIElement {
        headers(in: app).matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
    }

    /// The exercises in order, read in "Ordenar exercícios", where they are all on the screen; it is
    /// closed again with "Concluir".
    @MainActor
    private func order(in app: XCUIApplication) -> [String] {
        app.buttons["workout.menu"].tap()
        let option = app.buttons["Ordenar exercícios"]
        XCTAssertTrue(option.waitForExistence(timeout: 10), "No Ordenar exercícios in the menu")
        option.tap()
        let rows = app.descendants(matching: .any).matching(identifier: "workout.ordering.exercise")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "Reorder mode not entered")
        let names = rows.allElementsBoundByIndex.map { $0.label.components(separatedBy: ", ").first ?? $0.label }
        app.buttons["workout.ordering.done"].tap()
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "Reorder mode not left")
        return names
    }

    /// Touches the exercise `name` on its name, holds it, then drags it to the height `y` of the window
    /// (0 is the top, 1 the bottom) and releases it there.
    @MainActor
    private func hold(_ name: String, andDropAt y: CGFloat, in app: XCUIApplication) {
        let start = header(name, in: app)
        // The list makes only the cards near the screen: one further down is brought up first.
        for _ in 0..<3 where !(start.exists && start.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(start.waitForExistence(timeout: 10), "No header for \(name)")
        XCTAssertTrue(waitUntilSettled(start), "\(name) still moving")
        start.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).press(
            forDuration: 0.8,
            thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)),
            withVelocity: XCUIGestureVelocity(rawValue: 150),
            thenHoldForDuration: 0.6
        )
    }

    @MainActor
    func testHoldAndDragAnExerciseToTheEndAndToTheTop() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: seed)
        openWorkout(named: "Push", in: app)

        // The first one, dropped below the others, becomes the last; the screen shows it.
        hold("Supino Reto (Barra)", andDropAt: 0.85, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        let moved = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "The exercise moved is not on the screen")
        XCTAssertTrue(waitUntilSettled(moved), "Screen still moving")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(moved.frame), "The exercise moved is out of view: \(moved.frame)")
        attachScreenshot(named: "175-editor-hold-dropped", of: app)
        XCTAssertEqual(order(in: app), ["Supino Inclinado (Halter)", "Desenvolvimento (Halter)", "Supino Reto (Barra)"])

        // The last one, dropped above the others, becomes the first.
        hold("Supino Reto (Barra)", andDropAt: 0.1, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        XCTAssertEqual(order(in: app), ["Supino Reto (Barra)", "Supino Inclinado (Halter)", "Desenvolvimento (Halter)"])

        // Kept after leaving.
        goBackFromEditor(in: app)
        openWorkout(named: "Push", in: app)
        XCTAssertEqual(order(in: app), ["Supino Reto (Barra)", "Supino Inclinado (Halter)", "Desenvolvimento (Halter)"])
    }

    @MainActor
    func testMovingBeforeHalfASecondScrollsAndAHoldInPlaceChangesNothing() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: seed)
        openWorkout(named: "Push", in: app)
        let first = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 10), "Exercises not shown")
        XCTAssertTrue(waitUntilSettled(first), "Screen still moving")
        let top = first.frame.minY

        // A drag at once, from the top of an exercise: the screen scrolls, nothing is lifted.
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).press(
            forDuration: 0.05,
            thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: -3)),
            withVelocity: XCUIGestureVelocity(rawValue: 600),
            thenHoldForDuration: 0.3
        )
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "Reorder shown after a drag")
        XCTAssertFalse(app.buttons["workout.ordering.done"].exists, "Concluir shown after a drag")
        XCTAssertTrue(waitUntilSettled(app.buttons["workout.back"]), "Screen still moving")
        XCTAssertTrue(!first.exists || first.frame.minY < top - 20, "The screen did not scroll: \(top) → \(first.frame.minY)")
        XCTAssertEqual(order(in: app), ["Supino Reto (Barra)", "Supino Inclinado (Halter)", "Desenvolvimento (Halter)"])

        // Held and released where it was: the same order, and the cards back. As in the model, the one held
        // goes under the finger in the list of "Ordenar exercícios", which starts at the top: the first one
        // stays in its place there; one further down, under the shorter list, would go to the end.
        scrollToTop(in: app)
        let held = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(held.waitForExistence(timeout: 10), "No first exercise")
        XCTAssertTrue(waitUntilSettled(held), "Screen still moving")
        held.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        XCTAssertEqual(order(in: app), ["Supino Reto (Barra)", "Supino Inclinado (Halter)", "Desenvolvimento (Halter)"])

        // The ⋯ of an exercise still opens its options.
        let menu = app.buttons.matching(identifier: "workout.exercise.menu").firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ of an exercise")
        menu.tap()
        XCTAssertTrue(app.buttons["Substituir exercício"].waitForExistence(timeout: 10), "The ⋯ of the exercise did not open")
    }

    @MainActor
    func testHoldWithTheLargestText() throws {
        continueAfterFailure = false
        let app = launchOnTab(
            "Treinos",
            seed: seed,
            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        )
        openWorkout(named: "Push", in: app)

        hold("Supino Reto (Barra)", andDropAt: 0.92, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        let moved = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "The exercise moved is not on the screen")
        XCTAssertTrue(waitUntilSettled(moved), "Screen still moving")
        attachScreenshot(named: "176-editor-hold-accessibility", of: app)
        // With the largest text the list of "Ordenar exercícios" may not show every exercise at once: the
        // first one is another now.
        XCTAssertNotEqual(order(in: app).first, "Supino Reto (Barra)", "Not moved down")
    }
}
