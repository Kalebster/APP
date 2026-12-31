import XCTest

/// "Bi-set" and "tri-set": put together and separated in the workout editor, undone by a new order, and the
/// rounds of the session, with the rest only at their end.
final class ExerciseGroupUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    private let pair = "2 exercícios seguidos, sem descanso entre eles"

    @MainActor
    private func groups(_ identifier: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: identifier)
    }

    /// Opens the ⋯ of the exercise `name` in the editor and waits for `option`.
    @MainActor
    private func openMenu(of name: String, showing option: XCUIElement, in app: XCUIApplication) throws {
        let menu = app.buttons["Opções de \(name)"]
        try bringIntoReach(menu, in: app)
        tap(menu, in: app, until: { option.exists }, "The ⋯ of \(name) did not open")
    }

    /// A double tap puts two exercises together once: "Juntar com o próximo" is not repeated on the third.
    @MainActor
    func testJoinUpToThreeAndSeparate() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let labels = groups("workout.group", in: app)
        let join = app.buttons["Juntar com o próximo"]
        let split = app.buttons["Separar do grupo"]
        XCTAssertFalse(labels.firstMatch.exists, "A group before any was made")

        try openMenu(of: "Supino Reto (Barra)", showing: join, in: app)
        XCTAssertFalse(split.exists, "Separar do grupo outside a group")
        join.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        XCTAssertTrue(waitForToast("BI-SET: Supino Reto + Supino Inclinado", in: app), "No notice of the bi-set")
        XCTAssertTrue(labels.firstMatch.waitForExistence(timeout: 10), "No label over the group")
        XCTAssertTrue(labels.firstMatch.label.hasPrefix("BI-SET"), "Label: \(labels.firstMatch.label)")
        XCTAssertTrue(labels.firstMatch.label.contains(pair), "Label: \(labels.firstMatch.label)")
        let headers = groups("workout.exercise", in: app)
        XCTAssertTrue(headers.element(boundBy: 0).label.hasSuffix("Bi-set, 1 de 2"), "First: \(headers.element(boundBy: 0).label)")
        XCTAssertTrue(headers.element(boundBy: 1).label.hasSuffix("Bi-set, 2 de 2"), "Second: \(headers.element(boundBy: 1).label)")
        XCTAssertTrue(waitForToastToLeave(in: app), "Notice still shown")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "The second tap reached the field under the menu")
        attachScreenshot(named: "195-editor-biset", of: app)

        try openMenu(of: "Supino Inclinado (Halter)", showing: join, in: app)
        join.tap()
        XCTAssertTrue(waitForToast("TRI-SET: Supino Reto + Supino Inclinado + Desenvolvimento", in: app), "No notice of the tri-set")
        // The start of the group may be above the screen by now.
        scrollToTop(in: app)
        XCTAssertTrue(waitForLabel(of: labels.firstMatch, containing: "TRI-SET"), "Label: \(labels.firstMatch.label)")
        XCTAssertTrue(waitForToastToLeave(in: app), "Notice still shown")
        attachScreenshot(named: "196-editor-triset", of: app)

        // Three is the most: the fourth cannot come in.
        try openMenu(of: "Desenvolvimento (Halter)", showing: split, in: app)
        let full = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Juntar com o próximo")).firstMatch
        XCTAssertTrue(full.exists, "Juntar com o próximo hidden at the limit")
        XCTAssertFalse(full.isEnabled, "Juntar com o próximo available with 3 exercises")
        split.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        XCTAssertTrue(waitForToast("Separado do grupo", in: app), "No notice of the separation")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "The second tap reached the field under the menu")
        scrollToTop(in: app)
        XCTAssertTrue(waitForLabel(of: labels.firstMatch, containing: "BI-SET"), "The other two did not stay together: \(labels.firstMatch.label)")
        XCTAssertEqual(labels.count, 1)
    }

    /// An order that leaves the exercises apart undoes the group when it ends, with a notice.
    @MainActor
    func testANewOrderUndoesTheGroup() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "group:Push:1-2"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let labels = groups("workout.group", in: app)
        XCTAssertTrue(labels.firstMatch.waitForExistence(timeout: 10), "No group")

        let reorder = app.buttons["Ordenar exercícios"]
        let done = app.buttons["workout.ordering.done"]
        try openMenu(of: "Supino Reto (Barra)", showing: reorder, in: app)
        reorder.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 10), "Reorder mode not entered")
        // Supino Inclinado below Desenvolvimento.
        app.buttons["Descer Supino Inclinado (Halter)"].tap()
        let rows = groups("workout.ordering.exercise", in: app)
        XCTAssertTrue(waitForLabel(of: rows.element(boundBy: 2), containing: "Supino Inclinado (Halter)"), "Not moved: \(rows.element(boundBy: 2).label)")
        done.tap()
        XCTAssertTrue(waitForToast("O grupo foi desfeito: os exercícios não estão mais seguidos", in: app), "No notice of the group undone")
        XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10), "Reorder mode not left")
        XCTAssertFalse(labels.firstMatch.exists, "The group is still there")
    }

    /// Set 1 of each exercise without a rest between them, the screen on the next one; the rest at the end of the
    /// round, and then set 2 of the first. Each ✓ is a double tap: the second one, with the list on its way to the
    /// other exercise, neither marks nor unmarks anything.
    @MainActor func testProva5SemPausa() throws { try rounds(5, ["-prova-sem-pausa"]) }
    @MainActor func testProva6SemPausa() throws { try rounds(6, ["-prova-sem-pausa"]) }
    @MainActor func testProva5ComPausa() throws { try rounds(5, []) }
    @MainActor func testProva6ComPausa() throws { try rounds(6, []) }

    @MainActor
    private func rounds(_ taps: Int, _ extra: [String]) throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push", "rest:Push:300", "group:Push:1-2"], extraArguments: ["-ui-tap-shield-seconds", "2"] + extra)
        startWorkout(named: "Push", in: app)
        let label = groups("session.group", in: app).firstMatch
        XCTAssertTrue(label.waitForExistence(timeout: 10), "No label over the group")
        XCTAssertTrue(label.label.contains(pair), "Label: \(label.label)")
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "Bi-set, 1 de 2")).firstMatch
        XCTAssertTrue(first.exists, "The first exercise does not say its place in the group")

        // The first set of Supino Reto: no rest, and set 1 of Supino Inclinado is the current one, in sight.
        let progress = element("session.progress", in: app)
        app.buttons.matching(identifier: "session.set.check").element(boundBy: 0).tap(withNumberOfTaps: taps, numberOfTouches: 1)
        XCTAssertTrue(waitForLabel(of: progress, containing: "1 de 14 séries"), "Progress: \(progress.label)")
        let current = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "session.set.type", "atual"))
        XCTAssertTrue(waitForLabel(of: current.firstMatch, toBe: "Série 1, atual"), "Current set: \(current.firstMatch.label)")
        XCTAssertTrue(waitUntilSettled(current.firstMatch), "The list did not stop moving")
        XCTAssertTrue(current.firstMatch.isHittable, "The next exercise of the round is out of sight: \(current.firstMatch.frame)")
        let rest = element("session.rest", in: app)
        XCTAssertFalse(rest.waitForExistence(timeout: 2), "A rest started in the middle of the round")
        attachScreenshot(named: "197-session-biset-round", of: app)

        // Its set 1: the round ends, the rest starts and set 2 of Supino Reto comes next, in sight again: here the
        // list was dragged up until the first exercise left the screen.
        let window = app.windows.firstMatch
        for _ in 0..<4 where current.firstMatch.frame.minY > window.frame.height * 0.35 {
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            start.press(
                forDuration: 0.05,
                thenDragTo: start.withOffset(CGVector(dx: 0, dy: window.frame.height * 0.3 - current.firstMatch.frame.minY)),
                withVelocity: .slow,
                thenHoldForDuration: 0.3
            )
        }
        XCTAssertTrue(waitUntilSettled(current.firstMatch), "The list did not stop moving")
        let row = current.firstMatch.frame.midY
        let checks = app.buttons.matching(identifier: "session.set.check").allElementsBoundByIndex
        let check = try XCTUnwrap(checks.first { abs($0.frame.midY - row) < 10 }, "No ✓ on the current set")
        check.tap(withNumberOfTaps: taps, numberOfTouches: 1)
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "No rest at the end of the round")
        XCTAssertTrue(progress.label.hasPrefix("2 de 14 séries"), "The second tap reached a ✓: \(progress.label)")
        XCTAssertTrue(progress.label.contains("Exercício 1 de 4"), "Progress: \(progress.label)")
        XCTAssertTrue(waitForLabel(of: current.firstMatch, containing: "Série 2, "), "Current set: \(current.firstMatch.label)")
        XCTAssertTrue(waitUntilSettled(current.firstMatch), "The first exercise of the group is out of sight: \(current.firstMatch.frame)")
        recordMeasurement("Medição: a série atual no fim da rodada", "y \(Int(current.firstMatch.frame.midY)) de \(Int(window.frame.height))")
    }
}
