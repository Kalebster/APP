import Foundation

extension Session {
    /// Gives each of its exercises without a link the exercise of its workout it came from
    /// (`SessionExercise.plannedExerciseID`), found by the library exercise: a workout holds an exercise at
    /// most once. For the sessions in progress at the migration to the version with the link; an exercise
    /// the workout no longer has, or one added during the session, stays without it.
    func linkToPlan() {
        guard let workout else { return }
        var items: [UUID: UUID] = [:]
        for item in workout.exercises {
            if let exerciseID = item.exercise?.id, items[exerciseID] == nil {
                items[exerciseID] = item.id
            }
        }
        for performed in exercises where performed.plannedExerciseID == nil {
            if let exerciseID = performed.exercise?.id {
                performed.plannedExerciseID = items[exerciseID]
            }
        }
    }
}
