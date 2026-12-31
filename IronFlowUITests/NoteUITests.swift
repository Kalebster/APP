import XCTest

/// The notes: the exercise's, shown below its name in every workout, and the session's, written when it is
/// finished and shown in the Histórico.
final class NoteUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)"

    /// The field of a note. With several lines, it is a text view for the system and a text field for the tests of
    /// iOS 27.2, so it is found by its name alone.
    @MainActor
    private func noteField(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        element(identifier, in: app)
    }

    /// Types `text` in the open field and answers what it then holds: the iPhone may correct a word.
    @MainActor
    private func type(_ text: String, in field: XCUIElement) -> String {
        field.typeText(text)
        XCTAssertTrue(
            waitUntilTrue({ (field.value as? String)?.count ?? 0 >= text.count - 2 }, timeout: 20),
            "The field holds \(String(describing: field.value))"
        )
        return field.value as? String ?? ""
    }

    /// Opens the ⋯ of the first exercise and chooses `option`.
    @MainActor
    private func choose(_ option: String, from menu: String, in app: XCUIApplication) {
        let button = app.buttons.matching(identifier: menu).firstMatch
        let item = app.buttons[option]
        tap(button, in: app, until: { item.exists }, "'\(option)' not in the ⋯ of the exercise")
        item.tap()
    }

    /// Written in the editor, shown there and in the session, changed from the session and erased.
    @MainActor
    func testNoteOfAnExercise() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let note = app.buttons["exercise.note"]
        XCTAssertFalse(note.exists, "A note before any was written")

        choose("Adicionar nota", from: "workout.exercise.menu", in: app)
        let field = noteField("note.field", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Nota do exercício not shown")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        dismissKeyboardIntroductionIfShown(in: app)
        XCTAssertTrue(
            element("note.explanation", in: app).label.contains("Aparece neste exercício em todos os treinos."),
            "Explanation: \(element("note.explanation", in: app).label)"
        )
        XCTAssertFalse(app.buttons["note.delete"].exists, "Apagar nota without a note")
        // Its 3 lines of 22 whole (the sheet draws everything at 96 %): shorter, the first one lost its top.
        XCTAssertGreaterThanOrEqual(field.frame.height, 3 * 22 * 0.96, "The field does not hold its 3 lines")
        let written = type("Banco no furo 4 · pegada um dedo depois da marca", in: field)
        XCTAssertTrue(waitForLabel(of: element("note.count", in: app), toBe: "\(written.count) de 200 letras"), "Count: \(element("note.count", in: app).label)")
        attachScreenshot(named: "192-exercise-note", of: app)

        // A double tap on Salvar saves once, and nothing under it answers.
        let save = app.buttons["note.save"]
        save.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        XCTAssertTrue(waitForToast("Nota salva", in: app), "No notice after saving")
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "The sheet did not close")
        XCTAssertTrue(note.waitForExistence(timeout: 10), "The note does not show below the exercise")
        XCTAssertEqual(note.label, "Nota do exercício: \(written)")
        XCTAssertGreaterThanOrEqual(note.frame.height, 44, "The note answers on less than 44 points")
        XCTAssertTrue(waitForToastToLeave(in: app), "Notice still shown")
        attachScreenshot(named: "193-editor-note", of: app)

        // The same note in the session; a tap on it opens the sheet, and an empty one erases it.
        scrollToBottom(in: app)
        let session = element("session.name", in: app)
        tap(app.buttons["workout.start"], in: app, until: { session.exists }, "Session not started")
        XCTAssertTrue(waitForLabel(of: note, toBe: "Nota do exercício: \(written)"), "Not the note in the session")
        attachScreenshot(named: "194-session-note", of: app)
        note.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 10), "The note did not open")
        XCTAssertTrue(field.waitForValue(written), "The field holds \(String(describing: field.value))")
        app.buttons["note.delete"].tap()
        XCTAssertTrue(waitForToast("Nota apagada", in: app), "No notice after erasing")
        XCTAssertTrue(note.waitForNonExistence(timeout: 10), "The note is still there")

        // Cancelar keeps nothing of what was typed.
        choose("Adicionar nota", from: "session.exercise.menu", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Nota do exercício not shown in the session")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        _ = type("Outra", in: field)
        app.buttons["note.cancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "Cancelar did not close the sheet")
        XCTAssertFalse(note.exists, "Cancelar kept the note")
    }

    /// The field takes 200 letters and nothing after them.
    @MainActor
    func testNoteOfAnExerciseStopsAt200Letters() throws {
        continueAfterFailure = false
        let long = String(repeating: "banco no furo ", count: 14) + "ab"
        XCTAssertEqual(long.count, 198)
        let app = launchOnTab("Treinos", seed: [push, "exercise-note:Supino Reto (Barra):\(long)"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        choose("Editar nota", from: "workout.exercise.menu", in: app)
        let field = noteField("note.field", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Nota do exercício not shown")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        dismissKeyboardIntroductionIfShown(in: app)
        // Many letters, fast: on iOS 26 one typed while the one before it was given back stayed in the field
        // (run 52742305497).
        field.typeText("12345678901234567890")
        let count = element("note.count", in: app)
        XCTAssertTrue(waitForLabel(of: count, toBe: "200 de 200 letras"), "Count: \(count.label)")
        XCTAssertTrue(waitUntilTrue({ field.value as? String == long + "12" }, timeout: 15), "The field holds \((field.value as? String)?.count ?? 0) letters")
        app.buttons["note.save"].tap()
        XCTAssertTrue(waitForToast("Nota salva", in: app), "No notice after saving")
    }

    /// Drags the sheet of the note down by its title, past where it closes.
    @MainActor
    private func dragTheSheetDown(in app: XCUIApplication) {
        let title = app.staticTexts["Nota do exercício"].firstMatch
        XCTAssertTrue(waitUntilSettled(title), "The sheet is not in place")
        let start = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(
            forDuration: 0.05,
            thenDragTo: start.withOffset(CGVector(dx: 0, dy: app.windows.firstMatch.frame.maxY - title.frame.maxY - 20)),
            withVelocity: .fast,
            thenHoldForDuration: 0
        )
    }

    /// The sheet dragged down with the note changed asks "Descartar a nota?": "Cancelar" goes back to what was typed
    /// and "Descartar" closes. With nothing changed the drag closes it, and the sheet's own "Cancelar" always does.
    @MainActor
    func testDraggingTheNoteAwayAsksOnceItChanged() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "exercise-note:Supino Reto (Barra):banco no furo 4"])
        openWorkout(named: "Push", in: app)
        let note = app.buttons["exercise.note"]
        let field = noteField("note.field", in: app)
        let question = app.staticTexts["Descartar a nota?"]
        XCTAssertTrue(note.waitForExistence(timeout: 10), "The note is not in the editor")

        tap(note, in: app, until: { field.exists }, "Nota do exercício not shown")
        dismissKeyboardIntroductionIfShown(in: app)
        dragTheSheetDown(in: app)
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "The drag did not close the sheet with nothing changed")
        XCTAssertFalse(question.exists, "Asked to discard nothing")

        tap(note, in: app, until: { field.exists }, "Nota do exercício not shown again")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        field.typeText(" 7")
        XCTAssertTrue(waitUntilTrue({ (field.value as? String)?.hasSuffix(" 7") == true }, timeout: 15), "The field holds \(String(describing: field.value))")
        let typed = field.value as? String ?? ""
        dragTheSheetDown(in: app)
        XCTAssertTrue(question.waitForExistence(timeout: 10), "No question before losing the note")
        attachScreenshot(named: "203-exercise-note-discard", of: app)
        cancelDialog(confirmLabel: "Descartar", in: app)
        XCTAssertTrue(question.waitForNonExistence(timeout: 10), "The question did not close")
        XCTAssertTrue(field.waitForValue(typed), "The note typed was lost: \(String(describing: field.value))")

        dragTheSheetDown(in: app)
        confirm("Descartar", title: "Descartar a nota?", in: app)
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "Descartar did not close the sheet")
        XCTAssertEqual(note.label, "Nota do exercício: banco no furo 4")

        // "Cancelar" is already an answer: it does not ask.
        tap(note, in: app, until: { field.exists }, "Nota do exercício not shown once more")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        field.typeText(" 8")
        XCTAssertTrue(waitUntilTrue({ (field.value as? String)?.hasSuffix(" 8") == true }, timeout: 15), "The field holds \(String(describing: field.value))")
        app.buttons["note.cancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "Cancelar did not close the sheet")
        XCTAssertFalse(question.exists, "Cancelar asked")
        XCTAssertEqual(note.label, "Nota do exercício: banco no furo 4")
    }

    /// Kept while it is typed: it is there after the sheet and the app were closed, and in the Histórico,
    /// where "Corrigir treino" changes it.
    @MainActor
    func testNoteOfASessionSurvivesAndIsCorrected() throws {
        continueAfterFailure = false
        let store = "nota-\(UUID().uuidString.prefix(8))"
        let app = launchApp(seed: [push, "set-types:Push", "rest:Push:0"], extraArguments: ["-ui-store", store, "-ui-store-new"])
        openTab("Treinos", in: app)
        startWorkout(named: "Push", in: app)
        app.buttons.matching(identifier: "session.set.check").element(boundBy: 0).tap()

        let finish = app.buttons["session.finish"]
        let field = noteField("finish.note", in: app)
        tap(finish, in: app, until: { field.exists }, "Concluir treino? not shown")
        field.tapAndWaitForKeyboardFocus()
        dismissKeyboardIntroductionIfShown(in: app)
        // Ends in a number: the tap at the end of a word the iPhone does not know selects the word, and what is
        // typed next takes its place (run 52668098146, iOS 26.5).
        let first = type("Dormi mal, 5 h", in: field)
        // Closed without "Concluir": what was typed is there when it opens again.
        app.buttons["finish.continue"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "The sheet did not close")
        tap(finish, in: app, until: { field.exists }, "Concluir treino? not shown again")
        XCTAssertTrue(field.waitForValue(first), "The note was lost with the sheet: \(String(describing: field.value))")

        // The app leaves and is closed with the sheet open.
        field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.8))
        field.typeText(" 30")
        XCTAssertTrue(waitUntilTrue({ (field.value as? String)?.count == first.count + 3 }, timeout: 15), "The field holds \(String(describing: field.value))")
        let second = field.value as? String ?? ""
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10), "The app did not go to the background")
        app.terminate()
        app.launchArguments = ["-ui-testing", "-ui-store", store] + longToastArguments
        app.launch()
        openTab("Treinos", in: app)
        openSessionFromTheBar(in: app)
        tap(finish, in: app, until: { field.exists }, "Concluir treino? not shown after the app was closed")
        XCTAssertTrue(field.waitForValue(second), "The note was lost with the app: \(String(describing: field.value))")
        attachScreenshot(named: "200-session-finish-note", of: app)
        app.buttons["finish.save"].tap()
        XCTAssertTrue(element("session.name", in: app).waitForNonExistence(timeout: 10), "Session screen not closed")

        // Above the exercises in the Histórico; "Corrigir treino" changes it.
        openTab("Histórico", in: app)
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        let note = element("history.detail.note", in: app)
        tap(session, in: app, until: { note.exists }, "The detail shows no note")
        XCTAssertEqual(note.label, "Nota do treino: \(second)")
        XCTAssertLessThan(note.frame.maxY, app.descendants(matching: .any).matching(identifier: "history.detail.exercise").firstMatch.frame.minY, "The note is not above the exercises")
        let correct = app.buttons["history.detail.correct"]
        tap(app.buttons["history.detail.menu"], in: app, until: { correct.exists }, "The ⋯ did not open")
        correct.tap()
        let correction = noteField("history.correct.note", in: app)
        XCTAssertTrue(correction.waitForExistence(timeout: 10), "No Nota in Corrigir treino")
        XCTAssertTrue(correction.waitForValue(second), "Corrigir has \(String(describing: correction.value))")
        correction.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.8))
        correction.typeText(".")
        XCTAssertTrue(correction.waitForValue(second + "."), "The field holds \(String(describing: correction.value))")
        app.buttons["history.correct.save"].tap()
        XCTAssertTrue(waitForLabel(of: note, toBe: "Nota do treino: \(second)."), "Note after correcting: \(note.exists ? note.label : "none")")
        XCTAssertTrue(waitForToastToLeave(in: app), "Notice still shown")
        attachScreenshot(named: "201-history-note", of: app)
    }
}
