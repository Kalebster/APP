import XCTest

/// A double tap on a button that leaves the screen when it is tapped, with something else that can be
/// tapped coming to its place: the second tap must do nothing. Each screen is checked in three ways: the
/// double tap acts once and opens nothing; a tap anywhere else right after it works at once; and a little
/// later the same place answers again. The place is protected for longer than usual here
/// (`-ui-tap-shield-seconds`), so on a slow machine the tap elsewhere is made while it still is; the usual
/// time is the one of the double taps of `MoveWorkoutUITests` and `SetSwipeUITests`.
final class DoubleTapUITests: IronFlowUITestCase, CountsByPeriod {
    private let longShield = ["-ui-tap-shield-seconds", "8"]
    /// The notices with "Desfazer" stay while the list is brought under them.
    private let lastingToasts = ["-ui-toast-seconds", "90"]
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    // MARK: - Helpers

    @MainActor
    private func all(_ identifier: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: identifier)
    }

    @MainActor
    private func middle(of element: XCUIElement) -> CGPoint {
        CGPoint(x: element.frame.midX, y: element.frame.midY)
    }

    @MainActor
    private func waitForCount(of query: XCUIElementQuery, toBe count: Int) -> Bool {
        waitUntilTrue({ query.count == count }, timeout: 10)
    }

    /// Whether `element` does not come: nothing says that it will not, so it is looked for during 2 s after
    /// the app has handled both taps.
    @MainActor
    private func staysAway(_ element: XCUIElement) -> Bool {
        !element.waitForExistence(timeout: 2)
    }

    /// Taps the place of the button that left until what is there now answers.
    @MainActor
    private func tapThePlace(
        _ place: CGPoint,
        in app: XCUIApplication,
        until done: () -> Bool,
        _ failure: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let target = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.x, dy: place.y))
        let deadline = Date().addingTimeInterval(40)
        repeat {
            target.tap()
            if waitUntilTrue(done, timeout: 5) {
                return
            }
        } while Date() < deadline
        XCTFail(failure, file: file, line: line)
    }

    /// Scrolls the screen, one drag at a time, until an element of `query` has its middle at the height of
    /// `place`, and checks that it is under it.
    @MainActor
    private func bring(_ query: XCUIElementQuery, under place: CGPoint, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let middleOfScreen = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for _ in 0..<6 {
            let frames = query.allElementsBoundByIndex.map(\.frame)
            guard let nearest = frames.min(by: { abs($0.midY - place.y) < abs($1.midY - place.y) }) else { break }
            let distance = place.y - nearest.midY
            if abs(distance) <= 10 {
                XCTAssertTrue(nearest.contains(place), "\(nearest) is not under \(place)", file: file, line: line)
                return
            }
            // The list starts to move only after the first 10 points of the drag.
            let drag = distance + (distance < 0 ? -10 : 10)
            middleOfScreen.press(
                forDuration: 0.05,
                thenDragTo: middleOfScreen.withOffset(CGVector(dx: 0, dy: drag)),
                withVelocity: .slow,
                thenHoldForDuration: 0.3
            )
        }
        XCTFail("Nothing brought under \(place)", file: file, line: line)
    }

    /// Whether the session's progress starts with `done` sets of `total`.
    @MainActor
    private func waitForProgress(_ done: Int, of total: Int, in app: XCUIApplication) -> Bool {
        let progress = element("session.progress", in: app)
        return waitUntilTrue({ progress.label.hasPrefix("\(done) de \(total) séries") }, timeout: 20)
    }

    /// Starts Push (14 sets, 5 of them in the first exercise, with rests of 5 minutes).
    @MainActor
    private func startPush() -> XCUIApplication {
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push", "rest:Push:300"], extraArguments: lastingToasts + longShield)
        startWorkout(named: "Push", in: app)
        XCTAssertTrue(waitForProgress(0, of: 14, in: app), "Progress: \(element("session.progress", in: app).label)")
        return app
    }

    /// Drags a set of the session sideways until it stays open with its button in view.
    @MainActor
    private func openSet(_ index: Int, by distance: CGFloat, showing button: XCUIElement, in app: XCUIApplication) {
        let row = all("session.set", in: app).element(boundBy: index)
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: distance, dy: 0)), withVelocity: 500, thenHoldForDuration: 0.1)
        XCTAssertTrue(button.waitForExistence(timeout: 10), "The set did not stay open")
        XCTAssertTrue(waitUntilSettled(button), "The set did not stop moving")
    }

    /// Opens "Corrigir treino" of the last session of the prototype's history, "Pernas".
    @MainActor
    private func openCorrection() -> XCUIApplication {
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + longShield)
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        let menu = app.buttons["history.detail.menu"]
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in October")
        tap(session, in: app, until: { menu.exists }, "The session did not open")
        let correct = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { correct.exists }, "The ⋯ did not open")
        let form = element("history.correct", in: app)
        tap(correct, in: app, until: { form.exists }, "Corrigir not opened")
        return app
    }

    // MARK: - Corrigir treino

    @MainActor
    func testTakingASetOutOfTheCorrectionOnce() throws {
        continueAfterFailure = false
        let app = openCorrection()
        let squat = all("history.correct.exercise", in: app).element(boundBy: 0)
        let sets = squat.buttons.matching(identifier: "history.correct.setType")
        XCTAssertTrue(waitForCount(of: sets, toBe: 4), "Sets of the squat: \(sets.count)")
        let minus = squat.buttons.matching(identifier: "history.correct.removeSet").element(boundBy: 1)
        XCTAssertTrue(waitUntilSettled(minus), "The form did not stop moving")
        let place = middle(of: minus)

        minus.doubleTap()
        XCTAssertTrue(waitForCount(of: sets, toBe: 3), "The double tap left \(sets.count) sets of 4")

        squat.buttons["history.correct.addSet"].tap()
        XCTAssertTrue(waitForCount(of: sets, toBe: 4), "Adicionar série did not answer right after the double tap: \(sets.count) sets")

        tapThePlace(place, in: app, until: { sets.count == 3 }, "The − in the same place does not answer: \(sets.count) sets")
    }

    @MainActor
    func testTakingAnExerciseOutOfTheCorrectionOnce() throws {
        continueAfterFailure = false
        let app = openCorrection()
        let exercises = all("history.correct.exercise", in: app)
        XCTAssertTrue(waitForCount(of: exercises, toBe: 5), "Exercises: \(exercises.count)")
        let trash = app.buttons.matching(identifier: "history.correct.removeExercise").element(boundBy: 0)
        XCTAssertTrue(waitUntilSettled(trash), "The form did not stop moving")
        let place = middle(of: trash)

        trash.doubleTap()
        XCTAssertTrue(waitForCount(of: exercises, toBe: 4), "The double tap left \(exercises.count) exercises of 5")

        let first = exercises.element(boundBy: 0)
        let sets = first.buttons.matching(identifier: "history.correct.setType")
        let count = sets.count
        first.buttons["history.correct.addSet"].tap()
        XCTAssertTrue(waitForCount(of: sets, toBe: count + 1), "Adicionar série did not answer right after the double tap: \(sets.count) sets")

        tapThePlace(place, in: app, until: { exercises.count == 3 }, "The bin in the same place does not answer: \(exercises.count) exercises")
    }

    // MARK: - Programação semanal

    private let workouts = [
        "workout:Push:Supino Reto (Barra)",
        "workout:Pull:Barra Fixa (Pegada Aberta)",
        "workout:Pernas:Agachamento Livre (Barra)",
    ]
    private let plan = ["plan:Pull:1", "plan:Push:3|5", "plan:Pernas:4"]

    /// Opens "Programação semanal" with the swaps of days given.
    @MainActor
    private func openPlan(moves: [String]) -> XCUIApplication {
        let app = launchOnTab("Treinos", seed: workouts + plan + moves, extraArguments: longToastArguments + longShield)
        let screen = element("plan.screen", in: app)
        let row = app.buttons["workouts.plan"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Programação semanal row not found")
        tap(row, in: app, until: { screen.exists }, "Plan screen not shown")
        return app
    }

    @MainActor
    func testUndoingASwapOfDaysKeepsTheOther() throws {
        continueAfterFailure = false
        let app = openPlan(moves: ["move:1:2", "move:3:6"])
        let notices = all("plan.move", in: app)
        XCTAssertTrue(waitForCount(of: notices, toBe: 2), "Notices: \(notices.count)")
        let undo = app.buttons.matching(identifier: "plan.move.undo").element(boundBy: 0)
        XCTAssertTrue(waitUntilSettled(undo), "The plan did not stop moving")
        let place = middle(of: undo)

        undo.doubleTap()
        XCTAssertTrue(waitForCount(of: notices, toBe: 1), "The double tap left \(notices.count) swaps of 2")
        XCTAssertTrue(notices.firstMatch.label.contains("Push vai de quarta para sábado."), "Swap left: \(notices.firstMatch.label)")
        let cancel = app.buttons["plan.sheet.cancel"]
        XCTAssertFalse(cancel.exists, "The double tap opened a day")

        element("plan.day.1", in: app).tap()
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "Monday did not open right after the double tap")
        tap(cancel, in: app, until: { !cancel.exists }, "Sheet not closed")

        tapThePlace(place, in: app, until: { notices.count == 0 }, "The other Desfazer, in the same place, does not answer")
    }

    @MainActor
    func testUndoingTheOnlySwapOfDaysOpensNoDay() throws {
        continueAfterFailure = false
        let app = openPlan(moves: ["move:1:2"])
        let notice = element("plan.move", in: app)
        let undo = app.buttons["plan.move.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "No Desfazer")
        XCTAssertTrue(waitUntilSettled(undo), "The plan did not stop moving")
        let place = middle(of: undo)

        undo.doubleTap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 10), "The swap was not undone")
        let cancel = app.buttons["plan.sheet.cancel"]
        XCTAssertTrue(staysAway(cancel), "The double tap opened a day")

        element("plan.day.4", in: app).tap()
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "Thursday did not open right after the double tap")
        tap(cancel, in: app, until: { !cancel.exists }, "Sheet not closed")

        tapThePlace(place, in: app, until: { cancel.exists }, "The day in the place of Desfazer does not answer")
    }

    // MARK: - The session in progress

    @MainActor
    func testUndoingASetOfTheSessionTouchesNothingUnderIt() throws {
        continueAfterFailure = false
        let app = startPush()
        let delete = app.buttons["session.set.swipe.delete"]
        openSet(2, by: -90, showing: delete, in: app)
        delete.tap()
        XCTAssertTrue(waitForProgress(0, of: 13, in: app), "Set not deleted")
        let undo = app.buttons["undo.button"]
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "No Desfazer")
        let place = middle(of: undo)
        bring(app.textFields.matching(identifier: "session.set.reps"), under: place, in: app)

        undo.doubleTap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(staysAway(keyboard), "The double tap went to the field under Desfazer")
        XCTAssertTrue(waitForProgress(0, of: 14, in: app), "Desfazer did not bring the set back")

        app.buttons.matching(identifier: "session.set.check").element(boundBy: 3).tap()
        XCTAssertTrue(waitForProgress(1, of: 14, in: app), "The ✓ of another set did not answer right after the double tap")

        tapThePlace(place, in: app, until: { keyboard.exists }, "The field in the place of Desfazer does not answer")
    }

    @MainActor
    func testSkippingTheRestMarksNoSetUnderIt() throws {
        continueAfterFailure = false
        let app = startPush()
        let checks = app.buttons.matching(identifier: "session.set.check")
        let first = checks.element(boundBy: 0)
        let skip = app.buttons["session.rest.skip"]
        tap(first, in: app, until: { skip.exists }, "No rest after checking a set")
        XCTAssertTrue(waitUntilSettled(skip), "The rest bar did not stop moving")
        let place = middle(of: skip)
        bring(checks, under: place, in: app)

        skip.doubleTap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 10), "The rest goes on")
        XCTAssertTrue(waitForProgress(1, of: 14, in: app), "The double tap marked the set under Pular: \(element("session.progress", in: app).label)")

        checks.element(boundBy: 0).tap()
        XCTAssertTrue(waitForProgress(0, of: 14, in: app), "The ✓ of another set did not answer right after the double tap")

        let progress = element("session.progress", in: app)
        tapThePlace(place, in: app, until: { progress.label.hasPrefix("1 de ") }, "The ✓ in the place of Pular does not answer")
    }

    @MainActor
    func testDeletingASwipedSetMarksNotTheNext() throws {
        continueAfterFailure = false
        let app = startPush()
        let delete = app.buttons["session.set.swipe.delete"]
        openSet(1, by: -90, showing: delete, in: app)
        let place = middle(of: delete)

        delete.doubleTap()
        XCTAssertTrue(waitForProgress(0, of: 13, in: app), "The double tap did more than delete the set: \(element("session.progress", in: app).label)")

        app.buttons.matching(identifier: "session.set.check").element(boundBy: 3).tap()
        XCTAssertTrue(waitForProgress(1, of: 13, in: app), "The ✓ of another set did not answer right after the double tap")

        let progress = element("session.progress", in: app)
        tapThePlace(place, in: app, until: { progress.label.hasPrefix("2 de ") }, "The ✓ in the place of Apagar does not answer")
    }

    @MainActor
    func testCopyingASwipedSetOpensNotItsType() throws {
        continueAfterFailure = false
        let app = startPush()
        let copy = app.buttons["session.set.swipe.copy"]
        openSet(1, by: 90, showing: copy, in: app)
        // Over the number of the set, at the left of the button.
        let offset = CGVector(dx: 0.25, dy: 0.5)
        let place = CGPoint(x: copy.frame.minX + copy.frame.width * offset.dx, y: copy.frame.midY)

        copy.coordinate(withNormalizedOffset: offset).doubleTap()
        let type = app.buttons["setType.working"]
        XCTAssertTrue(staysAway(type), "The double tap opened the type of the set")
        XCTAssertTrue(waitForProgress(0, of: 15, in: app), "Progress after the copy: \(element("session.progress", in: app).label)")

        app.buttons.matching(identifier: "session.set.check").element(boundBy: 4).tap()
        XCTAssertTrue(waitForProgress(1, of: 15, in: app), "The ✓ of another set did not answer right after the double tap")

        tapThePlace(place, in: app, until: { type.exists }, "The number in the place of Copiar does not answer")
    }

    // MARK: - Histórico

    @MainActor
    func testTakingTheFilterOffOpensNothing() throws {
        continueAfterFailure = false
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + longShield)
        let filter = app.buttons["history.filter"]
        let options = app.buttons.matching(identifier: "history.filter.option")
        XCTAssertTrue(filter.waitForExistence(timeout: 10), "No filter")
        tap(filter, in: app, until: { options.firstMatch.exists }, "Filter not opened")
        let name = options.element(boundBy: 0)
        tap(name, in: app, until: { name.isSelected }, "Name not chosen")
        let clear = app.buttons["history.filter.clear"]
        tap(app.buttons["history.filter.apply"], in: app, until: { clear.exists }, "Filter not on")
        XCTAssertTrue(waitUntilSettled(clear), "The Histórico did not stop moving")
        let place = middle(of: clear)

        clear.doubleTap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10), "Filter not taken off")
        let customize = app.buttons["history.customize.done"]
        XCTAssertTrue(staysAway(customize), "The double tap opened Personalizar")

        app.buttons["history.period.7"].tap()
        XCTAssertTrue(waitForLabel(of: element("history.subtitle", in: app), toBe: "Últimos 7 dias"), "The period did not answer right after the double tap")

        tapThePlace(place, in: app, until: { customize.exists }, "Personalizar, in the place of the ✕, does not answer")
    }

    @MainActor
    func testShowingOlderMonthsOpensNone() throws {
        continueAfterFailure = false
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + longShield)
        let months = app.buttons.matching(identifier: "history.month")
        XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "No months")
        let more = app.buttons["history.moreMonths"]
        swipeUpUntilExists(more, in: app)
        scrollToBottom(in: app)
        XCTAssertTrue(waitUntilSettled(more), "The Histórico did not stop moving")
        let place = middle(of: more)

        more.doubleTap()
        XCTAssertTrue(waitForCount(of: months, toBe: 7), "Months: \(months.count)")
        let states = months.allElementsBoundByIndex.map { month in month.value as? String }
        XCTAssertEqual(Array(states.suffix(3)), ["Fechado", "Fechado", "Fechado"], "The double tap opened a month")

        // Maio opens below the place, which keeps what it has.
        let may = months.element(boundBy: 5)
        may.tap()
        XCTAssertTrue(waitUntilTrue({ may.value as? String == "Aberto" }, timeout: 10), "Maio did not open right after the double tap")

        let june = months.element(boundBy: 4)
        tapThePlace(place, in: app, until: { june.value as? String == "Aberto" }, "Junho, in the place of the button, does not answer")
    }

    // MARK: - Exercícios

    @MainActor
    func testShowingMoreOfTheHistoryOpensNoSession() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios", seed: ["prototype-history"], extraArguments: prototypeNowArguments + longShield)
        search("supino reto barra", in: app)
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "exercises.card", "Supino Reto, "))
            .firstMatch
        let screen = element("exercise.screen", in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No card for Supino Reto")
        tap(card, in: app, until: { screen.exists }, "Exercise not opened")
        chooseCombination(equipment: "barbell", in: app)
        let more = app.buttons["exercise.history.more"]
        swipeUpUntilExists(more, in: app)
        scrollToBottom(in: app)
        XCTAssertTrue(waitUntilSettled(more), "The exercise did not stop moving")
        let place = middle(of: more)
        let sessions = app.buttons.matching(identifier: "exercise.history.session")
        let last = sessions.element(boundBy: sessions.count - 1).label

        more.doubleTap()
        let detail = element("history.detail", in: app)
        XCTAssertTrue(staysAway(detail), "The double tap opened a session")

        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@", "exercise.history.session", last)).firstMatch.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "The session above did not open right after the double tap")
        let back = app.navigationBars.buttons.element(boundBy: 0)
        tap(back, in: app, until: { !detail.exists }, "Did not go back to the exercise")

        tapThePlace(place, in: app, until: { detail.exists }, "The session in the place of Mostrar mais does not answer")
    }

    @MainActor
    func testClearingTheFiltersOpensNoExercise() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios", extraArguments: longShield)
        search("supino", in: app)
        chooseMuscle("chest", prefix: "exercises", in: app)
        let clear = app.buttons["exercises.clearFilters"]
        XCTAssertTrue(clear.waitForExistence(timeout: 10), "No Limpar filtros")
        XCTAssertTrue(waitUntilSettled(clear), "The list did not stop moving")
        let place = middle(of: clear)

        clear.doubleTap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10), "Filters not cleared")
        let screen = element("exercise.screen", in: app)
        XCTAssertTrue(staysAway(screen), "The double tap opened an exercise")

        // A card at another height.
        let cards = all("exercises.card", in: app).allElementsBoundByIndex
        let other = cards.first { card in
            card.isHittable && !(card.frame.minY - 1...card.frame.maxY + 1).contains(place.y)
        }
        try XCTUnwrap(other, "No other card").tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 10), "Another exercise did not open right after the double tap")
        let back = app.buttons["exercise.back"]
        tap(back, in: app, until: { !screen.exists }, "Did not go back to the list")

        tapThePlace(place, in: app, until: { screen.exists }, "The exercise in the place of Limpar filtros does not answer")
    }

    @MainActor
    func testRestoringAnExerciseOpensNothing() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios", seed: ["\(ownExercise):archived"], extraArguments: longToastArguments + longShield)
        let mine = app.buttons["exercises.filter.mine"]
        XCTAssertTrue(mine.waitForExistence(timeout: 10), "No Meus")
        let archived = element("exercises.archived.title", in: app)
        tap(mine, in: app, until: { archived.exists }, "Meus not chosen")
        let card = all("exercises.card", in: app).firstMatch
        let restore = app.buttons["exercise.restore"]
        tap(card, in: app, until: { restore.exists }, "Exercise not opened")
        XCTAssertTrue(waitUntilSettled(restore), "The exercise did not stop moving")
        let place = middle(of: restore)

        restore.doubleTap()
        XCTAssertTrue(restore.waitForNonExistence(timeout: 10), "Not restored")
        let title = element("exercise.title", in: app)
        XCTAssertTrue(title.isHittable, "The double tap opened something over the exercise")
        XCTAssertFalse(app.buttons["machineTypes.done"].exists, "The double tap opened the kinds of machine")

        // What answers in the place, if anything.
        let answers = app.buttons.allElementsBoundByIndex.filter { $0.frame.contains(place) }
        XCTAssertFalse(answers.isEmpty, "Nothing that can be tapped comes to the place of Restaurar")
    }

    /// Types `text` in the search of the Exercícios tab and lets the keyboard go.
    @MainActor
    private func search(_ text: String, in app: XCUIApplication) {
        let field = app.textFields["exercises.search"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Search field not found")
        field.tapAndWaitForKeyboardFocus()
        field.typeText(text)
        XCTAssertTrue(field.waitForValue(text, timeout: 15), "The search field holds \(String(describing: field.value))")
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
    }
}
