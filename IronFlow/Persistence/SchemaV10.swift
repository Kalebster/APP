import SwiftData

/// Version 10 of the Iron Flow data schema: the current one.
///
/// Adds the notes, the groups of exercises and the rest of one set: to `Exercise` its note (`note`), shown in
/// every workout that has it; to `Session` the note of the workout (`note`); to `PlannedSet` and `SetLog` a rest
/// of their own (`restSeconds`), instead of their exercise's; and to `WorkoutExercise` and `SessionExercise` the
/// group they are in (`groupID`: "Bi-set", "Tri-set"). Every new attribute is optional and empty in the records
/// already stored, so nothing changes for who already uses the app: the migration from V9 only adds them. The
/// seven main models are redeclared here (see `Models/`), because their relationships point to each other's
/// classes; the models without relationships are unchanged and reused as they are.
///
/// Open until the TestFlight: no store of it was distributed yet, so the next rounds may add to it, and its
/// fingerprint is recorded again each time (`FrozenSchemaFingerprints.v10`). From then on it is frozen, as the
/// others: every model is named explicitly, never through the app's aliases.
enum SchemaV10: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(10, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            SchemaV10.Exercise.self,
            SchemaV10.Workout.self,
            SchemaV10.WorkoutExercise.self,
            SchemaV10.PlannedSet.self,
            SchemaV10.Session.self,
            SchemaV10.SessionExercise.self,
            SchemaV10.SetLog.self,
            SchemaV9.BodyWeightEntry.self,
            SchemaV6.UserProfile.self,
            SchemaV9.ExternalWorkoutDay.self,
            SchemaV4.WeeklyPlanDay.self,
            SchemaV9.WeekGoal.self,
            SchemaV9.WeekPlanSwap.self,
        ]
    }
}
