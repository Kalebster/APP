import Foundation
import SwiftData

typealias SetLog = SchemaV10.SetLog

extension SchemaV10 {
    /// One set of a performed exercise. A set that was not done stays recorded with
    /// `isCompleted == false` and `completedAt == nil`.
    @Model
    final class SetLog {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// Position inside the exercise; the set order is defined by this value only.
        var sortIndex: Int = 0
        /// Load used, in kilograms.
        var weightKg: Double?
        /// Repetitions performed.
        var reps: Int?
        var isCompleted: Bool = false
        var completedAt: Date?
        /// Planned targets copied when the session was created, so the history keeps them.
        var targetWeightKg: Double?
        var targetRepsMin: Int?
        var targetRepsMax: Int?
        /// Stable storage key of the set type; read and write it through `setType`. Added in version 5;
        /// the sets of older stores are migrated as working sets.
        var setTypeRaw: String = SetType.working.rawValue
        /// The `id` of the planned set it came from (`PlannedSet`): set when the session starts from a workout,
        /// kept when its exercise is replaced ("Substituir exercício") and when "Desfazer" brings it back, so
        /// finishing compares it with that planned set (`PlanUpdate`); `nil` for a copy, a set added during
        /// the session ("+ série"), the sets of an exercise added during it and those of a free session. Kept
        /// as the `id`, not a relationship: the plan may change or lose the set, and the history never
        /// depends on it. Added in version 9, before it was released; the migration from version 8 gives it
        /// to the sets of a session in progress.
        var plannedSetID: UUID?
        /// The rest after this set, in seconds, instead of its exercise's; 0 is "Sem timer" and `nil` the
        /// exercise's. Copied from the plan when the session starts; changed during it, it is only of that session
        /// (`PlanUpdate` never offers it). Added in version 10.
        var restSeconds: Int?

        var sessionExercise: SessionExercise?

        init(
            sortIndex: Int,
            weightKg: Double? = nil,
            reps: Int? = nil,
            targetWeightKg: Double? = nil,
            targetRepsMin: Int? = nil,
            targetRepsMax: Int? = nil,
            setType: SetType = .working
        ) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.sortIndex = sortIndex
            self.weightKg = weightKg
            self.reps = reps
            self.targetWeightKg = targetWeightKg
            self.targetRepsMin = targetRepsMin
            self.targetRepsMax = targetRepsMax
            self.setTypeRaw = setType.rawValue
        }

        var setType: SetType {
            get { SetType(storageKey: setTypeRaw) }
            set { setTypeRaw = newValue.rawValue }
        }
    }
}
