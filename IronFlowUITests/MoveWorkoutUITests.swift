import XCTest

/// "Mover para outro dia": the ⋯ of "Treino de hoje", "Mover Push para…", the Início once today's workout
/// moved, the "HOJE" of "Escolher treino" and of the Treinos tab, the notice of the Programação semanal and
/// "Desfazer". Today is the prototype's Friday (`periodNowArguments`), with its plan: Pull on Monday, Push on
/// Wednesday and Friday, Pernas on Thursday, and the weekend free.
final class MoveWorkoutUITests: IronFlowUITestCase, CountsByPeriod {
    private let workouts = [
        "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)",
        "workout:Pull:Barra Fixa (Pegada Aberta)|Rosca Direta (Barra)",
        "workout:Pernas:Agachamento Livre (Barra)|Cadeira Extensora (Máquina)",
    ]
    private let plan = ["plan:Pull:1", "plan:Push:3|5", "plan:Pernas:4"]

    /// Opens the ⋯ of "Treino de hoje" and waits for `item` in its menu.
    @MainActor
    private func openMenu(waitingFor item: String, in app: XCUIApplication) -> XCUIElement {
        let menu = app.buttons["home.today.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ on Treino de hoje")
        menu.tap()
        let button = app.buttons[item]
        if !button.waitForExistence(timeout: 5), menu.isHittable {
            // A tap right after the launch can be lost, as on the tabs.
            menu.tap()
        }
        XCTAssertTrue(button.waitForExistence(timeout: 10), "'\(item)' not in the menu")
        return button
    }

    /// "Mover para outro dia" and then `weekday` in "Mover Push para…", tapped twice: it moves once.
    @MainActor
    private func move(to weekday: Int, in app: XCUIApplication) throws {
        openMenu(waitingFor: "Mover para outro dia", in: app).tap()
        let day = app.buttons["move.day.\(weekday)"]
        XCTAssertTrue(day.waitForExistence(timeout: 10), "Day \(weekday) not in the sheet")
        XCTAssertTrue(waitUntilSettled(day), "The sheet did not stop moving")
        try bringIntoReach(day, in: app)
        day.doubleTap()
        XCTAssertTrue(day.waitForNonExistence(timeout: 10), "Sheet not closed")
    }

    /// The card of `name` on the Treinos tab.
    @MainActor
    private func card(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "workouts.card", "\(name), ")).firstMatch
    }

    /// Opens "Programação semanal" from the Treinos tab.
    @MainActor
    private func openPlan(in app: XCUIApplication) {
        openTab("Treinos", in: app)
        let row = app.buttons["workouts.plan"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Programação semanal row not found")
        row.tap()
        XCTAssertTrue(element("plan.screen", in: app).waitForExistence(timeout: 10), "Plan screen not shown")
    }

    @MainActor
    func testMoveTodayToARestDayAndUndo() throws {
        continueAfterFailure = false
        let app = launchOnHome(seed: workouts + plan, extraArguments: longToastArguments)

        // The ⋯ beside "Programado", 8 points into the card's margin, as in the model: its dots on 32
        // points, 15 below the card's top, in a 44-point touch area. The card's content ends 32 points from
        // the screen's edge (16 of margin, 1 of border and 15 inside), so the dots are centered 40 from it
        // (39,2 in the model's image).
        let menu = app.buttons["home.today.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ on Treino de hoje")
        XCTAssertEqual(menu.label, "Opções do treino de hoje")
        let width = app.windows.firstMatch.frame.width
        recordMeasurement("Mover: ⋯", "\(menu.frame)")
        XCTAssertEqual(menu.frame.width, 44, accuracy: 0.5)
        XCTAssertEqual(menu.frame.midX, width - 39.2, accuracy: 1, "The ⋯ is not where the model has it: \(menu.frame)")
        let saturday = element(labelStartingWith: "Sábado, 17", in: app)
        XCTAssertFalse(saturday.label.contains("treino programado"), "Saturday: \(saturday.label)")

        XCTAssertTrue(openMenu(waitingFor: "Mover para outro dia", in: app).isEnabled)
        attachScreenshot(named: "166-home-move-menu", of: app)
        app.buttons["Mover para outro dia"].tap()

        // The later days of the week, each with what it brings to today; Cancelar changes nothing.
        let sheetSaturday = app.buttons["move.day.6"]
        XCTAssertTrue(sheetSaturday.waitForExistence(timeout: 10), "Mover Push para… not shown")
        XCTAssertTrue(app.staticTexts["Mover Push para…"].exists, "No sheet title")
        XCTAssertTrue(app.staticTexts["Só nesta semana. A Programação semanal não muda."].exists, "No sheet text")
        XCTAssertEqual(sheetSaturday.label, "Sábado, 17, Descanso: hoje fica sem treino")
        XCTAssertEqual(app.buttons["move.day.7"].label, "Domingo, 18, Descanso: hoje fica sem treino")
        XCTAssertFalse(app.buttons["move.day.5"].exists, "Today offered")
        XCTAssertTrue(waitUntilSettled(sheetSaturday), "The sheet did not stop moving")
        let gap = app.buttons["move.cancel"].frame.minY - app.buttons["move.day.7"].frame.maxY
        XCTAssertTrue((0...40).contains(gap), "Space between the last day and Cancelar: \(gap)")
        attachScreenshot(named: "167-home-move-sheet", of: app)
        app.buttons["move.cancel"].tap()
        XCTAssertTrue(sheetSaturday.waitForNonExistence(timeout: 10), "Sheet not closed")
        XCTAssertTrue(element("home.today", in: app).label.hasPrefix("Push, programado para hoje"))

        // Saturday, tapped twice: Push goes there once, and today is free.
        try move(to: 6, in: app)
        XCTAssertTrue(waitForToast("Push foi para sábado", in: app), "No notice of the move")
        let today = element("home.today", in: app)
        XCTAssertTrue(waitForLabel(of: today, toBe: "Descanso hoje. Push foi para sábado. Nada programado para hoje."), "Today: \(today.label)")
        XCTAssertEqual(app.buttons["home.chooseWorkout"].label, "Escolher treino")
        XCTAssertTrue(app.buttons["home.startFree"].exists, "No free workout")
        XCTAssertTrue(element(labelStartingWith: "Sábado, 17", in: app).label.contains("treino programado"), "Saturday has no dot")
        XCTAssertFalse(element("home.week.today", in: app).label.contains("treino programado"), "Today still has a dot")
        attachScreenshot(named: "168-home-moved", of: app)

        // Today is in a swap: the ⋯ undoes it, and only it.
        let undo = openMenu(waitingFor: "Desfazer a troca de dia", in: app)
        XCTAssertFalse(app.buttons["Mover para outro dia"].exists, "Mover offered on a moved day")
        undo.tap()
        XCTAssertTrue(waitForToast("Troca de dia desfeita", in: app), "No notice of the undo")
        XCTAssertTrue(waitForLabel(of: today, containing: "Push, programado para hoje, 4 exercícios"), "Today: \(today.label)")
        XCTAssertTrue(app.buttons["home.startPlanned"].exists, "No Iniciar Push")
        XCTAssertFalse(element(labelStartingWith: "Sábado, 17", in: app).label.contains("treino programado"), "Saturday kept the dot")
    }

    @MainActor
    func testTheWorkoutOfTheOtherDayComesToTodayAndThePlanShowsTheSwap() throws {
        continueAfterFailure = false
        let app = launchOnHome(seed: workouts + plan + ["plan:Pernas:6"], extraArguments: longToastArguments)

        openMenu(waitingFor: "Mover para outro dia", in: app).tap()
        let saturday = app.buttons["move.day.6"]
        XCTAssertTrue(saturday.waitForExistence(timeout: 10), "Mover Push para… not shown")
        XCTAssertEqual(saturday.label, "Sábado, 17, Tem Pernas: ele vem para hoje")
        app.buttons["move.cancel"].tap()
        XCTAssertTrue(saturday.waitForNonExistence(timeout: 10), "Sheet not closed")

        try move(to: 6, in: app)
        XCTAssertTrue(waitForToast("Push foi para sábado", in: app), "No notice of the move")
        let today = element("home.today", in: app)
        XCTAssertTrue(waitForLabel(of: today, containing: "Pernas, programado para hoje, Push foi para sábado. Hoje: Pernas."), "Today: \(today.label)")
        XCTAssertEqual(app.buttons["home.startPlanned"].label, "Iniciar Pernas")

        // "Escolher outro": Pernas is today's.
        app.buttons["home.chooseWorkout"].tap()
        let rows = app.buttons.matching(identifier: "workoutPicker.workout")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "Workout picker not shown")
        XCTAssertTrue(rows.firstMatch.label.hasPrefix("Pernas, hoje, "), "First: \(rows.firstMatch.label)")
        XCTAssertFalse(rows.element(boundBy: 1).label.contains(", hoje, "), "Second: \(rows.element(boundBy: 1).label)")
        app.buttons["workoutPicker.cancel"].tap()
        XCTAssertTrue(rows.firstMatch.waitForNonExistence(timeout: 10), "Picker not closed")

        // The Treinos tab: "HOJE" on Pernas.
        openTab("Treinos", in: app)
        let pernas = card("Pernas", in: app)
        XCTAssertTrue(pernas.waitForExistence(timeout: 10), "No Pernas card")
        XCTAssertTrue(pernas.label.hasPrefix("Pernas, programado para hoje, "), "Pernas: \(pernas.label)")
        XCTAssertFalse(card("Push", in: app).label.contains("programado para hoje"), "Push still today's")

        // The Programação semanal keeps the plan, with a notice of the swap and its Desfazer.
        let row = app.buttons["workouts.plan"]
        row.tap()
        let notice = element("plan.move", in: app)
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "No notice of the swap")
        XCTAssertTrue(notice.label.contains("Push vai de sexta para sábado, e Pernas vem para sexta."), "Notice: \(notice.label)")
        XCTAssertTrue(element("plan.today", in: app).label.contains(", hoje, Push, "), "Today's row: \(element("plan.today", in: app).label)")
        XCTAssertTrue(element("plan.day.6", in: app).label.contains(", Pernas, "), "Saturday's row: \(element("plan.day.6", in: app).label)")

        // Desfazer, tapped twice: one undo, and the notice goes.
        let undo = app.buttons["plan.move.undo"]
        XCTAssertEqual(undo.label, "Desfazer a troca de dia")
        undo.doubleTap()
        XCTAssertTrue(waitForToast("Troca de dia desfeita", in: app), "No notice of the undo")
        XCTAssertTrue(notice.waitForNonExistence(timeout: 10), "The notice stayed")

        // The notice of the undo draws over the top of the screen (without taking a touch): the back button
        // is touched once the test can reach it.
        let back = app.buttons["plan.back"]
        XCTAssertTrue(waitUntilSettled(back), "Back button not reachable")
        back.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Workout list not shown")
        XCTAssertTrue(waitForLabel(of: card("Push", in: app), containing: "programado para hoje"), "Push is not today's again")
    }

    @MainActor
    func testThePlanNoticeAndAChangedDayUndoesTheSwap() throws {
        continueAfterFailure = false
        let app = launchOnHome(seed: workouts + plan, extraArguments: longToastArguments)
        try move(to: 6, in: app)
        XCTAssertTrue(waitForToast("Push foi para sábado", in: app), "No notice of the move")

        // The notice of the model, between the goal and the days: 14 points below the goal and 26 above the
        // first day, with Desfazer 12 points after its text.
        openPlan(in: app)
        let notice = element("plan.move", in: app)
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "No notice of the swap")
        XCTAssertTrue(notice.label.contains("Push vai de sexta para sábado."), "Notice: \(notice.label)")
        let undo = app.buttons["plan.move.undo"]
        let goal = element("plan.goal", in: app)
        let monday = element("plan.day.1", in: app)
        recordMeasurement("Mover: aviso", "texto \(notice.frame), Desfazer \(undo.frame), meta \(goal.frame), segunda \(monday.frame)")
        // The text starts 15 points into the card (the border and 14), which starts at the screen's 16; the
        // button is 44 high with its touch area.
        XCTAssertEqual(notice.frame.minX, 16 + 15, accuracy: 1)
        XCTAssertEqual(undo.frame.minX - notice.frame.maxX, 12 - 4, accuracy: 1)
        XCTAssertEqual(undo.frame.height, 44, accuracy: 1)
        // Heights from the button, as the frame of a text leaves out the room its line height adds: the
        // card 14 below the goal, the button's 32 in the middle of the text's 36 (the border, 12 and 2
        // more), its touch area 6 beyond; the days 26 below the card.
        XCTAssertEqual(undo.frame.minY - goal.frame.maxY, 14 + 1 + 12 + 2 - 6, accuracy: 1)
        XCTAssertEqual(monday.frame.minY - undo.frame.maxY, 26 + 1 + 12 + 2 - 6, accuracy: 1)
        attachScreenshot(named: "169-plan-move", of: app)

        // Saturday gets another workout: the swap is undone with it, and today has Push again.
        element("plan.day.6", in: app).tap()
        let pull = app.buttons["plan.option.Pull"]
        XCTAssertTrue(pull.waitForExistence(timeout: 10), "Saturday's sheet not shown")
        XCTAssertTrue(waitUntilSettled(pull), "The sheet did not stop moving")
        pull.tap()
        XCTAssertTrue(pull.waitForNonExistence(timeout: 10), "Sheet not closed")
        XCTAssertTrue(notice.waitForNonExistence(timeout: 10), "The notice stayed after the plan changed")

        app.buttons["plan.back"].tap()
        openTab("Início", in: app)
        let today = element("home.today", in: app)
        XCTAssertTrue(waitForLabel(of: today, containing: "Push, programado para hoje"), "Today: \(today.label)")
    }

    @MainActor
    func testMoveWithTheLargestText() throws {
        continueAfterFailure = false
        let app = launchOnHome(
            seed: workouts + plan,
            extraArguments: longToastArguments + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        )
        let screen = app.windows.firstMatch.frame
        let menu = app.buttons["home.today.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "No ⋯ on Treino de hoje")
        XCTAssertTrue(menu.frame.maxX <= screen.maxX, "The ⋯ is off the screen: \(menu.frame)")

        try move(to: 7, in: app)
        XCTAssertTrue(waitForToast("Push foi para domingo", in: app), "No notice of the move")
        attachScreenshot(named: "170-home-moved-accessibility", of: app)

        openPlan(in: app)
        let undo = app.buttons["plan.move.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "No Desfazer on the plan")
        XCTAssertTrue(undo.frame.minX >= screen.minX && undo.frame.maxX <= screen.maxX, "Desfazer is off the screen: \(undo.frame)")
        attachScreenshot(named: "171-plan-move-accessibility", of: app)
        undo.tap()
        XCTAssertTrue(waitForToast("Troca de dia desfeita", in: app), "No notice of the undo")
    }
}
