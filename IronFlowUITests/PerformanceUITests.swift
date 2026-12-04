import XCTest

/// The app with 3 years of training (`training-years:3`: 624 sessions and 14 560 sets, and a body
/// weight a week) on a store on disk: its opening, the Início and the Histórico from their tabs, the
/// scrolling of both, and the ✓ and the typing in a session. The app measures each moment itself and,
/// launched with `-ui-perf`, writes it to its log (`PerformanceTrace`); the CI job "Desempenho com 3 anos"
/// reads the log, shows the numbers and fails above twice the limits (`ci/performance.py`). This test
/// only goes through the moments, as a person would, and checks that each screen shows its data. It
/// runs only in that job, never in the parts of the interface tests.
final class PerformanceUITests: IronFlowUITestCase, CountsByPeriod {
    /// The workout of the session, with exercises of the 3 years, so the column ÚLTIMA has values.
    private let push = "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Tríceps Corda (Polia)"

    @MainActor
    func testThreeYearsOfTraining() throws {
        continueAfterFailure = false
        let store = "perf-\(UUID().uuidString.prefix(8))"
        let measured = ["-ui-testing", "-ui-store", store, "-ui-perf"] + periodNowArguments

        // The 3 years are written at the first launch, which is not measured.
        let app = launchApp(seed: [push, "training-years:3"], extraArguments: ["-ui-store", store, "-ui-store-new", "-ui-perf"])
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 180), "Início not shown after writing the 3 years")

        // The opening, 3 times, on the store with the 3 years.
        for _ in 0..<3 {
            app.terminate()
            app.launchArguments = measured
            app.launch()
            XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 30), "Início not shown")
            XCTAssertTrue(element("home.metric.bodyWeight", in: app).waitForExistence(timeout: 10), "Indicators not shown")
        }

        // The Início and the Histórico from their tabs, 5 times each.
        for _ in 0..<5 {
            openTab("Histórico", in: app)
            XCTAssertTrue(element("history.month", in: app).waitForExistence(timeout: 10), "Histórico without its months")
            openTab("Início", in: app)
            XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 10), "Início not shown")
        }

        // The scrolling of the Início, then of the Histórico with three months open.
        for _ in 0..<3 {
            app.swipeUp()
        }
        for _ in 0..<3 {
            app.swipeDown()
        }
        openTab("Histórico", in: app)
        let months = app.buttons.matching(identifier: "history.month")
        XCTAssertTrue(months.firstMatch.waitForExistence(timeout: 10), "Histórico without its months")
        XCTAssertEqual(months.count, 4, "The list does not have the current month and the 3 before it")
        for index in [1, 2] {
            months.element(boundBy: index).tap()
            XCTAssertEqual(months.element(boundBy: index).value as? String, "Aberto")
        }
        for _ in 0..<5 {
            app.swipeUp()
        }
        for _ in 0..<5 {
            app.swipeDown()
        }

        // The typing and the ✓ in a session of Push.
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

    /// Waits until the field shows `value`.
    @MainActor
    private func waitForValue(of field: XCUIElement, toBe value: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
        return XCTWaiter().wait(for: [expectation], timeout: 10) == .completed
    }
}
