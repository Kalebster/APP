import OSLog
import SwiftData
import SwiftUI

private let persistenceLogger = Logger(subsystem: AppLog.subsystem, category: "persistence")

@main
struct IronFlowApp: App {
    /// Keeps the end-of-rest notification from showing while the app is open.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    /// Result of opening the data store. On failure the store is left untouched
    /// and the app shows `PersistenceErrorView` instead of the main tabs.
    @State private var store: Result<ModelContainer, any Error>

    init() {
        PerformanceTrace.sinceStart("Abertura · 1 até o app começar")
        #if DEBUG
        // Test hook: the touches that reach the window go to the log in the interface tests (`-ui-testing`).
        TouchLog.startIfTesting()
        // Test hook: another icon for the screenshots of the Home Screen (`-ui-app-icon`).
        UITestAppIcon.applyIfRequested()
        #endif
        _store = State(initialValue: Self.loadStore())
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch store {
                case .success(let container):
                    RootView()
                        .modelContainer(container)
                case .failure(let error):
                    PersistenceErrorView(error: error) {
                        // Only tries to open the same store again.
                        store = Self.loadStore()
                    }
                }
            }
        }
    }

    /// Opens the store and, when it opened, installs or updates the built-in exercise library
    /// before the tabs are shown.
    @MainActor
    private static func loadStore() -> Result<ModelContainer, any Error> {
        let result = PerformanceTrace.part("Abertura · 2 só abrir o banco") { openStore() }
        if case .success(let container) = result {
            PerformanceTrace.part("Abertura · 3 só conferir a biblioteca") { seedExerciseLibrary(in: container) }
            PerformanceTrace.sinceStart("Abertura · 4 até o banco pronto")
            #if DEBUG
            // Test hook: ready-made data for the interface tests (`-ui-testing` and `-ui-seed`).
            UITestSeed.applyIfRequested(in: container)
            ReviewProbe.dump(container.mainContext)
            #endif
        }
        return result
    }

    /// A seeding failure does not block the app: the store is left as it was (the seeder
    /// rolls back) and seeding runs again on the next launch.
    @MainActor
    private static func seedExerciseLibrary(in container: ModelContainer) {
        do {
            // A normal launch only counts the library exercises; the full check runs when something changed.
            guard let result = try ExerciseLibrarySeeder(context: container.mainContext).seedIfNeeded(marker: .app) else { return }
            if !result.skippedKeys.isEmpty {
                persistenceLogger.error("Library entries skipped because their id is in use: \(result.skippedKeys.joined(separator: ", "), privacy: .public)")
            }
            // Only the library's own keys are logged, never an exercise name: the clashing exercise
            // may be one the user created.
            if !result.keptNameKeys.isEmpty {
                persistenceLogger.error("Library names not applied because another active exercise, or an archived one of the user's own, uses them: \(result.keptNameKeys.joined(separator: ", "), privacy: .public)")
            }
        } catch {
            persistenceLogger.error("Could not seed the exercise library: \(String(describing: error), privacy: .private)")
        }
    }

    nonisolated private static func openStore() -> Result<ModelContainer, any Error> {
        let result = Result { try makeContainer() }
        if case .failure(let error) = result {
            persistenceLogger.error("Could not open the data store: \(String(describing: error), privacy: .private)")
        }
        return result
    }

    nonisolated private static func makeContainer() throws -> ModelContainer {
        #if DEBUG
        // Test hooks; compiled into Debug builds only.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-simulate-persistence-failure") {
            throw SimulatedPersistenceFailure()
        }
        if arguments.contains("-ui-testing") {
            // A store on disk in the app's temporary folder, never the real one, for the tests that
            // close the app and open it again (`-ui-store <name>`); otherwise one in memory.
            if let url = try UITestStore.url(in: arguments) {
                return try ModelContainerFactory.makePersistent(at: url)
            }
            return try ModelContainerFactory.makeInMemory()
        }
        #endif
        return try ModelContainerFactory.makePersistent()
    }
}

#if DEBUG
/// Error used by the `-simulate-persistence-failure` test hook.
private struct SimulatedPersistenceFailure: LocalizedError {
    var errorDescription: String? {
        "Simulated persistence failure (-simulate-persistence-failure)."
    }
}
#endif
