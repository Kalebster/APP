import XCTest

/// The Histórico: the periods and the "Resumo do período", its choice of indicators kept when the app
/// opens again, the months of the list, the calendar, a session's detail with the types of its sets, the
/// largest text sizes and the empty screen. Runs on an in-memory store with the built-in library; the
/// prototype's history comes ready (`prototype-history-list`), at the prototype's today (16 October 2026,
/// `-ui-now`), so the screen shows the prototype's numbers. Finishing a session through the screens is
/// checked by `SessionUITests`.
final class HistoryUITests: IronFlowUITestCase, CountsByPeriod {
    /// The prototype's exercise of the user's own, in its last 6 "Pull".
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    private var prototypeSeed: [String] { [ownExercise, "prototype-history-list"] }

    /// Opens the Histórico on the prototype's history, at the prototype's today.
    @MainActor
    private func launchOnPrototypeHistory(extraArguments: [String] = []) -> XCUIApplication {
        let app = launchOnTab("Histórico", seed: prototypeSeed, extraArguments: prototypeNowArguments + extraArguments)
        XCTAssertTrue(element("history.metric.workouts", in: app).waitForExistence(timeout: 10), "Summary not shown")
        return app
    }

    /// The labels of the summary's cards, in the order they are shown: by row, then from left to right.
    /// Each frame is read once, and cards less than a point apart in height are in the same row, so a
    /// fraction of a point between the cards of a row does not change their order.
    @MainActor
    private func summaryLabels(in app: XCUIApplication) -> [String] {
        struct Card {
            let frame: CGRect
            let label: String
        }
        let query = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "history.metric."))
        let cards = query.allElementsBoundByIndex.map { Card(frame: $0.frame, label: $0.label) }
        let shown = cards.sorted { (first: Card, second: Card) -> Bool in
            let rowDistance: CGFloat = abs(first.frame.minY - second.frame.minY)
            if rowDistance < 1 {
                return first.frame.minX < second.frame.minX
            }
            return first.frame.minY < second.frame.minY
        }
        return shown.map(\.label)
    }

    /// Chooses a period and waits for the subtitle to follow it.
    @MainActor
    private func choosePeriod(_ days: Int, in app: XCUIApplication) {
        let button = app.buttons["history.period.\(days)"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "No period of \(days) days")
        button.tap()
        XCTAssertTrue(waitForLabel(of: element("history.subtitle", in: app), toBe: "Últimos \(days) dias"), "Period of \(days) days not chosen")
        XCTAssertTrue(button.isSelected, "Period of \(days) days not marked")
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

    // MARK: - Empty

    @MainActor
    func testEmptyHistory() throws {
        continueAfterFailure = false
        let app = launchOnTab("Histórico")

        let empty = element("history.empty", in: app)
        XCTAssertTrue(empty.waitForExistence(timeout: 10), "No empty card")
        XCTAssertTrue(empty.label.contains("Nenhum treino realizado"), "Empty: \(empty.label)")
        XCTAssertTrue(empty.label.contains("Seus treinos concluídos aparecerão aqui."), "Empty: \(empty.label)")
        XCTAssertEqual(element("history.subtitle", in: app).label, "Últimos 30 dias")
        XCTAssertTrue(app.buttons["history.period.30"].isSelected, "30 days not chosen at first")
        // The four indicators of the default, at 0.
        XCTAssertEqual(summaryLabels(in: app), [
            "Treinos: 0 treinos",
            "Tempo de treino: 0 minutos de treino",
            "Volume: 0 toneladas de volume",
            "Séries: 0 séries",
        ])
        XCTAssertTrue(element("history.chart", in: app).exists, "No chart")
        XCTAssertFalse(app.buttons["history.month"].exists, "A month without sessions")
        attachScreenshot(named: "147-history-empty", of: app)
    }

    // MARK: - Periods

    @MainActor
    func testPeriodsChangeTheSummaryAndTheChart() throws {
        continueAfterFailure = false
        let app = launchOnPrototypeHistory()

        // 30 days at first, the volume by week.
        XCTAssertTrue(app.buttons["history.period.30"].isSelected, "30 days not chosen at first")
        XCTAssertEqual(element("history.subtitle", in: app).label, "Últimos 30 dias")
        // Two cards in a row, their tops together.
        let volume = element("history.metric.volume", in: app).frame
        let sets = element("history.metric.sets", in: app).frame
        XCTAssertEqual(sets.minY, volume.minY, accuracy: 1, "Séries not beside Volume")
        XCTAssertGreaterThan(sets.minX, volume.maxX, "Séries not right of Volume")
        XCTAssertEqual(summaryLabels(in: app), [
            "Treinos: 12 treinos",
            "Tempo de treino: 11 horas e 18 minutos de treino",
            "Volume: 80,6 toneladas de volume",
            "Séries: 189 séries",
        ])
        XCTAssertEqual(element("history.chart", in: app).label, "Volume por semana")
        attachScreenshot(named: "148-history-30", of: app)

        // 7 days: the volume by day.
        choosePeriod(7, in: app)
        XCTAssertEqual(summaryLabels(in: app), [
            "Treinos: 2 treinos",
            "Tempo de treino: 1 hora e 43 minutos de treino",
            "Volume: 13,7 toneladas de volume",
            "Séries: 31 séries",
        ])
        XCTAssertTrue(waitForLabel(of: element("history.chart", in: app), toBe: "Volume por dia"), "Chart: \(element("history.chart", in: app).label)")
        XCTAssertFalse(app.buttons["history.period.30"].isSelected, "Two periods marked")
        attachScreenshot(named: "149-history-7", of: app)

        choosePeriod(60, in: app)
        XCTAssertEqual(summaryLabels(in: app), [
            "Treinos: 25 treinos",
            "Tempo de treino: 23 horas e 5 minutos de treino",
            "Volume: 167,1 toneladas de volume",
            "Séries: 396 séries",
        ])
        XCTAssertTrue(waitForLabel(of: element("history.chart", in: app), toBe: "Volume por semana"), "Chart: \(element("history.chart", in: app).label)")
        attachScreenshot(named: "150-history-60", of: app)

        choosePeriod(90, in: app)
        XCTAssertEqual(summaryLabels(in: app), [
            "Treinos: 37 treinos",
            "Tempo de treino: 34 horas e 12 minutos de treino",
            "Volume: 245,4 toneladas de volume",
            "Séries: 585 séries",
        ])
        attachScreenshot(named: "151-history-90", of: app)

        // The period changes the summary and the chart only: the list keeps its 4 months.
        XCTAssertEqual(app.buttons.matching(identifier: "history.month").count, 4)
    }

    // MARK: - Months

    @MainActor
    func testMonthsOpenAndClose() throws {
        continueAfterFailure = false
        let app = launchOnPrototypeHistory()

        // The current month and the 3 before it, the current one open.
        let months = app.buttons.matching(identifier: "history.month")
        XCTAssertEqual(months.allElementsBoundByIndex.map(\.label), [
            "Outubro, 7 treinos · 6 h 26 · 48,7 t",
            "Setembro, 12 treinos · 11 h 37 · 79,7 t",
            "Agosto, 13 treinos · 11 h 11 · 83,2 t",
            "Julho, 13 treinos · 12 h 07 · 84,5 t",
        ])
        XCTAssertEqual(months.allElementsBoundByIndex.compactMap { $0.value as? String }, ["Aberto", "Fechado", "Fechado", "Fechado"])
        let sessions = app.buttons.matching(identifier: "history.session")
        XCTAssertEqual(sessions.count, 7)
        XCTAssertEqual(
            sessions.element(boundBy: 0).label,
            "Pernas, quinta-feira, 15 de outubro, 55 min · 8,1 t, Agachamento Livre (Barra), Leg Press 45° (Máquina), Cadeira Extensora (Máquina), Mesa Flexora (Máquina), Stiff (Barra)"
        )
        XCTAssertTrue(sessions.element(boundBy: 2).label.hasPrefix("Push, sexta-feira, 9 de outubro, 1 h 02 · 6,2 t, "), "Row: \(sessions.element(boundBy: 2).label)")
        scrollToBottom(in: app)
        attachScreenshot(named: "152-history-months", of: app)

        // September opens below October; October closes.
        months.element(boundBy: 1).tap()
        XCTAssertTrue(waitForCount(of: sessions, toBe: 19), "September not opened: \(sessions.count)")
        XCTAssertEqual(months.element(boundBy: 1).value as? String, "Aberto")
        XCTAssertGreaterThan(sessions.element(boundBy: 7).frame.minY, months.element(boundBy: 1).frame.maxY, "September's sessions not below it")
        scrollToTop(in: app)
        months.element(boundBy: 0).tap()
        XCTAssertTrue(waitForCount(of: sessions, toBe: 12), "October not closed: \(sessions.count)")
        XCTAssertEqual(months.element(boundBy: 0).value as? String, "Fechado")
        months.element(boundBy: 1).tap()
        XCTAssertTrue(waitForCount(of: sessions, toBe: 0), "September not closed: \(sessions.count)")
        scrollToBottom(in: app)
        attachScreenshot(named: "153-history-months-closed", of: app)

        // A session of an open month opens its detail.
        months.element(boundBy: 3).tap()
        XCTAssertTrue(waitForCount(of: sessions, toBe: 13), "July not opened: \(sessions.count)")
        sessions.element(boundBy: 0).tap()
        XCTAssertTrue(element("history.detail", in: app).waitForExistence(timeout: 10), "Session detail not opened")
    }

    // MARK: - Calendar

    @MainActor
    func testCalendarGoesThroughTheMonths() throws {
        continueAfterFailure = false
        let app = launchOnPrototypeHistory()

        app.buttons["history.calendar"].tap()
        let month = element("history.calendar.month", in: app)
        XCTAssertTrue(month.waitForExistence(timeout: 10), "Calendar not opened")
        XCTAssertEqual(month.label, "Outubro 2026")
        XCTAssertEqual(element("history.calendar.summary", in: app).label, "7 treinos em outubro")
        let trained = app.descendants(matching: .any).matching(identifier: "history.calendar.trained")
        XCTAssertEqual(trained.count, 7)
        XCTAssertEqual(trained.element(boundBy: 0).label, "quinta-feira, 1 de outubro, com treino")
        let today = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND label ENDSWITH %@", "history.calendar.day", ", hoje"))
        XCTAssertEqual(today.count, 1)
        XCTAssertEqual(today.element(boundBy: 0).label, "sexta-feira, 16 de outubro, hoje")
        // No month after the current one.
        XCTAssertFalse(app.buttons["history.calendar.next"].exists, "› shown in the current month")
        attachScreenshot(named: "154-history-calendar", of: app)

        // ‹ goes back a month at a time, to months older than the list.
        let previous = app.buttons["history.calendar.previous"]
        previous.tap()
        XCTAssertTrue(waitForLabel(of: month, toBe: "Setembro 2026"), "Month: \(month.label)")
        XCTAssertTrue(waitForLabel(of: element("history.calendar.summary", in: app), toBe: "12 treinos em setembro"), "September's count")
        XCTAssertEqual(trained.count, 12)
        XCTAssertTrue(app.buttons["history.calendar.next"].exists, "No › before the current month")
        for _ in 0..<5 {
            previous.tap()
        }
        XCTAssertTrue(waitForLabel(of: month, toBe: "Abril 2026"), "Month: \(month.label)")
        XCTAssertTrue(waitForLabel(of: element("history.calendar.summary", in: app), toBe: "3 treinos em abril"), "April's count")
        previous.tap()
        XCTAssertTrue(waitForLabel(of: element("history.calendar.summary", in: app), toBe: "0 treinos em março"), "March's count")
        XCTAssertEqual(trained.count, 0)
        app.buttons["history.calendar.next"].tap()
        XCTAssertTrue(waitForLabel(of: month, toBe: "Abril 2026"), "› did not go forward: \(month.label)")

        app.buttons["history.calendar.close"].tap()
        XCTAssertTrue(month.waitForNonExistence(timeout: 10), "Calendar not closed")
        XCTAssertEqual(element("history.subtitle", in: app).label, "Últimos 30 dias")
    }

    // MARK: - Personalizar

    @MainActor
    func testCustomizeChoosesUpToFourInOrderAndKeepsThem() throws {
        continueAfterFailure = false
        let store = "history-\(UUID().uuidString.prefix(8))"
        let app = launchOnPrototypeHistory(extraArguments: ["-ui-store", store, "-ui-store-new"])

        app.buttons["history.customize"].tap()
        let done = app.buttons["history.customize.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "Personalizar not opened")
        func row(_ key: String) -> XCUIElement { app.buttons["history.customize.\(key)"] }
        // The defaults, numbered in their order.
        XCTAssertEqual(["workouts", "trainingTime", "volume", "sets"].compactMap { row($0).value as? String }, ["1º", "2º", "3º", "4º"])
        XCTAssertTrue(row("workouts").isSelected, "Treinos not marked")
        XCTAssertFalse(row("reps").isSelected, "Repetições marked")
        XCTAssertFalse(row("reps").isEnabled, "A fifth can be marked")
        XCTAssertEqual(row("reps").label, "Repetições, Repetições feitas nas séries")
        attachScreenshot(named: "155-history-customize", of: app)

        // None: the summary says how to choose.
        for key in ["workouts", "trainingTime", "volume", "sets"] {
            row(key).tap()
        }
        XCTAssertFalse(row("sets").isSelected, "Séries still marked")
        done.tap()
        let empty = element("history.metrics.empty", in: app)
        XCTAssertTrue(empty.waitForExistence(timeout: 10), "No card without indicators")
        XCTAssertEqual(empty.label, "Nenhum indicador escolhido. Toque em Personalizar.")

        // Four in the order they are marked; a fifth cannot be marked.
        app.buttons["history.customize"].tap()
        XCTAssertTrue(done.waitForExistence(timeout: 10), "Personalizar not opened again")
        for key in ["reps", "largestVolume", "averageDuration", "workoutsPerWeek"] {
            row(key).tap()
        }
        XCTAssertEqual(row("workoutsPerWeek").value as? String, "4º")
        XCTAssertFalse(row("volume").isEnabled, "A fifth can be marked")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 10), "Personalizar not closed")
        XCTAssertEqual(summaryLabels(in: app), [
            "Repetições: 1.890 repetições",
            "Maior volume: 8,6 toneladas, maior volume · Pernas",
            "Duração média: 57 minutos por treino",
            "Treinos por semana: 2,8 treinos por semana",
        ])
        choosePeriod(90, in: app)
        let chosen = [
            "Repetições: 5.819 repetições",
            "Maior volume: 8,6 toneladas, maior volume · Pernas",
            "Duração média: 55 minutos por treino",
            "Treinos por semana: 2,9 treinos por semana",
        ]
        XCTAssertEqual(summaryLabels(in: app), chosen)

        // Closed and opened again on the same store: the period and the indicators are kept.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10), "The app did not go to the background")
        app.terminate()
        app.launchArguments = ["-ui-testing", "-ui-store", store] + prototypeNowArguments
        app.launch()
        openTab("Histórico", in: app)
        XCTAssertTrue(element("history.metric.reps", in: app).waitForExistence(timeout: 10), "The indicators chosen were lost")
        XCTAssertEqual(element("history.subtitle", in: app).label, "Últimos 90 dias")
        XCTAssertTrue(app.buttons["history.period.90"].isSelected, "The period chosen was lost")
        XCTAssertEqual(summaryLabels(in: app), chosen)
    }

    // MARK: - Detail

    @MainActor
    func testSessionDetailShowsTheTypesOfTheSets() throws {
        continueAfterFailure = false
        let app = launchOnPrototypeHistory()

        let sessions = app.buttons.matching(identifier: "history.session")
        XCTAssertTrue(sessions.firstMatch.waitForExistence(timeout: 10), "No session in October")
        sessions.element(boundBy: 0).tap()
        let detail = element("history.detail", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "Session detail not opened")
        XCTAssertTrue(app.navigationBars["Pernas"].exists, "The detail does not show the session's name")
        XCTAssertTrue(element("history.detail.date", in: app).label.hasPrefix("15 de outubro, "), "Date: \(element("history.detail.date", in: app).label)")
        XCTAssertEqual(element("history.detail.duration", in: app).label, "Duração: 55 minutos de treino")
        XCTAssertEqual(element("history.detail.volume", in: app).label, "Volume: 8.100 kg de volume")

        let exercises = detail.descendants(matching: .any).matching(identifier: "history.detail.exercise")
        XCTAssertEqual(exercises.count, 5)
        XCTAssertTrue(exercises.element(boundBy: 0).staticTexts["Agachamento Livre (Barra)"].exists, "First exercise")
        let squat = exercises.element(boundBy: 0).descendants(matching: .any).matching(identifier: "history.detail.set")
        XCTAssertEqual(squat.allElementsBoundByIndex.map(\.label), [
            "Série 1, Aquecimento: 40 kg × 10",
            "Série 2, Válida: 100 kg × 8",
            "Série 3, Válida: 100 kg × 7",
            "Série 4, Válida: 100 kg × 6",
        ])
        let legExtension = exercises.element(boundBy: 2).descendants(matching: .any).matching(identifier: "history.detail.set")
        XCTAssertEqual(legExtension.allElementsBoundByIndex.last?.label, "Série 3, Falha: 40 kg × 17")
        // Read-only: nothing to type in and no action to take.
        XCTAssertEqual(detail.textFields.count, 0, "The detail has editable fields")
        XCTAssertEqual(detail.buttons.count, 0, "The detail has action buttons")
        attachScreenshot(named: "156-history-detail", of: app)

        // A Graviton exercise says its kg is the help.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10), "Detail still shown after going back")
        sessions.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars["Pull"].waitForExistence(timeout: 10), "Pull not opened")
        let graviton = element("history.detail", in: app).descendants(matching: .any).matching(identifier: "history.detail.exercise").element(boundBy: 1)
        XCTAssertTrue(graviton.staticTexts["Barra Fixa (Graviton)"].exists, "Second exercise of Pull")
        XCTAssertTrue(graviton.staticTexts["kg é a ajuda"].exists, "The Graviton does not say its kg is the help")
    }

    @MainActor
    func testFinishedSessionDetailAfterItsWorkoutIsDeleted() throws {
        continueAfterFailure = false
        // A session with two sets done (20 kg for 10 repetitions; no load for 12) and one not done.
        let app = launchOnTab("Treinos", seed: ["workout:Push:Barra Fixa (Pegada Aberta)", "session-detail:Push"])

        // The planned workout is deleted; the session it came from stays in the history.
        openWorkout(named: "Push", in: app)
        deleteWorkoutFromEditor(in: app)
        XCTAssertTrue(element("workouts.empty", in: app).waitForExistence(timeout: 10), "Workout not deleted")

        openTab("Histórico", in: app)
        let card = app.buttons["history.session"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Finished session not in the history")
        XCTAssertTrue(card.label.hasPrefix("Push, "), "History: \(card.label)")
        XCTAssertTrue(card.label.contains(" · 0,2 t, Barra Fixa (Pegada Aberta)"), "History: \(card.label)")
        card.tap()

        // The record: the original name, the exercise, and the sets done with their values and type.
        let detail = element("history.detail", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "Session detail not opened")
        XCTAssertTrue(app.navigationBars["Push"].exists, "The detail does not show the session's name")
        XCTAssertEqual(element("history.detail.volume", in: app).label, "Volume: 200 kg de volume")
        let exercises = detail.descendants(matching: .any).matching(identifier: "history.detail.exercise")
        XCTAssertEqual(exercises.count, 1)
        XCTAssertTrue(exercises.element(boundBy: 0).staticTexts["Barra Fixa (Pegada Aberta)"].exists, "Exercise name not shown")
        let sets = detail.descendants(matching: .any).matching(identifier: "history.detail.set")
        XCTAssertEqual(sets.allElementsBoundByIndex.map(\.label), ["Série 1, Válida: 20 kg × 10", "Série 2, Válida: 12 reps"])
        XCTAssertEqual(detail.textFields.count, 0, "The detail has editable fields")
        XCTAssertEqual(detail.buttons.count, 0, "The detail has action buttons")
        attachScreenshot(named: "37-history-detail", of: app)

        // Back to the list, which still opens the detail.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10), "Detail still shown after going back")
        XCTAssertTrue(card.waitForExistence(timeout: 10), "History list not shown after going back")
        card.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "Session detail not opened again")
    }

    /// A phone set to another calendar (the Buddhist one, a year 543 ahead) still shows the app's dates:
    /// a session of another year, in "Treinos recentes" and in the detail it opens, is of 2026.
    @MainActor
    func testDatesKeepTheAppCalendarOnAPhoneWithAnother() throws {
        continueAfterFailure = false
        let app = launchOnTab(
            "Treinos",
            seed: prototypeSeed,
            extraArguments: ["-ui-now", "2027-01-08T12:00", "-AppleLocale", "pt_BR@calendar=buddhist"]
        )
        let recent = app.buttons["workouts.recent"].firstMatch
        XCTAssertTrue(recent.waitForExistence(timeout: 10), "No recent session")
        XCTAssertTrue(recent.label.hasPrefix("Pernas, 15 de outubro de 2026, "), "Recent session: \(recent.label)")
        scrollToBottom(in: app)
        recent.tap()
        let date = element("history.detail.date", in: app)
        XCTAssertTrue(date.waitForExistence(timeout: 10), "Session detail not opened")
        XCTAssertTrue(date.label.hasPrefix("15 de outubro de 2026, "), "Detail: \(date.label)")
    }

    // MARK: - Largest text

    @MainActor
    func testLargestTextKeepsEverythingReadable() throws {
        continueAfterFailure = false
        let app = launchOnPrototypeHistory(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let width = app.windows.firstMatch.frame.width

        // The periods two by two, the capsules 6 points apart. A period's frame holds the 5 points that
        // respond to touches above and below its capsule, so the frames of the two rows overlap by 4.
        let week = app.buttons["history.period.7"].frame
        let month = app.buttons["history.period.30"].frame
        let twoMonths = app.buttons["history.period.60"].frame
        XCTAssertEqual(week.minY, month.minY, accuracy: 1, "7 and 30 days not side by side")
        XCTAssertEqual(twoMonths.minY - week.maxY, 6 - 2 * 5, accuracy: 1, "60 days not 6 points below 7 days")
        XCTAssertEqual(twoMonths.minX, week.minX, accuracy: 1, "60 days not under 7 days")

        // The summary in one column, "Personalizar" below its title, at the left: side by side they do not fit.
        let workouts = element("history.metric.workouts", in: app).frame
        let time = element("history.metric.trainingTime", in: app).frame
        let customize = app.buttons["history.customize"].frame
        XCTAssertEqual(customize.minX, workouts.minX, accuracy: 1, "Personalizar not at the left, below the title")
        XCTAssertLessThanOrEqual(customize.maxY, workouts.minY, "Personalizar not above the summary")
        XCTAssertEqual(time.minX, workouts.minX, accuracy: 1, "The summary is not in one column")
        XCTAssertGreaterThan(time.minY, workouts.maxY, "Tempo de treino not below Treinos")
        XCTAssertLessThanOrEqual(workouts.maxX, width, "A card wider than the screen")
        attachScreenshot(named: "157-history-large-text", of: app)

        // The rows of the open month fit the width: their texts wrap.
        let session = app.buttons["history.session"].firstMatch
        for _ in 0..<12 where !session.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(session.isHittable, "No session reached")
        XCTAssertLessThanOrEqual(session.frame.maxX, width, "A row wider than the screen")
        attachScreenshot(named: "158-history-large-text-rows", of: app)
    }
}
