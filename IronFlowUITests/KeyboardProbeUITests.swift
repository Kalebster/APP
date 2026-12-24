import UIKit
import XCTest

/// Temporary, only on the branch prova-teclado, never merged: where a field near the end of the list ends up, with
/// the keyboard and its OK, in the three screens that have that OK.
final class KeyboardProbeUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    @MainActor
    private func dragUp(in app: XCUIApplication) {
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: 200, dy: 700)).press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: 200, dy: 330)))
    }

    @MainActor
    private func measure(_ name: String, _ fields: XCUIElementQuery, in app: XCUIApplication) throws {
        for round in 1...2 {
            for _ in 0..<5 { dragUp(in: app) }
            var found = fields.allElementsBoundByIndex.last { $0.isHittable }
            for _ in 0..<4 where found == nil {
                let origin = app.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: 200, dy: 400)).press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: 200, dy: 560)))
                found = fields.allElementsBoundByIndex.last { $0.isHittable }
            }
            let target = try XCTUnwrap(found, "No field")
            let before = target.frame
            if round == 1 { image(name + " antes", in: app) }
            var taps = 0
            while taps < 3, !app.keyboards.firstMatch.exists {
                taps += 1
                target.tap()
                _ = app.keyboards.firstMatch.waitForExistence(timeout: 8)
                print("TECLADO|\(name)|\(round)|toque \(taps) em \(before)|teclado \(app.keyboards.firstMatch.exists)|agora \(target.frame)")
                if !app.keyboards.firstMatch.exists { image(name + " sem teclado \(taps)", in: app) }
            }
            XCTAssertTrue(app.keyboards.firstMatch.exists, "No keyboard")
            let field = app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 10), "No focus")
            func write(_ moment: String) {
                let ok = app.buttons["OK"].frame
                print("TECLADO|\(name)|\(round)|\(moment)|antes \(before.minY)-\(before.maxY)|campo \(field.frame.minY)-\(field.frame.maxY)|OK \(ok.minY)-\(ok.maxY)|teclado \(app.keyboards.firstMatch.frame.minY)|folga \(ok.minY - field.frame.maxY)")
            }
            write("aberto")
            if round == 1 { image(name + " aberto", in: app) }
            field.typeText("8")
            write("digitado")
            // Only here, in a probe: whether the list still moves by itself afterwards.
            _ = app.buttons["não existe"].waitForExistence(timeout: 4)
            write("4 s depois")
            if round == 1 { image(name + " digitado", in: app) }
            app.buttons["OK"].tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
        }
    }

    @MainActor
    private func image(_ name: String, in app: XCUIApplication) {
        let shot = app.screenshot().image
        let size = CGSize(width: shot.size.width, height: shot.size.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in shot.draw(in: CGRect(origin: .zero, size: size)) }
        let text = small.jpegData(compressionQuality: 0.6)?.base64EncodedString() ?? ""
        var index = text.startIndex
        while index < text.endIndex {
            let end = text.index(index, offsetBy: 3000, limitedBy: text.endIndex) ?? text.endIndex
            print("IMAGEM|\(name)|\(text[index..<end])")
            index = end
        }
    }

    @MainActor
    private func session(_ margin: String) throws {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: ["-probe-keyboard-margin", margin])
        startWorkout(named: "Push", in: app)
        try measure("treino \(margin)", app.textFields.matching(identifier: "session.set.reps"), in: app)
    }

    @MainActor
    private func editor(_ margin: String) throws {
        let app = launchOnTab("Treinos", seed: [push], extraArguments: ["-probe-keyboard-margin", margin])
        openWorkout(named: "Push", in: app)
        try measure("editor \(margin)", app.textFields.matching(NSPredicate(format: "identifier == 'workout.set.max'")), in: app)
    }

    @MainActor func testSession16() throws { try session("16") }
    @MainActor func testSession40() throws { try session("40") }
    @MainActor func testSession50() throws { try session("50") }
    @MainActor func testEditor16() throws { try editor("16") }
    @MainActor func testEditor50() throws { try editor("50") }

    @MainActor
    func testCorrection() throws {
        let app = launchOnTab("Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: ["-ui-now", "2026-10-16T00:00"])
        let row = app.buttons.matching(identifier: "history.session").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let menu = app.buttons["history.detail.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        let item = app.buttons["history.detail.correct"]
        tap(menu, in: app, until: { item.exists }, "The ⋯ did not open")
        item.tap()
        XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10))
        try measure("corrigir", app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH 'history.correct'")), in: app)
    }
}
