import XCTest

/// Not a test of the app: the warm-up of a simulator that has just booted, run alone before the tests of the
/// jobs of the screen sizes (it is under "separate" in ci/ui-test-shards.json, so in no part). For its first
/// minutes such a simulator answers slowly: in 22 jobs of interface tests (main at 3b63b5e and the 4 commits
/// before it), 35 of the 36 readings of the screen or waits for the app that took more than 10 s came in the
/// first 6 minutes of tests, none after 10, whatever the test; in the jobs of 375 and 430 pt of then the first tests were those of
/// the workout editor. It works the app as they do (the editor opened and closed, the whole screen read)
/// until every step has answered quickly for 3 minutes in a row, and gives up after 10: the tests then run
/// all the same. Each slow step and the result are in the log as "Aquecimento". It runs only when the CI
/// asks for it (`IRONFLOW_WARMUP`, given to xcodebuild as `TEST_RUNNER_IRONFLOW_WARMUP`), so a run of every
/// test in Xcode skips it.
final class SimulatorWarmUpUITests: IronFlowUITestCase {
    /// A step slower than this is one of a simulator still busy: on a warm one, a tap with the wait for
    /// what it opens, or a reading of the whole screen, takes a few seconds; the slow ones of the first
    /// minutes took 8 to 40.
    private let slowStep: TimeInterval = 8
    /// How long every step must stay quick: in those minutes, the slow readings of the jobs of 375 and 430
    /// came up to about 45 s apart.
    private let quietPeriod: TimeInterval = 180
    /// When it gives up.
    private let limit: TimeInterval = 600

    @MainActor
    func testWaitUntilTheSimulatorAnswersQuickly() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["IRONFLOW_WARMUP"] == "1", "Only before the tests of the CI")
        let app = launchOnTab("Treinos", seed: ["workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)"])
        let card = app.buttons["workouts.card"].firstMatch
        let title = element("workout.title", in: app)
        let back = app.buttons["workout.back"]
        let list = app.buttons["workouts.add"]
        let start = Date()
        var quietSince = start
        var steps = 0
        var slowSteps = 0
        var slowest: TimeInterval = 0

        /// Runs one step and counts it; a slow one starts the quiet period again. Past the limit no step
        /// runs, so the warm-up ends within one step of it.
        func measure(_ name: String, _ step: () -> Void) {
            guard Date().timeIntervalSince(start) < limit else { return }
            let began = Date()
            step()
            let seconds = Date().timeIntervalSince(began)
            steps += 1
            slowest = max(slowest, seconds)
            guard seconds > slowStep else { return }
            slowSteps += 1
            quietSince = Date()
            let at = Date().timeIntervalSince(start)
            XCTContext.runActivity(named: String(format: "Aquecimento: %@ levou %.1f s, aos %.0f s", name, seconds, at)) { _ in }
        }

        while Date().timeIntervalSince(quietSince) < quietPeriod {
            guard Date().timeIntervalSince(start) < limit else {
                XCTContext.runActivity(
                    named: String(
                        format: "Aquecimento: sem %.0f s rápidos em %.0f s (%ld passos, %ld lentos, o mais lento %.1f s); os testes rodam assim mesmo",
                        quietPeriod, limit, steps, slowSteps, slowest
                    )
                ) { _ in }
                return
            }
            measure("abrir o treino") {
                if card.waitForExistence(timeout: 30) {
                    card.tap()
                    _ = title.waitForExistence(timeout: 30)
                }
            }
            measure("ler o editor") { _ = app.descendants(matching: .any).count }
            measure("voltar") {
                if back.waitForExistence(timeout: 30) {
                    back.tap()
                    _ = list.waitForExistence(timeout: 30)
                }
            }
            measure("ler a lista") { _ = app.descendants(matching: .any).count }
        }
        XCTContext.runActivity(
            named: String(
                format: "Aquecimento: rápido por %.0f s seguidos, pronto aos %.0f s (%ld passos, %ld lentos, o mais lento %.1f s)",
                quietPeriod, Date().timeIntervalSince(start), steps, slowSteps, slowest
            )
        ) { _ in }
    }
}
