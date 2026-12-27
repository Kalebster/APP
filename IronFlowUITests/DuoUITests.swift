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
    /// What iOS takes at the side for the tabs and the clock.
    private let tabsWidth: CGFloat = 84

    private enum Fold: String {
        case closed = "fechado"
        case open = "aberto"
    }

    /// How many screenshots of each name this test already has: opened twice, the second is "…-aberto-2".
    private var attached: [String: Int] = [:]

    override func setUp() async throws {
        try await super.setUp()
        let hasHinge = await MainActor.run { DuoUITests.hinge != nil }
        try XCTSkipUnless(hasHinge, "Only on the iPhone Duo")
        // Open since a test that failed halfway, the iPhone would start the next one open.
        await MainActor.run { DuoUITests.setHinge(.closed) }
    }

    override func tearDown() async throws {
        // First the record of a failure, with the iPhone as it was.
        try await super.tearDown()
        await MainActor.run { DuoUITests.setHinge(.closed) }
    }

    /// The hinge of the iPhone Duo, nil on the others. Read by its name: naming its class, which only the Xcode 27 has,
    /// would keep all the interface tests from loading in the job of iOS 26.5, which runs them with the Xcode 26.6.
    @MainActor
    private static var hinge: NSObject? {
        let device = XCUIDevice.shared
        guard device.responds(to: NSSelectorFromString("hinge")) else { return nil }
        return device.value(forKey: "hinge") as? NSObject
    }

    /// iOS 27.2 of the simulator ignores it; 27.3 opens and closes the iPhone.
    @MainActor
    private static func setHinge(_ fold: Fold) {
        hinge?.setValue(fold == .open ? Double.pi : 0, forKey: "angle")
    }

    /// Opens or closes the iPhone and waits until the app has the size of the other screen: its window grows or shrinks
    /// there, so its frame has to be the same in three readings in a row.
    @MainActor
    private func turn(_ fold: Fold, _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        Self.setHinge(fold)
        let window = app.windows.firstMatch
        var frames: [CGRect] = []
        let isThere = waitUntilTrue({
            frames.append(window.frame)
            return (window.frame.width > columnWidth) == (fold == .open) && frames.count >= 3 && frames.suffix(3).allSatisfy { $0 == frames.last }
        }, timeout: 20)
        XCTAssertTrue(isThere, "The window is \(window.frame) with the iPhone \(fold.rawValue)", file: file, line: line)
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
        var upright: UIImage?
        // Black for a moment after the iPhone opens or closes.
        _ = waitUntilTrue({
            guard let image = XCUIScreen.screens.first?.screenshot().image else { return false }
            upright = UIGraphicsImageRenderer(size: image.size).image { _ in image.draw(at: .zero) }
            return !Self.isBlack(image)
        }, timeout: 10)
        guard let upright else { return }
        let attachment = XCTAttachment(image: upright)
        let title = "192-duo-\(name)-\(fold.rawValue)"
        let times = attached[title, default: 0] + 1
        attached[title] = times
        attachment.name = times == 1 ? title : "\(title)-\(times)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Whether nothing in `image` is lighter than the app's dark cards, looking at 64 × 64 points of it.
    private static func isBlack(_ image: UIImage) -> Bool {
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side)
        guard let picture = image.cgImage, let context = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return false }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: side, height: side))
        return pixels.allSatisfy { $0 < 60 }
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
        app.windows.firstMatch.swipeUp(velocity: .slow)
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

    /// The weight in its sheet, the name of an exercise on its own screen and the search of a tab.
    @MainActor
    func testWhatIsTypedStays() throws {
        let app = launchClosed("Início", seed: [push])
        app.windows.firstMatch.swipeUp()
        tap(app.buttons["home.metric.bodyWeight"], in: app, until: { app.textFields["metric.editor.field"].exists }, "The weight did not open")
        typeAndTurn("80,5", in: app.textFields["metric.editor.field"], "peso", app)
        tap(app.buttons["metric.editor.cancel"], in: app, until: { !app.buttons["metric.editor.cancel"].exists }, "The weight did not close")

        openTab("Exercícios", in: app)
        typeAndTurn("supino", in: app.textFields["exercises.search"], "busca", app)

        turn(.closed, app)
        tap(app.buttons["exercises.new"], in: app, until: { app.textFields["exerciseForm.name"].exists }, "Novo exercício did not open")
        typeAndTurn("Remada do", in: app.textFields["exerciseForm.name"], "novo-exercicio", app)
    }

    /// Over a screen pushed in a tab: the new name of a workout and the search of the exercises to add.
    @MainActor
    func testWhatIsTypedOverTheEditorStays() throws {
        let app = launchClosed("Treinos", seed: ["workout:Push:Supino Reto (Barra)"])
        openWorkout(named: "Push", in: app)
        let rename = app.buttons["Renomear treino"]
        tap(app.buttons["workout.menu"], in: app, until: { rename.exists }, "The menu did not open")
        let name = app.textFields["workout.name.field"]
        tap(rename, in: app, until: { name.exists }, "Renomear treino did not open")
        typeAndTurn(" pesado", toHold: "Push pesado", in: name, "renomear", app)
        let cancel = app.buttons["workout.name.cancel"]
        tap(cancel, in: app, until: { !cancel.exists }, "Renomear treino did not close")

        turn(.closed, app)
        let search = app.textFields["picker.search"]
        tap(app.buttons["workout.addExercises"], in: app, until: { search.exists }, "The picker did not open")
        typeAndTurn("remada", in: search, "adicionar-ao-treino", app)
    }

    /// Over the session: the search of the exercises to add.
    @MainActor
    func testWhatIsTypedOverTheSessionStays() throws {
        let app = launchClosed("Treinos", seed: ["workout:Push:Supino Reto (Barra)"])
        startWorkout(named: "Push", in: app)
        let search = app.textFields["picker.search"]
        tap(app.buttons["session.addExercise"], in: app, until: { search.exists }, "The picker did not open")
        typeAndTurn("remada", in: search, "adicionar-na-sessao", app)
    }

    /// Over the screen of an exercise: the name of the person's own version of it.
    @MainActor
    func testWhatIsTypedOverAnExerciseStays() throws {
        let app = launchClosed("Exercícios")
        let card = app.descendants(matching: .any).matching(identifier: "exercises.card").firstMatch
        let copy = app.buttons["Criar minha versão"]
        tap(card, in: app, until: { app.buttons["exercise.menu"].exists }, "The exercise did not open")
        tap(app.buttons["exercise.menu"], in: app, until: { copy.exists }, "The menu did not open")
        let name = app.textFields["exerciseForm.name"]
        tap(copy, in: app, until: { name.exists }, "Criar minha versão did not open")
        let start = try XCTUnwrap(name.value as? String)
        // At the end of the field, after the name.
        typeAndTurn(" meu", toHold: start + " meu", in: name, at: CGVector(dx: 0.95, dy: 0.5), "minha-versao", app)
    }

    /// The exercises chosen in "Montar treino" and the workout chosen in the filter of the Histórico, not applied yet.
    @MainActor
    func testWhatIsChosenStays() throws {
        let app = launchClosed("Exercícios", seed: [push, "last-time:Push"])
        let add = app.buttons["picker.add"]
        tap(app.buttons["exercises.build"], in: app, until: { add.exists }, "Montar treino did not open")
        searchPicker(for: "Remada Alta", in: app)
        chooseInPicker("Remada Alta", in: app)
        XCTAssertTrue(waitForLabel(of: add, toBe: "Continuar (1)"), "Not chosen: \(add.label)")
        for fold in [Fold.open, .closed] {
            turn(fold, app)
            XCTAssertTrue(waitForLabel(of: add, toBe: "Continuar (1)"), "\(fold.rawValue): the choice left: \(add.label)")
            attachScreen("montar-treino", fold)
        }
        tap(app.buttons["picker.cancel"], in: app, until: { !add.exists }, "Montar treino did not close")

        openTab("Histórico", in: app)
        let option = app.buttons.matching(identifier: "history.filter.option").firstMatch
        tap(app.buttons["history.filter"], in: app, until: { option.exists }, "The filter did not open")
        tap(option, in: app, until: { option.isSelected }, "The workout was not chosen")
        for fold in [Fold.open, .closed] {
            turn(fold, app)
            XCTAssertTrue(option.waitForExistence(timeout: 10) && option.isSelected, "\(fold.rawValue): the workout is not chosen anymore")
            attachScreen("filtro", fold)
        }
    }

    /// Types `text` with the iPhone closed and opens, closes and opens it with the keyboard there.
    @MainActor
    private func typeAndTurn(
        _ text: String, toHold held: String? = nil, in field: XCUIElement, at place: CGVector? = nil, _ name: String, _ app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let held = held ?? text
        turn(.closed, app)
        field.tapAndWaitForKeyboardFocus(at: place)
        dismissKeyboardIntroductionIfShown(in: app)
        field.typeAndWait(text, toHold: held)
        for fold in [Fold.open, .closed, .open] {
            turn(fold, app)
            XCTAssertTrue(field.waitForValue(held), "\(name), \(fold.rawValue): “\(held)” is now \(String(describing: field.value))", file: file, line: line)
            XCTAssertTrue(waitUntilSettled(field), "\(name), \(fold.rawValue): the field is out of reach", file: file, line: line)
            attachScreen("digitando-\(name)", fold)
        }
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
                // Beside the tabs, which iOS puts in a column of their own. `app.frame` is no measure here: it stays
                // upright, 669 × 951, with the window on its side.
                let room = app.windows.firstMatch.frame.width - tabsWidth
                recordMeasurement("Medição: \(tab) no Duo aberto", "\(piece) em \(frame), espaço de \(room)")
                XCTAssertLessThanOrEqual(frame.width, columnWidth, "\(tab): \(piece) is wider than the column: \(frame)")
                // The first workout is the left one of two side by side.
                let left = frame.minX - 16
                XCTAssertEqual(left, (room - columnWidth) / 2, accuracy: 1, "\(tab): \(piece) is not in the column in the middle: \(frame) in \(room)")
            }
            attachScreen("aba-\(tab)", .open)
        }
    }

    /// Open and beside another app (here, the iPhone's own Home Screen), each tab goes from its start to its end with
    /// nothing past the sides, covered or too small to touch.
    @MainActor
    func testBesideAnotherAppNothingIsCut() throws {
        let app = launchClosed("Treinos", seed: [push, "plan-today:Push", "last-time:Push"])
        turn(.open, app)
        let window = app.windows.firstMatch
        let whole = window.frame.width
        // As a person does: up from the bottom edge and to the left side.
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.998)).press(
            forDuration: 0.4, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)),
            withVelocity: .slow, thenHoldForDuration: 1.5
        )
        XCTAssertTrue(waitUntilTrue({ window.frame.width < whole * 0.6 }, timeout: 20), "The app still has \(window.frame.width) points of width")
        let check = ScreenCheck(self, of: app, textSize: "", keepsScreenshots: false)
        for (tab, name) in [("Início", "inicio"), ("Treinos", "treinos"), ("Exercícios", "exercicios"), ("Histórico", "historico"), ("Ajustes", "ajustes")] {
            openTab(tab, in: app)
            attachScreen("dividido-\(name)", .open)
            try check.look(at: "duo-dividido-\(name)")
        }
        check.finish("Duo ao lado de outro app")
    }
}
