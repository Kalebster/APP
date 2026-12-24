import XCTest

/// The app with 3 years of training (`training-years:3`: 624 sessions and 14 560 sets, and a body
/// weight a week) on a store on disk: its opening, the Início and the Histórico from their tabs, the
/// scrolling of both, the Histórico filtered, the calendar's year, and the ✓ and the typing in a session.
/// The same moments are measured on a store without sessions (`-ui-perf-empty`), so what the 3 years add is
/// told apart from what the simulator and the build take by themselves, on the same machine: the openings
/// alternate, five of each, one without data and one with the 3 years in turn. The Início is scrolled 6 times
/// in each of them, so a machine that stops for a moment spoils one measure of five and not the only one; the
/// last of each goes on through the other moments. The app measures each moment itself and, launched with
/// `-ui-perf`, writes it to its log (`PerformanceTrace`); the CI job "Desempenho com 3 anos" builds it
/// optimized, reads the log, shows the numbers and fails when what the 3 years add is above twice the limits
/// (`ci/performance.py`). This test only goes through the moments, as a person would, and checks that each
/// screen shows its data. It runs only in that job, never in the parts of the interface tests.
final class PerformanceUITests: IronFlowUITestCase, CountsByPeriod {
    /// The workout of the session, with exercises of the 3 years, so the column ÚLTIMA has values.
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Tríceps Corda (Polia)"
    /// The openings measured of each store.
    private let openings = 5

    @MainActor
    func testThreeYearsOfTraining() throws {
        continueAfterFailure = false

        // Both stores are written first, at launches that are not measured: one with only the workout, and
        // one with the 3 years.
        let empty = "perf-empty-\(UUID().uuidString.prefix(8))"
        let withoutData = launchApp(seed: [push], extraArguments: ["-ui-store", empty, "-ui-store-new", "-ui-perf", "-ui-perf-empty"])
        XCTAssertTrue(element("home.header", in: withoutData).waitForExistence(timeout: 30), "Início not shown")
        withoutData.terminate()
        let store = "perf-\(UUID().uuidString.prefix(8))"
        let app = launchApp(seed: [push, "training-years:3"], extraArguments: ["-ui-store", store, "-ui-store-new", "-ui-perf"])
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 180), "Início not shown after writing the 3 years")
        app.terminate()

        let probe = [String]()
        let emptyArguments = ["-ui-testing", "-ui-store", empty, "-ui-perf", "-ui-perf-empty"] + probe + periodNowArguments
        let arguments = ["-ui-testing", "-ui-store", store, "-ui-perf"] + probe + periodNowArguments
        for opening in 1...openings {
            open(withoutData, with: emptyArguments)
            touchTheGlass(of: withoutData)
            scrollTheHome(of: withoutData)
            withoutData.terminate()
            open(app, with: arguments)
            touchTheGlass(of: app)
            scrollTheHome(of: app)
            app.terminate()
        }
    }

    /// Opens the app on its store, as a person does from the Home Screen, until the Início shows its data.
    @MainActor
    private func open(_ app: XCUIApplication, with arguments: [String]) {
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 30), "Início not shown")
        XCTAssertTrue(element("home.metric.bodyWeight", in: app).waitForExistence(timeout: 10), "Indicators not shown")
    }

    /// Where the glass buttons are and, with PROBE_WARM, a first touch on one before the scrollings, which leaves
    /// it sideways and so does nothing.
    @MainActor
    private func touchTheGlass(of app: XCUIApplication) {
        for name in ["home.chooseWorkout", "home.startFree", "home.today.menu"] {
            let button = app.buttons[name]
            print("BOTAO \(name) \(button.exists ? "\(button.frame)" : "não há")")
        }
        guard ProcessInfo.processInfo.environment["PROBE_WARM"] == "1" else { return }
        let start = app.buttons["home.startFree"].coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.4, thenDragTo: start.withOffset(CGVector(dx: -200, dy: 0)))
        XCTAssertTrue(element("home.header", in: app).exists, "The Início left")
    }

    /// Six scrollings of the Início: three down its content and three back. `ci/performance.py` compares each
    /// one with the same one of the other openings.
    @MainActor
    private func scrollTheHome(of app: XCUIApplication) {
        for _ in 0..<3 {
            app.swipeUp()
        }
        for _ in 0..<3 {
            app.swipeDown()
        }
    }

    /// The Início and the Histórico from their tabs 5 times each, the scrolling of the Histórico (with sessions,
    /// three months open), and the typing and the ✓ in a session of Push.
    @MainActor
    private func goThroughTheMoments(of app: XCUIApplication, hasSessions: Bool) {
        let months = app.buttons.matching(identifier: "history.month")
        for _ in 0..<5 {
            openTab("Histórico", in: app)
            XCTAssertTrue(element("history.subtitle", in: app).waitForExistence(timeout: 10), "Histórico not shown")
            if hasSessions {
                XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "Histórico without its months")
            }
            openTab("Início", in: app)
            XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 10), "Início not shown")
        }

        openTab("Histórico", in: app)
        if hasSessions {
            XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "Histórico without its months")
            XCTAssertEqual(months.count, 4, "The list does not have the current month and the 3 before it")
            for index in [1, 2] {
                months.element(boundBy: index).tap()
                XCTAssertTrue(waitForValue(of: months.element(boundBy: index), toBe: "Aberto"), "The month did not open")
            }
        } else {
            XCTAssertTrue(element("history.empty", in: app).waitForExistence(timeout: 10), "Histórico without its empty list")
        }
        // Without sessions the screen may be too short to scroll: then there is nothing to measure.
        for _ in 0..<5 {
            app.swipeUp()
        }
        for _ in 0..<5 {
            app.swipeDown()
        }
        goThroughTheFilterAndTheYear(of: app, hasSessions: hasSessions)

        openTab("Treinos", in: app)
        startWorkout(named: "Push", in: app)
        let weights = app.textFields.matching(identifier: "session.set.weight")
        let reps = app.textFields.matching(identifier: "session.set.reps")
        for index in 0..<3 {
            weights.element(boundBy: index).tapAndWaitForKeyboardFocus()
            weights.element(boundBy: index).typeText("100")
            reps.element(boundBy: index).tapAndWaitForKeyboardFocus()
            reps.element(boundBy: index).typeText("12")
        }
        XCTAssertTrue(waitForValue(of: weights.element(boundBy: 2), toBe: "100"), "The typed weight was not kept")
        // Five sets, each the first not checked yet: the first exercise closes once its 3 are done.
        let unchecked = app.buttons.matching(NSPredicate(format: "identifier == %@ AND selected == false", "session.set.check"))
        for done in 1...5 {
            unchecked.firstMatch.tap()
            XCTAssertTrue(waitForLabel(of: element("session.progress", in: app), containing: "\(done) de "), "Progress: \(element("session.progress", in: app).label)")
        }
    }

    /// The Histórico filtered by Push and back to all of it, 3 times, and the calendar's year, 3 times. Without
    /// sessions there is no workout to filter by: only the year.
    @MainActor
    private func goThroughTheFilterAndTheYear(of app: XCUIApplication, hasSessions: Bool) {
        if hasSessions {
            let strip = element("history.filter.strip", in: app)
            for _ in 0..<3 {
                app.buttons["history.filter"].tap()
                let push = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "history.filter.option", "Push, ")).firstMatch
                XCTAssertTrue(push.waitForExistence(timeout: 10), "Push not in the filter")
                push.tap()
                XCTAssertTrue(waitForLabel(of: app.buttons["history.filter.apply"], containing: "Mostrar "), "Filter not applicable")
                app.buttons["history.filter.apply"].tap()
                XCTAssertTrue(waitForLabel(of: strip, toBe: "Só Push"), "Histórico not filtered")
                app.buttons["history.filter.clear"].tap()
                XCTAssertTrue(strip.waitForNonExistence(timeout: 10), "Filter not taken off")
            }
        }
        let yearMode = app.buttons["history.calendar.yearMode"]
        let summary = element("history.calendar.summary", in: app)
        for _ in 0..<3 {
            app.buttons["history.calendar"].tap()
            XCTAssertTrue(yearMode.waitForExistence(timeout: 10), "Calendar not opened")
            yearMode.tap()
            XCTAssertTrue(element("history.calendar.year", in: app).waitForExistence(timeout: 10), "Year not shown")
            XCTAssertTrue(waitForLabel(of: summary, containing: " em 20"), "Year without its count: \(summary.label)")
            if hasSessions {
                XCTAssertFalse(summary.label.hasPrefix("0 treinos"), "The year has no session")
            }
            app.buttons["history.calendar.close"].tap()
            XCTAssertTrue(yearMode.waitForNonExistence(timeout: 10), "Calendar not closed")
        }
    }

    /// Waits until the field shows `value`.
    @MainActor
    private func waitForValue(of field: XCUIElement, toBe value: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
        return XCTWaiter().wait(for: [expectation], timeout: 10) == .completed
    }
}
