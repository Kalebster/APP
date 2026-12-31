import XCTest

/// Only in the branch prova-revisao: a day of a person who starts with nothing, on a store on disk, each step with a
/// photo. A step that fails is written down and the day goes on from the app opened again.
final class ReviewDayUITests: IronFlowUITestCase {
    private let store = "revisao-dia"
    private var minutes = 0
    private var number = 0
    private var results: [String] = []

    /// Wednesday, 14 October 2026: each opening some minutes later than the one before.
    @MainActor
    private func arguments(new: Bool = false) -> [String] {
        let time = String(format: "2026-10-14T%02d:%02d", 12 + minutes / 60, minutes % 60)
        return ["-ui-testing", "-ui-store", store] + (new ? ["-ui-store-new"] : []) + ["-ui-now", time] + longToastArguments
    }

    @MainActor
    private func reopen(_ app: XCUIApplication, after more: Int = 15, new: Bool = false) {
        if app.state == .runningForeground || app.state == .runningBackground || app.state == .runningBackgroundSuspended { app.terminate() }
        if !new { minutes += more }
        app.launchArguments = arguments(new: new)
        app.launch()
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 40), "O Início não apareceu")
    }

    /// One step: its photo at the end, whatever happened, and a line in the log.
    @MainActor
    private func step(_ name: String, in app: XCUIApplication, photo: Bool = true, _ work: () throws -> Void) {
        number += 1
        let before = testRun?.totalFailureCount ?? 0
        let start = Date()
        XCTContext.runActivity(named: "Passo \(number): \(name)") { _ in
            do { try work() } catch { XCTFail("\(error)") }
        }
        if photo, app.state == .runningForeground {
            let slug = name.folding(options: .diacriticInsensitive, locale: Locale(identifier: "pt_BR")).lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
            attachScreenshot(named: String(format: "dia-%02d-%@", number, slug), of: app)
        }
        let failed = (testRun?.totalFailureCount ?? 0) - before
        let line = "PASSO|\(number)|\(name)|\(failed == 0 ? "ok" : "FALHOU (\(failed))")|\(Int(Date().timeIntervalSince(start))) s"
        results.append(line)
        print(line)
        if failed > 0 {
            print("TELA|\(number)|" + visible(in: app).joined(separator: " ¦ "))
            reopen(app)
        }
    }

    /// The texts and buttons on the screen, for the log of a step that failed.
    @MainActor
    private func visible(in app: XCUIApplication) -> [String] {
        guard app.state == .runningForeground, let screen = try? app.snapshot() else { return ["app fora da tela"] }
        var found: [String] = []
        func walk(_ node: any XCUIElementSnapshot) {
            if !node.label.isEmpty, screen.frame.intersects(node.frame), found.count < 80 {
                let id = node.identifier.isEmpty ? "" : "[\(node.identifier)] "
                let text = id + String(node.label.prefix(70)) + ((node.value as? String).map { " = \($0.prefix(30))" } ?? "")
                if !found.contains(text) { found.append(text) }
            }
            for child in node.children { walk(child) }
        }
        walk(screen)
        return found
    }

    /// The label, without ending the test when the element is not there.
    @MainActor private func text(_ element: XCUIElement) -> String { element.exists ? element.label : "(fora da tela)" }
    @MainActor private func buttons(_ id: String, _ app: XCUIApplication) -> XCUIElementQuery { app.buttons.matching(identifier: id) }
    @MainActor private func fields(_ id: String, _ app: XCUIApplication) -> XCUIElementQuery { app.textFields.matching(identifier: id) }
    @MainActor private func all(_ id: String, _ app: XCUIApplication) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }

    /// The session on screen, from the bar when it is minimized.
    @MainActor
    private func showSession(_ app: XCUIApplication) {
        guard !element("session.name", in: app).exists else { return }
        openTab("Treinos", in: app)
        openSessionFromTheBar(in: app)
        scrollToTop(in: app)
    }

    @MainActor
    private func fill(_ field: XCUIElement, _ text: String) {
        tapAboveTheTextAndWaitForFocus(of: field)
        let current = field.value as? String ?? ""
        let count = current == field.placeholderValue ? 0 : current.count
        if count > 0 { field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count)) }
        field.typeAndWait(text)
    }

    @MainActor
    private func closeKeyboard(_ app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists else { return }
        tap(app.buttons["OK"], in: app, until: { !keyboard.exists }, "O teclado não fechou")
    }

    @MainActor
    private func openMenu(of name: String, showing option: XCUIElement, in app: XCUIApplication) throws {
        let menu = app.buttons["Opções de \(name)"]
        try bringIntoReach(menu, in: app)
        tap(menu, in: app, until: { option.exists }, "O ⋯ de \(name) não abriu")
    }

    @MainActor
    private func waitForUndo(_ text: String, in app: XCUIApplication) -> Bool {
        let notice = all("undo", app).firstMatch
        return waitUntilTrue({ notice.exists && notice.staticTexts[text].exists }, timeout: 12)
    }

    @MainActor
    func testTheDayOfAPerson() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        let workout = "Peito e Tríceps"
        let progress = element("session.progress", in: app)

        step("Abrir sem nada", in: app) {
            reopen(app, new: true)
            XCTAssertTrue(element("home.today", in: app).label.contains("Nenhum treino criado"), "Hoje: \(element("home.today", in: app).label)")
        }
        step("Criar um treino", in: app) {
            openTab("Treinos", in: app)
            app.buttons["workouts.empty.create"].tap()
            let field = app.textFields["workout.name.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tapAndWaitForKeyboardFocus()
            field.typeAndWait(workout)
            app.buttons["workout.name.save"].tap()
            waitForEditor(of: workout, in: app)
        }
        step("Por quatro exercicios", in: app) {
            app.buttons["workout.addExercises"].firstMatch.tap()
            for name in ["Supino Reto", "Supino Inclinado", "Desenvolvimento", "Tríceps Corda"] {
                searchPicker(for: name, in: app)
                chooseInPicker(name, in: app)
            }
            let add = app.buttons["picker.add"]
            XCTAssertEqual(add.label, "Adicionar (4)")
            add.tap()
            XCTAssertTrue(add.waitForNonExistence(timeout: 10), "A escolha não fechou")
            XCTAssertTrue(waitForLabel(of: element("workout.summary", in: app), toBe: "4 exercícios · 12 séries"), "Resumo: \(element("workout.summary", in: app).label)")
            XCTAssertTrue(waitForToastToLeave(in: app))
        }
        // The names as the app writes them, with the equipment of each.
        let headers = all("workout.exercise", app)
        var names: [String] = []
        step("Ordenar", in: app) {
            try openMenu(of: headers.element(boundBy: 0).label.components(separatedBy: ",")[0], showing: app.buttons["Ordenar exercícios"], in: app)
            app.buttons["Ordenar exercícios"].tap()
            let rows = all("workout.ordering.exercise", app)
            XCTAssertTrue(rows.element(boundBy: 3).waitForExistence(timeout: 10), "Sem as 4 linhas de ordenar")
            let before = (0..<4).map { rows.element(boundBy: $0).label.components(separatedBy: ",")[0] }
            // The last one goes up one place, and comes in the third.
            app.buttons["Subir \(before[3])"].tap()
            XCTAssertTrue(waitForLabel(of: rows.element(boundBy: 2), containing: before[3]), "A ordem não mudou")
            attachScreenshot(named: "dia-04-ordenar-aberto", of: app)
            app.buttons["workout.ordering.done"].tap()
            XCTAssertTrue(app.buttons["workout.menu"].waitForExistence(timeout: 10))
            names = [before[0], before[1], before[3], before[2]]
        }
        if names.isEmpty { names = ["Supino Reto (Barra)", "Supino Inclinado (Barra)", "Tríceps Corda (Polia)", "Desenvolvimento (Barra)"] }
        print("NOMES|" + names.joined(separator: "|"))
        step("Juntar dois em bi-set", in: app) {
            if !element("workout.title", in: app).exists { openTab("Treinos", in: app); openWorkout(named: workout, in: app) }
            scrollToTop(in: app)
            let join = app.buttons["Juntar com o próximo"]
            try openMenu(of: names[0], showing: join, in: app)
            join.tap()
            XCTAssertTrue(all("workout.group", app).firstMatch.waitForExistence(timeout: 10), "Sem o rótulo do grupo")
            XCTAssertTrue(waitForToastToLeave(in: app))
        }
        step("Tipo, nota e descanso no treino", in: app) {
            if !element("workout.title", in: app).exists { openTab("Treinos", in: app); openWorkout(named: workout, in: app) }
            scrollToTop(in: app)
            let warmup = app.buttons["setType.warmup"]
            tap(buttons("workout.set.type", app).element(boundBy: 0), in: app, until: { warmup.exists }, "A folha do tipo não abriu")
            tap(warmup, in: app, until: { !warmup.exists }, "A folha do tipo não fechou")
            let note = app.buttons["Adicionar nota"]
            try openMenu(of: names[0], showing: note, in: app)
            note.tap()
            let field = element("note.field", in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
            dismissKeyboardIntroductionIfShown(in: app)
            field.typeText("Banco no furo 4")
            _ = waitUntilTrue({ (field.value as? String)?.count ?? 0 >= 13 }, timeout: 15)
            app.buttons["note.save"].tap()
            XCTAssertTrue(app.buttons["exercise.note"].waitForExistence(timeout: 10), "A nota não aparece no exercício")
            let rest = app.buttons["rest.option.90"]
            for index in 0..<2 {
                let capsule = buttons("workout.rest", app).element(boundBy: index)
                try bringIntoReach(capsule, in: app)
                tap(capsule, in: app, until: { rest.exists }, "O descanso não abriu")
                tap(rest, in: app, until: { !rest.exists }, "O descanso não fechou")
                XCTAssertTrue(waitForToastToLeave(in: app))
            }
            XCTAssertTrue(waitForToastToLeave(in: app))
        }
        step("Iniciar o treino", in: app) {
            if element("workout.title", in: app).exists { goBackFromEditor(in: app) } else { openTab("Treinos", in: app) }
            startWorkout(named: workout, in: app)
            XCTAssertTrue(waitForLabel(of: progress, containing: "0 de 12 séries"), "Progresso: \(text(progress))")
        }
        step("Digitar carga e repeticoes com virgula", in: app) {
            showSession(app)
            fill(fields("session.set.weight", app).element(boundBy: 0), "22,5")
            fill(fields("session.set.reps", app).element(boundBy: 0), "12")
            attachScreenshot(named: "dia-08-teclado-aberto", of: app)
            closeKeyboard(app)
            let check = buttons("session.set.check", app).element(boundBy: 0)
            tap(check, in: app, until: { check.isSelected }, "A série não foi marcada")
            XCTAssertTrue(waitForLabel(of: progress, containing: "1 de 12 séries"), "Progresso: \(text(progress))")
        }
        step("Primeira serie do segundo do bi-set", in: app) {
            showSession(app)
            let current = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "session.set.type", "atual")).firstMatch
            XCTAssertTrue(current.waitForExistence(timeout: 10), "Sem a série da vez")
            XCTAssertTrue(waitUntilSettled(current))
            let row = current.frame.midY
            @MainActor func field(_ id: String) -> XCUIElement? { fields(id, app).allElementsBoundByIndex.first { abs($0.frame.midY - row) < 14 } }
            fill(try XCTUnwrap(field("session.set.weight")), "30")
            let again = current.frame.midY
            let reps = fields("session.set.reps", app).allElementsBoundByIndex.first { abs($0.frame.midY - again) < 14 }
            fill(try XCTUnwrap(reps), "10")
            closeKeyboard(app)
            XCTAssertTrue(waitUntilSettled(current))
            let now = current.frame.midY
            let check = try XCTUnwrap(buttons("session.set.check", app).allElementsBoundByIndex.first { abs($0.frame.midY - now) < 14 })
            check.tap()
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 12 séries"), "Progresso: \(text(progress))")
            XCTAssertTrue(element("session.rest", in: app).waitForExistence(timeout: 10), "Sem descanso no fim da rodada (descanso do 2º exercício: \(buttons("workout.rest", app).count))")
        }
        step("Mudar o tipo de uma serie e o descanso dela", in: app) {
            showSession(app)
            scrollToTop(in: app)
            let drop = app.buttons["setType.dropset"]
            let second = buttons("session.set.type", app).element(boundBy: 2)
            tap(second, in: app, until: { drop.exists }, "A folha do tipo não abriu")
            tap(drop, in: app, until: { !drop.exists }, "A folha do tipo não fechou")
            XCTAssertTrue(waitForLabel(of: second, containing: "Drop set"), "Tipo: \(text(second))")
            let own = app.buttons["setType.rest"]
            tap(buttons("session.set.type", app).element(boundBy: 1), in: app, until: { own.exists }, "A folha do tipo não abriu")
            own.tap()
            let option = app.buttons["rest.option.180"]
            XCTAssertTrue(option.waitForExistence(timeout: 10))
            tap(option, in: app, until: { !option.exists }, "O descanso da série não fechou")
        }
        step("Minimizar e passar pelas abas", in: app) {
            showSession(app)
            app.buttons["session.minimize"].tap()
            let bar = app.buttons["session.bar"]
            for tab in ["Exercícios", "Histórico", "Ajustes", "Treinos"] {
                openTab(tab, in: app)
                XCTAssertTrue(bar.waitForExistence(timeout: 10), "Sem a barra em \(tab)")
            }
            openTab("Início", in: app)
            XCTAssertTrue(app.buttons["home.continue"].waitForExistence(timeout: 10), "Sem Continuar no Início")
        }
        step("Digitar e fechar o app no meio", in: app) {
            openTab("Treinos", in: app)
            showSession(app)
            // The second set of the first exercise, typed and not checked; the app goes away and is closed at once.
            fill(fields("session.set.weight", app).element(boundBy: 1), "25")
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
            app.terminate()
            reopen(app, after: 10)
            showSession(app)
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 12 séries"), "Progresso: \(text(progress))")
            XCTAssertEqual(fields("session.set.weight", app).element(boundBy: 0).value as? String, "22,5")
            XCTAssertEqual(fields("session.set.weight", app).element(boundBy: 1).value as? String, "25", "A carga digitada antes de fechar sumiu")
            XCTAssertTrue(app.buttons["exercise.note"].firstMatch.exists, "A nota do exercício sumiu")
        }
        step("Fechar o app a forca com o teclado aberto", in: app) {
            showSession(app)
            fill(fields("session.set.reps", app).element(boundBy: 1), "9")
            // Without going to the background first: as a crash or an empty battery.
            app.terminate()
            reopen(app, after: 5)
            showSession(app)
            let kept = fields("session.set.reps", app).element(boundBy: 1).value as? String
            print("OBSERVACAO|repetições digitadas sem sair do campo, app morto na hora: \(kept ?? "nada")")
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 12 séries"), "Progresso: \(text(progress))")
        }
        step("Substituir um exercicio", in: app) {
            showSession(app)
            let swap = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Substituir exercício")).firstMatch
            try openMenu(of: names[2], showing: swap, in: app)
            swap.tap()
            XCTAssertTrue(element("picker.title", in: app).waitForExistence(timeout: 10))
            searchPicker(for: "Tríceps Testa", in: app)
            pickerCard("Tríceps Testa", in: app).tap()
            let replace = app.buttons["choice.replace"]
            XCTAssertTrue(replace.waitForExistence(timeout: 10))
            replace.tap()
            let new = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Opções de Tríceps Testa")).firstMatch
            XCTAssertTrue(new.waitForExistence(timeout: 10), "O exercício não foi substituído")
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 12 séries"), "Progresso: \(text(progress))")
        }
        step("Apagar uma serie e desfazer", in: app) {
            showSession(app)
            scrollToTop(in: app)
            let row = all("session.set", app).element(boundBy: 2)
            XCTAssertTrue(waitUntilSettled(row))
            let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -(row.frame.width / 2 + 24), dy: 0)), withVelocity: 500, thenHoldForDuration: 0.1)
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 11 séries"), "Progresso: \(text(progress))")
            XCTAssertTrue(waitForUndo("Série 3 apagada", in: app), "Sem o Desfazer")
            attachScreenshot(named: "dia-15-desfazer-aberto", of: app)
            app.buttons["undo.button"].tap()
            XCTAssertTrue(waitForLabel(of: progress, containing: "2 de 12 séries"), "Desfazer não trouxe a série: \(text(progress))")
            XCTAssertTrue(waitForLabel(of: buttons("session.set.type", app).element(boundBy: 2), containing: "Drop set"), "A série voltou sem o tipo")
        }
        step("Concluir com nota", in: app) {
            showSession(app)
            let note = element("finish.note", in: app)
            tap(app.buttons["session.finish"], in: app, until: { note.exists }, "Concluir treino? não abriu")
            note.tapAndWaitForKeyboardFocus()
            dismissKeyboardIntroductionIfShown(in: app)
            note.typeText("Dormi mal, 5 h")
            _ = waitUntilTrue({ (note.value as? String)?.count ?? 0 >= 12 }, timeout: 15)
            attachScreenshot(named: "dia-16-concluir-aberto", of: app)
            print("RESUMO|\(element("finish.sets", in: app).label)|\(element("finish.volume", in: app).label)|\(element("finish.duration", in: app).label)|\(element("finish.notDone", in: app).label)")
            app.buttons["finish.save"].tap()
            XCTAssertTrue(element("session.name", in: app).waitForNonExistence(timeout: 15), "A sessão não fechou")
        }
        step("Atualizar o treino", in: app) {
            let apply = app.buttons["planUpdate.apply"]
            XCTAssertTrue(apply.waitForExistence(timeout: 15), "Atualizar o treino? não apareceu")
            let changes = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "planUpdate.change.")).allElementsBoundByIndex.map(\.label)
            print("MUDANCAS|" + changes.joined(separator: "|"))
            attachScreenshot(named: "dia-17-atualizar-aberto", of: app)
            apply.tap()
            XCTAssertTrue(apply.waitForNonExistence(timeout: 10), "A folha não fechou")
        }
        step("Inicio depois do treino", in: app) {
            openTab("Início", in: app)
            XCTAssertTrue(waitForToastToLeave(in: app))
            print("HOJE|\(element("home.today", in: app).label)")
        }
        step("Historico", in: app) {
            openTab("Histórico", in: app)
            let row = buttons("history.session", app)
            XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 10), "O treino não está no Histórico")
            XCTAssertEqual(row.count, 1, "Treinos no Histórico")
            print("LINHA|\(row.firstMatch.label)")
        }
        step("Detalhe do treino", in: app) {
            if !buttons("history.session", app).firstMatch.exists { openTab("Histórico", in: app) }
            buttons("history.session", app).firstMatch.tap()
            let sets = all("history.detail.set", app)
            XCTAssertTrue(sets.firstMatch.waitForExistence(timeout: 10), "O detalhe não abriu")
            let labels = sets.allElementsBoundByIndex.map(\.label)
            print("SERIES|" + labels.joined(separator: "|"))
            XCTAssertEqual(labels.count, 2)
            XCTAssertTrue(labels.first?.contains("22,5 kg × 12") == true, "Série 1: \(labels.first ?? "nada")")
        }
        step("Corrigir o treino", in: app) {
            if !app.buttons["history.detail.menu"].exists {
                openTab("Histórico", in: app)
                buttons("history.session", app).firstMatch.tap()
            }
            let item = app.buttons["history.detail.correct"]
            tap(app.buttons["history.detail.menu"], in: app, until: { item.exists }, "O ⋯ do detalhe não abriu")
            item.tap()
            let weight = fields("history.correct.weight", app).element(boundBy: 0)
            XCTAssertTrue(weight.waitForExistence(timeout: 10), "Corrigir não abriu")
            weight.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 0.5))
            weight.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "27,5")
            XCTAssertTrue(weight.waitForValue("27,5"), "Carga: \(String(describing: weight.value))")
            attachScreenshot(named: "dia-21-corrigir-aberto", of: app)
            app.buttons["OK"].tap()
            app.buttons["history.correct.save"].tap()
            let first = all("history.detail.set", app).firstMatch
            XCTAssertTrue(waitForLabel(of: first, containing: "27,5 kg × 12"), "Depois de corrigir: \(text(first))")
        }
        step("Evolucao do exercicio", in: app) {
            openTab("Exercícios", in: app)
            let search = app.textFields["exercises.search"]
            search.tapAndWaitForKeyboardFocus()
            search.typeText("supino inclinado")
            XCTAssertTrue(search.waitForValue("supino inclinado"))
            search.typeText("\n")
            let card = all("exercises.card", app).matching(NSPredicate(format: "label BEGINSWITH %@", "Supino Inclinado, ")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 10), "Sem o cartão do Supino Inclinado")
            card.tap()
            let last = element("exercise.lastTime", in: app)
            XCTAssertTrue(last.waitForExistence(timeout: 15), "Sem a última vez")
            print("ULTIMA|\(text(last))")
        }
        step("Montar a semana", in: app) {
            openTab("Treinos", in: app)
            let row = app.buttons["workouts.plan"]
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            row.tap()
            let today = element("plan.today", in: app)
            XCTAssertTrue(today.waitForExistence(timeout: 10), "A Programação semanal não abriu")
            today.tap()
            let option = app.buttons["plan.option.\(workout)"]
            XCTAssertTrue(option.waitForExistence(timeout: 10))
            tap(option, in: app, until: { !option.exists }, "A folha do dia não fechou")
            XCTAssertTrue(waitForLabel(of: today, containing: workout), "Hoje: \(text(today))")
        }
        step("Mover o treino de dia", in: app) {
            // The next week's Wednesday, with nothing done yet that day.
            app.terminate()
            app.launchArguments = ["-ui-testing", "-ui-store", store, "-ui-now", "2026-10-21T09:00"] + longToastArguments
            app.launch()
            let today = element("home.today", in: app)
            XCTAssertTrue(waitForLabel(of: today, containing: "programado para hoje"), "Hoje: \(text(today))")
            let item = app.buttons["Mover para outro dia"]
            tap(app.buttons["home.today.menu"], in: app, until: { item.exists }, "O ⋯ de hoje não abriu")
            item.tap()
            let friday = app.buttons["move.day.5"]
            XCTAssertTrue(friday.waitForExistence(timeout: 10))
            attachScreenshot(named: "dia-24-mover-aberto", of: app)
            tap(friday, in: app, until: { !friday.exists }, "A folha não fechou")
            XCTAssertTrue(waitForLabel(of: today, containing: "foi para sexta"), "Hoje: \(text(today))")
        }
        step("Criar um exercicio proprio", in: app) {
            openTab("Exercícios", in: app)
            app.buttons["exercises.new"].tap()
            let name = app.textFields["exerciseForm.name"]
            XCTAssertTrue(name.waitForExistence(timeout: 10))
            name.tapAndWaitForKeyboardFocus()
            name.typeText("Meu Supino da Garagem")
            if app.keyboards.firstMatch.exists { name.typeText("\n") }
            let save = app.buttons["exerciseForm.save"]
            for id in ["exerciseForm.group.chest", "exerciseForm.equipment.barbell"] {
                let chip = app.buttons[id]
                XCTAssertTrue(chip.waitForExistence(timeout: 10), "Sem \(id)")
                var swipes = 0
                while swipes < 6, chip.frame.maxY > save.frame.minY - 60 { app.swipeUp(velocity: .slow); swipes += 1 }
                tap(chip, in: app, until: { chip.isSelected }, "\(id) não foi escolhido")
            }
            attachScreenshot(named: "dia-25-exercicio-proprio-aberto", of: app)
            save.tap()
            XCTAssertTrue(save.waitForNonExistence(timeout: 15), "O formulário não fechou")
            let title = all("exercise.title", app).matching(NSPredicate(format: "label == %@", "Meu Supino da Garagem")).firstMatch
            XCTAssertTrue(title.waitForExistence(timeout: 20), "A tela do exercício não abriu")
        }
        step("Registrar o peso", in: app) {
            if app.buttons["exercise.back"].exists { app.buttons["exercise.back"].tap() }
            openTab("Início", in: app)
            let card = app.buttons["home.metric.bodyWeight"]
            card.tap()
            let field = app.textFields["metric.editor.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.99, dy: 0.5))
            field.typeAndWait("80,5")
            attachScreenshot(named: "dia-26-peso-aberto", of: app)
            app.buttons["metric.editor.save"].tap()
            XCTAssertTrue(waitForLabel(of: card, containing: "80,5"), "Peso: \(text(card))")
        }
        step("Segundo treino com a ultima vez", in: app) {
            openTab("Treinos", in: app)
            startWorkout(named: workout, in: app)
            let previous = all("session.set.previous", app).allElementsBoundByIndex.prefix(4).map(\.label)
            print("ULTIMA NA SESSAO|" + previous.joined(separator: "|"))
            let weights = fields("session.set.weight", app)
            print("CARGAS|" + (0..<3).map { "\(weights.element(boundBy: $0).value as? String ?? "nada") / \(weights.element(boundBy: $0).placeholderValue ?? "")" }.joined(separator: "|"))
            let check = buttons("session.set.check", app).element(boundBy: 0)
            tap(check, in: app, until: { check.isSelected }, "A série não foi marcada")
            saveSessionFromTheFinishSheet(in: app)
            let skip = app.buttons["planUpdate.skip"]
            if skip.waitForExistence(timeout: 5) { skip.tap() }
        }
        step("Fechar abrir e conferir tudo", in: app) {
            app.terminate()
            app.launchArguments = ["-ui-testing", "-ui-store", store, "-ui-now", "2026-10-21T20:00"] + longToastArguments
            app.launch()
            XCTAssertTrue(waitForLabel(of: app.buttons["home.metric.bodyWeight"], containing: "80,5"), "O peso sumiu")
            openTab("Histórico", in: app)
            let rows = buttons("history.session", app)
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
            XCTAssertEqual(rows.count, 2, "Treinos no Histórico")
            print("LINHAS|" + rows.allElementsBoundByIndex.map(\.label).joined(separator: "|"))
            openTab("Exercícios", in: app)
            print("EXERCICIOS|\(text(element("exercises.total", in: app)))")
            openTab("Treinos", in: app)
            openWorkout(named: workout, in: app)
            XCTAssertTrue(all("workout.group", app).firstMatch.waitForExistence(timeout: 10), "O bi-set sumiu do treino")
            XCTAssertTrue(app.buttons["exercise.note"].firstMatch.exists, "A nota sumiu do exercício")
            XCTAssertTrue(text(element("workout.summary", in: app)).hasPrefix("4 exercícios"), "Resumo: \(text(element("workout.summary", in: app)))")
        }
        recordMeasurement("Medição: o dia de uma pessoa", results.joined(separator: "\n"))
    }
}
