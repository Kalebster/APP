import XCTest

/// The Histórico, part 2: a session's ⋯ with "Corrigir treino" (the fields, a set's type, adding and taking
/// out sets, the fields in red, discarding) and "Apagar treino"; "Filtrar treinos" and its strip; the
/// calendar's "Ano", a day trained that opens its session or the choice between two; "Mostrar meses
/// anteriores"; "Desde o começo"; and the largest text. On an in-memory store with the prototype's history
/// (`prototype-history-list`), at the prototype's today (16 October 2026), with the notices kept 15 s so
/// they can be read. Also runs on the other sizes of iPhone (jobs of the screen sizes).
final class HistoryEditUITests: IronFlowUITestCase {
    /// The prototype's exercise of the user's own, in its last 6 "Pull".
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    /// Opens the Histórico on the prototype's history, at the prototype's today or at `now`.
    @MainActor
    private func launchOnHistory(seed: [String] = [], now: String = "2026-10-16T00:00", extraArguments: [String] = []) -> XCUIApplication {
        let app = launchOnTab(
            "Histórico",
            seed: [ownExercise, "prototype-history-list"] + seed,
            extraArguments: ["-ui-now", now] + longToastArguments + extraArguments
        )
        XCTAssertTrue(element("history.metric.workouts", in: app).waitForExistence(timeout: 10), "Summary not shown")
        return app
    }

    /// Opens the first session of October, "Pernas" of the 15th.
    @MainActor
    private func openPernas(in app: XCUIApplication) {
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in October")
        XCTAssertTrue(session.label.hasPrefix("Pernas, quinta-feira, 15 de outubro"), "First row: \(session.label)")
        session.tap()
        XCTAssertTrue(app.navigationBars["Pernas"].waitForExistence(timeout: 10), "Pernas not opened")
    }

    /// Chooses an action of the detail's ⋯.
    @MainActor
    private func chooseInMenu(_ identifier: String, in app: XCUIApplication) {
        let menu = app.buttons["history.detail.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ on the detail")
        let item = app.buttons[identifier]
        tap(menu, in: app, until: { item.exists }, "The ⋯ did not open")
        item.tap()
    }

    /// Opens "Corrigir treino" from the ⋯.
    @MainActor
    private func startCorrection(in app: XCUIApplication) {
        chooseInMenu("history.detail.correct", in: app)
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
        XCTAssertTrue(app.navigationBars["Corrigir treino"].exists, "Corrigir without its title")
    }

    /// Types `text` in the field in place of what it had, and waits for it: a value out of the limits is read with
    /// ", inválido" after it.
    @MainActor
    private func replace(_ field: XCUIElement, with text: String) {
        field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + text)
        XCTAssertTrue(
            waitUntilTrue({ [text, "\(text), inválido"].contains(field.value as? String) }, timeout: 15),
            "The field holds \(String(describing: field.value)), not \(text)"
        )
    }

    /// The labels of the sets of an exercise of the detail.
    @MainActor
    private func detailSets(ofExercise index: Int, in app: XCUIApplication) -> [String] {
        let exercise = element("history.detail", in: app).descendants(matching: .any).matching(identifier: "history.detail.exercise").element(boundBy: index)
        return exercise.descendants(matching: .any).matching(identifier: "history.detail.set").allElementsBoundByIndex.map(\.label)
    }

    // MARK: - Corrigir

    @MainActor
    func testCorrectChangesTheSetsAndTheTotals() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        let row = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No session in October")
        let rowBefore = row.label
        openPernas(in: app)
        XCTAssertEqual(element("history.detail.volume", in: app).label, "Volume: 8.100 kg de volume")

        startCorrection(in: app)
        XCTAssertEqual(element("history.correct.subtitle", in: app).label, "Pernas · as mudanças refazem os totais do Histórico.")
        let save = app.buttons["history.correct.save"]
        XCTAssertTrue(save.isEnabled, "Salvar off with nothing wrong")
        // No way back but Cancelar and Salvar.
        XCTAssertFalse(app.navigationBars.buttons["Histórico"].exists, "The back button is still there")
        let cancel = app.buttons["history.correct.cancel"]
        XCTAssertTrue(cancel.exists, "No Cancelar")
        // "Cancelar" in one line, as wide as the word: not broken in two ("Canc", "elar").
        XCTAssertGreaterThanOrEqual(cancel.frame.width, 50, "Cancelar broken in two lines: \(cancel.frame)")
        let exercises = app.descendants(matching: .any).matching(identifier: "history.correct.exercise")
        XCTAssertEqual(exercises.count, 5)
        let types = app.buttons.matching(identifier: "history.correct.setType")
        let weights = app.textFields.matching(identifier: "history.correct.weight")
        let reps = app.textFields.matching(identifier: "history.correct.reps")
        XCTAssertEqual(types.element(boundBy: 0).label, "Série 1, Aquecimento")
        XCTAssertEqual(weights.element(boundBy: 1).value as? String, "100")
        XCTAssertEqual(reps.element(boundBy: 1).value as? String, "8")
        attachScreenshot(named: "177-history-correct", of: app)

        // The load and the repetitions of the squat's second set.
        replace(weights.element(boundBy: 1), with: "105")
        replace(reps.element(boundBy: 1), with: "9")
        app.buttons["OK"].tap()

        // Its type: the sheet of the 4 types, and "Tirar esta série".
        types.element(boundBy: 1).tap()
        let failure = app.buttons["history.correct.type.failure"]
        XCTAssertTrue(failure.waitForExistence(timeout: 10), "Type sheet not opened")
        XCTAssertTrue(app.staticTexts["Série 2"].exists, "The sheet does not name the set")
        for type in ["warmup", "feeder", "working"] {
            XCTAssertTrue(app.buttons["history.correct.type.\(type)"].exists, "No type \(type)")
        }
        XCTAssertTrue(app.buttons["history.correct.type.remove"].exists, "No Tirar esta série")
        attachScreenshot(named: "178-history-correct-type", of: app)
        failure.tap()
        XCTAssertTrue(failure.waitForNonExistence(timeout: 10), "Type sheet not closed")
        XCTAssertTrue(waitForLabel(of: types.element(boundBy: 1), toBe: "Série 2, Falha"), "Type: \(types.element(boundBy: 1).label)")

        // The last set out; then one more, a copy of the new last one.
        let squatTypes = exercises.element(boundBy: 0).buttons.matching(identifier: "history.correct.setType")
        app.buttons.matching(identifier: "history.correct.removeSet").element(boundBy: 3).tap()
        XCTAssertTrue(waitForCount(of: squatTypes, toBe: 3), "Set 4 not taken out: \(squatTypes.count)")
        app.buttons.matching(identifier: "history.correct.addSet").element(boundBy: 0).tap()
        XCTAssertTrue(waitForCount(of: squatTypes, toBe: 4), "No set added: \(squatTypes.count)")
        XCTAssertEqual(squatTypes.element(boundBy: 3).label, "Série 4, Válida")
        XCTAssertEqual(weights.element(boundBy: 3).value as? String, "100")
        XCTAssertEqual(reps.element(boundBy: 3).value as? String, "7")

        save.tap()
        XCTAssertTrue(waitForToast("Treino corrigido", in: app), "No notice after saving")
        XCTAssertTrue(element("history.detail", in: app).waitForExistence(timeout: 10), "Detail not shown after saving")
        XCTAssertTrue(app.navigationBars["Pernas"].exists, "The detail lost its name")
        XCTAssertEqual(detailSets(ofExercise: 0, in: app), [
            "Série 1, Aquecimento: 40 kg × 10",
            "Série 2, Falha: 105 kg × 9",
            "Série 3, Válida: 100 kg × 7",
            "Série 4, Válida: 100 kg × 7",
        ])
        // The totals are those of the sets now, no longer the recorded ones.
        XCTAssertNotEqual(element("history.detail.volume", in: app).label, "Volume: 8.100 kg de volume")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10), "List not shown after going back")
        XCTAssertTrue(row.label.hasPrefix("Pernas, quinta-feira, 15 de outubro, 55 min · "), "Row: \(row.label)")
        XCTAssertNotEqual(row.label, rowBefore, "The row kept the old totals")
    }

    @MainActor
    func testInvalidFieldsTurnRedAndCancelAsksToDiscard() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        openPernas(in: app)

        // Without a change, Cancelar just leaves.
        startCorrection(in: app)
        app.buttons["history.correct.cancel"].tap()
        XCTAssertTrue(app.buttons["history.detail.menu"].waitForExistence(timeout: 10), "Cancelar without changes did not leave")
        XCTAssertFalse(app.staticTexts["Descartar as correções?"].exists, "Asked to discard nothing")

        startCorrection(in: app)
        let save = app.buttons["history.correct.save"]
        let problem = element("history.correct.problem", in: app)
        let reps = app.textFields.matching(identifier: "history.correct.reps").element(boundBy: 1)
        replace(reps, with: "0")
        XCTAssertTrue(
            waitForLabel(of: problem, toBe: "Confira os campos em vermelho: repetições de 1 a 100 e kg até 1.000, com até 2 casas decimais."),
            "Notice: \(problem.label)"
        )
        XCTAssertEqual(reps.value as? String, "0, inválido")
        XCTAssertFalse(save.isEnabled, "Salvar on with a field in red")
        let weight = app.textFields.matching(identifier: "history.correct.weight").element(boundBy: 1)
        replace(weight, with: "1001")
        XCTAssertTrue(weight.waitForValue("1001, inválido"), "Weight: \(String(describing: weight.value))")
        app.buttons["OK"].tap()
        attachScreenshot(named: "179-history-correct-invalid", of: app)

        replace(reps, with: "8")
        replace(weight, with: "100")
        XCTAssertTrue(problem.waitForNonExistence(timeout: 10), "The notice stayed: \(problem.label)")
        XCTAssertTrue(save.isEnabled, "Salvar off with everything right")

        // The duration: 1 to 600 minutes, its field in red too.
        let duration = app.textFields["history.correct.duration"]
        XCTAssertEqual(duration.value as? String, "55")
        replace(duration, with: "0")
        XCTAssertTrue(waitForLabel(of: problem, toBe: "A duração vai de 1 a 600 minutos."), "Notice: \(problem.label)")
        XCTAssertEqual(duration.value as? String, "0, inválido")
        XCTAssertFalse(save.isEnabled, "Salvar on with the duration in red")
        replace(duration, with: "601")
        XCTAssertTrue(waitForLabel(of: problem, toBe: "A duração vai de 1 a 600 minutos."), "Notice: \(problem.label)")
        replace(duration, with: "50")
        XCTAssertTrue(problem.waitForNonExistence(timeout: 10), "The notice stayed: \(problem.label)")
        app.buttons["OK"].tap()

        // With changes, Cancelar asks; keeping on goes back to the fields as they were typed.
        app.buttons["history.correct.cancel"].tap()
        let discard = confirmationButton("Descartar", title: "Descartar as correções?", in: app)
        let keepOn = app.sheets.buttons["Cancelar"]
        if keepOn.exists {
            keepOn.tap()
        } else {
            // Without a Cancelar of its own, the question closes with a touch outside it.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        }
        XCTAssertTrue(discard.waitForNonExistence(timeout: 10), "Question not closed")
        XCTAssertEqual(duration.value as? String, "50")
        app.buttons["history.correct.cancel"].tap()
        confirm("Descartar", title: "Descartar as correções?", in: app)
        XCTAssertTrue(app.buttons["history.detail.menu"].waitForExistence(timeout: 10), "Not back to the detail")
        XCTAssertEqual(element("history.detail.duration", in: app).label, "Duração: 55 minutos de treino")
        XCTAssertEqual(element("history.detail.volume", in: app).label, "Volume: 8.100 kg de volume")
    }

    /// The fields answer on 44 points, 3 above and below those of the sets, 5 around the duration, and VoiceOver still
    /// reads each one once.
    @MainActor
    func testTheFieldsOfTheCorrectionAnswerOn44Points() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        openPernas(in: app)
        startCorrection(in: app)
        XCTAssertTrue(app.textFields["history.correct.weight"].firstMatch.waitForExistence(timeout: 10), "Sets not shown")
        assertOneElementPerField(["history.correct.duration", "history.correct.weight", "history.correct.reps"], in: app)
        assertAnswers(on: 44, app.textFields["history.correct.duration"], in: app)
        assertAnswers(on: 44, app.textFields.matching(identifier: "history.correct.weight").element(boundBy: 1), in: app)
        assertAnswers(on: 44, app.textFields.matching(identifier: "history.correct.reps").element(boundBy: 1), in: app)
    }

    // MARK: - Apagar

    @MainActor
    func testDeleteTakesTheSessionOutOfTheHistory() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        let months = app.buttons.matching(identifier: "history.month")
        XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "No months")
        XCTAssertEqual(months.element(boundBy: 0).label, "Outubro, 7 treinos · 6 h 26 · 48,7 t")
        XCTAssertEqual(element("history.metric.workouts", in: app).label, "Treinos: 12 treinos")
        let allTime = element("history.allTime", in: app)
        XCTAssertTrue(allTime.waitForExistence(timeout: 10), "No Desde o começo")
        let allTimeCount = try XCTUnwrap(Int(try XCTUnwrap(allTime.label.firstMatch(of: #/, (\d+) treinos, /#)).1), "Desde o começo: \(allTime.label)")
        openPernas(in: app)

        // Cancelar keeps it.
        chooseInMenu("history.detail.delete", in: app)
        XCTAssertTrue(element(labelStartingWith: "Apagar este treino?", in: app).waitForExistence(timeout: 10), "No question before deleting")
        XCTAssertTrue(
            app.staticTexts["Ele sai do histórico, dos totais e da meta da semana. Não dá para desfazer."].exists,
            "The question does not say what deleting does"
        )
        attachScreenshot(named: "180-history-delete", of: app)
        app.alerts.buttons["Cancelar"].tap()
        XCTAssertTrue(element(labelStartingWith: "Apagar este treino?", in: app).waitForNonExistence(timeout: 10), "Question not closed")
        XCTAssertTrue(app.navigationBars["Pernas"].exists, "Cancelar left the detail")

        chooseInMenu("history.detail.delete", in: app)
        let delete = app.alerts.buttons["Apagar"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "No Apagar in the question")
        delete.tap()
        XCTAssertTrue(waitForToast("Treino apagado", in: app), "No notice after deleting")
        XCTAssertTrue(waitForLabel(of: months.element(boundBy: 0), toBe: "Outubro, 6 treinos · 5 h 31 · 40,6 t"), "October: \(months.element(boundBy: 0).label)")
        XCTAssertEqual(element("history.metric.workouts", in: app).label, "Treinos: 11 treinos")
        let first = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(first.label.hasPrefix("Pull, segunda-feira, 12 de outubro"), "First row: \(first.label)")

        // Nor in the calendar.
        app.buttons["history.calendar"].tap()
        let summary = element("history.calendar.summary", in: app)
        XCTAssertTrue(waitForLabel(of: summary, toBe: "6 treinos em outubro"), "Calendar: \(summary.label)")
        app.buttons["history.calendar.close"].tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 10), "Calendar not closed")

        // "Desde o começo" is read again after the deletion, and kept as it is when the tab opens again.
        XCTAssertTrue(waitForLabel(of: allTime, containing: ", \(allTimeCount - 1) treinos, "), "Desde o começo: \(allTime.label)")
        let allTimeAfter = allTime.label
        openTab("Início", in: app)
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 10), "Início not shown")
        openTab("Histórico", in: app)
        XCTAssertTrue(allTime.waitForExistence(timeout: 10), "No Desde o começo when the tab opens again")
        XCTAssertEqual(allTime.label, allTimeAfter)
    }

    // MARK: - Filter

    @MainActor
    func testFilterByWorkout() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        let filter = app.buttons["history.filter"]
        XCTAssertEqual(filter.label, "Filtrar treinos")

        filter.tap()
        let options = app.buttons.matching(identifier: "history.filter.option")
        XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 10), "Filter not opened")
        expectFilterOpenedAtItsHeight(options.firstMatch)
        let labels = options.allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(labels.map { label in String(label.prefix { $0 != "," }) }, ["Pernas", "Pull", "Push"])
        let apply = app.buttons["history.filter.apply"]
        XCTAssertEqual(apply.label, "Mostrar todos")
        XCTAssertTrue(app.buttons["history.filter.cancel"].exists, "No Cancelar without a filter")
        // "Push, 23 treinos": how many the button shows.
        let push = options.element(boundBy: 2)
        let pushCount = push.label.replacingOccurrences(of: "Push, ", with: "")
        push.tap()
        XCTAssertTrue(push.isSelected, "Push not marked")
        XCTAssertTrue(waitForLabel(of: apply, toBe: "Mostrar \(pushCount)"), "Button: \(apply.label)")
        attachScreenshot(named: "181-history-filter", of: app)
        apply.tap()

        // The strip, the button lit, and only Push in the summary, the list and the calendar.
        let strip = element("history.filter.strip", in: app)
        XCTAssertTrue(waitForLabel(of: strip, toBe: "Só Push"), "No strip")
        XCTAssertEqual(filter.value as? String, "Filtro ligado")
        XCTAssertEqual(element("history.metric.workouts", in: app).label, "Treinos: 4 treinos")
        let sessions = app.buttons.matching(identifier: "history.session")
        XCTAssertGreaterThan(sessions.count, 0)
        XCTAssertTrue(sessions.allElementsBoundByIndex.allSatisfy { $0.label.hasPrefix("Push, ") }, "A row of another workout")
        attachScreenshot(named: "182-history-filtered", of: app)
        app.buttons["history.calendar"].tap()
        let calendarSummary = element("history.calendar.summary", in: app)
        XCTAssertTrue(calendarSummary.waitForExistence(timeout: 10), "Calendar not opened")
        let trained = app.descendants(matching: .any).matching(identifier: "history.calendar.trained")
        XCTAssertEqual(calendarSummary.label, trained.count == 1 ? "1 treino em outubro" : "\(trained.count) treinos em outubro")
        XCTAssertLessThan(trained.count, 7, "The calendar is not filtered")
        app.buttons["history.calendar.close"].tap()
        XCTAssertTrue(calendarSummary.waitForNonExistence(timeout: 10), "Calendar not closed")

        // With the filter on, the sheet takes it off.
        filter.tap()
        let remove = app.buttons["history.filter.remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10), "No Tirar o filtro")
        XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 10), "No names")
        expectFilterOpenedAtItsHeight(options.firstMatch)
        XCTAssertTrue(options.element(boundBy: 2).isSelected, "Push not marked when the sheet opens again")
        remove.tap()
        XCTAssertTrue(strip.waitForNonExistence(timeout: 10), "Filter not taken off")
        XCTAssertEqual(element("history.metric.workouts", in: app).label, "Treinos: 12 treinos")

        // And the ✕ of the strip.
        filter.tap()
        XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 10), "Filter not opened")
        expectFilterOpenedAtItsHeight(options.firstMatch)
        options.element(boundBy: 0).tap()
        options.element(boundBy: 1).tap()
        apply.tap()
        XCTAssertTrue(waitForLabel(of: strip, toBe: "Só Pernas, Pull"), "Strip: \(strip.label)")
        app.buttons["history.filter.clear"].tap()
        XCTAssertTrue(strip.waitForNonExistence(timeout: 10), "✕ did not take the filter off")
        XCTAssertEqual(filter.value as? String ?? "", "")
    }

    // MARK: - Calendar

    @MainActor
    func testCalendarYearAndTheDaysTrained() throws {
        continueAfterFailure = false
        let app = launchOnHistory()

        // A day trained opens its session.
        app.buttons["history.calendar"].tap()
        let fifteenth = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "history.calendar.trained", "quinta-feira, 15 de outubro")).firstMatch
        XCTAssertTrue(fifteenth.waitForExistence(timeout: 10), "15 October not trained")
        fifteenth.tap()
        XCTAssertTrue(app.navigationBars["Pernas"].waitForExistence(timeout: 10), "The day did not open its session")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element("history.subtitle", in: app).waitForExistence(timeout: 10), "Not back to the Histórico")

        // Ano: the twelve months, the months to come unavailable, no year before the first session.
        app.buttons["history.calendar"].tap()
        let yearMode = app.buttons["history.calendar.yearMode"]
        XCTAssertTrue(yearMode.waitForExistence(timeout: 10), "Calendar not opened")
        XCTAssertTrue(app.buttons["history.calendar.monthMode"].isSelected, "Mês not chosen at first")
        yearMode.tap()
        let year = element("history.calendar.year", in: app)
        XCTAssertTrue(year.waitForExistence(timeout: 10), "Year not shown")
        XCTAssertEqual(year.label, "2026")
        XCTAssertTrue(yearMode.isSelected, "Ano not marked")
        let summary = element("history.calendar.summary", in: app)
        XCTAssertTrue(summary.label.hasSuffix(" treinos em 2026"), "Summary: \(summary.label)")
        XCTAssertFalse(app.buttons["history.calendar.previousYear"].exists, "‹ before the year of the first session")
        XCTAssertFalse(app.buttons["history.calendar.nextYear"].exists, "› after the current year")
        let months = app.buttons.matching(identifier: "history.calendar.yearMonth")
        XCTAssertEqual(months.count, 12)
        XCTAssertEqual(months.element(boundBy: 8).label, "setembro de 2026, 12 treinos")
        XCTAssertEqual(months.element(boundBy: 0).label, "janeiro de 2026, 0 treinos")
        XCTAssertTrue(months.element(boundBy: 9).isEnabled, "October unavailable")
        XCTAssertFalse(months.element(boundBy: 10).isEnabled, "November available")
        XCTAssertFalse(months.element(boundBy: 11).isEnabled, "December available")
        attachScreenshot(named: "183-history-year", of: app)

        // A month opens it in Mês.
        months.element(boundBy: 8).tap()
        let month = element("history.calendar.month", in: app)
        XCTAssertTrue(waitForLabel(of: month, toBe: "Setembro 2026"), "Month: \(month.label)")
        XCTAssertTrue(waitForLabel(of: summary, toBe: "12 treinos em setembro"), "Summary: \(summary.label)")
        XCTAssertTrue(app.buttons["history.calendar.monthMode"].isSelected, "Mês not marked")
        app.buttons["history.calendar.close"].tap()
        XCTAssertTrue(month.waitForNonExistence(timeout: 10), "Calendar not closed")
    }

    @MainActor
    func testTwoSessionsOnADayOpenAChoice() throws {
        continueAfterFailure = false
        // Two sessions of Push this morning, besides the prototype's history.
        let app = launchOnHistory(
            seed: ["workout:Push:Supino Reto (Barra)", "finished-today:Push", "finished-today:Push"],
            now: "2026-10-16T10:00"
        )
        app.buttons["history.calendar"].tap()
        let today = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "history.calendar.trained", "sexta-feira, 16 de outubro")).firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 10), "Today not trained")
        XCTAssertEqual(today.label, "sexta-feira, 16 de outubro, com treino, hoje")
        today.tap()

        let rows = app.buttons.matching(identifier: "history.day.session")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "No choice between the sessions of the day")
        XCTAssertTrue(app.staticTexts["16 de outubro"].exists, "The choice does not name the day")
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allElementsBoundByIndex.allSatisfy { $0.label.hasPrefix("Push") }, "Rows: \(rows.allElementsBoundByIndex.map(\.label))")
        attachScreenshot(named: "184-history-day-choice", of: app)

        // Fechar keeps the Histórico; a row opens its session.
        app.buttons["history.day.close"].tap()
        XCTAssertTrue(rows.firstMatch.waitForNonExistence(timeout: 10), "Choice not closed")
        XCTAssertFalse(app.navigationBars["Push"].exists, "Fechar opened a session")
        app.buttons["history.calendar"].tap()
        XCTAssertTrue(today.waitForExistence(timeout: 10), "Calendar not opened again")
        today.tap()
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 10), "No choice")
        rows.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars["Push"].waitForExistence(timeout: 10), "The row did not open its session")
        XCTAssertTrue(element("history.detail", in: app).exists, "No detail")
    }

    // MARK: - Older months and since the start

    @MainActor
    func testOlderMonthsAndSinceTheStart() throws {
        continueAfterFailure = false
        let app = launchOnHistory()
        let months = app.buttons.matching(identifier: "history.month")
        XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "No months")
        XCTAssertEqual(months.count, 4)

        let allTime = element("history.allTime", in: app)
        XCTAssertTrue(allTime.waitForExistence(timeout: 10), "No Desde o começo")
        let since = allTime.label
        XCTAssertTrue(since.hasSuffix(" h de treino, desde 24 de abril de 2026"), "Desde o começo: \(since)")
        XCTAssertTrue(since.contains(" t levantadas, "), "Desde o começo: \(since)")
        let more = app.buttons["history.moreMonths"]
        XCTAssertTrue(more.exists, "No Mostrar meses anteriores")
        swipeUpUntilHittable(more, in: app)
        scrollToBottom(in: app)
        attachScreenshot(named: "185-history-all-time", of: app)

        // June, May and April: the months left, and the button leaves with them.
        more.tap()
        XCTAssertTrue(waitForLabel(of: months.element(boundBy: 6), containing: "Abril, "), "April not listed: \(months.count)")
        XCTAssertEqual(months.allElementsBoundByIndex.map { month in String(month.label.prefix { $0 != "," }) }, ["Outubro", "Setembro", "Agosto", "Julho", "Junho", "Maio", "Abril"])
        XCTAssertTrue(more.waitForNonExistence(timeout: 10), "Mostrar meses anteriores with no older month")
        scrollToBottom(in: app)
        attachScreenshot(named: "186-history-older-months", of: app)

        // Neither the period nor the filter changes "Desde o começo".
        scrollToTop(in: app)
        app.buttons["history.period.7"].tap()
        XCTAssertTrue(waitForLabel(of: element("history.subtitle", in: app), toBe: "Últimos 7 dias"), "Period not chosen")
        app.buttons["history.filter"].tap()
        let pull = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "history.filter.option", "Pull, ")).firstMatch
        XCTAssertTrue(pull.waitForExistence(timeout: 10), "Filter not opened")
        pull.tap()
        app.buttons["history.filter.apply"].tap()
        XCTAssertTrue(element("history.filter.strip", in: app).waitForExistence(timeout: 10), "Filter not on")
        XCTAssertEqual(allTime.label, since)
        // The months already listed stay with the filter, only those with a Pull.
        XCTAssertTrue(months.allElementsBoundByIndex.allSatisfy { !$0.label.hasPrefix("Outubro, 7 ") }, "The months are not filtered")
    }

    // MARK: - Largest text

    @MainActor
    func testLargestTextKeepsTheNewScreensReadable() throws {
        continueAfterFailure = false
        let app = launchOnHistory(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let width = app.windows.firstMatch.frame.width

        // Corrigir: the set's fields stay on the screen.
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10), "No session in October")
        swipeUpUntilHittable(session, in: app)
        session.tap()
        XCTAssertTrue(app.navigationBars["Pernas"].waitForExistence(timeout: 10), "Pernas not opened")
        startCorrection(in: app)
        // Everything within the screen, on both sides: the day, the duration and each part of a set.
        func expectOnScreen(_ element: XCUIElement, _ name: String) {
            XCTAssertTrue(element.exists, "No \(name)")
            XCTAssertGreaterThanOrEqual(element.frame.minX, 0, "\(name) out of the screen on the left: \(element.frame)")
            XCTAssertLessThanOrEqual(element.frame.maxX, width, "\(name) out of the screen on the right: \(element.frame)")
        }
        expectOnScreen(element("history.correct.subtitle", in: app), "Subtitle")
        expectOnScreen(element("history.correct.date", in: app), "Data")
        expectOnScreen(element("history.correct.duration", in: app), "Duração")
        let reps = app.textFields.matching(identifier: "history.correct.reps").firstMatch
        XCTAssertTrue(reps.waitForExistence(timeout: 10), "No set")
        swipeUpUntilHittable(reps, in: app)
        expectOnScreen(app.buttons.matching(identifier: "history.correct.setType").firstMatch, "Set number")
        expectOnScreen(app.textFields.matching(identifier: "history.correct.weight").firstMatch, "kg")
        expectOnScreen(reps, "Reps")
        let removeSet = app.buttons.matching(identifier: "history.correct.removeSet").firstMatch
        expectOnScreen(removeSet, "−")
        XCTAssertGreaterThanOrEqual(removeSet.frame.height, 44, "The − smaller than 44 points")
        attachScreenshot(named: "187-history-correct-large-text", of: app)
        app.buttons["history.correct.cancel"].tap()
        XCTAssertTrue(app.buttons["history.detail.menu"].waitForExistence(timeout: 10), "Corrigir not closed")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // The filter: its names whole, within the screen.
        let filter = app.buttons["history.filter"]
        swipeDownUntilHittable(filter, in: app)
        filter.tap()
        let option = app.buttons.matching(identifier: "history.filter.option").firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 10), "Filter not opened")
        expectFilterOpenedAtItsHeight(option)
        XCTAssertLessThanOrEqual(option.frame.maxX, width, "A name out of the screen")
        attachScreenshot(named: "188-history-filter-large-text", of: app)
        app.buttons["history.filter.cancel"].tap()
        XCTAssertTrue(option.waitForNonExistence(timeout: 10), "Filter not closed")

        // The year: twelve months within the screen.
        app.buttons["history.calendar"].tap()
        let yearMode = app.buttons["history.calendar.yearMode"]
        XCTAssertTrue(yearMode.waitForExistence(timeout: 10), "Calendar not opened")
        yearMode.tap()
        let months = app.buttons.matching(identifier: "history.calendar.yearMonth")
        XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "Year not shown")
        XCTAssertEqual(months.count, 12)
        XCTAssertLessThanOrEqual(months.element(boundBy: 2).frame.maxX, width, "A month out of the screen")
        attachScreenshot(named: "189-history-year-large-text", of: app)
    }

    /// The filter opens at its height: where the first name is when it appears is where it stays. A sheet
    /// that grows once open moves it up; the screen is read again until it stops moving.
    @MainActor
    private func expectFilterOpenedAtItsHeight(_ option: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let first = option.frame.minY
        var last = first
        let deadline = Date().addingTimeInterval(10)
        repeat {
            let now = option.frame.minY
            if abs(now - last) < 0.5 {
                break
            }
            last = now
        } while Date() < deadline
        XCTAssertEqual(last, first, accuracy: 1, "The filter grew after it opened: the first name from \(first) to \(last)", file: file, line: line)
    }

    /// Waits until the query finds `count` elements, reading the screen again each time.
    @MainActor
    private func waitForCount(of query: XCUIElementQuery, toBe count: Int, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if query.count == count {
                return true
            }
        } while Date() < deadline
        return false
    }

    /// Scrolls down the screen until `element` can be tapped.
    @MainActor
    private func swipeUpUntilHittable(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) not reached")
    }

    /// Scrolls up the screen until `element` can be tapped.
    @MainActor
    private func swipeDownUntilHittable(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !(element.exists && element.isHittable) {
            app.swipeDown()
        }
        XCTAssertTrue(element.isHittable, "\(element) not reached")
    }
}
