import CoreGraphics
import UIKit
import XCTest

/// Highest brightness (0...1) a pixel of the app's background may have for the app to count as dark.
/// The dark background is about 0.05 and a light one is above 0.9, so there is a wide margin.
let darkBrightnessLimit: CGFloat = 0.3

/// Highest brightness (0...1) the space bar may have for the keyboard to count as dark. The keys of the
/// dark keyboard are gray, not black, so the background limit does not fit them: in CI the space bar
/// measured 0.25 on the app's keyboard and 1.00 on the light keyboard of the simulator's Settings app
/// (white keys). The limit lies between the two, with a wide margin on both sides.
let darkKeyBrightnessLimit: CGFloat = 0.6

/// Brightness (0...1) of the pixel at (`x`, `y`) of `image`, counted in pixels from its top left corner.
func pixelBrightness(of image: CGImage, x: Int, y: Int) -> CGFloat? {
    let x = min(max(x, 0), image.width - 1)
    let y = min(max(y, 0), image.height - 1)
    var pixel = [UInt8](repeating: 0, count: 4)
    guard let context = CGContext(
        data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    context.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
    return (CGFloat(pixel[0]) + CGFloat(pixel[1]) + CGFloat(pixel[2])) / (3 * 255)
}

/// The RGBA bytes of `rect` of `image`, in pixels from its top left corner.
func pixels(of image: CGImage, in rect: CGRect) -> [UInt8]? {
    let rect = rect.integral.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
    guard !rect.isEmpty, let cropped = image.cropping(to: rect) else { return nil }
    let width = cropped.width
    let height = cropped.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
        guard let context = CGContext(
            data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
    return drawn ? bytes : nil
}

/// Whether two areas of the same size look different: more than 8 pixels changed clearly in a color.
/// Two screenshots of a screen that does not change give the same pixels.
func pixelsDiffer(_ first: [UInt8], _ second: [UInt8]) -> Bool {
    guard first.count == second.count else { return true }
    var changed = 0
    for index in stride(from: 0, to: first.count, by: 4) {
        let red = abs(Int(first[index]) - Int(second[index]))
        let green = abs(Int(first[index + 1]) - Int(second[index + 1]))
        let blue = abs(Int(first[index + 2]) - Int(second[index + 2]))
        if max(red, green, blue) > 24 {
            changed += 1
            if changed > 8 {
                return true
            }
        }
    }
    return false
}

/// Launch arguments that keep each notice (toast) 15 s on screen instead of 2,5 or 4 s, a test hook of
/// Debug builds (`ToastDuration`). On a slow CI machine a test looked at the screen again only 9,6 s after
/// the tap that showed a notice, which was gone by then. Used by every test that checks a notice. A screenshot
/// that shows the notice (38, 93, 98, 101, 102 and 103) is taken while it is still there; one that was taken
/// without it is taken after `waitForToastToLeave`, so no screenshot changes.
let longToastArguments = ["-ui-toast-seconds", "15"]

/// The moment the tests that count by day, week or month start from (`AppClock`, a test hook of Debug
/// builds): the prototype's today (Friday, 16 October 2026), so their screenshots show the day of the
/// references, at noon, so no test crosses midnight, a Monday or the first of a month while it runs,
/// whatever the time of the CI machine.
let periodNowArguments = ["-ui-now", "2026-10-16T12:00"]

/// The moment of `periodNowArguments` as the app reads it, in the device's time zone: what a test that
/// counts by period compares with ("hoje", the day's number, the month's name), never the real date.
let periodNow: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: 16, hour: 12)) ?? .distantPast
}()

/// The prototype's today (16 October 2026, at its start, as its script's `H_TODAY`), for the screens
/// compared with it that read the prototype's history (`prototype-history`).
let prototypeNowArguments = ["-ui-now", "2026-10-16T00:00"]

/// A test class whose tests count by day, week or month ("hoje", "esta semana", "no mês"): every launch
/// starts at `periodNowArguments`, unless the test gives its own moment.
protocol CountsByPeriod {}

/// The base of every interface test. When a test fails it keeps the text of what was on the app's
/// screen, which the CI report prints: a failure message says which element was not found, and this
/// says what was there instead. Xcode attaches only the query that failed, not the screen.
class IronFlowUITestCase: XCTestCase {
    /// XCTest runs its asynchronous `tearDown` off the main actor, and a test case is not `Sendable`, so
    /// it cannot be sent to the main actor as it is. The screen is read there, and nothing else uses the
    /// test case meanwhile: the test has ended.
    private struct Handle: @unchecked Sendable {
        let testCase: IronFlowUITestCase
    }

    override func tearDown() async throws {
        let handle = Handle(testCase: self)
        await MainActor.run { handle.testCase.attachScreenHierarchyIfTheTestFailed() }
        try await super.tearDown()
    }
}

/// What every interface test needs: launching the app (on an in-memory store, with ready-made data
/// when a test only needs the data to exist), moving between tabs, finding elements, creating a
/// workout through the interface, running a session, and screenshots and measurements.
extension XCTestCase {
    // MARK: - Launching

    /// Launches the app on an in-memory store. `seed` lists what `-ui-seed` should create before the
    /// first screen (see `UITestSeed`); `extraArguments` are added to the launch arguments.
    @MainActor
    func launchApp(seed: [String] = [], extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        var arguments = ["-ui-testing"]
        if !seed.isEmpty {
            // Percent-encoded (ASCII only), so accented names reach the app as written; `UITestSeed` decodes it.
            let list = seed.joined(separator: ",")
            arguments += ["-ui-seed", list.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? list]
        }
        if self is CountsByPeriod, !extraArguments.contains("-ui-now") {
            arguments += periodNowArguments
        }
        app.launchArguments = arguments + extraArguments
        app.launch()
        return app
    }

    /// Launches the app on its first tab, Início, and waits for its header.
    @MainActor
    func launchOnHome(seed: [String] = [], extraArguments: [String] = []) -> XCUIApplication {
        let app = launchApp(seed: seed, extraArguments: extraArguments)
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 10), "Home not shown")
        return app
    }

    /// Launches the app and opens the tab with the given label ("Treinos", "Exercícios"...).
    @MainActor
    func launchOnTab(_ label: String, seed: [String] = [], extraArguments: [String] = []) -> XCUIApplication {
        let app = launchApp(seed: seed, extraArguments: extraArguments)
        openTab(label, in: app)
        return app
    }

    /// Opens a tab and waits until it is the selected one. The first tap right after the launch can be
    /// lost (seen in CI: the tab never opened and the first button of its screen was never found), so a
    /// tab that is still not selected is tapped again, up to three taps. On a machine short of capacity
    /// a single query of the tab took 13 to 22 s and both taps of a 5 + 10 s wait were lost (run
    /// 47457812845), so each new tap waits longer. Nothing waits when the first tap works. On the iPhone Duo closed,
    /// iOS puts the tabs in a column on the right, which is not a tab bar for the tests.
    @MainActor
    func openTab(_ label: String, in app: XCUIApplication) {
        let inTheBar = app.tabBars.buttons[label]
        let onTheSide = app.buttons[label].firstMatch
        XCTAssertTrue(waitUntilTrue({ inTheBar.exists || onTheSide.exists }, timeout: 10), "Tab '\(label)' not found")
        let tab = inTheBar.exists ? inTheBar : onTheSide
        for timeout: TimeInterval in [5, 15, 30] {
            tab.tap()
            if waitUntilSelected(tab, timeout: timeout) {
                return
            }
        }
        XCTFail("Tab '\(label)' did not open")
    }

    /// Opens the session from the "Treino em andamento" bar and waits for its screen. A tap a few seconds
    /// after the launch can be lost, as on the tabs (seen in CI: the app did not react to it, and 10 s later
    /// the bar was still on Treinos with nothing over it), so when the session has not opened in 5 s and
    /// the bar can still be tapped, it is tapped once more. Nothing waits when the first tap works.
    @MainActor
    func openSessionFromTheBar(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bar = app.buttons["session.bar"]
        let name = element("session.name", in: app)
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "Session bar not shown", file: file, line: line)
        bar.tap()
        if !name.waitForExistence(timeout: 5), bar.isHittable {
            bar.tap()
        }
        XCTAssertTrue(name.waitForExistence(timeout: 10), "Session not opened from the bar", file: file, line: line)
    }

    /// Taps a filter of the exercise list or picker (a group or equipment chip, or "Limpar filtros") and
    /// waits for its effect: the text of `effect` changing, or `effect` appearing or leaving. A tap can be
    /// lost on a slow machine, as on the tabs (main at 99d88c8, run 44635190069: Peito was tapped and the
    /// count never showed), so when after 5 s the text is the same and the filter's selection did not
    /// change either (the app never got the tap) it is tapped once more. The selection keeps a tap that
    /// came late from being undone: a second tap on an equipment chip unselects it. Nothing waits when
    /// the first tap works; the caller checks the result as before.
    @MainActor
    func tapFilter(_ filter: XCUIElement, changing effect: XCUIElement) {
        let before = effect.exists ? effect.label : nil
        let wasSelected = filter.isSelected
        filter.tap()
        let changed = before.map { NSPredicate(format: "exists == false OR label != %@", $0) } ?? NSPredicate(format: "exists == true")
        let expectation = XCTNSPredicateExpectation(predicate: changed, object: effect)
        if XCTWaiter().wait(for: [expectation], timeout: 5) != .completed, filter.exists, filter.isSelected == wasSelected {
            XCTContext.runActivity(named: "Tap lost: tapping the filter once more") { _ in
                filter.tap()
            }
        }
    }

    /// The region of each muscle chip of the group filters (Ajustar o treino na hora, parte 2): a muscle is
    /// shown only in its region's box, opened by a tap on the region.
    static let muscleRegions: [String: String] = [
        "chest": "trunk", "abs": "trunk",
        "back": "back", "upperBack": "back", "traps": "back", "lowerBack": "back",
        "shoulders": "arms", "biceps": "arms", "triceps": "arms", "forearms": "arms",
        "quadriceps": "legs", "hamstrings": "legs", "glutes": "legs", "adductors": "legs", "calves": "legs",
    ]

    /// The chip of a muscle (`chest`) of the list or picker with `prefix` ("exercises", "picker"), its region
    /// opened first when its box is not: a tap on the region, which also filters the whole region.
    @MainActor
    func muscleChip(_ muscle: String, prefix: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let chip = app.buttons["\(prefix).filter.\(muscle)"]
        guard let region = Self.muscleRegions[muscle] else { return chip }
        let regionChip = app.buttons["\(prefix).filter.region.\(region)"]
        XCTAssertTrue(regionChip.waitForExistence(timeout: 10), "No region \(region)", file: file, line: line)
        if !chip.exists {
            tapFilter(regionChip, changing: chip)
            XCTAssertTrue(chip.waitForExistence(timeout: 10), "\(muscle) not shown in its region", file: file, line: line)
        }
        return chip
    }

    /// Chooses a muscle (`chest`) of the list or picker with `prefix`, opening its region first, and waits
    /// until it is chosen; a lost tap is repeated once, as in `tapFilter`.
    @MainActor
    @discardableResult
    func chooseMuscle(_ muscle: String, prefix: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let chip = muscleChip(muscle, prefix: prefix, in: app, file: file, line: line)
        chip.tap()
        if !waitUntilSelected(chip, timeout: 5), !chip.isSelected {
            XCTContext.runActivity(named: "Tap lost: tapping the muscle once more") { _ in
                chip.tap()
            }
        }
        XCTAssertTrue(waitUntilSelected(chip, timeout: 10), "\(muscle) not chosen", file: file, line: line)
        return chip
    }

    @MainActor
    func waitUntilSelected(_ tab: XCUIElement, timeout: TimeInterval) -> Bool {
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: tab)
        return XCTWaiter().wait(for: [selected], timeout: timeout) == .completed
    }

    // MARK: - Finding and waiting

    /// Any element with this accessibility identifier.
    @MainActor
    func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    /// Any element whose accessibility label starts with `prefix`.
    @MainActor
    func element(labelStartingWith prefix: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// Waits until the tab bar is off the screen: hidden on the workout editor and the weekly plan, as in
    /// the model.
    @MainActor
    func waitForHiddenTabBar(in app: XCUIApplication, timeout: TimeInterval = 5) -> Bool {
        let hidden = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false OR hittable == false"),
            object: app.tabBars.buttons["Início"]
        )
        return XCTWaiter().wait(for: [hidden], timeout: timeout) == .completed
    }

    /// Waits until the element's label contains `text`.
    @MainActor
    func waitForLabel(of element: XCUIElement, containing text: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", text), object: element)
        // On a slow machine one reading alone took 9,3 s, and the time ended with the next one under way: what the
        // screen shows then still counts.
        return XCTWaiter().wait(for: [expectation], timeout: 10) == .completed || (element.exists && element.label.contains(text))
    }

    /// Waits for the notice at the top of the screen to read `text`, looking every tenth of a second. Every
    /// test that calls it keeps the notice 15 s (`longToastArguments`), so it waits up to 12 s, inside that
    /// time: on a slow CI machine one look at the screen took more than 5 s. The notice and its text are
    /// one query: reading the label after `exists` fails the test when the notice leaves in between.
    @MainActor
    func waitForToast(_ text: String, in app: XCUIApplication, timeout: TimeInterval = 12) -> Bool {
        let toast = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@", "toast", text)).firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if toast.exists {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < deadline
        return false
    }

    /// Waits until the notice on screen has gone: with `longToastArguments` a notice stays 15 s, so a test
    /// calls it before a screenshot that was taken without the notice when it lasted 2,5 or 4 s. The notice
    /// leaves the accessibility tree as it starts to fade out, and a screenshot taken then still showed it
    /// (seen in CI), so the wait ends only when its band of the screen no longer looks as it did with the
    /// notice and has stopped changing between two screenshots.
    @MainActor
    func waitForToastToLeave(in app: XCUIApplication) -> Bool {
        let toast = app.staticTexts.matching(identifier: "toast").firstMatch
        guard toast.exists else { return true }
        let band = CGRect(x: 0, y: toast.frame.minY - 12, width: app.frame.width, height: toast.frame.height + 24)
        guard let shown = screenPixels(of: app, in: band), toast.waitForNonExistence(timeout: 20) else { return false }
        var previous: [UInt8]?
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            guard let current = screenPixels(of: app, in: band) else { return false }
            if let previous, pixelsDiffer(current, shown), !pixelsDiffer(current, previous) {
                return true
            }
            previous = current
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return false
    }

    /// The RGBA bytes of `area` of the screen, in points, as the app's screenshot shows it.
    @MainActor
    func screenPixels(of app: XCUIApplication, in area: CGRect) -> [UInt8]? {
        guard let image = app.screenshot().image.cgImage, app.frame.width > 0 else { return nil }
        let scale = CGFloat(image.width) / app.frame.width
        return pixels(of: image, in: CGRect(x: area.minX * scale, y: area.minY * scale, width: area.width * scale, height: area.height * scale))
    }

    /// Waits until the element's label is exactly `label`.
    @MainActor
    func waitForLabel(of element: XCUIElement, toBe label: String, timeout: TimeInterval = 10) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
        // As in `waitForLabel(of:containing:)`: what the screen shows when the time ends still counts.
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed || (element.exists && element.label == label)
    }

    /// The button `label` of the confirmation whose title starts with `title`, once that confirmation is
    /// up and the menu item or sheet button that opened it, which often has the same name, is gone.
    @MainActor
    func confirmationButton(
        _ label: String,
        title: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        XCTAssertTrue(element(labelStartingWith: title, in: app).waitForExistence(timeout: 10), "Confirmation “\(title)” not shown", file: file, line: line)
        let buttons = app.buttons.matching(NSPredicate(format: "label == %@", label))
        let single = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 1"), object: buttons)
        XCTAssertEqual(XCTWaiter().wait(for: [single], timeout: 10), .completed, "Not one “\(label)” button: \(buttons.count)", file: file, line: line)
        return buttons.firstMatch
    }

    /// Taps the button of the confirmation on screen. A tap made while the question is still coming in can
    /// be lost (seen in CI on a slow machine: the question stayed, with its button), so it is made once more
    /// when the question and its button are still there after 5 s, as in `cancelDialog`.
    @MainActor
    func confirm(_ label: String, title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = confirmationButton(label, title: title, in: app, file: file, line: line)
        button.tap()
        if !element(labelStartingWith: title, in: app).waitForNonExistence(timeout: 5), button.exists {
            button.tap()
        }
    }

    /// Closes a confirmation dialog without confirming it. Depending on the system layout the dialog has a
    /// "Cancelar" button or is dismissed by tapping outside it (`tapOutside`). A tap made while the dialog was still
    /// coming in can be lost, so it is made once more when the dialog is still there after 5 s.
    @MainActor
    func cancelDialog(confirmLabel: String, in app: XCUIApplication) {
        let confirm = app.buttons[confirmLabel]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "Confirmation '\(confirmLabel)' not shown")
        let close = {
            let cancel = app.buttons["Cancelar"]
            if cancel.exists {
                cancel.tap()
            } else {
                self.tapOutside(confirm, in: app)
            }
        }
        close()
        if !confirm.waitForNonExistence(timeout: 5), confirm.exists {
            XCTContext.runActivity(named: "Tap lost: closing the confirmation once more") { _ in
                close()
            }
        }
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 10), "Confirmation not dismissed")
    }

    /// Taps outside the confirmation that has `button`, in the half of the screen it is not in: from iOS 27 on
    /// it can open beside the button it came from, up to the top of the screen.
    @MainActor
    func tapOutside(_ button: XCUIElement, in app: XCUIApplication) {
        let isAtTheTop = button.frame.midY < app.windows.firstMatch.frame.midY
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: isAtTheTop ? 0.92 : 0.08)).tap()
    }

    /// For a test that reads "today" from start to end: started less than `margin` before midnight on the
    /// simulator, it waits for the day to turn, so the day does not change halfway through it.
    @MainActor
    func waitForTheDayToTurnIfMidnightIsNear(margin: TimeInterval = 300) {
        let calendar = Calendar.current
        let now = Date()
        guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
              midnight.timeIntervalSince(now) < margin else { return }
        XCTContext.runActivity(named: "Waiting for midnight on the simulator, \(Int(midnight.timeIntervalSince(now))) s away") { _ in
            let turned = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in Date() >= midnight }, object: nil)
            XCTAssertEqual(XCTWaiter().wait(for: [turned], timeout: margin + 30), .completed, "The day did not turn")
        }
    }

    /// Closes the keyboard's one-time introduction to typing by sliding over the letters ("Speed up your
    /// typing…"), which covers the keys the first time a simulator shows the keyboard, by tapping its
    /// button. Does nothing when it is not shown; once closed, the simulator does not show it again. On a
    /// slow machine the first tap can be lost while the introduction is still coming in (main at 711820f,
    /// run 42393544305: still on screen 12 s after the tap), so the button is tapped again while the
    /// introduction stays, until it goes, for up to 30 s.
    @MainActor
    func dismissKeyboardIntroductionIfShown(in app: XCUIApplication) {
        let button = app.buttons.matching(NSPredicate(format: "label IN %@", ["Continue", "Continuar"])).firstMatch
        guard button.waitForExistence(timeout: 2) else { return }
        let deadline = Date().addingTimeInterval(30)
        repeat {
            if button.exists && button.isHittable {
                button.tap()
            }
            if button.waitForNonExistence(timeout: 5) {
                return
            }
        } while Date() < deadline
        XCTFail("The keyboard introduction did not close in 30 s")
    }

    /// Taps 15 points above the vertical center of a field, beside its text but inside a box 44 points
    /// tall, and waits until the field has keyboard focus: the whole box must respond, not only the text.
    @MainActor
    func tapAboveTheTextAndWaitForFocus(of field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: -15)).tap()
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
        XCTAssertTrue(XCTWaiter().wait(for: [focused], timeout: 10) == .completed, "A tap beside the text did not focus the field", file: file, line: line)
    }

    /// Ends typing with the keyboard's OK, which saves the field.
    @MainActor
    func tapOK(in app: XCUIApplication) {
        let ok = app.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 10), "Keyboard OK not shown")
        ok.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
    }

    /// Closes the keyboard with its OK at the largest text, where a touch held shows the OK larger and, as in iOS, does
    /// nothing else. On a slow machine the app took the end of a tap late and read it as one (run 53098251283, in the
    /// video of the failure), so there the OK is tapped again.
    @MainActor
    func closeKeyboardAtAnyTextSize(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let keyboard = app.keyboards.firstMatch
        tap(app.buttons["OK"], in: app, until: { !keyboard.exists }, "Keyboard still shown", file: file, line: line)
    }

    /// VoiceOver reads each field once: nothing but the text field carries its identifier (a tap gesture, or a touch
    /// area around the field, could add an element of its own, named like the field).
    @MainActor
    func assertOneElementPerField(_ identifiers: [String], in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for identifier in identifiers {
            let all = app.descendants(matching: .any).matching(identifier: identifier).count
            let fields = app.textFields.matching(identifier: identifier).count
            XCTAssertEqual(all, fields, "\(identifier): another element with the field's name", file: file, line: line)
        }
    }

    /// Checks that a field answers on at least `height` points, more than the ones it is drawn on: its area on the
    /// screen has them, and a tap on the first and on the last gives it the keyboard focus.
    @MainActor
    func assertAnswers(on height: CGFloat, _ field: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        for isTop in [true, false] {
            XCTAssertTrue(waitUntilSettled(field), "The field is not in place", file: file, line: line)
            let area = field.frame
            XCTAssertGreaterThanOrEqual(area.height, height - 0.5, "The field answers on \(area)", file: file, line: line)
            let y = isTop ? area.minY + 1 : area.maxY - 1
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: area.midX, dy: y)).tap()
            let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
            XCTAssertTrue(XCTWaiter().wait(for: [focused], timeout: 10) == .completed, "A tap at \(y) did not focus the field at \(area)", file: file, line: line)
            if isTop {
                tapOK(in: app)
            }
        }
        tapOK(in: app)
    }

    @MainActor
    func scrollToBottom(in app: XCUIApplication) {
        for _ in 0..<3 {
            app.swipeUp()
        }
    }

    @MainActor
    func scrollToTop(in app: XCUIApplication) {
        for _ in 0..<3 {
            app.swipeDown()
        }
    }

    /// Waits until `element` can be tapped and its frame is the same in three looks at the screen in a row,
    /// for up to `timeout` seconds. Each look reads the screen again, so it waits only as long as the
    /// element moves.
    @MainActor
    func waitUntilSettled(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        var frames: [CGRect] = []
        repeat {
            if element.exists, element.isHittable {
                frames.append(element.frame)
                if frames.count >= 3, frames.suffix(3).allSatisfy({ $0 == frames.last }) {
                    return true
                }
            } else {
                frames.removeAll()
            }
            // On a slow machine one reading alone took 14 s (run 51474294618): past the deadline, an element that
            // was in place in every reading so far still gets the readings that are missing.
        } while Date() < deadline || ((1..<3).contains(frames.count) && frames.allSatisfy { $0 == frames[0] })
        return false
    }

    /// Taps `element` and waits for what the tap does (`done`), as a person who taps again when nothing
    /// happened. Each tap waits first, up to 30 s (as long as one reading of the screen took on a simulator
    /// that had just booted), until the element is in place (the same frame in three readings in a row) and
    /// within reach: a tap on a sheet or menu still moving is the usual lost tap. When `done` has not come
    /// 10 s after a tap and the screen did not react (the element still there and within reach), it is
    /// tapped again, up to 3 taps, and each repeat is in the test log as "Toque repetido", so a tap the app
    /// needs twice shows in every run. When the screen reacted, `done` gets 10 s more, with no new tap. Seen
    /// in CI (main at 3b63b5e, run 48827084212, 375 pt): taps with no effect at all while the app answered
    /// every reading of the screen in about 1 s.
    @MainActor
    @discardableResult
    func tap(
        _ element: XCUIElement,
        in app: XCUIApplication,
        until done: () -> Bool,
        _ failure: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        for attempt in 1...3 {
            var frames: [CGRect] = []
            let deadline = Date().addingTimeInterval(30)
            while frames.count < 3 || frames.suffix(3).contains(where: { $0 != frames.last }) {
                // What the last tap does may come meanwhile, late: then there is no new tap.
                if attempt > 1, done() {
                    return true
                }
                // As in `waitUntilSettled`: past the deadline, an element that was in place in every reading so far still
                // gets the readings that are missing. On a slow machine each one took 5 to 16 s.
                guard Date() < deadline || ((1..<3).contains(frames.count) && frames.allSatisfy { $0 == frames[0] }) else {
                    XCTFail("\(failure) (\(element.description) not within reach and in place)", file: file, line: line)
                    return false
                }
                if element.exists, isWithinReach(element, in: app) {
                    frames.append(element.frame)
                } else {
                    frames.removeAll()
                }
            }
            if attempt == 1 {
                element.tap()
            } else {
                XCTContext.runActivity(named: "Toque repetido (\(attempt)º): \(failure)") { _ in element.tap() }
            }
            if waitUntilTrue(done, timeout: 10) {
                return true
            }
            if !(element.exists && isWithinReach(element, in: app)) {
                // The screen reacted (the element left or is covered) without what was expected yet.
                if waitUntilTrue(done, timeout: 10) {
                    return true
                }
                break
            }
        }
        XCTFail(failure, file: file, line: line)
        return false
    }

    /// Whether a tap can reach `element`: hittable, or with its middle out of the screen, where the tap
    /// scrolls it in first (the ▶ of a workout below the screen with the largest text).
    @MainActor
    private func isWithinReach(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        let frame = element.frame
        return element.isHittable || !app.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    /// Whether `condition` holds within `timeout` seconds, looking every tenth of a second and once more at
    /// the end.
    @MainActor
    func waitUntilTrue(_ condition: () -> Bool, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if condition() {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < deadline
        return condition()
    }

    /// Goes back from a pushed screen with the swipe from the left edge, as a person does. `back` is the
    /// screen's own "‹" button, which moves in with the screen and leaves with it. The swipe starts only
    /// once the screen has finished coming in (`back` can be tapped and stays in place): a swipe right
    /// after the push was not taken in CI (main at 68a5b1b, run 43960586107, the editor still open 10 s
    /// later). Should the screen still be there 5 s after the swipe, it swipes once more. The caller checks
    /// where it went back to.
    @MainActor
    func swipeBackFromTheEdge(closing back: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(back.waitForExistence(timeout: 10), "Back button not shown", file: file, line: line)
        XCTAssertTrue(waitUntilSettled(back), "The screen did not finish coming in", file: file, line: line)
        let window = app.windows.firstMatch
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: end)
        if !back.waitForNonExistence(timeout: 5), back.exists, back.isHittable {
            edge.press(forDuration: 0.05, thenDragTo: end)
        }
    }

    // MARK: - Workouts and sessions

    /// Creates a workout with the name sheet and waits for its editor.
    @MainActor
    func createWorkout(named name: String, in app: XCUIApplication) {
        let add = app.buttons["workouts.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 10), "Add workout button not found")
        add.tap()
        let field = app.textFields["workout.name.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Name field not found")
        field.tap()
        field.typeAndWait(name)
        app.buttons["workout.name.save"].tap()
        waitForEditor(of: name, in: app)
    }

    /// Opens the editor of the first workout on the Treinos list, from its card.
    @MainActor
    func openWorkout(named name: String, in app: XCUIApplication) {
        let card = app.buttons["workouts.card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Workout card not shown")
        // Right after the tab was chosen, a plain tap was lost (run 50146422833). The editor covers the list.
        tap(card, in: app, until: { !card.exists }, "The workout card did not open its editor")
        waitForEditor(of: name, in: app)
    }

    /// Waits for the editor of the workout `name`: its title reading `name`, found by one query. On a slow
    /// CI machine one reading of the screen took 9,5 s (run 42325279175), and a wait of 10 s for the title
    /// followed by another for its text failed with the right title already on screen. One query waiting
    /// up to 30 s covers such a reading and still returns as soon as the title is there.
    @MainActor
    func waitForEditor(of name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let title = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label == %@", "workout.title", name))
            .firstMatch
        if !title.waitForExistence(timeout: 30) {
            let shown = app.descendants(matching: .any).matching(identifier: "workout.title").firstMatch
            XCTFail(shown.exists ? "Editor title: \(shown.label)" : "Editor of '\(name)' did not open", file: file, line: line)
        }
    }

    /// In the workout editor on screen: goes back to the Treinos list with "‹ Treinos".
    @MainActor
    func goBackFromEditor(in app: XCUIApplication) {
        let back = app.buttons["workout.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10), "Back button not found")
        back.tap()
        XCTAssertTrue(app.buttons["workouts.add"].waitForExistence(timeout: 10), "Treinos list not shown")
    }

    /// In the workout editor on screen: deletes the workout from its ⋮ menu, confirming the question. A tap
    /// on the menu item made while the menu was still coming in can be lost (the menu closes and no
    /// question comes), so when the question is not there after 5 s the item is tapped once more, opening
    /// the menu again if it closed.
    @MainActor
    func deleteWorkoutFromEditor(in app: XCUIApplication) {
        let delete = app.buttons["Excluir treino"]
        let question = element(labelStartingWith: "Excluir “", in: app)
        app.buttons["workout.menu"].tap()
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "Delete option not found")
        delete.tap()
        if !question.waitForExistence(timeout: 5) {
            if !delete.exists {
                app.buttons["workout.menu"].tap()
                XCTAssertTrue(delete.waitForExistence(timeout: 10), "Delete option not found again")
            }
            // The question's own "Excluir treino" is not tapped here, should it have come in meanwhile.
            if !question.exists {
                delete.tap()
            }
        }
        confirm("Excluir treino", title: "Excluir “", in: app)
    }

    /// Chooses one exercise in the exercise picker on screen (the one of a workout or of a session), and
    /// confirms with "Adicionar": a base exercise searched by its name, with its combination chosen in the
    /// choice sheet (`equipment` and `variation` are the buttons' identifiers' ends, such as "cable" and
    /// "Aberta"; `nil` keeps the one the sheet opens on), or an exercise of the user's own (`isCustom`).
    @MainActor
    func pickExercise(_ name: String, equipment: String? = nil, variation: String? = nil, isCustom: Bool = false, in app: XCUIApplication) {
        searchPicker(for: name, in: app)
        chooseInPicker(name, equipment: equipment, variation: variation, isCustom: isCustom, in: app)
        app.buttons["picker.add"].tap()
    }

    /// Taps the card of `name` in the picker on screen and, for a base, chooses the combination in the choice
    /// sheet with "Escolher" (the sheet closes).
    @MainActor
    func chooseInPicker(_ name: String, equipment: String? = nil, variation: String? = nil, isCustom: Bool = false, in app: XCUIApplication) {
        let card = pickerCard(name, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Exercise '\(name)' not found in the picker")
        card.tap()
        guard !isCustom else { return }
        let choose = app.buttons["choice.choose"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10), "Choice sheet of '\(name)' not shown")
        chooseCombination(equipment: equipment, variation: variation, prefix: "choice", in: app)
        choose.tap()
        XCTAssertTrue(choose.waitForNonExistence(timeout: 10), "Choice sheet of '\(name)' not closed")
    }

    /// In the rows of a base exercise, on its screen (`prefix` "exercise") or in the choice sheet ("choice"):
    /// chooses the equipment (the raw value of its `LibraryEquipment`) and the grip or variation (its text)
    /// given, and waits for each to be chosen. One already chosen is not tapped.
    @MainActor
    func chooseCombination(
        equipment: String? = nil,
        variation: String? = nil,
        prefix: String = "exercise",
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let identifiers = [equipment.map { "\(prefix).equipment.\($0)" }, variation.map { "\(prefix).variation.\($0)" }]
        for identifier in identifiers.compactMap({ $0 }) {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "No \(identifier)", file: file, line: line)
            if !button.isSelected {
                tap(button, in: app, until: { button.isSelected }, "\(identifier) not chosen", file: file, line: line)
            }
        }
    }

    /// Types `text` in the search of the exercise picker on screen, replacing what it held, and closes the
    /// keyboard, as on the Exercícios tab: with every group in view, the cards start lower, near the keyboard
    /// and the bar at the bottom that rides on it.
    @MainActor
    func searchPicker(for text: String, in app: XCUIApplication) {
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Picker search field not found")
        let clear = app.buttons["picker.search.clear"]
        if clear.exists {
            clear.tap()
        }
        search.tapAndWaitForKeyboardFocus()
        search.typeText(text)
        XCTAssertTrue(search.waitForValue(text), "The search field holds \(String(describing: search.value))")
        search.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Keyboard still shown")
    }

    /// Waits up to 10 s for `element`, as without the largest text, and only then swipes the screen up, at
    /// most `maxSwipes` times, until it exists: with the largest text, the groups of the exercise lists,
    /// every one in view, take more than the screen, and the cards after them are drawn only once they are
    /// near. Waiting first keeps the list in place on a slow machine, where the cards take a few seconds.
    @MainActor
    func swipeUpUntilExists(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 12) {
        guard !element.waitForExistence(timeout: 10) else { return }
        var swipes = 0
        while swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
            if element.waitForExistence(timeout: 2) { return }
        }
    }

    /// The card of the exercise `name` (a base or an exercise of the user's own) in the exercise picker on
    /// screen. Its label starts with the name, followed by the group and the equipment.
    @MainActor
    func pickerCard(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons
            .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "picker.card", "\(name), "))
            .firstMatch
    }

    /// Starts a workout from its ▶ button on the Treinos tab and waits for the session screen.
    @MainActor
    func startWorkout(named name: String, in app: XCUIApplication) {
        let start = app.buttons["Iniciar \(name)"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), "No ▶ for '\(name)'")
        let session = element("session.name", in: app)
        tap(start, in: app, until: { session.exists }, "Session screen not shown")
    }

    /// In the session on screen: completes the first set and finishes it with "Concluir e salvar"; the
    /// sets left undone are not saved.
    @MainActor
    func completeFirstSetAndFinishSession(in app: XCUIApplication) {
        app.buttons.matching(identifier: "session.set.check").element(boundBy: 0).tap()
        saveSessionFromTheFinishSheet(in: app)
    }

    /// In the session on screen, with a set done: "Concluir", then "Concluir e salvar" in "Concluir treino?".
    @MainActor
    func saveSessionFromTheFinishSheet(in app: XCUIApplication) {
        app.buttons["session.finish"].tap()
        let save = app.buttons["finish.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "Concluir treino? not shown")
        save.tap()
        XCTAssertTrue(element("session.name", in: app).waitForNonExistence(timeout: 10), "Session screen not closed")
    }

    /// Discards the session on screen from "Opções do treino" (its ⋯), confirming the question.
    @MainActor
    func discardSession(in app: XCUIApplication) {
        app.buttons["session.more"].tap()
        let option = app.buttons["Descartar treino"]
        XCTAssertTrue(option.waitForExistence(timeout: 10), "No Descartar treino in Opções do treino")
        option.tap()
        confirmationButton("Descartar treino", title: "Descartar treino?", in: app).tap()
        XCTAssertTrue(element("session.name", in: app).waitForNonExistence(timeout: 10), "Session screen not closed")
    }

    /// Whether a text of 13 points semibold is whole at the largest text size: the room it takes on screen, `frame`,
    /// is no less than the text needs, in one line or in the lines it wraps in. A text cut with "…" reads the same
    /// to the tests as a whole one.
    @MainActor
    func isWholeWithTheLargestText(_ text: String, in frame: CGRect) -> Bool {
        let largest = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let size = UIFontMetrics(forTextStyle: .footnote).scaledValue(for: 13, compatibleWith: largest)
        let font = UIFont.systemFont(ofSize: size, weight: .semibold)
        let needed = NSAttributedString(string: text, attributes: [.font: font]).size().width
        let lines = max(1, (frame.height / font.lineHeight + 0.05).rounded(.down))
        recordMeasurement("Medição: \(text), com o maior texto", "precisa de \(Int(needed)), tem \(Int(frame.width)) em \(Int(lines)) linha(s)")
        // A line that wraps leaves its space out.
        return frame.width * lines >= needed - size / 3
    }

    // MARK: - Screenshots and measurements

    /// Attaches the hierarchy of the app's screen, as text, when the test that just ended has failed.
    /// The app is only asked for it while it is running, so a crash is not made worse by a second error.
    @MainActor
    func attachScreenHierarchyIfTheTestFailed() {
        guard (testRun?.totalFailureCount ?? 0) > 0 else { return }
        let app = XCUIApplication()
        let attachment = XCTAttachment(string: app.state == .runningForeground
            ? app.debugDescription
            : "The app was not on screen when the test ended (state \(app.state.rawValue)).")
        attachment.name = "App UI hierarchy (failed test)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Keeps a screenshot with the test result. Away from the iPhone 17 (402 pt), as in the jobs of the
    /// screen sizes, its name carries the width ("143-exercises-muscles-375"), and on iOS 26, in the job of
    /// that iOS, it ends in "-ios26", so the same test on each screen and iOS gives a screenshot of its own.
    @MainActor
    func attachScreenshot(named name: String, of app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        let width = Int(app.frame.width.rounded())
        var fullName = width == 402 ? name : "\(name)-\(width)"
        // The two iPhones of 375 points: the iPhone SE, shorter, carries its height too.
        if width == 375, app.frame.height < 700 { fullName += "x\(Int(app.frame.height.rounded()))" }
        if #unavailable(iOS 27.0) { fullName += "-ios26" }
        screenshot.name = fullName
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// Keeps a measured value with the test result. The CI report prints the attachments whose name
    /// starts with "Medição", so a measurement can be read even when the test passes.
    @MainActor
    func recordMeasurement(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Brightness (0...1) of the screen at (`x`, `y`), in points, as the app's screenshot shows it.
    @MainActor
    func brightness(of app: XCUIApplication, atX x: CGFloat, y: CGFloat) -> CGFloat? {
        guard let image = app.screenshot().image.cgImage else { return nil }
        let frame = app.frame
        guard frame.width > 0, frame.height > 0 else { return nil }
        let column = Int(x / frame.width * CGFloat(image.width))
        let row = Int(y / frame.height * CGFloat(image.height))
        return pixelBrightness(of: image, x: column, y: row)
    }

    /// Checks that the screen background is dark: samples the left margin, a quarter of the way down,
    /// and keeps the measured value and the limit with the result.
    @MainActor
    func assertScreenIsDark(_ app: XCUIApplication, _ description: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let image = app.screenshot().image.cgImage,
              let value = pixelBrightness(of: image, x: 4, y: image.height / 4) else {
            XCTFail("Could not measure the brightness of \(description)", file: file, line: line)
            return
        }
        recordMeasurement(
            "Medição: brilho do fundo (\(description))",
            String(format: "%.3f (limite %.2f)", value, darkBrightnessLimit)
        )
        XCTAssertLessThan(value, darkBrightnessLimit, "\(description) is not dark: brightness \(value)", file: file, line: line)
    }
}
