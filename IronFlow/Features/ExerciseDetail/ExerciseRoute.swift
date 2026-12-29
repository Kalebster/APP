import Foundation

/// A row of the Exercícios tab opens the screen of the exercise of the user's own with this id.
struct ExerciseRoute: Hashable {
    let exerciseID: UUID
}

/// A base's row of the Exercícios tab opens its screen on the library exercise with this key: the
/// combination done last, or the first of the base.
struct ExerciseBaseRoute: Hashable {
    let key: String
}

/// "Ver exercício", in the ⋯ of an exercise, opens the screen of this one. It compares the exercises itself: with
/// Xcode 27.3 the Debug build may not see, in the files of these screens, that `@Model` makes them `Hashable`.
struct ShownExercise: Hashable {
    let exercise: Exercise

    init?(_ exercise: Exercise?) {
        guard let exercise else { return nil }
        self.exercise = exercise
    }

    static func == (one: ShownExercise, other: ShownExercise) -> Bool {
        one.exercise === other.exercise
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(exercise))
    }
}
