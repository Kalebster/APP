import Observation

/// Whether a "Corrigir treino" open somewhere in a tab has something to lose, so that the tab does not close it by
/// itself. Kept by the tab and read from its environment; a tab that never closes one has none.
@MainActor
@Observable
final class OpenCorrection {
    var hasChanges = false
}
