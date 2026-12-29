import Foundation
import SwiftData

/// Version 9 of the Iron Flow data schema.
///
/// Adds to `Session` its calendar day and time zone (`dayKey`, `timeZoneIdentifier`), so a workout never
/// changes day when the iPhone is in another time zone, and the totals recorded when it is finished
/// (`doneSetCount`, `doneRepCount`, `exerciseCount`, `volumeKg`), so the Histórico never opens every set;
/// adds to `SessionExercise` whether it was assisted when its session was finished (`wasAssisted`), so the
/// detail of a session keeps it; adds the goal of each week (`WeekGoal`), so the "Sequência" counts every
/// past week with the goal it had; adds to `SessionExercise` the exercise of the plan it came from
/// (`plannedExerciseID`) and the library exercise the plan had there at the start (`startExerciseID`), and to
/// `SetLog` the planned set it came from (`plannedSetID`), so finishing can offer to update the plan; adds
/// the swaps of the days of a week (`WeekPlanSwap`, "Mover para outro dia"); and indexes the sessions by day
/// and by start, the body weights by date, the days marked as trained outside the app by day and the swaps
/// by week. The plan links and the swaps were added before the version was released (no store of it was
/// ever distributed). The seven main models are redeclared here (below, as
/// they were released; the app's own are those of `SchemaV10`), not only `Session`: their relationships point
/// to each other's classes. `BodyWeightEntry` and `ExternalWorkoutDay` are redeclared for their indexes: they,
/// `WeekGoal` and `WeekPlanSwap` are still the app's (see `Models/`). The profile and the weekly plan are unchanged and
/// reused as they are.
///
/// The migration from V8 (`SessionRecordsMigration`) adds the new attributes and fills them: every session
/// gets the day and the time zone of the device at the migration, every finished session its totals and
/// whether each of its exercises is assisted, every exercise of a session in progress the exercise of its
/// plan it came from and its sets their planned sets, and the current week the goal of the weekly plan of
/// that day.
/// No record is removed or changed otherwise.
/// Frozen: every model is named explicitly, never through the app's aliases.
enum SchemaV9: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(9, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            SchemaV9.Exercise.self,
            SchemaV9.Workout.self,
            SchemaV9.WorkoutExercise.self,
            SchemaV9.PlannedSet.self,
            SchemaV9.Session.self,
            SchemaV9.SessionExercise.self,
            SchemaV9.SetLog.self,
            SchemaV9.BodyWeightEntry.self,
            SchemaV6.UserProfile.self,
            SchemaV9.ExternalWorkoutDay.self,
            SchemaV4.WeeklyPlanDay.self,
            SchemaV9.WeekGoal.self,
            SchemaV9.WeekPlanSwap.self,
        ]
    }
}

// The seven main models exactly as version 9 had them (they were the app's models until version 10): the same
// stored properties, relationships, delete rules, indexes and unique ids, every type named explicitly. The app
// does not use these classes; they only describe the stores to migrate. `SchemaFreezeTests` checks that they
// still write the same store.
extension SchemaV9 {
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

        @Relationship(deleteRule: .nullify, inverse: \SchemaV9.WorkoutExercise.exercise)
        var workoutExercises: [SchemaV9.WorkoutExercise] = []

        @Relationship(deleteRule: .nullify, inverse: \SchemaV9.SessionExercise.exercise)
        var sessionExercises: [SchemaV9.SessionExercise] = []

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

        @Relationship(deleteRule: .cascade, inverse: \SchemaV9.WorkoutExercise.workout)
        var exercises: [SchemaV9.WorkoutExercise] = []

        @Relationship(deleteRule: .nullify, inverse: \SchemaV9.Session.workout)
        var sessions: [SchemaV9.Session] = []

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

        var workout: SchemaV9.Workout?
        var exercise: SchemaV9.Exercise?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV9.PlannedSet.workoutExercise)
        var plannedSets: [SchemaV9.PlannedSet] = []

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

        var workoutExercise: SchemaV9.WorkoutExercise?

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
        #Index<SchemaV9.Session>([\.dayKey], [\.startedAt])

        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var startedAt: Date = Date.now
        var endedAt: Date?
        var workoutNameSnapshot: String = ""

        var workout: SchemaV9.Workout?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV9.SessionExercise.session)
        var exercises: [SchemaV9.SessionExercise] = []

        var dayKey: String = ""
        var timeZoneIdentifier: String = ""
        var doneSetCount: Int = 0
        var doneRepCount: Int = 0
        var exerciseCount: Int = 0
        var volumeKg: Double = 0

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
        var wasAssisted: Bool = false
        var plannedExerciseID: UUID?
        var startExerciseID: UUID?

        var session: SchemaV9.Session?
        var exercise: SchemaV9.Exercise?

        @Relationship(deleteRule: .cascade, inverse: \SchemaV9.SetLog.sessionExercise)
        var setLogs: [SchemaV9.SetLog] = []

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
        var plannedSetID: UUID?

        var sessionExercise: SchemaV9.SessionExercise?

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
