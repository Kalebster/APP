import SwiftData

/// Version 9 of the Iron Flow data schema: the current one.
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
/// ever distributed). The seven main models are redeclared here (see
/// `Models/`), not only `Session`: their relationships point to each other's classes. `BodyWeightEntry` and
/// `ExternalWorkoutDay` are redeclared for their indexes. The profile and the weekly plan are unchanged and
/// reused as they are.
///
/// The migration from V8 (`SessionRecordsMigration`) adds the new attributes and fills them: every session
/// gets the day and the time zone of the device at the migration, every finished session its totals and
/// whether each of its exercises is assisted, every exercise of a session in progress the exercise of its
/// plan it came from and its sets their planned sets, and the current week the goal of the weekly plan of
/// that day.
/// No record is removed or changed otherwise.
/// Frozen once released: every model is named explicitly, never through the app's aliases.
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
