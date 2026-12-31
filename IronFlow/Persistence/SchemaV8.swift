import Foundation
import SwiftData

/// Version 8 of the Iron Flow data schema.
///
/// Adds to `Exercise` what an exercise of the user's own chooses: its equipment, its kind of machine and
/// its main and secondary muscles, as stable keys (`Equipment`, `MachineType`, `Muscle`). The seven main
/// models are redeclared here (below, as they were released; the app's own are those of `SchemaV10`), not
/// only `Exercise`: their relationships point to each other's classes, so a version 7 class reused here
/// would still point to the version 7 ones. The models without relationships (body data, profile, days
/// trained outside the app, weekly plan) are unchanged and reused as they are. The migration from V7 only
/// adds the new attributes, all optional: every exercise already stored has no equipment ("Outro"), no kind
/// of machine and no muscle lists (`nil`, not empty), so the exercise screen keeps showing the muscle of its
/// group. Frozen: every model is named explicitly, never through the app's aliases.
enum SchemaV8: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(8, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            SchemaV8.Exercise.self,
            SchemaV8.Workout.self,
            SchemaV8.WorkoutExercise.self,
            SchemaV8.PlannedSet.self,
            SchemaV8.Session.self,
            SchemaV8.SessionExercise.self,
            SchemaV8.SetLog.self,
            SchemaV2.BodyWeightEntry.self,
            SchemaV6.UserProfile.self,
            SchemaV3.ExternalWorkoutDay.self,
            SchemaV4.WeeklyPlanDay.self,
        ]
    }
}

// The seven main models exactly as version 8 released them (they were the app's models until version 9):
// the same stored properties, relationships, delete rules and unique ids, every type named explicitly.
// The app does not use these classes; they only describe the stores to migrate. `SchemaFreezeTests`
// checks that they still write the released store.
extension SchemaV8 {
    @Model
    final class Exercise {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var name: String = ""
        var muscleGroupRaw: String = MuscleGroup.other.rawValue
        var isCustom: Bool = false
        var isArchived: Bool = false
        var libraryKey: String?
        var equipmentRaw: String?
        var machineTypeRaw: String?
        var primaryMuscleKeys: [String]?
        var secondaryMuscleKeys: [String]?

        @Relationship(deleteRule: .nullify, inverse: \SchemaV8.WorkoutExercise.exercise)
        var workoutExercises: [SchemaV8.WorkoutExercise] = []

        @Relationship(deleteRule: .nullify, inverse: \SchemaV8.SessionExercise.exercise)
        var sessionExercises: [SchemaV8.SessionExercise] = []

        init(name: String, muscleGroup: MuscleGroup, isCustom: Bool, libraryKey: String? = nil) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.name = name
            self.muscleGroupRaw = muscleGroup.rawValue
            self.isCustom = isCustom
            self.libraryKey = libraryKey
        }
    }

    @Model
    final class Workout {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var name: String = ""

        @Relationship(deleteRule: .cascade, inverse: \SchemaV8.WorkoutExercise.workout)
        var exercises: [SchemaV8.WorkoutExercise] = []

        @Relationship(deleteRule: .nullify, inverse: \SchemaV8.Session.workout)
        var sessions: [SchemaV8.Session] = []

        init(name: String) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.name = name
        }
    }

    @Model
    final class WorkoutExercise {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var sortIndex: Int = 0
        var restSeconds: Int = 90

        var workout: SchemaV8.Workout?
        var exercise: SchemaV8.Exercise?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV8.PlannedSet.workoutExercise)
        var plannedSets: [SchemaV8.PlannedSet] = []

        init(sortIndex: Int) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.sortIndex = sortIndex
        }
    }

    @Model
    final class PlannedSet {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var sortIndex: Int = 0
        var weightKg: Double?
        var repsMin: Int = 1
        var repsMax: Int = 1
        var setTypeRaw: String = SetType.working.rawValue

        var workoutExercise: SchemaV8.WorkoutExercise?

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
    }

    @Model
    final class Session {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var startedAt: Date = Date.now
        var endedAt: Date?
        var workoutNameSnapshot: String = ""

        var workout: SchemaV8.Workout?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV8.SessionExercise.session)
        var exercises: [SchemaV8.SessionExercise] = []

        init(startedAt: Date, workoutNameSnapshot: String) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.startedAt = startedAt
            self.workoutNameSnapshot = workoutNameSnapshot
        }
    }

    @Model
    final class SessionExercise {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var sortIndex: Int = 0
        var exerciseNameSnapshot: String = ""
        var muscleGroupSnapshotRaw: String = MuscleGroup.other.rawValue
        var restSeconds: Int = 90

        var session: SchemaV8.Session?
        var exercise: SchemaV8.Exercise?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV8.SetLog.sessionExercise)
        var setLogs: [SchemaV8.SetLog] = []

        init(sortIndex: Int, exerciseNameSnapshot: String, muscleGroupSnapshot: MuscleGroup) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.sortIndex = sortIndex
            self.exerciseNameSnapshot = exerciseNameSnapshot
            self.muscleGroupSnapshotRaw = muscleGroupSnapshot.rawValue
        }
    }

    @Model
    final class SetLog {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var sortIndex: Int = 0
        var weightKg: Double?
        var reps: Int?
        var isCompleted: Bool = false
        var completedAt: Date?
        var targetWeightKg: Double?
        var targetRepsMin: Int?
        var targetRepsMax: Int?
        var setTypeRaw: String = SetType.working.rawValue

        var sessionExercise: SchemaV8.SessionExercise?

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
    }
}
