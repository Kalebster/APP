import XCTest

/// The field being typed in, near the end of the screen, on the three screens whose keyboard has an OK: the
/// session, the workout editor and "Corrigir treino". It stays above the OK as soon as the keyboard opens, and
/// not only after the first number (until then iOS 26.5 leaves it 34 points lower). Where the list is once the
/// keyboard has closed is only measured: at its end, iOS 27.2 leaves the session 34 points above it, with the margin
/// or without (ROTEIRO, Pendências). Also runs on iOS 26.5 and on the other widths.
final class KeyboardUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    /// The prototype's exercise of the user's own, in its last 6 "Pull".
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    /// The least room between the field and the OK: `keyboardMargin` leaves 9 points or more.
    private let leastGap: CGFloat = 8

    /// Drags the list up from above its end to near its top, away from the header and the bars at the bottom.
    @MainActor
    private func dragListUp(in app: XCUIApplication) {
        let screen = app.windows.firstMatch.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: screen.midX, dy: screen.maxY * 0.8))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: screen.midX, dy: screen.maxY * 0.38)))
    }

    /// Types in the last of `fields` with the screen at its end and measures its room to the OK: with the
    /// keyboard just open, after the first number, and where the field is once the keyboard has closed.
    @MainActor
    private func checkTheLastField(of name: String, _ fields: XCUIElementQuery, in app: XCUIApplication) throws {
        for _ in 0..<4 {
            dragListUp(in: app)
        }
        let target = try XCTUnwrap(fields.allElementsBoundByIndex.last { $0.isHittable }, "No field at the end of the screen")
        let before = target.frame
        let identifier = target.identifier
        let label = target.label
        let keyboard = app.keyboards.firstMatch
        tap(target, in: app, until: { keyboard.exists }, "The field did not open the keyboard")
        // The list moves to keep the field in sight, which changes the order of its rows: the field is
        // found again by its focus, not by its place in the list.
        let field = app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true AND identifier == %@", identifier)).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No field with the focus")
        let ok = app.buttons["OK"]
        XCTAssertTrue(waitUntilSettled(ok), "No OK above the keyboard")
        XCTAssertTrue(waitUntilSettled(field), "The keyboard hides the field just as it opens: \(field.frame), OK \(ok.frame)")
        let opened = field.frame
        let openedGap = ok.frame.minY - opened.maxY

        // A reading of the screen can miss the focus on a slow machine (run 51678160709): look again before typing.
        XCTAssertTrue(field.waitForExistence(timeout: 10), "The field lost the focus")
        field.typeText("8")
        XCTAssertTrue(waitUntilSettled(field), "The keyboard hides the field after a number: \(field.frame), OK \(ok.frame)")
        let typed = field.frame
        let typedGap = ok.frame.minY - typed.maxY
        let okFrame = ok.frame
        XCTAssertTrue(field.waitForExistence(timeout: 10), "The field lost the focus after a number")
        field.typeText(XCUIKeyboardKey.delete.rawValue)

        ok.tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "Keyboard still shown")
        let same = fields.matching(NSPredicate(format: "label == %@", label))
        let after = same.allElementsBoundByIndex.last { $0.isHittable }?.frame ?? .zero
        recordMeasurement(
            "Medição: campo e OK do teclado, \(name)",
            """
            campo até \(before.maxY) antes do teclado, \(opened.maxY) com ele aberto, \(typed.maxY) depois do 1º número \
            e \(after.maxY) depois de fechar; OK em \(okFrame.minY)–\(okFrame.maxY); folga \(openedGap) e \(typedGap)
            """
        )
        XCTAssertGreaterThanOrEqual(openedGap, leastGap, "The OK reaches the field as the keyboard opens: field to \(opened.maxY), OK from \(okFrame.minY)")
        XCTAssertGreaterThanOrEqual(typedGap, leastGap, "The OK reaches the field after a number: field to \(typed.maxY), OK from \(okFrame.minY)")
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheSession() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        startWorkout(named: "Push", in: app)
        try checkTheLastField(of: "treino", app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheEditor() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        openWorkout(named: "Push", in: app)
        try checkTheLastField(of: "editor", app.textFields.matching(identifier: "workout.set.max"), in: app)
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInCorrigir() throws {
        continueAfterFailure = false
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments)
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in October")
        let menu = app.buttons["history.detail.menu"]
        tap(session, in: app, until: { menu.exists }, "The session did not open")
        let correct = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { correct.exists }, "The ⋯ did not open")
        correct.tap()
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
        try checkTheLastField(of: "Corrigir treino", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }
}
