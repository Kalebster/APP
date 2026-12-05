import Foundation
import SwiftData

typealias SessionExercise = SchemaV9.SessionExercise

extension SchemaV9 {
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
