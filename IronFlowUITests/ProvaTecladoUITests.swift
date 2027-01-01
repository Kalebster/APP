import XCTest

/// Only in prova-correcoes: the two keyboard failures of run 53098251283, many times in a row.
final class ProvaTecladoUITests: IronFlowUITestCase {
    private func log(_ text: String) {
        let line = String(format: "%.3f ", Date().timeIntervalSince1970) + "TESTE " + text + "\n"
        try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
        let path = "/tmp/ironflow-prova/app.log"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: URL(fileURLWithPath: path))
        }
    }

    /// Opened anew each time, with and without the wait in turn: the letters stayed on the first time past the limit.
    @MainActor
    func testNotaComESemEspera() throws {
        continueAfterFailure = true
        let long = String(repeating: "banco no furo ", count: 14) + "ab12"
        var failures = ["com": 0, "sem": 0]
        var opened = ["com": 0, "sem": 0]
        for launch in 1...36 {
            let kind = launch.isMultiple(of: 2) ? "com" : "sem"
            let app = launchOnTab(
                "Treinos",
                seed: ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)", "exercise-note:Supino Reto (Barra):\(long)"],
                extraArguments: kind == "sem" ? ["-prova-sem-espera"] : []
            )
            openWorkout(named: "Push", in: app)
            let menu = app.buttons.matching(identifier: "workout.exercise.menu").firstMatch
            let item = app.buttons["Editar nota"]
            guard menu.waitForExistence(timeout: 10) else { continue }
            menu.tap()
            guard item.waitForExistence(timeout: 10) else { continue }
            item.tap()
            let field = element("note.field", in: app)
            guard field.waitForExistence(timeout: 10), app.keyboards.firstMatch.waitForExistence(timeout: 20) else { continue }
            dismissKeyboardIntroductionIfShown(in: app)
            opened[kind, default: 0] += 1
            for round in 1...2 {
                field.typeText("34567890345678903456")
                if !waitUntilTrue({ field.value as? String == long }, timeout: 3) {
                    failures[kind, default: 0] += 1
                    log("nota \(kind) \(launch).\(round): holds \((field.value as? String)?.count ?? 0), ends with \((field.value as? String)?.suffix(8) ?? "")")
                }
            }
            log("nota \(kind) \(launch): done")
            app.terminate()
        }
        log("RESULTADO nota: aberta \(opened), falhas \(failures)")
        XCTAssertEqual(failures["com"], 0)
    }

    @MainActor
    func testTheOKAlwaysClosesTheKeyboard() throws {
        continueAfterFailure = false
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let app = launchOnTab("Treinos", seed: ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"], extraArguments: largest)
        startWorkout(named: "Push", in: app)
        let field = app.textFields.matching(identifier: "session.set.reps").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Sets not shown")
        let keyboard = app.keyboards.firstMatch
        var failures = 0
        for round in 1...45 {
            tap(field, in: app, until: { keyboard.exists }, "The field did not open the keyboard")
            let ok = app.buttons["OK"]
            XCTAssertTrue(ok.waitForExistence(timeout: 10), "No OK")
            _ = waitUntilSettled(ok)
            field.typeText("8")
            field.typeText(XCUIKeyboardKey.delete.rawValue)
            log("ok \(round): tap")
            ok.tap()
            if keyboard.waitForNonExistence(timeout: 5) {
                log("ok \(round): closed")
            } else {
                failures += 1
                log("ok \(round): STILL OPEN")
                ok.tap()
                log("ok \(round): second tap, \(keyboard.waitForNonExistence(timeout: 5) ? "closed" : "STILL OPEN")")
            }
        }
        log("ok: \(failures) de 45")
        XCTAssertEqual(failures, 0, "PROVA ok: \(failures) de 45")
    }
}
