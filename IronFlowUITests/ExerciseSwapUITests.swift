import XCTest

/// "Substituir exercício" (Ajustar o treino na hora, parte 1): the item in the ⋯ of the workout editor
/// and of the session in progress, the picker opened on the exercise's group with the line of what
/// happens, the choice sheet with "É o exercício atual" and "Já está no treino", the notice, and what
/// changes: in the editor, only the exercise; in the session, the session only, with the sets done kept
/// with the old exercise and both in the history.
final class ExerciseSwapUITests: IronFlowUITestCase {
    /// Push with four exercises of the built-in library, like the prototype's.
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"

    @MainActor
    private func checks(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "session.set.check")
    }

    /// The "Substituir exercício" item of the ⋯ menu on screen (with "Nas séries que faltam" under it, its
    /// label may carry that line too).
    @MainActor
    private func swapItem(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Substituir exercício")).firstMatch
    }

    /// Opens the picker from the ⋯ menu already open and checks its title, the line under it, the group it
    /// opened on and that it has no button at the bottom.
    @MainActor
    private func openSwapPicker(caption: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let item = swapItem(in: app)
        XCTAssertTrue(item.waitForExistence(timeout: 10), "No Substituir exercício in the ⋯ menu", file: file, line: line)
        item.tap()
        let title = element("picker.title", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 10), "The picker did not open", file: file, line: line)
        XCTAssertEqual(title.label, "Substituir exercício", file: file, line: line)
        XCTAssertEqual(element("picker.swapCaption", in: app).label, caption, file: file, line: line)
        XCTAssertTrue(app.buttons["picker.filter.chest"].isSelected, "The picker did not open on Peito", file: file, line: line)
        XCTAssertFalse(app.buttons["picker.add"].exists, "A button at the bottom of the picker", file: file, line: line)
    }

    /// The labels of the ⋯ of the first `count` exercises of the editor or the session, in order ("Opções
    /// de …"). Only the first ones: the lists draw the rows near the screen.
    @MainActor
    private func exerciseMenus(_ identifier: String, first count: Int, in app: XCUIApplication) -> [String] {
        let menus = app.buttons.matching(identifier: identifier)
        return (0..<count).map { menus.element(boundBy: $0).label }
    }

    /// "3 de 12 séries, …": the session's progress starts with the sets done and the sets in all.
    @MainActor
    private func waitForProgress(_ start: String, in app: XCUIApplication) -> Bool {
        let progress = element("session.progress", in: app)
        let shows = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH %@", start), object: progress)
        return XCTWaiter().wait(for: [shows], timeout: 10) == .completed
    }

    // MARK: - Editor

    @MainActor
    func testSwapInTheEditorKeepsThePlannedSets() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "set-types:Push"], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let types = app.buttons.matching(identifier: "workout.set.type")
        XCTAssertTrue(types.firstMatch.waitForExistence(timeout: 10), "Sets not shown")
        let setsBefore = (0..<5).map { types.element(boundBy: $0).label }

        // The item comes right after Ver exercício.
        app.buttons.matching(identifier: "workout.exercise.menu").element(boundBy: 0).tap()
        let item = swapItem(in: app)
        XCTAssertTrue(item.waitForExistence(timeout: 10), "No Substituir exercício in the ⋯ menu")
        XCTAssertEqual(item.label, "Substituir exercício")
        let show = app.buttons["Ver exercício"]
        XCTAssertTrue(show.exists, "No Ver exercício in the ⋯ menu")
        XCTAssertLessThan(show.frame.minY, item.frame.minY, "Substituir exercício is not after Ver exercício")
        attachScreenshot(named: "134-editor-exercise-menu", of: app)
        openSwapPicker(caption: "No lugar de Supino Reto (Barra). As séries planejadas ficam.", in: app)
        attachScreenshot(named: "137-swap-picker", of: app)

        // The exercise replaced: É o exercício atual, off.
        searchPicker(for: "supino reto", in: app)
        pickerCard("Supino Reto", in: app).tap()
        let current = app.buttons["choice.current"]
        XCTAssertTrue(current.waitForExistence(timeout: 10), "No É o exercício atual")
        XCTAssertFalse(current.isEnabled, "É o exercício atual can be tapped")
        XCTAssertEqual(current.label, "É o exercício atual")
        XCTAssertTrue(app.buttons["choice.equipment.barbell"].isSelected, "Not on Barra")
        attachScreenshot(named: "139-swap-choice-current", of: app)
        app.buttons["choice.close"].tap()
        XCTAssertTrue(current.waitForNonExistence(timeout: 10), "The sheet did not close")

        // Another exercise of the workout: Já está no treino, off.
        searchPicker(for: "supino inclinado", in: app)
        pickerCard("Supino Inclinado", in: app).tap()
        XCTAssertTrue(app.buttons["choice.close"].waitForExistence(timeout: 10), "The sheet did not open")
        chooseCombination(equipment: "dumbbell", prefix: "choice", in: app)
        let inWorkout = app.buttons["choice.inWorkout"]
        XCTAssertTrue(inWorkout.waitForExistence(timeout: 10), "No Já está no treino")
        XCTAssertFalse(inWorkout.isEnabled, "Já está no treino can be tapped")
        attachScreenshot(named: "140-swap-choice-in-workout", of: app)

        // Substituir, tapped twice, replaces once, in the same place, and the picker closes.
        chooseCombination(equipment: "barbell", prefix: "choice", in: app)
        let replace = app.buttons["choice.replace"]
        XCTAssertTrue(replace.waitForExistence(timeout: 10), "No Substituir")
        XCTAssertEqual(replace.label, "Substituir")
        replace.doubleTap()
        XCTAssertTrue(waitForToast("Substituído por Supino Inclinado (Barra)", in: app), "No Substituído por")
        XCTAssertTrue(app.textFields["picker.search"].waitForNonExistence(timeout: 10), "The picker did not close")
        XCTAssertEqual(exerciseMenus("workout.exercise.menu", first: 2, in: app), [
            "Opções de Supino Inclinado (Barra)", "Opções de Supino Inclinado (Halter)",
        ])
        // The planned sets stay.
        XCTAssertEqual(element("workout.summary", in: app).label, "4 exercícios · 14 séries")
        XCTAssertEqual((0..<5).map { types.element(boundBy: $0).label }, setsBefore)
        attachScreenshot(named: "141-swap-toast", of: app)
    }

    // MARK: - Session

    @MainActor
    func testSwapInTheSessionKeepsTheSetsDoneAndThePlan() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push, "last-time:Push"], extraArguments: longToastArguments)
        startWorkout(named: "Push", in: app)
        XCTAssertTrue(waitForProgress("0 de 12 séries", in: app), "Progress: \(element("session.progress", in: app).label)")

        // Without a set done: in its place, with the same sets.
        app.buttons["Opções de Supino Reto (Barra)"].tap()
        let item = swapItem(in: app)
        XCTAssertTrue(item.waitForExistence(timeout: 10), "No Substituir exercício in the ⋯ menu")
        XCTAssertEqual(item.label, "Substituir exercício")
        // One line: the item with "Nas séries que faltam" under it is taller.
        let oneLineHeight = item.frame.height
        attachScreenshot(named: "135-session-exercise-menu", of: app)
        openSwapPicker(caption: "No lugar de Supino Reto (Barra). O treino planejado não muda.", in: app)
        searchPicker(for: "supino reto", in: app)
        pickerCard("Supino Reto", in: app).tap()
        XCTAssertTrue(app.buttons["choice.current"].waitForExistence(timeout: 10), "No É o exercício atual")
        chooseCombination(equipment: "dumbbell", prefix: "choice", in: app)
        app.buttons["choice.replace"].tap()
        XCTAssertTrue(waitForToast("Substituído por Supino Reto (Halter)", in: app), "No Substituído por")
        XCTAssertTrue(app.buttons["Opções de Supino Reto (Halter)"].waitForExistence(timeout: 10), "Not replaced")
        XCTAssertFalse(app.buttons["Opções de Supino Reto (Barra)"].exists, "The old exercise is still there")
        XCTAssertTrue(waitForProgress("0 de 12 séries", in: app), "Progress: \(element("session.progress", in: app).label)")

        // With a set done: the item says so, and the new exercise takes only the sets left.
        XCTAssertTrue(waitForToastToLeave(in: app), "The notice did not leave")
        checks(in: app).element(boundBy: 3).tap()
        XCTAssertTrue(checks(in: app).element(boundBy: 3).isSelected, "Set of Supino Inclinado not checked")
        app.buttons["Opções de Supino Inclinado (Halter)"].tap()
        let afterDone = swapItem(in: app)
        XCTAssertTrue(afterDone.waitForExistence(timeout: 10), "No Substituir exercício in the ⋯ menu")
        // Up to iOS 26 the menu reads only the title of the item, with no value; from iOS 27 on, also the line
        // under it, which shows as the item's second line and makes it taller.
        if #available(iOS 27, *) {
            XCTAssertEqual(afterDone.label, "Substituir exercício, Nas séries que faltam")
        } else {
            XCTAssertEqual(afterDone.label, "Substituir exercício")
        }
        XCTAssertGreaterThan(
            afterDone.frame.height, oneLineHeight + 8,
            "No Nas séries que faltam under the item: \(afterDone.frame.height) against \(oneLineHeight) pt with one line"
        )
        attachScreenshot(named: "136-session-exercise-menu-done", of: app)
        openSwapPicker(
            caption: "As séries feitas ficam com Supino Inclinado (Halter). O novo entra logo depois, com as séries que faltam. O treino planejado não muda.",
            in: app
        )
        attachScreenshot(named: "138-swap-picker-session-done", of: app)

        // An exercise created in the picker replaces too.
        searchPicker(for: "Supino Especial", in: app)
        let create = app.buttons["picker.empty.create"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "No + Criar in the picker")
        create.tap()
        let save = app.buttons["exerciseForm.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "The form did not open")
        tapFormChip("exerciseForm.group.chest", in: app)
        tapFormChip("exerciseForm.equipment.other", in: app)
        XCTAssertTrue(save.isEnabled, "Criar exercício is not enabled")
        save.tap()
        XCTAssertTrue(waitForToast("Supino Especial entrou nas séries que faltam", in: app), "No … entrou nas séries que faltam")
        XCTAssertTrue(app.textFields["picker.search"].waitForNonExistence(timeout: 10), "The picker did not close")
        // The old exercise keeps its set done, alone: finished, it closes into its row (1/1), as in the
        // prototype, and the new one comes right after it with the 2 sets left.
        XCTAssertEqual(exerciseMenus("session.exercise.menu", first: 2, in: app), ["Opções de Supino Reto (Halter)", "Opções de Supino Especial"])
        let oldRow = app.buttons
            .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "session.exercise.done", "Supino Inclinado (Halter), concluído"))
            .firstMatch
        XCTAssertTrue(oldRow.waitForExistence(timeout: 10), "The set done left the old exercise")
        let menus = app.buttons.matching(identifier: "session.exercise.menu")
        XCTAssertLessThan(menus.element(boundBy: 0).frame.minY, oldRow.frame.minY, "The old exercise is not after Supino Reto (Halter)")
        XCTAssertLessThan(oldRow.frame.maxY, menus.element(boundBy: 1).frame.minY, "Supino Especial is not right after the old exercise")
        XCTAssertTrue(waitForProgress("1 de 12 séries", in: app), "Progress: \(element("session.progress", in: app).label)")
        attachScreenshot(named: "142-swap-session-split", of: app)

        // A set of the new exercise (its first, after the 3 of Supino Reto), then Concluir: the history keeps both.
        checks(in: app).element(boundBy: 3).tap()
        XCTAssertTrue(checks(in: app).element(boundBy: 3).isSelected, "Set of Supino Especial not checked")
        saveSessionFromTheFinishSheet(in: app)
        openTab("Histórico", in: app)
        let card = app.descendants(matching: .any).matching(identifier: "history.session").element(boundBy: 0)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Session not in the history")
        card.tap()
        let detail = element("history.detail", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "Session detail not opened")
        let exercises = detail.descendants(matching: .any).matching(identifier: "history.detail.exercise")
        XCTAssertEqual(exercises.count, 2, "The history does not keep both exercises")
        XCTAssertTrue(exercises.element(boundBy: 0).staticTexts["Supino Inclinado (Halter)"].exists, "The old exercise is not in the history")
        XCTAssertTrue(exercises.element(boundBy: 1).staticTexts["Supino Especial"].exists, "The new exercise is not in the history")

        // The planned workout did not change.
        openTab("Treinos", in: app)
        openWorkout(named: "Push", in: app)
        XCTAssertTrue(app.buttons["Opções de Supino Reto (Barra)"].waitForExistence(timeout: 10), "The editor did not open")
        XCTAssertEqual(exerciseMenus("workout.exercise.menu", first: 2, in: app), [
            "Opções de Supino Reto (Barra)", "Opções de Supino Inclinado (Halter)",
        ])
        XCTAssertFalse(app.buttons["Opções de Supino Especial"].exists, "The planned workout changed")
    }

    @MainActor
    func testFinishedExerciseHasNoSwap() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: ["workout:Pull:Rosca Direta (Barra)|Barra Fixa (Pegada Aberta)"])
        startWorkout(named: "Pull", in: app)
        for index in 0..<3 {
            checks(in: app).element(boundBy: index).tap()
        }
        let done = app.buttons["session.exercise.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "The finished exercise did not close")
        done.tap()
        app.buttons["Opções de Rosca Direta (Barra)"].tap()
        XCTAssertTrue(app.buttons["Remover do treino"].waitForExistence(timeout: 10), "No ⋯ menu")
        XCTAssertTrue(app.buttons["Ver exercício"].exists, "No Ver exercício")
        XCTAssertFalse(swapItem(in: app).exists, "Substituir exercício offered for a finished exercise")
    }

    /// Taps a chip of the exercise form, bringing it above the form's bottom bar first.
    @MainActor
    private func tapFormChip(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let chip = app.buttons[identifier]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No chip \(identifier)", file: file, line: line)
        let save = app.buttons["exerciseForm.save"]
        var swipes = 0
        while swipes < 6, chip.frame.maxY > save.frame.minY - 60 {
            app.swipeUp(velocity: .slow)
            _ = waitUntilSettled(chip)
            swipes += 1
        }
        chip.tap()
        let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: chip)
        XCTAssertEqual(XCTWaiter().wait(for: [chosen], timeout: 10), .completed, "Chip \(identifier) not chosen", file: file, line: line)
    }
}
