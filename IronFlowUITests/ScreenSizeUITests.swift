import XCTest

/// The screens and sheets of the app at the size of the iPhone the test runs on, at the default text size and at the
/// largest: each one from its start to its end (`ScreenCheck`), and the fields with the keyboard open. The CI runs it on
/// the three sizes it always tests (375 × 667, 402 × 874 and 440 × 956); the other iPhones and the iPhone Duo, in the
/// run started by hand with "tamanhos" (ios-ci.yml). At the prototype's today, with its history.
final class ScreenSizeUITests: IronFlowUITestCase {
    private let workouts = [
        "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)",
        "workout:Pull:Puxada Alta Aberta (Polia)|Rosca Direta (Barra)",
        "workout:Pernas:Agachamento Livre (Barra)|Leg Press 45° (Máquina)|Cadeira Extensora (Máquina)|Mesa Flexora (Máquina)|Stiff (Barra)",
    ]
    private let plan = ["plan:Push:1|5", "plan:Pull:2", "plan:Pernas:4"]
    private let body = ["weights:81.2@14|80.6@7|80@2", "profile:180:2300", "bmr:male:30:lose"]
    /// A note of two lines and a "bi-set" in Push, below the exercise whose set starts a rest.
    private let notesAndGroup = ["exercise-note:Supino Reto (Barra):Banco no furo 4 e pegada um dedo depois da marca", "group:Push:2-3"]
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    private enum TextSize: String {
        case standard = ""
        case largest = "-letra-maior"

        var arguments: [String] {
            self == .largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        }
    }

    @MainActor
    private func launch(_ tab: String, seed: [String], _ size: TextSize, extraArguments: [String] = []) -> (XCUIApplication, ScreenCheck) {
        let app = launchOnTab(tab, seed: seed, extraArguments: periodNowArguments + size.arguments + extraArguments)
        return (app, ScreenCheck(self, of: app, textSize: size.rawValue))
    }

    // MARK: - Início

    @MainActor
    private func goThroughTheHome(_ size: TextSize) throws {
        let (app, check) = launch("Início", seed: workouts + plan + body + ["prototype-history"], size)
        let menu = app.buttons["home.today.menu"]
        try check.open(menu, showing: app.buttons["Mover para outro dia"], "Opções do dia")
        try check.open(app.buttons["Mover para outro dia"], showing: app.buttons["move.cancel"], "Mover")
        try check.look(at: "mover")
        try check.close(app.buttons["move.cancel"], "Mover")

        try check.open(app.buttons["home.chooseWorkout"], showing: app.buttons["workoutPicker.cancel"], "Escolher treino")
        try check.look(at: "escolher-treino")
        try check.close(app.buttons["workoutPicker.cancel"], "Escolher treino")

        try check.open(app.buttons["home.metric.bodyWeight"], showing: app.buttons["metric.editor.save"], "Peso")
        try check.look(at: "peso")
        try check.lookAtTheKeyboard(of: "peso", in: app.textFields["metric.editor.field"], main: app.buttons["metric.editor.save"])
        try check.close(app.buttons["metric.editor.cancel"], "Peso")

        try check.open(app.buttons["home.metric.dailyCalorieGoal"], showing: app.buttons["metric.editor.bmr"], "Meta de calorias")
        try check.open(app.buttons["metric.editor.bmr"], showing: element("bmr.intro", in: app), "Calculadora")
        try check.look(at: "calculadora")
        try check.close(app.buttons["bmr.close"], "Calculadora")
        try check.close(app.buttons["metric.editor.cancel"], "Meta de calorias")

        try check.open(app.buttons["home.customize"], showing: app.buttons["customize.done"], "Personalizar")
        try check.look(at: "personalizar")
        try check.close(app.buttons["customize.done"], "Personalizar")

        try check.look(at: "inicio")
        check.finish("Início")
    }

    @MainActor
    func testTheHome() throws { try goThroughTheHome(.standard) }

    @MainActor
    func testTheHomeWithTheLargestText() throws { try goThroughTheHome(.largest) }

    // MARK: - Treinos, plano da semana e editor

    @MainActor
    private func goThroughTheWorkouts(_ size: TextSize) throws {
        let (app, check) = launch("Treinos", seed: workouts + plan + ["set-types:Push"] + notesAndGroup, size)
        try check.open(app.buttons["workouts.plan"], showing: app.buttons["plan.back"], "Plano da semana")
        try check.open(element("plan.day.6", in: app), showing: app.buttons["plan.sheet.cancel"], "Sábado")
        try check.look(at: "plano-dia")
        try check.close(app.buttons["plan.sheet.cancel"], "Sábado")
        try check.look(at: "plano")
        try check.close(app.buttons["plan.back"], "Plano da semana")

        let add = app.buttons["workouts.add"]
        try check.open(add, showing: app.buttons["workout.name.save"], "Novo treino")
        try check.lookAtTheKeyboard(of: "novo-treino", in: app.textFields["workout.name.field"], main: app.buttons["workout.name.save"])
        try check.close(app.buttons["workout.name.cancel"], "Novo treino")

        let card = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "workouts.card", "Push, ")).firstMatch
        try check.open(card, showing: element("workout.title", in: app), "Push")
        try check.open(app.buttons.matching(identifier: "workout.set.type").firstMatch, showing: app.buttons["setType.warmup"], "Tipo da série")
        try check.look(at: "tipo-da-serie")
        try check.open(app.buttons["setType.rest"], showing: app.buttons["ownRest.cancel"], "Descanso da série")
        try check.look(at: "descanso-da-serie")
        try check.close(app.buttons["rest.option.180"], "Descanso da série")
        try check.open(app.buttons["exercise.note"], showing: app.buttons["note.save"], "Nota do exercício")
        try check.lookAtTheKeyboard(of: "nota-do-exercicio", in: app.textViews["note.field"], main: app.buttons["note.save"])
        try check.close(app.buttons["note.cancel"], "Nota do exercício")
        try check.open(app.buttons.matching(identifier: "workout.rest").firstMatch, showing: app.buttons["rest.cancel"], "Descanso")
        // Two columns with the largest text, so "PADRÃO" stays on one line; three with the default one.
        XCTAssertEqual(app.buttons["rest.option.30"].frame.minY, app.buttons["rest.option.45"].frame.minY, accuracy: 1, "0:30 and 0:45 are not on the same row")
        XCTAssertEqual(app.buttons["rest.option.60"].frame.minY > app.buttons["rest.option.30"].frame.maxY, size == .largest, "The wrong number of columns")
        try check.look(at: "descanso")
        try check.close(app.buttons["rest.cancel"], "Descanso")
        try check.lookAtTheKeyboard(of: "editor", in: app.textFields.matching(identifier: "workout.set.max").element(boundBy: 1), main: nil)
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")

        try check.open(app.buttons["workout.addExercises"], showing: app.buttons["picker.add"], "Seletor")
        try check.look(at: "seletor")
        searchPicker(for: "Remada", in: app)
        let exercise = app.descendants(matching: .any).matching(identifier: "picker.card").firstMatch
        try check.open(exercise, showing: app.buttons["choice.close"], "Escolha")
        try check.look(at: "escolha")
        try check.close(app.buttons["choice.close"], "Escolha")
        try check.close(app.buttons["picker.cancel"], "Seletor")
        try check.look(at: "editor")
        try check.close(app.buttons["workout.back"], "Push")
        try check.look(at: "treinos")
        check.finish("Treinos")
    }

    @MainActor
    func testTheWorkouts() throws { try goThroughTheWorkouts(.standard) }

    @MainActor
    func testTheWorkoutsWithTheLargestText() throws { try goThroughTheWorkouts(.largest) }

    // MARK: - Treino em andamento

    @MainActor
    private func goThroughTheSession(_ size: TextSize) throws {
        let (app, check) = launch(
            "Treinos", seed: workouts + ["set-types:Push", "last-time:Push"] + notesAndGroup, size,
            extraArguments: ["-ui-notifications", "notDetermined"]
        )
        startWorkout(named: "Push", in: app)
        try check.open(app.buttons.matching(identifier: "session.set.type").firstMatch, showing: app.buttons["setType.warmup"], "Tipo da série")
        try check.look(at: "treino-tipo-da-serie")
        try check.close(app.buttons["setType.warmup"], "Tipo da série")
        try check.lookAtTheKeyboard(of: "treino", in: app.textFields.matching(identifier: "session.set.reps").element(boundBy: 1), main: app.buttons["session.finish"])
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")

        try check.open(app.buttons.matching(identifier: "session.set.check").firstMatch, showing: app.buttons["restAlert.decline"], "Aviso do descanso")
        try check.look(at: "aviso-do-descanso")
        try check.close(app.buttons["restAlert.decline"], "Aviso do descanso")

        try check.open(app.buttons["session.more"], showing: app.buttons["options.cancel"], "Opções do treino")
        try check.look(at: "treino-opcoes")
        try check.close(app.buttons["options.cancel"], "Opções do treino")
        try check.look(at: "treino")

        try check.open(app.buttons["session.finish"], showing: app.buttons["finish.save"], "Concluir treino?")
        try check.look(at: "concluir")
        try check.lookAtTheKeyboard(of: "concluir", in: app.textViews["finish.note"], whole: true, main: app.buttons["finish.save"])
        try check.close(app.buttons["finish.save"], "Concluir treino?")
        check.finish("Treino em andamento")
    }

    @MainActor
    func testTheSession() throws { try goThroughTheSession(.standard) }

    @MainActor
    func testTheSessionWithTheLargestText() throws { try goThroughTheSession(.largest) }

    // MARK: - Exercícios

    /// Searches `text` on the Exercícios tab, closes the keyboard and opens the first exercise found.
    @MainActor
    private func openExercise(_ text: String, in app: XCUIApplication, _ check: ScreenCheck) throws {
        let field = app.textFields["exercises.search"]
        XCTAssertTrue(try check.reach(field), "No search")
        field.tapAndWaitForKeyboardFocus()
        field.typeText(text)
        XCTAssertTrue(field.waitForValue(text, timeout: 15), "The search field holds \(String(describing: field.value))")
        field.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        let card = app.descendants(matching: .any).matching(identifier: "exercises.card").firstMatch
        try check.open(card, showing: element("exercise.title", in: app), text)
    }

    @MainActor
    private func goThroughTheExercises(_ size: TextSize) throws {
        let (app, check) = launch("Exercícios", seed: workouts + ["prototype-history"], size)
        try check.open(app.buttons["exercises.new"], showing: app.buttons["exerciseForm.save"], "Novo exercício")
        try check.lookAtTheKeyboard(of: "novo-exercicio", in: app.textFields["exerciseForm.name"], main: app.buttons["exerciseForm.save"])
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        try check.open(app.buttons["exerciseForm.primary"], showing: app.buttons["muscles.done"], "Músculos")
        try check.look(at: "musculos")
        try check.close(app.buttons["muscles.done"], "Músculos")
        try check.look(at: "novo-exercicio")
        try check.close(app.buttons["exerciseForm.cancel"], "Novo exercício")

        try openExercise("Supino Reto", in: app, check)
        try check.open(app.buttons["exercise.addToWorkout"], showing: app.buttons["addToWorkout.cancel"], "Adicionar a um treino")
        try check.look(at: "adicionar-a-um-treino")
        try check.close(app.buttons["addToWorkout.cancel"], "Adicionar a um treino")
        try check.look(at: "exercicio")
        try check.close(app.buttons["exercise.back"], "Supino Reto")
        let clear = app.buttons["exercises.search.clear"]
        XCTAssertTrue(try check.reach(clear), "No ✕ on the search")
        clear.tap()

        try openExercise("Leg Press", in: app, check)
        try check.open(element("exercise.machine", in: app), showing: app.buttons["machineTypes.done"], "Tipos de máquina")
        try check.look(at: "tipos-de-maquina")
        try check.close(app.buttons["machineTypes.done"], "Tipos de máquina")
        try check.close(app.buttons["exercise.back"], "Leg Press")
        XCTAssertTrue(try check.reach(clear), "No ✕ on the search")
        clear.tap()
        // The whole list last: from its end, more than a hundred exercises down, there is nothing to come back to.
        XCTAssertTrue(clear.waitForNonExistence(timeout: 10), "The search was not cleared")
        try check.look(at: "exercicios")
        check.finish("Exercícios")
    }

    @MainActor
    func testTheExercises() throws { try goThroughTheExercises(.standard) }

    @MainActor
    func testTheExercisesWithTheLargestText() throws { try goThroughTheExercises(.largest) }

    // MARK: - Histórico e Ajustes

    @MainActor
    private func goThroughTheHistory(_ size: TextSize) throws {
        let (app, check) = launch("Histórico", seed: [ownExercise, "prototype-history-list", "session-note:Dormi mal e o ombro incomodou na série 3"], size)
        try check.open(app.buttons["history.filter"], showing: app.buttons["history.filter.cancel"], "Filtrar")
        try check.look(at: "historico-filtro")
        try check.close(app.buttons["history.filter.cancel"], "Filtrar")

        try check.open(app.buttons["history.calendar"], showing: app.buttons["history.calendar.yearMode"], "Calendário")
        try check.look(at: "historico-mes")
        let year = app.buttons["history.calendar.yearMode"]
        try check.open(year, showing: app.buttons.matching(identifier: "history.calendar.yearMonth").firstMatch, "Ano")
        try check.look(at: "historico-ano")
        try check.close(app.buttons["history.calendar.close"], "Calendário")

        try check.open(app.buttons["history.customize"], showing: app.buttons["history.customize.done"], "Personalizar")
        try check.look(at: "historico-personalizar")
        try check.close(app.buttons["history.customize.done"], "Personalizar")
        try check.look(at: "historico")

        let menu = app.buttons["history.detail.menu"]
        try check.open(app.buttons.matching(identifier: "history.session").firstMatch, showing: menu, "Pernas")
        try check.look(at: "historico-treino")
        let correct = app.buttons["history.detail.correct"]
        try check.open(menu, showing: correct, "Opções do treino")
        try check.open(correct, showing: app.buttons["history.correct.cancel"], "Corrigir treino")
        try check.open(app.buttons.matching(identifier: "history.correct.setType").firstMatch, showing: app.buttons["history.correct.type.cancel"], "Série")
        try check.look(at: "corrigir-serie")
        try check.close(app.buttons["history.correct.type.cancel"], "Série")
        try check.lookAtTheKeyboard(
            of: "corrigir", in: app.textFields.matching(identifier: "history.correct.reps").element(boundBy: 1), main: app.buttons["history.correct.save"]
        )
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        try check.lookAtTheKeyboard(of: "corrigir-nota", in: app.textFields["history.correct.note"], atTheEnd: true, main: app.buttons["history.correct.save"])
        app.buttons["OK"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        try check.look(at: "corrigir")
        // At the end of the list. The bar of the iPhone Duo left with the title, and "Salvar" was cut beside it.
        XCTAssertTrue(app.buttons["history.correct.cancel"].isHittable, "\"Cancelar\" left with the list")
        XCTAssertGreaterThan(app.buttons["history.correct.save"].frame.width, 74, "\"Salvar\" is cut")
        try check.close(app.buttons["history.correct.cancel"], "Corrigir treino")

        openTab("Ajustes", in: app)
        try check.look(at: "ajustes")
        check.finish("Histórico e Ajustes")
    }

    @MainActor
    func testTheHistory() throws { try goThroughTheHistory(.standard) }

    @MainActor
    func testTheHistoryWithTheLargestText() throws { try goThroughTheHistory(.largest) }
}
