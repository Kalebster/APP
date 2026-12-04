import Foundation

/// "Substituir exercício": the exercise the picker replaces, the group it opens on and the line it shows
/// under its title. Pure logic: no UI and no store access.
struct ExerciseSwap: Equatable {
    /// Where the picker was opened from.
    enum Origin: Equatable {
        /// The workout editor: the planned sets stay.
        case editor
        /// The session in progress, without a set done: the planned workout does not change.
        case session
        /// The session in progress, with sets done: those stay with the exercise, and the new one comes
        /// right after it with the sets left.
        case sessionAfterDoneSets
    }

    /// The icon of "Substituir exercício" in the ⋯ menus: two arrows, the upper one to the right and the
    /// lower one to the left, as the prototype's.
    static let menuSymbol = "arrow.right.arrow.left"

    /// The exercise being replaced; `nil` once it no longer exists.
    let currentExerciseID: UUID?
    /// Its name, as the editor or the session shows it.
    let currentName: String
    /// The group the picker opens on: the exercise's; `nil` opens on "Todos".
    let group: MuscleGroup?
    let origin: Origin

    /// The line under the title.
    var caption: String {
        switch origin {
        case .editor:
            String(localized: "No lugar de \(currentName). As séries planejadas ficam.")
        case .session:
            String(localized: "No lugar de \(currentName). O treino planejado não muda.")
        case .sessionAfterDoneSets:
            String(localized: "As séries feitas ficam com \(currentName). O novo entra logo depois, com as séries que faltam. O treino planejado não muda.")
        }
    }

    /// The notice once replaced: "Substituído por …", or "… entrou nas séries que faltam" when the sets
    /// done stayed with the old exercise.
    static func notice(newName: String, keepsDoneSets: Bool) -> String {
        keepsDoneSets
            ? String(localized: "\(newName) entrou nas séries que faltam")
            : String(localized: "Substituído por \(newName)")
    }
}
