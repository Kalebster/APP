import Foundation
import SwiftData

typealias PlannedSet = SchemaV10.PlannedSet

extension SchemaV10 {
    /// One planned set of an exercise in a workout.
    @Model
    final class PlannedSet {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// Position inside the exercise; the set order is defined by this value only.
        var sortIndex: Int = 0
        /// Planned load in kilograms; `nil` when no load is planned.
        var weightKg: Double?
        var repsMin: Int = 1
        var repsMax: Int = 1
        /// Stable storage key of the set type; read and write it through `setType`. Added in version 5;
        /// the sets of older stores are migrated as working sets.
        var setTypeRaw: String = SetType.working.rawValue
        /// The rest after this set, in seconds, instead of its exercise's; 0 is "Sem timer" and `nil` the
        /// exercise's. Copied to the session when it starts. Added in version 10.
        var restSeconds: Int?

        var workoutExercise: WorkoutExercise?

        init(sortIndex: Int, weightKg: Double?, repsMin: Int, repsMax: Int, setType: SetType = .working) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.sortIndex = sortIndex
            self.weightKg = weightKg
            self.repsMin = repsMin
            self.repsMax = repsMax
            self.setTypeRaw = setType.rawValue
        }

        var setType: SetType {
            get { SetType(storageKey: setTypeRaw) }
            set { setTypeRaw = newValue.rawValue }
        }
    }
}
