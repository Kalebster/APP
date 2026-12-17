import Observation

/// The finished sessions changed from a session's detail ("Corrigir treino", "Apagar treino"). The screens
/// that read them once, rather than through a query, read them again when `version` changes: the history
/// of an exercise and its chart, "Desde o começo" and a session's detail open in another tab. Kept by
/// `RootView` and read from the environment; a screen shown outside it (a preview) has none.
@MainActor
@Observable
final class HistoryChanges {
    /// One more at each change.
    private(set) var version = 0

    /// A finished session was corrected or deleted.
    func record() {
        version += 1
    }
}
