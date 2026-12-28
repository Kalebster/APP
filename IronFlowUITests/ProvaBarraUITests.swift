import XCTest

/// Temporary, only on the branch prova-1b2: "Corrigir treino" on the iPhone Duo with each way of the bar.
final class ProvaBarraUITests: IronFlowUITestCase {
    @MainActor
    private func fold(_ angle: Double) {
        let device = XCUIDevice.shared
        guard device.responds(to: NSSelectorFromString("hinge")) else { return }
        (device.value(forKey: "hinge") as? NSObject)?.setValue(angle, forKey: "angle")
    }

    @MainActor
    private func keep(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        var text = ""
        for id in ["history.correct.cancel", "history.correct.save", "history.correct.subtitle"] {
            let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
            text += " \(id)=\(element.exists ? "\(element.frame) toca=\(element.isHittable) \(element.label)" : "não existe")"
        }
        print("MEDIDA|\(name)|\(text)")
    }

    @MainActor
    private func go(_ n: Int, largest: Bool) throws {
        continueAfterFailure = true
        fold(0)
        let size = largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        let app = launchOnTab("Histórico", seed: ["own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack", "prototype-history-list"], extraArguments: periodNowArguments + size + ["-prova-barra", "\(n)"])
        let name = "b\(n)\(largest ? "-maior" : "")"
        let row = app.buttons.matching(identifier: "history.session").firstMatch
        for _ in 0..<12 where !(row.exists && row.isHittable && row.frame.maxY < app.windows.firstMatch.frame.maxY - 60) {
            app.windows.firstMatch.swipeUp(velocity: .slow)
        }
        row.tap()
        let menu = app.buttons["history.detail.menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20))
        app.windows.firstMatch.swipeUp()
        app.windows.firstMatch.swipeUp()
        menu.tap()
        let correct = app.buttons["history.detail.correct"]
        XCTAssertTrue(correct.waitForExistence(timeout: 20))
        correct.tap()
        let form = app.descendants(matching: .any).matching(identifier: "history.correct").firstMatch
        XCTAssertTrue(form.waitForExistence(timeout: 20))
        _ = waitUntilSettled(form)
        keep("\(name)-abre", app)
        scrollToTop(in: app)
        _ = waitUntilSettled(form)
        keep("\(name)-topo", app)
        app.windows.firstMatch.swipeUp()
        _ = waitUntilSettled(form)
        keep("\(name)-rolado", app)
        if !largest {
            scrollToTop(in: app)
            app.textFields.matching(identifier: "history.correct.reps").element(boundBy: 1).tap()
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 20)
            _ = waitUntilSettled(app.keyboards.firstMatch)
            keep("\(name)-teclado", app)
            app.buttons["OK"].tap()
            _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 10)
        }
        fold(.pi)
        _ = waitUntilTrue({ app.windows.firstMatch.frame.width > 700 }, timeout: 30)
        _ = waitUntilSettled(form)
        keep("\(name)-aberto", app)
        app.windows.firstMatch.swipeUp()
        _ = waitUntilSettled(form)
        keep("\(name)-aberto-rolado", app)
        fold(0)
    }

    @MainActor func test1() throws { try go(1, largest: false) }
    @MainActor func test2() throws { try go(2, largest: false) }
    @MainActor func test3() throws { try go(3, largest: false) }
    @MainActor func test4() throws { try go(4, largest: false) }
    @MainActor func test5() throws { try go(5, largest: false) }
    @MainActor func test2Maior() throws { try go(2, largest: true) }
    @MainActor func test3Maior() throws { try go(3, largest: true) }
    @MainActor func test4Maior() throws { try go(4, largest: true) }
    @MainActor func test5Maior() throws { try go(5, largest: true) }
}
