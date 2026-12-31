import XCTest

/// Swiping a set of the session in progress, as in the approved model: to the left "Apagar", to the right
/// "Copiar"; released past 60 points the row stays open with its 84-point button, past half its width it
/// acts at once; then "Desfazer" at the top. The points count from where the finger touched the row. Deleting the set that started the rest ends the rest, and
/// "Desfazer" brings both back. An exercise keeps at least 1 set. "Copiar série" is also in the set's type
/// sheet, which is how VoiceOver reaches it besides the row's own actions (which an interface test cannot
/// trigger).
final class SetSwipeUITests: IronFlowUITestCase {
    /// Push with four exercises of the built-in library, like the model.
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    private let pull = "workout:Pull:Barra Fixa (Pegada Aberta)|Rosca Direta (Barra)"

    @MainActor
    private func rows(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "session.set")
    }

    @MainActor
    private func checks(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "session.set.check")
    }

    @MainActor
    private func types(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "session.set.type")
    }

    /// The session's sets in all, as its progress says ("0 de 14 séries"): the list makes only the rows near
    /// the screen, so counting them would miss the others.
    @MainActor
    private func setsText(_ total: Int) -> String {
        " de \(total) séries"
    }

    /// Waits until the session has `total` sets in all, up to 20 s: on the CI's slow simulators one look at
    /// the screen took 9 s, leaving no second look within 10 s.
    @MainActor
    private func waitForSets(_ total: Int, in app: XCUIApplication) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", setsText(total)),
            object: element("session.progress", in: app)
        )
        return XCTWaiter().wait(for: [expectation], timeout: 20) == .completed
    }

    /// Whether the session has `total` sets in all now.
    @MainActor
    private func hasSets(_ total: Int, in app: XCUIApplication) -> Bool {
        element("session.progress", in: app).label.contains(setsText(total))
    }

    /// Drags a set row sideways by `distance` points (to the left when negative) from the middle of the
    /// row, slowly unless `velocity` is given, as a finger that holds on at the end: past 60 points the row
    /// stays open, past half its width it acts.
    @MainActor
    private func drag(_ row: XCUIElement, by distance: CGFloat, velocity: XCUIGestureVelocity = 500) {
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: distance, dy: 0)), withVelocity: velocity, thenHoldForDuration: 0.1)
    }

    /// Drags a set row past half its width (to the left when `toTheLeft`), by 24 points more, so it acts on
    /// every iPhone, whatever the row's width. It starts a little off the middle, so the finger ends on the
    /// screen.
    @MainActor
    private func swipePastHalf(_ row: XCUIElement, toTheLeft: Bool) {
        let distance = row.frame.width / 2 + 24
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: toTheLeft ? 0.55 : 0.45, dy: 0.5))
        start.press(
            forDuration: 0.05,
            thenDragTo: start.withOffset(CGVector(dx: toTheLeft ? -distance : distance, dy: 0)),
            withVelocity: 500,
            thenHoldForDuration: 0.1
        )
    }

    /// The notice with "Desfazer", once it reads `text`.
    @MainActor
    private func waitForUndo(_ text: String, in app: XCUIApplication, timeout: TimeInterval = 12) -> Bool {
        let notice = app.descendants(matching: .any).matching(identifier: "undo").firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if notice.exists, notice.staticTexts[text].exists {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < deadline
        return false
    }

    @MainActor
    func testSwipePastHalfDeletesAndCopiesWithUndo() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [pull], extraArguments: longToastArguments)
        startWorkout(named: "Pull", in: app)
        XCTAssertTrue(waitForSets(6, in: app), "The session should have 6 sets")

        // The first set done starts the rest.
        checks(in: app).element(boundBy: 0).tap()
        let rest = element("session.rest", in: app)
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "No rest after checking a set")

        // Past half the width to the left: it goes at once, done as it is, and its rest ends.
        swipePastHalf(rows(in: app).element(boundBy: 0), toTheLeft: true)
        XCTAssertTrue(waitForSets(5, in: app), "Set not deleted by the swipe")
        XCTAssertTrue(waitForUndo("Série 1 apagada", in: app), "No Desfazer after deleting a set")
        XCTAssertTrue(rest.waitForNonExistence(timeout: 10), "The rest of the set deleted goes on")
        XCTAssertFalse(app.buttons["session.set.swipe.delete"].exists, "The row stayed open after acting")

        // "Desfazer": the set comes back done, in its place, and so does its rest.
        app.buttons["undo.button"].tap()
        XCTAssertTrue(waitForSets(6, in: app), "Desfazer did not bring the set back")
        XCTAssertTrue(checks(in: app).element(boundBy: 0).isSelected, "The set came back not done")
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "Desfazer did not bring the rest back")
        XCTAssertTrue(element("undo", in: app).waitForNonExistence(timeout: 5), "The notice stayed after Desfazer")

        // Past half the width to the right: a copy right below, with the same repetitions, not done (the
        // copy of the load and of the type is checked in `SessionServiceTests` and below).
        let repetitions = app.textFields.matching(identifier: "session.set.reps")
        swipePastHalf(rows(in: app).element(boundBy: 0), toTheLeft: false)
        XCTAssertTrue(waitForSets(7, in: app), "Set not copied by the swipe")
        XCTAssertTrue(waitForUndo("Série 1 copiada abaixo", in: app), "No Desfazer after copying a set")
        XCTAssertFalse(checks(in: app).element(boundBy: 1).isSelected, "The copy is done")
        let copiedReps = repetitions.element(boundBy: 1).value as? String
        XCTAssertEqual(copiedReps, repetitions.element(boundBy: 0).value as? String)
        XCTAssertNotNil(copiedReps.flatMap(Int.init), "The copy has no repetitions: \(copiedReps ?? "nil")")
        XCTAssertEqual(types(in: app).element(boundBy: 1).label, "Série 2, atual")
        XCTAssertTrue(rest.exists, "Copying a set ended the rest")

        // A double tap on "Desfazer" undoes once: the copy goes, and only the copy. The double tap returns
        // once the app has handled both touches; a second undo would say it can no longer undo.
        app.buttons["undo.button"].doubleTap()
        XCTAssertTrue(waitForSets(6, in: app), "Desfazer did not take the copy away")
        XCTAssertTrue(element("undo", in: app).waitForNonExistence(timeout: 5), "The notice stayed after Desfazer")
        XCTAssertFalse(app.staticTexts["Não dá mais para desfazer"].exists, "A double tap on Desfazer undid twice")
        XCTAssertTrue(hasSets(6, in: app), "A double tap on Desfazer undid twice")
        XCTAssertTrue(checks(in: app).element(boundBy: 0).isSelected, "The set copied was taken away")

        // An exercise keeps at least 1 set: Rosca Direta goes down to one, and then says why.
        let curlFirst = rows(in: app).element(boundBy: 3)
        swipePastHalf(curlFirst, toTheLeft: true)
        XCTAssertTrue(waitForSets(5, in: app), "Second exercise's set not deleted")
        swipePastHalf(rows(in: app).element(boundBy: 3), toTheLeft: true)
        XCTAssertTrue(waitForSets(4, in: app), "Second exercise's set not deleted")
        swipePastHalf(rows(in: app).element(boundBy: 3), toTheLeft: true)
        XCTAssertTrue(waitForToast("O exercício precisa ter pelo menos 1 série.", in: app), "No notice for the last set")
        XCTAssertTrue(hasSets(4, in: app), "The last set of an exercise was deleted")
        XCTAssertTrue(element("undo", in: app).waitForNonExistence(timeout: 5), "The notice and Desfazer show together")
    }

    @MainActor
    func testReleasedPastSixtyPointsTheButtonStaysAndATouchElsewhereCloses() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push"], extraArguments: longToastArguments)
        startWorkout(named: "Push", in: app)
        XCTAssertTrue(waitForSets(14, in: app), "The session should have 14 sets")
        checks(in: app).element(boundBy: 0).tap()
        XCTAssertTrue(element("session.rest", in: app).waitForExistence(timeout: 10), "No rest after checking a set")

        // The type sheet has "Copiar série" before "Remover série"; choosing the type it has closes it.
        types(in: app).element(boundBy: 1).tap()
        let sheetCopy = app.buttons["setType.copy"]
        XCTAssertTrue(sheetCopy.waitForExistence(timeout: 10), "No Copiar série in the type sheet")
        XCTAssertLessThan(sheetCopy.frame.maxY, app.buttons["setType.remove"].frame.minY, "Copiar série is not before Remover série")
        attachScreenshot(named: "164-session-type-sheet-copy", of: app)
        app.buttons["setType.feeder"].tap()
        XCTAssertTrue(sheetCopy.waitForNonExistence(timeout: 10), "Type sheet not closed")

        // Up to 60 points the row comes back.
        let second = rows(in: app).element(boundBy: 1)
        let delete = app.buttons["session.set.swipe.delete"]
        drag(second, by: -45)
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "The row stayed open after 45 points")

        // Past 60: "Apagar", 84 points wide at the card's right edge (16 from the screen's).
        drag(second, by: -110)
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "No Apagar after 110 points")
        XCTAssertTrue(waitUntilSettled(delete), "The row did not settle")
        let screen = app.windows.firstMatch.frame
        let button = delete.frame
        recordMeasurement(
            "Medição: botão Apagar da série aberta",
            "x \(Int(button.minX))–\(Int(button.maxX)) (largura \(Int(button.width))), y \(Int(button.minY))–\(Int(button.maxY)), linha y \(Int(second.frame.minY))–\(Int(second.frame.maxY)), tela \(Int(screen.width))"
        )
        XCTAssertEqual(button.width, 84, accuracy: 1, "Apagar is \(button.width) wide")
        XCTAssertEqual(button.maxX, screen.maxX - 16, accuracy: 1, "Apagar ends at \(button.maxX)")
        XCTAssertEqual(delete.label, "Apagar série")
        attachScreenshot(named: "161-session-swipe-delete", of: app)

        // A touch elsewhere closes it and does nothing else: the set touched stays not done.
        let fourth = checks(in: app).element(boundBy: 3)
        fourth.tap()
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "A touch elsewhere did not close the row")
        XCTAssertFalse(fourth.isSelected, "The touch that closed the row checked a set")
        XCTAssertTrue(hasSets(14, in: app), "The touch that closed the row changed the sets")

        // To the right: "Copiar", at the card's left edge; its button copies.
        let copy = app.buttons["session.set.swipe.copy"]
        drag(second, by: 110)
        XCTAssertTrue(copy.waitForExistence(timeout: 10), "No Copiar after 110 points")
        XCTAssertTrue(waitUntilSettled(copy), "The row did not settle")
        XCTAssertEqual(copy.frame.width, 84, accuracy: 1, "Copiar is \(copy.frame.width) wide")
        XCTAssertEqual(copy.frame.minX, screen.minX + 16, accuracy: 1, "Copiar starts at \(copy.frame.minX)")
        XCTAssertEqual(copy.label, "Copiar série")
        attachScreenshot(named: "162-session-swipe-copy", of: app)
        copy.tap()
        XCTAssertTrue(waitForSets(15, in: app), "Copiar did not copy the set")
        XCTAssertTrue(waitForUndo("Série 2 copiada abaixo", in: app), "No Desfazer after Copiar")
        XCTAssertEqual(types(in: app).element(boundBy: 2).label, "Série 3, Preparatória", "The copy lost its type")
        XCTAssertFalse(copy.exists, "The row stayed open after Copiar")

        // Open again to the left, its button deletes.
        drag(rows(in: app).element(boundBy: 2), by: -110)
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "No Apagar after 110 points")
        delete.tap()
        XCTAssertTrue(waitForSets(14, in: app), "Apagar did not delete the set")
        XCTAssertTrue(waitForUndo("Série 3 apagada", in: app), "No Desfazer after Apagar")
        attachScreenshot(named: "163-session-set-deleted-undo", of: app)
    }

    /// The row counts from where the finger touched it, not from where the system recognized the drag, some 10
    /// points later, or more when the finger is quick or the app is busy: it opens with 61 points of finger and
    /// closes with 59, from the closed row and from each open one, both ways.
    @MainActor
    func testTheSwipeCountsFromWhereTheFingerTouched() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [pull])
        startWorkout(named: "Pull", in: app)
        XCTAssertTrue(waitForSets(6, in: app), "The session should have 6 sets")
        let row = rows(in: app).element(boundBy: 1)
        let delete = app.buttons["session.set.swipe.delete"]
        let copy = app.buttons["session.set.swipe.copy"]

        // From the closed row.
        drag(row, by: -59)
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "59 points opened the row")
        drag(row, by: -61)
        XCTAssertTrue(waitUntilSettled(delete), "61 points did not open Apagar")

        // From "Apagar" open, at 84: back to 61 it stays, back to 59 it closes, and across to 61 of the other
        // side it opens "Copiar".
        drag(row, by: 23)
        XCTAssertTrue(waitUntilSettled(delete), "Apagar closed at 61 points")
        drag(row, by: 25)
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "Apagar stayed open at 59 points")
        drag(row, by: -61)
        XCTAssertTrue(waitUntilSettled(delete), "61 points did not open Apagar")
        drag(row, by: 145)
        XCTAssertTrue(waitUntilSettled(copy), "61 points past the middle did not open Copiar")
        XCTAssertFalse(delete.exists, "Both sides are open")

        // The same from "Copiar" open.
        drag(row, by: -23)
        XCTAssertTrue(waitUntilSettled(copy), "Copiar closed at 61 points")
        drag(row, by: -25)
        XCTAssertTrue(copy.waitForNonExistence(timeout: 5), "Copiar stayed open at 59 points")
        drag(row, by: 59)
        XCTAssertTrue(copy.waitForNonExistence(timeout: 5), "59 points opened the row")
        drag(row, by: 61)
        XCTAssertTrue(waitUntilSettled(copy), "61 points did not open Copiar")
        drag(row, by: -145)
        XCTAssertTrue(waitUntilSettled(delete), "61 points past the middle did not open Apagar")
        drag(row, by: 84)
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "Apagar stayed open")

        // A quick finger is already far when the system recognizes the drag: every point counts.
        drag(row, by: -70, velocity: 2000)
        XCTAssertTrue(waitUntilSettled(delete), "A quick swipe of 70 points did not open Apagar")
        XCTAssertTrue(hasSets(6, in: app), "Opening and closing the row changed the sets")
    }

    @MainActor
    func testTheTypeSheetCopiesAndKeepsTheLastSet() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [pull], extraArguments: longToastArguments)
        startWorkout(named: "Pull", in: app)
        XCTAssertTrue(waitForSets(6, in: app), "The session should have 6 sets")

        // "Copiar série", before "Remover série", copies once even with a double tap.
        types(in: app).element(boundBy: 0).tap()
        let copy = app.buttons["setType.copy"]
        let remove = app.buttons["setType.remove"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10), "No Copiar série in the type sheet")
        XCTAssertTrue(remove.isEnabled, "Remover série unavailable with 3 sets")
        copy.doubleTap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: 10), "Type sheet not closed")
        XCTAssertTrue(waitForSets(7, in: app), "Copiar série did not copy")
        XCTAssertTrue(waitForUndo("Série 1 copiada abaixo", in: app), "No Desfazer after Copiar série")
        // The double tap returns once the app has handled both touches: a second copy would be there now.
        XCTAssertTrue(hasSets(7, in: app), "A double tap on Copiar série copied twice")

        // With one set left, "Remover série" is unavailable and says why.
        for count in [6, 5, 4] {
            swipePastHalf(rows(in: app).element(boundBy: 0), toTheLeft: true)
            XCTAssertTrue(waitForSets(count, in: app), "Set not deleted")
        }
        XCTAssertEqual(types(in: app).element(boundBy: 0).label, "Série 1, atual")
        types(in: app).element(boundBy: 0).tap()
        XCTAssertTrue(remove.waitForExistence(timeout: 10), "Type sheet not shown")
        XCTAssertFalse(remove.isEnabled, "The last set can be removed")
        XCTAssertEqual(element("setType.removeHint", in: app).label, "O exercício precisa ter pelo menos 1 série.")
        XCTAssertTrue(copy.isEnabled, "The last set cannot be copied")
        copy.tap()
        XCTAssertTrue(waitForSets(5, in: app), "Copiar série did not copy the last set")
    }

    @MainActor
    func testSwipeWithTheLargestText() throws {
        continueAfterFailure = false
        let app = launchOnTab(
            "Treinos",
            seed: [pull],
            extraArguments: longToastArguments + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        )
        startWorkout(named: "Pull", in: app)
        XCTAssertTrue(waitForSets(6, in: app), "The session should have 6 sets")

        // With the set in two lines, the button is as tall as the row and still 84 points wide.
        let first = rows(in: app).element(boundBy: 0)
        let delete = app.buttons["session.set.swipe.delete"]
        drag(first, by: -110)
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "No Apagar with the largest text")
        XCTAssertTrue(waitUntilSettled(delete), "The row did not settle")
        recordMeasurement(
            "Medição: botão Apagar com o maior texto",
            "x \(Int(delete.frame.minX))–\(Int(delete.frame.maxX)), y \(Int(delete.frame.minY))–\(Int(delete.frame.maxY)), linha y \(Int(first.frame.minY))–\(Int(first.frame.maxY))"
        )
        XCTAssertEqual(delete.frame.width, 84, accuracy: 1)
        XCTAssertEqual(delete.frame.height, first.frame.height, accuracy: 1, "Apagar is not as tall as the row")
        attachScreenshot(named: "165-session-swipe-accessibility", of: app)
        delete.tap()
        XCTAssertTrue(waitForSets(5, in: app), "Apagar did not delete the set")
        let undo = app.buttons["undo.button"]
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "No Desfazer with the largest text")
        XCTAssertGreaterThanOrEqual(undo.frame.height, 44, "Desfazer answers on \(undo.frame.height) points")
        // The notice whole, with the button below it.
        let text = app.descendants(matching: .any).matching(identifier: "undo").firstMatch.staticTexts["Série 1 apagada"]
        XCTAssertTrue(text.exists, "The notice does not say what was deleted")
        XCTAssertTrue(isWholeWithTheLargestText("Série 1 apagada", in: text.frame), "The notice is cut: \(text.frame)")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(text.frame) && app.windows.firstMatch.frame.contains(undo.frame), "The notice leaves the screen: \(text.frame), \(undo.frame)")
        attachScreenshot(named: "204-session-undo-accessibility", of: app)
        undo.tap()
        XCTAssertTrue(waitForSets(6, in: app), "Desfazer did not bring the set back")
    }
}
