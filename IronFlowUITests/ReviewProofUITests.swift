import XCTest

/// Only in the branch prova-revisao: each test does what the review found in the code and says, in the log, what came
/// out of it. A test that fails here is the proof of what was found, not a broken test.
final class ReviewProofUITests: IronFlowUITestCase {
    private let two = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)"

    @MainActor private func checks(_ app: XCUIApplication) -> XCUIElementQuery { app.buttons.matching(identifier: "session.set.check") }
    @MainActor private func fields(_ id: String, _ app: XCUIApplication) -> XCUIElementQuery { app.textFields.matching(identifier: id) }
    private func say(_ text: String) { print("PROVA|\(text)") }

    /// The last ✓ of the first exercise tapped twice: only that set is done.
    @MainActor
    func test1DoubleTapOnTheLastCheckOfAnExercise() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two, "last-time:Push"])
        startWorkout(named: "Push", in: app)
        let progress = element("session.progress", in: app)
        say("começo: \(progress.label)")
        for done in 1...2 {
            checks(app).element(boundBy: done - 1).tap()
            XCTAssertTrue(waitForLabel(of: progress, containing: "\(done) de 6 séries"), "Progresso: \(progress.label)")
        }
        XCTAssertTrue(waitUntilSettled(checks(app).element(boundBy: 2)))
        // XCUITest's double tap has its second one 0.07 s later; a person's comes from 0.1 to 0.35 s later: 5 go through it.
        checks(app).element(boundBy: 2).tap(withNumberOfTaps: 5, numberOfTouches: 1)
        _ = waitUntilTrue({ !progress.label.contains("2 de 6") }, timeout: 5)
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        say("5 toques rápidos no último ✓ do exercício: \(progress.label)")
        attachScreenshot(named: "prova-1-toque-duplo-ultimo-check", of: app)
        XCTAssertTrue(progress.label.contains("3 de 6 séries"), "Depois do toque duplo: \(progress.label)")
    }

    /// A ✓ that is not the last, tapped twice: the set stays done.
    @MainActor
    func test2DoubleTapOnACheck() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two, "last-time:Push"])
        startWorkout(named: "Push", in: app)
        let progress = element("session.progress", in: app)
        XCTAssertTrue(waitUntilSettled(checks(app).element(boundBy: 0)))
        checks(app).element(boundBy: 0).tap(withNumberOfTaps: 4, numberOfTouches: 1)
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        say("4 toques rápidos no primeiro ✓: \(progress.label), descanso \(element("session.rest", in: app).exists)")
        attachScreenshot(named: "prova-2-toque-duplo-check", of: app)
        XCTAssertTrue(progress.label.contains("1 de 6 séries"), "Depois do toque duplo: \(progress.label)")
    }

    /// "Adicionar série" tapped twice: one set more, and nothing else.
    @MainActor
    func test3DoubleTapOnAddSet() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two, "last-time:Push"])
        startWorkout(named: "Push", in: app)
        let progress = element("session.progress", in: app)
        let add = app.buttons.matching(identifier: "session.addSet").firstMatch
        XCTAssertTrue(waitUntilSettled(add))
        add.tap(withNumberOfTaps: 4, numberOfTouches: 1)
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let sheet = app.buttons["setType.warmup"].exists
        say("4 toques rápidos em Adicionar série: \(progress.label), folha do tipo aberta \(sheet)")
        attachScreenshot(named: "prova-3-toque-duplo-adicionar", of: app)
        XCTAssertTrue(progress.label.contains("0 de 7 séries"), "Depois do toque duplo: \(progress.label)")
        XCTAssertFalse(sheet, "O segundo toque abriu a folha do tipo")
    }

    /// The load typed in the last set goes to the set added after it.
    @MainActor
    func test4AddedSetCopiesTheTypedLoad() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: ["workout:Push:Supino Reto (Barra)"])
        startWorkout(named: "Push", in: app)
        let weights = fields("session.set.weight", app)
        let last = weights.element(boundBy: 2)
        tapAboveTheTextAndWaitForFocus(of: last)
        last.typeAndWait("80")
        let add = app.buttons.matching(identifier: "session.addSet").firstMatch
        try bringIntoReach(add, in: app)
        add.tap()
        let new = weights.element(boundBy: 3)
        XCTAssertTrue(new.waitForExistence(timeout: 10), "A série não entrou")
        say("série nova depois de digitar 80 na última: valor \(new.value as? String ?? "nada"), sugestão \(new.placeholderValue ?? "nenhuma"); a última ficou com \(last.value as? String ?? "nada")")
        attachScreenshot(named: "prova-4-serie-nova-sem-carga", of: app)
        XCTAssertEqual(new.value as? String, "80", "A série nova não tem a carga digitada")
    }

    /// The tab tapped in the middle of "Corrigir treino": what was typed is still there, or the app asks.
    @MainActor
    func test5TabTappedWhileCorrecting() throws {
        continueAfterFailure = false
        let app = launchOnTab(
            "Histórico",
            seed: ["own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack", "prototype-history-list"],
            extraArguments: prototypeNowArguments
        )
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 10))
        session.tap()
        let correct = app.buttons["history.detail.correct"]
        tap(app.buttons["history.detail.menu"], in: app, until: { correct.exists }, "O ⋯ não abriu")
        correct.tap()
        let weight = fields("history.correct.weight", app).element(boundBy: 1)
        XCTAssertTrue(weight.waitForExistence(timeout: 10))
        weight.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
        weight.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "105")
        XCTAssertTrue(weight.waitForValue("105"))
        app.buttons["OK"].tap()
        let tab = app.tabBars.buttons["Histórico"]
        say("barra de abas durante a correção: \(tab.exists), tocável \(tab.exists && tab.isHittable)")
        guard tab.exists, tab.isHittable else { return }
        tab.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        let stays = element("history.correct", in: app).exists
        let asks = app.buttons["Descartar"].exists
        say("depois do toque na aba: correção na tela \(stays), pergunta \(asks), lista na tela \(app.buttons["history.filter"].exists)")
        attachScreenshot(named: "prova-5-aba-durante-correcao", of: app)
        XCTAssertTrue(stays || asks, "A correção digitada sumiu sem perguntar")
    }

    /// "Criar treino novo" from an exercise opened in the editor of another workout: the new workout's editor opens.
    @MainActor
    func test6NewWorkoutFromAnotherEditor() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        let show = app.buttons["Ver exercício"]
        tap(app.buttons.matching(identifier: "workout.exercise.menu").firstMatch, in: app, until: { show.exists }, "O ⋯ não abriu")
        show.tap()
        try createFromTheExercise(app)
        let title = element("workout.title", in: app)
        let opened = waitUntilTrue({ title.exists && title.label == "Peito" }, timeout: 12)
        say("caminho A, treino novo pelo exercício do editor: editor novo \(opened), título \(title.exists ? title.label : "nenhum"), tela do exercício \(element("exercise.title", in: app).exists)")
        attachScreenshot(named: "prova-6a-treino-novo", of: app)
        XCTAssertTrue(opened, "O editor do treino novo não abriu")
    }

    /// The same from the Exercícios tab, with the editor of another workout left open on the Treinos tab.
    @MainActor
    func test7NewWorkoutWithAnEditorLeftOpen() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two], extraArguments: longToastArguments)
        openWorkout(named: "Push", in: app)
        scrollToBottom(in: app)
        let session = element("session.name", in: app)
        tap(app.buttons["workout.start"], in: app, until: { session.exists }, "O treino não começou")
        completeFirstSetAndFinishSession(in: app)
        let skip = app.buttons["planUpdate.skip"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        openTab("Exercícios", in: app)
        app.descendants(matching: .any).matching(identifier: "exercises.card").firstMatch.tap()
        XCTAssertTrue(element("exercise.title", in: app).waitForExistence(timeout: 20))
        try createFromTheExercise(app)
        let title = element("workout.title", in: app)
        let opened = waitUntilTrue({ title.exists && title.label == "Peito" }, timeout: 12)
        say("caminho B, treino novo com um editor aberto: editor novo \(opened), título \(title.exists ? title.label : "nenhum"), aba Treinos \(app.tabBars.buttons["Treinos"].exists && app.tabBars.buttons["Treinos"].isSelected)")
        attachScreenshot(named: "prova-7-treino-novo", of: app)
        XCTAssertTrue(opened, "O editor do treino novo não abriu")
    }

    @MainActor
    private func createFromTheExercise(_ app: XCUIApplication) throws {
        let add = app.buttons["exercise.addToWorkout"]
        XCTAssertTrue(add.waitForExistence(timeout: 20))
        let new = app.buttons["addToWorkout.new"]
        tap(add, in: app, until: { new.exists }, "Adicionar a um treino não abriu")
        new.tap()
        let field = app.textFields["workout.name.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tapAndWaitForKeyboardFocus()
        field.typeAndWait("Peito")
        app.buttons["workout.name.save"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 15), "A folha do nome não fechou")
    }

    /// 0 repetitions typed, and then the type of the set opened: the app says what is wrong.
    @MainActor
    func test8InvalidValueAndTheTypeSheet() throws {
        continueAfterFailure = false
        let app = launchOnTab("Treinos", seed: [two])
        startWorkout(named: "Push", in: app)
        let reps = fields("session.set.reps", app).element(boundBy: 0)
        tapAboveTheTextAndWaitForFocus(of: reps)
        reps.typeAndWait("0")
        app.buttons.matching(identifier: "session.set.type").element(boundBy: 0).tap()
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        let alert = app.alerts.firstMatch.exists, sheet = app.buttons["setType.warmup"].exists
        say("0 repetições e abrir o tipo: aviso \(alert), folha do tipo \(sheet), campo \(reps.exists ? (reps.value as? String ?? "nada") : "fora")")
        attachScreenshot(named: "prova-8-valor-invalido", of: app)
        XCTAssertTrue(alert, "O valor inválido foi descartado sem aviso")
    }
}
