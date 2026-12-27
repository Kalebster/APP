import XCTest

/// Temporary: the room between the field and the OK, from many places of the field before the keyboard.
final class MargemUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"
    private let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    private let middle = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]

    @MainActor
    private func sweep(_ name: String, _ fields: XCUIElementQuery, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        let screen = window.frame
        let origin = window.coordinate(withNormalizedOffset: .zero)
        let keyboard = app.keyboards.firstMatch
        // The keyboard and its OK take 344 points on these iPhones, 301 with the button Início.
        let expected = screen.maxY - (screen.height < 700 ? 277 : 344)
        var worst = CGFloat.infinity
        for step in 0..<9 {
            let wanted = expected + 22 + CGFloat(step) * 8
            var target: XCUIElement?
            for _ in 0..<7 {
                let all = fields.allElementsBoundByIndex.filter { $0.frame.height > 0 }
                guard let near = all.min(by: { abs($0.frame.maxY - wanted) < abs($1.frame.maxY - wanted) }) else { break }
                target = near
                let away = wanted - near.frame.maxY
                if abs(away) <= 2.5 { break }
                let from = screen.midY + 20
                let more: CGFloat = away > 0 ? 10 : -10
                origin.withOffset(CGVector(dx: 8, dy: from))
                    .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 8, dy: from + away + more)), withVelocity: .slow, thenHoldForDuration: 0.3)
            }
            guard let target else { print("MEDIDA|\(name)|sem campo"); continue }
            let before = target.frame
            target.tap()
            guard keyboard.waitForExistence(timeout: 8) else { print("MEDIDA|\(name)|\(before.maxY)|sem teclado"); continue }
            let field = app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
            _ = field.waitForExistence(timeout: 5)
            _ = waitUntilSettled(field, timeout: 5)
            let opened = field.frame
            let ok = app.buttons["OK"].frame
            print("MEDIDA|\(name)|campo x \(opened.minX)–\(opened.maxX)|OK x \(ok.minX)–\(ok.maxX)")
            if ok.minY - opened.maxY < -20 { attachScreenshot(named: "prova-coberto-\(name)-\(step)", of: app) }
            field.typeText("8")
            _ = waitUntilSettled(field, timeout: 5)
            let typed = field.frame
            field.typeText(XCUIKeyboardKey.delete.rawValue)
            worst = min(worst, ok.minY - opened.maxY, ok.minY - typed.maxY)
            print("MEDIDA|\(name)|antes \(before.maxY) alto \(before.height)|aberto \(opened.maxY)|folga \(ok.minY - opened.maxY) e \(ok.minY - typed.maxY)|OK \(ok.minY)|teclado \(keyboard.frame.minY)")
            app.buttons["OK"].tap()
            _ = keyboard.waitForNonExistence(timeout: 8)
        }
        print("MEDIDA|\(name)|PIOR \(worst)")
    }

    @MainActor
    private func session(_ size: [String], _ margin: Int, _ name: String) {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: size + ["-ui-margin", "\(margin)"])
        startWorkout(named: "Push", in: app)
        app.windows.firstMatch.swipeUp(velocity: .slow)
        sweep("treino \(name) \(margin)", app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    private func editor(_ size: [String], _ margin: Int, _ name: String) {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: size + ["-ui-margin", "\(margin)"])
        openWorkout(named: "Push", in: app)
        app.windows.firstMatch.swipeUp(velocity: .slow)
        sweep("editor \(name) \(margin)", app.textFields.matching(identifier: "workout.set.max"), in: app)
    }

    @MainActor
    private func corrigir(_ size: [String], _ margin: Int, _ name: String) {
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + size + ["-ui-margin", "\(margin)"])
        let session = app.buttons.matching(identifier: "history.session").firstMatch
        let menu = app.buttons["history.detail.menu"]
        tap(session, in: app, until: { menu.exists }, "The session did not open")
        let correct = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { correct.exists }, "The menu did not open")
        correct.tap()
        _ = element("history.correct", in: app).waitForExistence(timeout: 10)
        app.windows.firstMatch.swipeUp(velocity: .slow)
        sweep("corrigir \(name) \(margin)", app.textFields.matching(identifier: "history.correct.reps"), in: app)
    }

    @MainActor func testSessionLargest() { session(largest, 74, "maior") }
    @MainActor func testEditorLargest() { editor(largest, 74, "maior") }
    @MainActor func testCorrigirLargest() { corrigir(largest, 74, "maior") }
    @MainActor func testSessionStandard() { session([], 50, "padrão") }
    @MainActor func testEditorStandard() { editor([], 50, "padrão") }
    @MainActor func testCorrigirStandard() { corrigir([], 50, "padrão") }
}
