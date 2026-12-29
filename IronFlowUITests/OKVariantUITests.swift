import XCTest

/// PROVA (temporária): em "Corrigir treino", com séries por baixo do OK do teclado, qual desenho dele os testes (e o
/// VoiceOver) alcançam, e se o toque de verdade nele fecha o teclado.
final class OKVariantUITests: IronFlowUITestCase {
    private let ownExercise = "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack"

    @MainActor
    func testWhichOKIsWithinReach() {
        continueAfterFailure = true
        var measures: [String] = []
        for variant in 0...9 {
            let app = launchOnTab(
                "Histórico", seed: [ownExercise, "prototype-history-list"], extraArguments: prototypeNowArguments + ["-ok-variante", "\(variant)"]
            )
            let menu = app.buttons["history.detail.menu"]
            tap(app.buttons.matching(identifier: "history.session").firstMatch, in: app, until: { menu.exists }, "The session did not open")
            let correct = app.buttons["history.detail.correct"]
            tap(menu, in: app, until: { correct.exists }, "The ⋯ did not open")
            correct.tap()
            XCTAssertTrue(element("history.correct", in: app).waitForExistence(timeout: 10), "Corrigir not opened")
            let keyboard = app.keyboards.firstMatch
            let field = app.textFields.matching(identifier: "history.correct.reps").element(boundBy: 1)
            field.tap()
            let ok = app.buttons["OK"]
            guard keyboard.waitForExistence(timeout: 10), ok.waitForExistence(timeout: 10) else {
                measures.append("\(variant): sem teclado ou sem OK")
                app.terminate()
                continue
            }
            Thread.sleep(forTimeInterval: 2)
            let frame = ok.frame
            let isHittable = ok.isHittable
            let middle = CGPoint(x: frame.midX, y: frame.midY)
            var below: [String] = []
            for query in [app.buttons, app.textFields, app.staticTexts] {
                for item in query.allElementsBoundByIndex where item.frame.contains(middle) {
                    below.append("\(item.identifier.isEmpty ? item.label : item.identifier) \(item.isHittable ? "alcançável" : "não")")
                }
            }
            app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: middle.x, dy: middle.y)).tap()
            let closes = keyboard.waitForNonExistence(timeout: 5)
            measures.append("\(variant): alcançável \(isHittable), o toque fecha \(closes), em \(frame), no meio dele [\(below.joined(separator: "; "))]")
            app.terminate()
        }
        recordMeasurement("Medição: variantes do OK", measures.joined(separator: "\n"))
    }
}
