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
    @MainActor
    func testAProbe() throws {
        continueAfterFailure = true
        let app = launchClosed("Treinos", seed: [push, "plan-today:Push", "last-time:Push"])
        func say(_ when: String, _ names: [String]) {
            print("DUO|\(when)|app \(app.frame) janelas \(app.windows.allElementsBoundByIndex.map(\.frame)) orientacao \(XCUIDevice.shared.orientation.rawValue)")
            for name in names {
                let found = app.descendants(matching: .any).matching(identifier: name)
                print("DUO|\(when)|\(name) \(found.allElementsBoundByIndex.prefix(3).map(\.frame))")
            }
            for tab in ["Início", "Ajustes"] where app.buttons[tab].firstMatch.exists { print("DUO|\(when)|\(tab) \(app.buttons[tab].firstMatch.frame)") }
        }
        say("fechado", ["workouts.card", "tab.workouts.root"])
        turn(.open, app)
        say("aberto", ["workouts.card", "tab.workouts.root"])
        print("DUO|imagem \(XCUIScreen.screens.map { screen in screen == XCUIScreen.main }) \(String(describing: XCUIScreen.screens.first?.screenshot().image.imageOrientation.rawValue)) \(String(describing: XCUIScreen.screens.first?.screenshot().image.size))")
        for line in app.debugDescription.split(separator: "\n").prefix(130) { print("ARVORE|aberto|\(line)") }
        app.buttons["workouts.add"].tap()
        XCTAssertTrue(app.textFields["workout.name.field"].waitForExistence(timeout: 10))
        dismissKeyboardIntroductionIfShown(in: app)
        say("folha", ["workout.name.field", "workout.name.save"])
        attachScreen("prova-folha", .open)
        app.buttons["workout.name.cancel"].tap()
        XCTAssertTrue(app.textFields["workout.name.field"].waitForNonExistence(timeout: 10))
        app.descendants(matching: .any).matching(identifier: "workouts.card").firstMatch.tap()
        _ = app.textFields.firstMatch.waitForExistence(timeout: 10)
        say("editor", ["workout.back", "workout.title", "workout.addExercises", "workout.start"])
        attachScreen("prova-editor", .open)
        turn(.closed, app)
        attachScreen("prova-editor", .closed)
        turn(.open, app)
        app.terminate()
    }

    /// Another app beside this one, by the gesture from the bottom edge.
    @MainActor
    func testBesideAnotherApp() throws {
        continueAfterFailure = true
        let app = launchClosed("Treinos", seed: [push, "plan-today:Push", "last-time:Push"])
        turn(.open, app)
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        _ = settings.wait(for: .runningForeground, timeout: 10)
        app.activate()
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let window = app.windows.firstMatch
        for (n, target) in [CGVector(dx: 0.02, dy: 0.5), CGVector(dx: 0.98, dy: 0.5)].enumerated() {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.998))
                .press(forDuration: 0.4, thenDragTo: window.coordinate(withNormalizedOffset: target), withVelocity: .slow, thenHoldForDuration: 1.5)
            RunLoop.current.run(until: Date().addingTimeInterval(3))
            print("DUO|dividido \(n)|app \(app.frame) estado \(app.state.rawValue) ajustes \(settings.state.rawValue)")
            attachScreen("prova-dividido-\(n)", .open)
            for line in board.debugDescription.split(separator: "\n").filter({ $0.contains("label") || $0.contains("identifier") }).prefix(40) { print("PASSO|dividido \(n)|\(line)") }
            app.activate()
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
