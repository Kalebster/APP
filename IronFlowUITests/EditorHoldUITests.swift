import XCTest

/// "Ordenar segurando" in the workout editor: half a second on the top of an exercise lifts it and shows
/// the exercises as in "Ordenar exercícios", with it under the finger; dragging and releasing puts it in its
/// new place, kept after leaving, and near the edges of the screen the list scrolls by itself. Released
/// without moving, nothing changes. Moving the finger first scrolls the screen and changes nothing. The
/// drags are slow and held a moment over the new place, so the screen follows them on a busy machine too.
final class EditorHoldUITests: IronFlowUITestCase {
    private let seed = ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)"]
    /// 14 exercises: the list of "Ordenar exercícios" is taller than the screen, on every iPhone.
    private let longSeed = ["workout:Longo:" + [
        "Supino Reto (Barra)", "Supino Reto (Halter)", "Supino Reto (Máquina)",
        "Supino Inclinado (Barra)", "Supino Inclinado (Halter)", "Supino Inclinado (Máquina)",
        "Supino Declinado (Barra)", "Supino Declinado (Halter)", "Supino Declinado (Máquina)",
        "Supino Sentado (Máquina)", "Crucifixo (Halter)", "Crucifixo (Máquina)",
        "Crucifixo (Polia)", "Crucifixo Inclinado (Halter)",
    ].joined(separator: "|")]

    /// How long the screen may take to stop moving: each look at the editor (whether the card is there,
    /// within reach, and where) took up to 25 s on the CI's slow simulators, and it takes three in a row.
    private let settleTimeout: TimeInterval = 30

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
    /// closed again with "Concluir". Each tap waits for what it opens (`tap(_:in:until:_:)`).
    @MainActor
    private func order(in app: XCUIApplication) -> [String] {
        let menu = app.buttons["workout.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ of the workout")
        let option = app.buttons["Ordenar exercícios"]
        tap(menu, in: app, until: { option.exists }, "No Ordenar exercícios in the menu")
        let rows = app.descendants(matching: .any).matching(identifier: "workout.ordering.exercise")
        tap(option, in: app, until: { rows.firstMatch.exists }, "Reorder mode not entered")
        let names = rows.allElementsBoundByIndex.map { $0.label.components(separatedBy: ", ").first ?? $0.label }
        let done = app.buttons["workout.ordering.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "No Concluir in reorder mode")
        tap(done, in: app, until: { menu.exists }, "Reorder mode not left")
        return names
    }

    /// Touches the exercise `name` on its name, holds it, then drags it to the height `y` of the window
    /// (0 is the top, 1 the bottom), stays there for `duration` seconds and releases it. A hold the app
    /// took moves the exercise, and the screen brings it to the middle; one it did not take leaves every
    /// exercise exactly where it was, with the same name in the same place (seen in CI: main at 3b63b5e,
    /// run 48827084212, 375 pt, with the app answering every reading of the screen at once), and is made
    /// once more, in the test log as "Gesto repetido". The caller checks where the exercise went.
    @MainActor
    private func hold(_ name: String, andDropAt y: CGFloat, holdingFor duration: TimeInterval = 0.6, in app: XCUIApplication) {
        let start = header(name, in: app)
        // The list makes only the cards near the screen: one further down is brought up first.
        for _ in 0..<3 where !(start.exists && start.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(start.waitForExistence(timeout: 10), "No header for \(name)")
        XCTAssertTrue(waitUntilSettled(start, timeout: settleTimeout), "\(name) still moving")
        let before = layout(in: app)
        drag(start, to: y, holdingFor: duration, in: app)
        guard app.buttons["workout.menu"].waitForExistence(timeout: 10),
              waitUntilSettled(start, timeout: settleTimeout),
              layout(in: app) == before
        else { return }
        XCTContext.runActivity(named: "Gesto repetido: segurar \(name)") { _ in
            drag(start, to: y, holdingFor: duration, in: app)
        }
    }

    /// The headers the list has made, each name with its place on the screen.
    @MainActor
    private func layout(in app: XCUIApplication) -> [String] {
        headers(in: app).allElementsBoundByIndex.map { "\($0.label) \($0.frame)" }
    }

    /// The hold itself: `start` pressed long enough to lift it, dragged slowly to the height `y` of the
    /// window and held there for `duration` seconds before it is released.
    @MainActor
    private func drag(_ start: XCUIElement, to y: CGFloat, holdingFor duration: TimeInterval, in app: XCUIApplication) {
        start.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).press(
            forDuration: 0.8,
            thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)),
            withVelocity: XCUIGestureVelocity(rawValue: 150),
            thenHoldForDuration: duration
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
        XCTAssertTrue(waitUntilSettled(moved, timeout: settleTimeout), "Screen still moving")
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
        XCTAssertTrue(waitUntilSettled(first, timeout: settleTimeout), "Screen still moving")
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
        XCTAssertTrue(waitUntilSettled(app.buttons["workout.back"], timeout: settleTimeout), "Screen still moving")
        XCTAssertTrue(!first.exists || first.frame.minY < top - 20, "The screen did not scroll: \(top) → \(first.frame.minY)")
        XCTAssertEqual(order(in: app), ["Supino Reto (Barra)", "Supino Inclinado (Halter)", "Desenvolvimento (Halter)"])

        // The one in the middle, held and released where it was: the list of "Ordenar exercícios" starts
        // with it under the finger, so the order is the same, and the cards come back.
        scrollToTop(in: app)
        let held = header("Supino Inclinado (Halter)", in: app)
        XCTAssertTrue(held.waitForExistence(timeout: 10), "No second exercise")
        XCTAssertTrue(waitUntilSettled(held, timeout: settleTimeout), "Screen still moving")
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

        // Past the bottom of the list, where it scrolls by itself the fastest.
        hold("Supino Reto (Barra)", andDropAt: 0.99, holdingFor: 2, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        let moved = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "The exercise moved is not on the screen")
        XCTAssertTrue(waitUntilSettled(moved, timeout: settleTimeout), "Screen still moving")
        attachScreenshot(named: "176-editor-hold-accessibility", of: app)
        // With the largest text the list of "Ordenar exercícios" may be taller than the screen: dropped at
        // its bottom, the list scrolls to its end and the exercise becomes the last, with none below it.
        let below = headers(in: app).allElementsBoundByIndex.filter { $0.frame.minY > moved.frame.minY }
        XCTAssertTrue(below.isEmpty, "Not the last: \(below.map(\.label))")
        XCTAssertEqual(order(in: app).first, "Supino Inclinado (Halter)", "Not moved down")
    }

    @MainActor
    func testTheListScrollsByItselfNearTheEdgesOfALongWorkout() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: longSeed)
        openWorkout(named: "Longo", in: app)

        // The first one, taken past the bottom of the list and held there: the list scrolls to its end, at
        // its fastest (some 700 points a second; the list is under 1000 taller than the screen), and it
        // becomes the last. The screen brings it to the middle, with no exercise below it.
        hold("Supino Reto (Barra)", andDropAt: 0.99, holdingFor: 3, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        let moved = header("Supino Reto (Barra)", in: app)
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "The exercise moved is not on the screen")
        XCTAssertTrue(waitUntilSettled(moved, timeout: settleTimeout), "Screen still moving")
        let below = headers(in: app).allElementsBoundByIndex.filter { $0.frame.minY > moved.frame.minY }
        XCTAssertTrue(below.isEmpty, "Not the last: \(below.map(\.label))")

        // Taken above the top of the list and held there: the list scrolls to its start and it is the first again.
        hold("Supino Reto (Barra)", andDropAt: 0.03, holdingFor: 3, in: app)
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "The cards did not come back")
        XCTAssertEqual(Array(order(in: app).prefix(2)), ["Supino Reto (Barra)", "Supino Reto (Halter)"])
    }
}
