import XCTest

/// The field being typed in, near the end of the screen, on the three screens whose keyboard has an OK: the
/// session, the workout editor and "Corrigir treino". It stays above the OK as soon as the keyboard opens, and
/// not only after the first number (until then iOS 26.5 leaves it 34 points lower). Where the list is once the
/// keyboard has closed is only measured: at its end, iOS 27.2 leaves the session 34 points above it, with the margin
/// or without (ROTEIRO, Pendências). At the default text size and at the largest, whose fields need more room. Also
/// runs on iOS 26.5 and on the other sizes. And the title of "Corrigir treino", which the keyboard must not leave
/// over "Cancelar".
final class KeyboardUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    /// The prototype's exercise of the user's own, in its last 6 "Pull".
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    /// The least room between the field and the OK: `keyboardOK` leaves 9 points or more.
    private let leastGap: CGFloat = 8
    private let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    /// Drags the list up from above its end to near its top, away from the header and the bars at the bottom.
    @MainActor
    private func dragListUp(in app: XCUIApplication) {
        let screen = app.windows.firstMatch.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: screen.midX, dy: screen.maxY * 0.8))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: screen.midX, dy: screen.maxY * 0.38)))
    }

    /// Moves the list by `distance`, down when positive, from its left margin, and holds it so that it stops there.
    @MainActor
    private func dragList(by distance: CGFloat, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        let middle = window.frame.midY
        let origin = window.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: 8, dy: middle - distance / 2)).press(
            forDuration: 0.05,
            thenDragTo: origin.withOffset(CGVector(dx: 8, dy: middle + distance / 2)),
            withVelocity: .slow,
            thenHoldForDuration: 0.3
        )
    }

    /// Types in the last of `fields` with the screen at its end and measures its room to the OK: with the
    /// keyboard just open, after the first number, and where the field is once the keyboard has closed.
    @MainActor
    private func checkTheLastField(of name: String, _ fields: XCUIElementQuery, in app: XCUIApplication) throws {
        for _ in 0..<4 {
            dragListUp(in: app)
        }
        // Near the end of the screen, where the keyboard comes over the field: iOS leaves where it is one already above the
        // keyboard (ROTEIRO, Pendências). On the iPhone SE at the largest text size, the buttons after the last field fill
        // the screen, so the list goes back until the field is there.
        let screen = app.windows.firstMatch.frame
        func isNearTheEnd(_ field: XCUIElement) -> Bool {
            field.isHittable && field.frame.midY > screen.maxY * 0.7
        }
        for _ in 0..<8 where !fields.allElementsBoundByIndex.contains(where: isNearTheEnd) {
            guard let last = fields.allElementsBoundByIndex.last else {
                app.swipeDown(velocity: .slow)
                continue
            }
            let limit = screen.maxY * 0.3
            dragList(by: max(-limit, min(limit, screen.maxY * 0.8 - last.frame.midY)), in: app)
        }
        let target = try XCTUnwrap(fields.allElementsBoundByIndex.last(where: isNearTheEnd), "No field at the end of the screen")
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

        // At the largest text, a touch held shows the OK larger and, as in iOS, does nothing else. On a slow machine the
        // app took the end of a tap late and read it as one (run 53098251283, in the video of the failure).
        tap(ok, in: app, until: { !keyboard.exists }, "Keyboard still shown")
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
    private func checkTheSession(_ textSize: [String] = [], named name: String) throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push], extraArguments: textSize)
        startWorkout(named: "Push", in: app)
        try checkTheLastField(of: name, app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    private func checkTheEditor(_ textSize: [String] = [], named name: String) throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push], extraArguments: textSize)
        openWorkout(named: "Push", in: app)
        try checkTheLastField(of: name, app.textFields.matching(identifier: "workout.set.max"), in: app)
    }

    /// Opens "Corrigir treino" on the first session of October, "Pernas", or on the only session of a `short` history:
    /// one exercise of 3 sets.
    @MainActor
    private func openCorrigir(_ textSize: [String] = [], short: Bool = false) throws -> XCUIApplication {
        continueAfterFailure = false
        let history = short ? ["workout:Push:Supino Reto (Barra)", "last-time:Push"] : [ownExercise, "prototype-history-list"]
        let app = launchOnTab("Histórico", seed: history, extraArguments: prototypeNowArguments + textSize)
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in the Histórico")
        let menu = app.buttons["history.detail.menu"]
        tap(session, in: app, until: { menu.exists }, "The session did not open")
        let correct = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { correct.exists }, "The ⋯ did not open")
        correct.tap()
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
        return app
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheSession() throws {
        try checkTheSession(named: "treino")
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheSessionWithTheLargestText() throws {
        try checkTheSession(largestText, named: "treino, letra maior")
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheEditor() throws {
        try checkTheEditor(named: "editor")
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInTheEditorWithTheLargestText() throws {
        try checkTheEditor(largestText, named: "editor, letra maior")
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInCorrigir() throws {
        let app = try openCorrigir()
        try checkTheLastField(of: "Corrigir treino", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }

    @MainActor
    func testTheOKStaysBelowTheFieldInCorrigirWithTheLargestText() throws {
        let app = try openCorrigir(largestText)
        try checkTheLastField(of: "Corrigir treino, letra maior", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }

    // MARK: - The title of "Corrigir treino"

    /// The title in the place of "Cancelar" or of "Salvar", if it is there: what a person sees when the large title
    /// stops halfway into the bar.
    @MainActor
    private func titleOverTheButtons(in app: XCUIApplication) -> String? {
        let titles = app.navigationBars.staticTexts.matching(NSPredicate(format: "label == %@", "Corrigir treino")).allElementsBoundByIndex.map(\.frame)
        for identifier in ["history.correct.cancel", "history.correct.save"] {
            let button = app.buttons[identifier].frame
            // 1 point: the edges may touch.
            if let title = titles.first(where: { $0.insetBy(dx: 1, dy: 1).intersects(button) }) {
                return "title \(title), \(identifier) \(button)"
            }
        }
        return nil
    }

    /// Each set of the first exercise in turn, from the top of the screen: with the keyboard open, after a number and
    /// once it has closed, the title is whole, below the buttons or between them. On the iPhones of 375 points the
    /// keyboard brings the second set up by less than the height of the large title (iOS 27.2).
    @MainActor
    func testTheKeyboardNeverLeavesTheTitleOverCancelar() throws {
        checkTheTitle(in: try openCorrigir(), "serie")
    }

    /// With little to correct, the content only scrolls while the keyboard is there.
    @MainActor
    func testTheKeyboardNeverLeavesTheTitleOverCancelarInAShortSession() throws {
        checkTheTitle(in: try openCorrigir(short: true), "curto-serie")
    }

    @MainActor
    private func checkTheTitle(in app: XCUIApplication, _ name: String) {
        continueAfterFailure = true
        let keyboard = app.keyboards.firstMatch
        let ok = app.buttons["OK"]
        for index in 0..<3 {
            app.swipeDown()
            let field = app.textFields.matching(identifier: "history.correct.reps").element(boundBy: index)
            XCTAssertTrue(waitUntilSettled(field), "Set \(index + 1) is not in sight")
            // At its end, so the number typed takes the place of the one there.
            field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
            XCTAssertTrue(waitUntilSettled(ok), "No OK above the keyboard")
            XCTAssertTrue(waitUntilSettled(field), "The keyboard hides set \(index + 1)")
            let opened = titleOverTheButtons(in: app)
            attachScreenshot(named: "191-corrigir-titulo-\(name)-\(index + 1)-teclado", of: app)
            field.typeAndWait(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "9", toHold: "9")
            let typed = titleOverTheButtons(in: app)
            ok.tap()
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "Keyboard still shown")
            XCTAssertTrue(waitUntilSettled(app.buttons["history.correct.cancel"]), "Cancelar still moving")
            let closed = titleOverTheButtons(in: app)
            attachScreenshot(named: "191-corrigir-titulo-\(name)-\(index + 1)", of: app)
            XCTAssertNil(opened, "Set \(index + 1), keyboard open: the title is over a button")
            XCTAssertNil(typed, "Set \(index + 1), after a number: the title is over a button")
            XCTAssertNil(closed, "Set \(index + 1), keyboard closed: the title is over a button")
        }
    }
}
