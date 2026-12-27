import XCTest
import UIKit

/// The iPhone Duo opened and closed in the middle of the use: the session with the rest running and the keyboard open,
/// a sheet with a name half typed, a list scrolled. Nothing typed is lost, the list stays at its place and the clock and
/// the rest go on. Open, the content is a column in the middle. Only on the simulator of the iPhone Duo, in the run
/// started by hand with "tamanhos" (ios-ci.yml); on every other iPhone the tests are skipped.
final class DuoUITests: IronFlowUITestCase {
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)"

    /// The widest the content gets (`Theme.Metrics.contentColumnWidth`).
    private let columnWidth: CGFloat = 466

    private enum Fold: String {
        case closed = "fechado"
        case open = "aberto"
    }

    override func setUp() async throws {
        try await super.setUp()
        let hasHinge = await MainActor.run { DuoUITests.hasHinge }
        try XCTSkipUnless(hasHinge, "Only on the iPhone Duo")
        // Open since a test that failed halfway, the iPhone would start the next one open.
        await MainActor.run { DuoUITests.setHinge(.closed) }
    }

    override func tearDown() async throws {
        // First the record of a failure, with the iPhone as it was.
        try await super.tearDown()
        await MainActor.run { DuoUITests.setHinge(.closed) }
    }

    #if compiler(>=6.4)
    /// Opens the iPhone over what `start` left on screen; the script outside samples the app if it stops answering.
    @MainActor
    private func openOver(_ what: String, rest: Bool = false, _ start: (XCUIApplication) -> Void) {
        continueAfterFailure = false
        let app = launchClosed("Treinos", seed: [push, "plan-today:Push"] + (rest ? ["rest:Push:300"] : []), extraArguments: ["-ui-notifications", "authorized"])
        start(app)
        func mark(_ text: String) { try? Data(text.utf8).write(to: URL(fileURLWithPath: "/tmp/iron-passo.txt")) }
        defer { mark("fim") }
        print("PASSO|\(what): pronto, abrindo")
        mark("abrindo \(what)")
        turn(.open, app)
        mark("aberto \(what)")
        print("PASSO|\(what): aberto \(app.windows.firstMatch.frame)")
        attachScreen("trava-\(what)", .open)
        mark("fechando \(what)")
        turn(.closed, app)
        mark("fechado \(what)")
        print("PASSO|\(what): fechado")
        turn(.open, app)
        print("PASSO|\(what): aberto de novo")
    }

    @MainActor
    func testOpenOverTheSession() { openOver("treino") { startWorkout(named: "Push", in: $0) } }

    @MainActor
    func testOpenOverTheSessionWithRest() {
        openOver("treino-descanso", rest: true) { app in
            startWorkout(named: "Push", in: app)
            app.buttons.matching(identifier: "session.set.check").firstMatch.tap()
            XCTAssertTrue(element("session.rest.time", in: app).waitForExistence(timeout: 10))
        }
    }

    @MainActor
    func testOpenOverASheet() {
        openOver("folha") { app in
            openTab("Início", in: app)
            tap(app.buttons["home.chooseWorkout"], in: app, until: { app.buttons["Cancelar"].exists }, "No sheet")
        }
    }

    @MainActor
    func testOpenOverASheetWithTheKeyboard() {
        openOver("folha-teclado") { app in
            tap(app.buttons["workouts.add"], in: app, until: { app.textFields["workout.name.field"].exists }, "No sheet")
            dismissKeyboardIntroductionIfShown(in: app)
        }
    }

    @MainActor
    func testOpenWithTheKeyboardAndNoSheet() {
        openOver("busca-teclado") { app in
            openTab("Exercícios", in: app)
            app.textFields["exercises.search"].tapAndWaitForKeyboardFocus()
        }
    }
    #endif

    @MainActor
    private static var hasHinge: Bool {
        #if compiler(>=6.4)
        XCUIDevice.shared.hinge != nil
        #else
        false
        #endif
    }

    /// iOS 27.2 of the simulator ignores it; 27.3 opens and closes the iPhone.
    @MainActor
    private static func setHinge(_ fold: Fold) {
        #if compiler(>=6.4)
        XCUIDevice.shared.hinge?.angle = fold == .open ? .pi : 0
        #endif
    }

    /// Opens or closes the iPhone and waits until the app has the size of the other screen.
    @MainActor
    private func turn(_ fold: Fold, _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        Self.setHinge(fold)
        XCTAssertTrue(
            waitUntilTrue({ (app.frame.width > columnWidth) == (fold == .open) }, timeout: 20),
            "The app has \(app.frame.width) points of width with the iPhone \(fold.rawValue)", file: file, line: line
        )
    }

    /// The Exercícios, Treinos… tab with the iPhone closed.
    @MainActor
    private func launchClosed(_ tab: String, seed: [String] = [], extraArguments: [String] = []) -> XCUIApplication {
        let app = launchApp(seed: seed, extraArguments: extraArguments)
        turn(.closed, app)
        openTab(tab, in: app)
        return app
    }

    /// The screen in use, upright: the first of the two, closed or open (the other one is off and gives no image).
    @MainActor
    private func attachScreen(_ name: String, _ fold: Fold) {
        guard let image = XCUIScreen.screens.first?.screenshot().image else { return }
        let upright = UIGraphicsImageRenderer(size: image.size).image { _ in image.draw(at: .zero) }
        let attachment = XCTAttachment(image: upright)
        attachment.name = "192-duo-\(name)-\(fold.rawValue)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The seconds a clock shows ("Descanso, 1:24" → 84).
    @MainActor
    private func seconds(_ element: XCUIElement) -> Int? {
        guard let match = element.label.firstMatch(of: /(\d+):(\d{2})/), let minutes = Int(match.1), let seconds = Int(match.2) else { return nil }
        return minutes * 60 + seconds
    }

    // MARK: - In the middle of the use

    @MainActor
    func testTheSessionGoesOnWithTheRestAndTheKeyboard() throws {
        continueAfterFailure = false
        let app = launchClosed("Treinos", seed: [push, "rest:Push:300"], extraArguments: ["-ui-notifications", "authorized"])
        startWorkout(named: "Push", in: app)
        attachScreen("treino", .closed)
        app.buttons.matching(identifier: "session.set.check").firstMatch.tap()
        let rest = element("session.rest.time", in: app)
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "No rest")
        let restBefore = try XCTUnwrap(seconds(rest), "Rest: \(rest.label)")
        attachScreen("treino-descanso", .closed)

        turn(.open, app)
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "The rest left as the iPhone opened")
        let restOpen = try XCTUnwrap(seconds(rest), "Rest: \(rest.label)")
        XCTAssertLessThanOrEqual(restOpen, restBefore, "The rest started again")
        XCTAssertGreaterThan(restOpen, 0, "The rest is over")
        attachScreen("treino-descanso", .open)

        // Typing, near the end of the list: the field, its text and the keyboard stay.
        let loads = app.textFields.matching(identifier: "session.set.weight")
        app.swipeUp(velocity: .slow)
        let load = try XCTUnwrap(loads.allElementsBoundByIndex.last { $0.isHittable }, "No field in sight")
        let keyboard = app.keyboards.firstMatch
        tap(load, in: app, until: { keyboard.exists }, "The field did not open the keyboard")
        let focused = app.textFields.matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        XCTAssertTrue(focused.waitForExistence(timeout: 10), "No field with the focus")
        let place = focused.label
        focused.typeAndWait("42,5")
        attachScreen("treino-teclado", .open)
        for fold in [Fold.closed, .open, .closed] {
            turn(fold, app)
            let field = app.textFields.matching(NSPredicate(format: "label == %@ AND value == %@", place, "42,5")).firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 10), "\(fold.rawValue): “42,5” was lost in \(place)")
            XCTAssertTrue(waitUntilSettled(field), "\(fold.rawValue): the field being typed in is out of reach")
            attachScreen("treino-digitando", fold)
        }
        if app.buttons["OK"].exists {
            app.buttons["OK"].tap()
        }
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "Keyboard still shown")
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "The rest left")
        let restAfter = try XCTUnwrap(seconds(rest), "Rest: \(rest.label)")
        XCTAssertLessThanOrEqual(restAfter, restOpen, "The rest started again")
        XCTAssertTrue(element("session.progress", in: app).label.hasPrefix("1 de "), "Progress: \(element("session.progress", in: app).label)")
    }

    @MainActor
    func testASheetKeepsWhatWasTyped() throws {
        continueAfterFailure = false
        let app = launchClosed("Treinos", seed: [push])
        let field = app.textFields["workout.name.field"]
        tap(app.buttons["workouts.add"], in: app, until: { field.exists }, "Novo treino did not open")
        field.typeAndWait("Peito e om")
        dismissKeyboardIntroductionIfShown(in: app)
        attachScreen("novo-treino", .closed)
        for fold in [Fold.open, .closed, .open] {
            turn(fold, app)
            XCTAssertTrue(field.waitForExistence(timeout: 10), "\(fold.rawValue): the sheet closed")
            XCTAssertTrue(field.waitForValue("Peito e om"), "\(fold.rawValue): the name holds \(String(describing: field.value))")
            XCTAssertTrue(waitUntilSettled(app.buttons["workout.name.save"]), "\(fold.rawValue): Salvar out of reach")
            attachScreen("novo-treino", fold)
        }
        field.tapAndWaitForKeyboardFocus()
        app.buttons["workout.name.save"].tap()
        XCTAssertTrue(app.staticTexts["Peito e om"].firstMatch.waitForExistence(timeout: 10), "The workout was not created")
    }

    @MainActor
    func testAListStaysAtItsPlace() throws {
        continueAfterFailure = false
        let app = launchClosed("Exercícios")
        let cards = app.descendants(matching: .any).matching(identifier: "exercises.card")
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 10), "No exercises")
        for _ in 0..<3 { app.swipeUp() }
        func inSight() -> [String] {
            cards.allElementsBoundByIndex.filter { $0.isHittable }.map(\.label)
        }
        let before = inSight()
        attachScreen("exercicios", .closed)
        for fold in [Fold.open, .closed] {
            turn(fold, app)
            _ = waitUntilSettled(cards.firstMatch, timeout: 5)
            let now = inSight()
            attachScreen("exercicios", fold)
            recordMeasurement("Medição: lista no Duo \(fold.rawValue)", "antes: \(before.joined(separator: "; "))\nagora: \(now.joined(separator: "; "))")
            XCTAssertFalse(Set(before).isDisjoint(with: now), "\(fold.rawValue): the list left its place. Before \(before), now \(now)")
        }
    }

    // MARK: - Open

    /// Open, the content of each tab is a column in the middle, never wider than the closed iPhone.
    @MainActor
    func testOpenTheContentIsAColumnInTheMiddle() throws {
        let app = launchClosed("Treinos", seed: [push, "plan-today:Push", "last-time:Push"])
        turn(.open, app)
        for (tab, piece) in [
            ("Início", "home.week"), ("Treinos", "workouts.card"), ("Exercícios", "exercises.card"), ("Histórico", "history.session"), ("Ajustes", ""),
        ] {
            openTab(tab, in: app)
            if !piece.isEmpty {
                let card = app.descendants(matching: .any).matching(identifier: piece).firstMatch
                XCTAssertTrue(card.waitForExistence(timeout: 10), "\(tab): no \(piece)")
                let frame = card.frame
                recordMeasurement("Medição: \(tab) no Duo aberto", "\(piece) em \(frame), tela \(app.frame)")
                XCTAssertLessThanOrEqual(frame.width, columnWidth, "\(tab): \(piece) is wider than the column: \(frame)")
                XCTAssertEqual(frame.midX, app.frame.midX, accuracy: 30, "\(tab): \(piece) is not in the middle: \(frame) in \(app.frame)")
            }
            attachScreen("aba-\(tab)", .open)
        }
    }
}
