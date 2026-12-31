import XCTest

/// "Criar treino novo" from an exercise, with the editor of another workout open on the Treinos tab: the editor of the
/// new workout always opens.
final class NewWorkoutUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)"

    /// "Adicionar a um treino" and "Criar treino novo", from the screen of an exercise.
    @MainActor
    private func createFromTheExercise(_ name: String, in app: XCUIApplication) {
        let add = app.buttons["exercise.addToWorkout"]
        XCTAssertTrue(add.waitForExistence(timeout: 20), "The exercise did not open")
        let new = app.buttons["addToWorkout.new"]
        tap(add, in: app, until: { new.exists }, "Adicionar a um treino not shown")
        let field = app.textFields["workout.name.field"]
        tap(new, in: app, until: { field.exists }, "Criar treino novo did not ask for a name")
        field.tapAndWaitForKeyboardFocus()
        field.typeAndWait(name)
        app.buttons["workout.name.save"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 15), "The sheet of the name did not close")
    }

    /// From an exercise opened in the editor of another workout ("Ver exercício"); "‹ Treinos" then goes to the list,
    /// where the other workout keeps what was typed in it.
    @MainActor
    func testFromAnExerciseOpenedInTheEditorOfAnother() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        openWorkout(named: "Push", in: app)
        let weight = app.textFields.matching(identifier: "workout.set.weight").element(boundBy: 0)
        tapAboveTheTextAndWaitForFocus(of: weight)
        weight.typeAndWait("62")
        let show = app.buttons["Ver exercício"]
        tap(app.buttons.matching(identifier: "workout.exercise.menu").firstMatch, in: app, until: { show.exists }, "The ⋯ did not open")
        show.tap()
        createFromTheExercise("Peito", in: app)
        waitForEditor(of: "Peito", in: app)

        goBackFromEditor(in: app)
        openWorkout(named: "Push", in: app)
        XCTAssertTrue(weight.waitForValue("62"), "The editor left lost the load: \(String(describing: weight.value))")
    }

    /// From the Exercícios tab, with the editor of another workout left open on the Treinos tab.
    @MainActor
    func testFromTheExercisesWithAnEditorLeftOpen() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [push])
        openWorkout(named: "Push", in: app)
        scrollToBottom(in: app)
        let session = element("session.name", in: app)
        tap(app.buttons["workout.start"], in: app, until: { session.exists }, "The workout did not start")
        completeFirstSetAndFinishSession(in: app)
        let skip = app.buttons["planUpdate.skip"]
        if skip.waitForExistence(timeout: 5) {
            skip.tap()
        }
        openTab("Exercícios", in: app)
        app.descendants(matching: .any).matching(identifier: "exercises.card").firstMatch.tap()
        createFromTheExercise("Peito", in: app)
        waitForEditor(of: "Peito", in: app)
        XCTAssertTrue(app.buttons["workout.back"].exists, "The editor has no way back")
    }
}
