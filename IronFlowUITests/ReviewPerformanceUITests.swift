import XCTest

/// Only in the branch prova-revisao: what `PerformanceUITests` does not measure, with 3 years of training and without
/// any. The app writes each time to its log (`-ui-perf`); the CI shows them. The marks tell the memory apart.
final class ReviewPerformanceUITests: IronFlowUITestCase {
    private let seed = [
        "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Tríceps Corda (Polia)",
        "workout:Novidade:Supino Reto (Barra)|Supino Inclinado (Halter)|Rosca Martelo (Halter)",
    ]

    @MainActor
    func testTheOtherMoments() throws {
        continueAfterFailure = true
        for (name, years) in [("vazio", false), ("3anos", true)] {
            let store = "revisao-medida-\(name)"
            let perf = ["-ui-perf"] + (years ? [] : ["-ui-perf-empty"])
            let app = launchApp(seed: seed + (years ? ["training-years:3"] : []), extraArguments: ["-ui-store", store, "-ui-store-new"] + periodNowArguments + perf)
            XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 240), "O Início não apareceu")
            app.terminate()
            app.launchArguments = ["-ui-testing", "-ui-store", store] + periodNowArguments + perf
            for opening in 1...4 {
                app.launch()
                XCTAssertTrue(element("home.metric.bodyWeight", in: app).waitForExistence(timeout: 60))
                if opening < 4 {
                    RunLoop.current.run(until: Date().addingTimeInterval(3))
                    app.terminate()
                }
            }
            mark("\(name): app aberto no Início")
            go(through: app, years: years, name: name)
            app.terminate()
        }
    }

    @MainActor
    private func go(through app: XCUIApplication, years: Bool, name: String) {
        for _ in 0..<4 {
            for tab in ["Treinos", "Exercícios", "Histórico", "Ajustes", "Início"] { openTab(tab, in: app) }
        }
        mark("\(name): abas 4 vezes")
        openTab("Treinos", in: app)
        for workout in ["Push", "Novidade", "Push", "Novidade", "Push", "Novidade"] {
            startWorkout(named: workout, in: app)
            XCTAssertTrue(app.textFields.matching(identifier: "session.set.weight").firstMatch.waitForExistence(timeout: 20))
            if workout == "Novidade" { mark("\(name): treino com exercício nunca feito aberto") }
            discardSession(in: app)
        }
        // Typing and ✓ in the workout with the new exercise, then finished.
        startWorkout(named: "Novidade", in: app)
        let weights = app.textFields.matching(identifier: "session.set.weight"), reps = app.textFields.matching(identifier: "session.set.reps")
        for index in 0..<3 {
            weights.element(boundBy: index).tapAndWaitForKeyboardFocus()
            weights.element(boundBy: index).typeText("82,5")
            reps.element(boundBy: index).tapAndWaitForKeyboardFocus()
            reps.element(boundBy: index).typeText("10")
        }
        let unchecked = app.buttons.matching(NSPredicate(format: "identifier == %@ AND selected == false", "session.set.check"))
        for done in 1...4 {
            unchecked.firstMatch.tap()
            XCTAssertTrue(waitForLabel(of: element("session.progress", in: app), containing: "\(done) de "))
        }
        saveSessionFromTheFinishSheet(in: app)
        let skip = app.buttons["planUpdate.skip"]
        if skip.waitForExistence(timeout: 8) { skip.tap() }
        mark("\(name): treino concluído")

        openTab("Exercícios", in: app)
        for _ in 0..<3 {
            let search = app.textFields["exercises.search"]
            let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "exercises.card", "Supino Reto, ")).firstMatch
            if !card.exists {
                search.tapAndWaitForKeyboardFocus()
                search.typeText("supino reto\n")
            }
            XCTAssertTrue(card.waitForExistence(timeout: 20))
            card.tap()
            XCTAssertTrue(element("exercise.lastTime", in: app).waitForExistence(timeout: 30))
            app.buttons["exercise.back"].tap()
            XCTAssertTrue(card.waitForExistence(timeout: 20))
        }
        mark("\(name): tela do exercício 3 vezes")

        guard years else { return }
        openTab("Histórico", in: app)
        let months = app.buttons.matching(identifier: "history.month")
        let more = app.buttons["history.moreMonths"]
        scrollToBottom(in: app)
        if more.waitForExistence(timeout: 10) {
            // Each tap lists 4 more months; the button leaves with the oldest.
            var taps = 0
            while more.exists, taps < 12 {
                var swipes = 0
                while swipes < 8, more.exists, !more.isHittable { app.swipeUp(); swipes += 1 }
                guard more.exists, more.isHittable else { break }
                let before = months.count
                more.tap()
                taps += 1
                _ = waitUntilTrue({ months.count > before || !more.exists }, timeout: 20)
            }
            print("MARCA|\(name): \(taps) toques em Mostrar meses anteriores")
        }
        mark("\(name): Histórico com todos os meses listados")
        print("MARCA|\(name): \(months.count) meses na lista")
        for index in stride(from: min(months.count, 12) - 1, through: 0, by: -1) where months.element(boundBy: index).isHittable {
            months.element(boundBy: index).tap()
        }
        mark("\(name): vários meses abertos")
        for _ in 0..<4 { app.swipeUp() }
        for _ in 0..<4 { app.swipeDown() }
        mark("\(name): rolagem com vários meses abertos")
    }

    /// A line with the time, beside the memory the CI reads every second.
    @MainActor
    private func mark(_ text: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(2.5))
        let line = "MARCA|\(Int(Date().timeIntervalSince1970))|\(text)"
        print(line)
        let path = "/tmp/ironflow-revisao/marcas.log"
        try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-revisao", withIntermediateDirectories: true)
        if let handle = FileHandle(forWritingAtPath: path) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data((line + "\n").utf8))
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: path, contents: Data((line + "\n").utf8))
        }
    }
}
