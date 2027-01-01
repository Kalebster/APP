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

    @MainActor
    func testNotaComEspera() throws {
        try checkTheNote([])
    }

    @MainActor
    func testNotaSemEspera() throws {
        try checkTheNote(["-prova-sem-espera"])
    }

    @MainActor
    private func checkTheNote(_ arguments: [String]) throws {
        continueAfterFailure = false
        let long = String(repeating: "banco no furo ", count: 14) + "ab12"
        let app = launchOnTab("Treinos", seed: ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)", "exercise-note:Supino Reto (Barra):\(long)"], extraArguments: arguments)
        openWorkout(named: "Push", in: app)
        let menu = app.buttons.matching(identifier: "workout.exercise.menu").firstMatch
        let item = app.buttons["Editar nota"]
        tap(menu, in: app, until: { item.exists }, "No Editar nota")
        item.tap()
        let field = element("note.field", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Nota do exercício not shown")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "The keyboard is not open")
        dismissKeyboardIntroductionIfShown(in: app)
        var failures = 0
        for round in 1...4 {
            field.typeText("3456789034")
            let kept = waitUntilTrue({ field.value as? String == long }, timeout: 3)
            if !kept {
                failures += 1
                log("nota \(round): holds \((field.value as? String)?.count ?? 0), ends with \((field.value as? String)?.suffix(8) ?? "")")
            } else {
                log("nota \(round): ok")
            }
        }
        log("nota \(arguments.isEmpty ? "com" : "sem") espera: \(failures) de 4")
        XCTAssertEqual(failures, 0, "PROVA nota: \(failures) de 4")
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
