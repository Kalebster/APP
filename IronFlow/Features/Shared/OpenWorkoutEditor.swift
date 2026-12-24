import SwiftUI

extension EnvironmentValues {
    /// Opens the editor of a workout in the Treinos tab, from any screen: "Criar treino novo" of "Adicionar a
    /// um treino". Set by `RootView`; does nothing elsewhere (previews, tests of a screen alone).
    @Entry var openWorkoutEditor = OpenWorkoutEditorAction()
}

/// The action of `openWorkoutEditor`, called as a function. There is one `RootView`, and its action only changes
/// that view's state, so every action it sets does the same: they are equal, and drawing `RootView` again never
/// draws again the screens that use it.
struct OpenWorkoutEditorAction: Equatable {
    private let action: (@MainActor @Sendable (Workout) -> Void)?

    init(_ action: (@MainActor @Sendable (Workout) -> Void)? = nil) {
        self.action = action
    }

    @MainActor
    func callAsFunction(_ workout: Workout) {
        action?(workout)
    }

    static func == (first: Self, second: Self) -> Bool {
        (first.action == nil) == (second.action == nil)
    }
}
