import Foundation

/// The rest after one set ("Descanso depois desta série"), as the set type sheet and "Descanso depois da
/// série N" show it, in the workout editor and in the session in progress. Pure logic.
struct OwnRest: Identifiable, Equatable, Sendable {
    /// The set.
    let id: UUID
    let number: Int
    /// Whether it is the last set of its exercise: the rest after it leads to the next exercise.
    let isLast: Bool
    /// The set's own rest, in seconds; `nil` is the exercise's.
    let seconds: Int?
    /// The rest of its exercise, in seconds.
    let exerciseSeconds: Int

    /// The rest after the set `id`, one of the sets `setIDs` of its exercise, in order; `nil` when it is not.
    init?(of id: UUID, in setIDs: [UUID], seconds: Int?, exerciseSeconds: Int) {
        guard let index = setIDs.firstIndex(of: id) else { return nil }
        self.id = id
        number = index + 1
        isLast = index == setIDs.count - 1
        self.seconds = seconds
        self.exerciseSeconds = exerciseSeconds
    }

    /// Below "Descanso depois desta série".
    var explanation: String {
        isLast
            ? String(localized: "Depois da última série, o descanso leva ao próximo exercício")
            : String(localized: "O tempo antes da série \(number + 1)")
    }

    /// "Padrão · 2:00", "Padrão · sem timer", "3:00" or "Sem timer".
    var valueText: String {
        seconds.map(RestDuration.text) ?? String(localized: "Padrão · \(exerciseText)")
    }

    /// What VoiceOver reads for `valueText`: "padrão, 2 min".
    var spokenValue: String {
        guard let seconds else {
            return String(localized: "padrão, \(exerciseSeconds > 0 ? RestDuration.spokenText(exerciseSeconds) : exerciseText)")
        }
        return RestDuration.spokenText(seconds)
    }

    /// The exercise's rest inside a sentence: "2:00", "sem timer".
    var exerciseText: String {
        exerciseSeconds > 0 ? RestDuration.text(exerciseSeconds) : String(localized: "sem timer")
    }

    /// The notice once it changed: "Série 2: descanso 3:00".
    static func notice(number: Int, seconds: Int?) -> String {
        guard let seconds else { return String(localized: "Série \(number): descanso padrão") }
        return seconds > 0
            ? String(localized: "Série \(number): descanso \(RestDuration.text(seconds))")
            : String(localized: "Série \(number): sem timer depois dela")
    }

    /// Below a set of the editor with its own rest: "Descanso 3:00" or "Sem timer depois desta série".
    static func tagText(_ seconds: Int) -> String {
        seconds > 0
            ? String(localized: "Descanso \(RestDuration.text(seconds))")
            : String(localized: "Sem timer depois desta série")
    }
}
