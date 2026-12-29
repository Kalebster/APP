import Foundation
import SwiftData

typealias SessionExercise = SchemaV10.SessionExercise

extension SchemaV10 {
    /// An exercise performed in a session. Keeps snapshots so the history stays
    /// readable after the original exercise is renamed, archived or deleted.
    @Model
    final class SessionExercise {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// Position inside the session; the order is defined by this value only.
        var sortIndex: Int = 0
        /// Name of the exercise when it was performed.
        var exerciseNameSnapshot: String = ""
        /// Stable storage key of the muscle group when it was performed.
        var muscleGroupSnapshotRaw: String = MuscleGroup.other.rawValue
        /// The rest between sets, in seconds, copied from the plan when the session started (1 min 30 s
        /// for an exercise added during it); 0 is "Sem timer". Added in version 7; the exercises of older
        /// stores are migrated with the default.
        var restSeconds: Int = RestDuration.defaultSeconds
        /// Whether the exercise was assisted (a Graviton machine, whose kg is the help) when its session was
        /// finished (`Session.recordAssistedExercises`), so its detail keeps saying so after the exercise
        /// changes or is deleted; `false` while the session is in progress. Added in version 9; the
        /// finished sessions of older stores get it from their exercise at the migration.
        var wasAssisted: Bool = false
        /// The `id` of the exercise of the planned workout it came from (`WorkoutExercise`): set when the session
        /// starts from a workout and given to the exercise that takes its place ("Substituir exercício"), so
        /// finishing can offer to update the plan (`PlanUpdate`); `nil` for an exercise added during the
        /// session and in a free session. Kept as the `id`, not a relationship: the plan may change or lose
        /// the exercise, and the history never depends on it. Added in version 9, before it was released;
        /// the migration from version 8 gives it to the exercises of a session in progress.
        var plannedExerciseID: UUID?
        /// The library exercise the plan had in that place when the session started: set with
        /// `plannedExerciseID` and kept when "Substituir exercício" changes the exercise, so finishing tells a
        /// swap made in the session from one made in the plan meanwhile (`PlanUpdate`); `nil` without a plan
        /// link. Added in version 9, before it was released; the migration from version 8 gives it to the
        /// exercises of a session in progress that it links to the plan.
        var startExerciseID: UUID?
        /// The group it is in, as `WorkoutExercise.groupID`, copied from the plan when the session starts: the
        /// plan's groups changed later never change it. Added in version 10.
        var groupID: UUID?

        var session: Session?
        /// The library exercise; `nil` once that exercise is deleted.
        var exercise: Exercise?

        /// The performed sets. They belong to this item and are deleted with it.
        @Relationship(deleteRule: .cascade, inverse: \SetLog.sessionExercise)
        var setLogs: [SetLog] = []

        init(sortIndex: Int, exerciseNameSnapshot: String, muscleGroupSnapshot: MuscleGroup) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.sortIndex = sortIndex
            self.exerciseNameSnapshot = exerciseNameSnapshot
            self.muscleGroupSnapshotRaw = muscleGroupSnapshot.rawValue
        }

        var muscleGroupSnapshot: MuscleGroup {
            MuscleGroup(storageKey: muscleGroupSnapshotRaw)
        }

        /// `setLogs` in set order.
        var orderedSetLogs: [SetLog] {
            setLogs.sortedByPosition()
        }
    }
}
