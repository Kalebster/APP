import Foundation

/// Invalid input. Always thrown before anything is changed.
enum ValidationError: Error, Equatable {
    case emptyName
    case nameTooLong
    case duplicateExerciseName
    case invalidRepsMin
    case invalidRepsMax
    /// More repetitions than a planned set allows.
    case repsTooHigh
    case repsMinGreaterThanMax
    case negativeWeight
    case invalidWeight
    case tooManyDecimals
    /// More load than a planned set allows.
    case weightTooHigh
    case invalidReps
    /// A body weight outside the allowed range. More than two decimal places is `tooManyDecimals`.
    case invalidBodyWeight
    /// A height that is not a whole number of centimeters within the allowed range.
    case invalidHeight
    /// A daily calorie goal that is not a whole number of kilocalories within the allowed range.
    case invalidCalorieGoal
    /// A rest between sets that is negative or longer than `RestDuration.maximumSeconds`.
    case invalidRest
}

/// An exercise operation that the business rules do not allow.
enum ExerciseError: Error, Equatable {
    case systemExerciseNotEditable
    case systemExerciseNotDeletable
    /// The exercise is used in these workouts; removing it needs explicit confirmation.
    case confirmationRequired(workoutIDs: [UUID])
    /// An exercise of the user's own needs a muscle group.
    case muscleGroupMissing
    /// An exercise of the user's own needs an equipment ("Outro" counts).
    case equipmentMissing
    /// An exercise of the user's own needs a main muscle, except for "Corpo inteiro".
    case primaryMuscleMissing
    /// A muscle cannot be both main and secondary.
    case muscleInBothLists
    /// An archived exercise of the user's own has the name; restoring it is the way to use the name.
    case archivedExerciseHasName(name: String)
    /// An archived exercise cannot be restored: an active exercise has its name.
    case nameTakenByActiveExercise(name: String)
}

/// A workout operation that the business rules do not allow.
enum WorkoutError: Error, Equatable {
    case exerciseArchived
    /// The exercise is already in the workout (or chosen twice in the same request).
    case exerciseAlreadyInWorkout
    case lastPlannedSet
    case workoutHasNoExercises
    /// A workout item has no library exercise.
    case exerciseMissing
    /// A workout item has no planned sets.
    case plannedSetsMissing
    case invalidPosition
}

/// A session operation that conflicts with the current state.
enum SessionError: Error, Equatable {
    case activeSessionExists
    /// More than one session without `endedAt` exists; the store is inconsistent.
    case multipleActiveSessions
    case sessionNotActive
    case noCompletedSets
    case repsRequired
    /// An exercise of the session keeps at least 1 set.
    case lastSet
    /// "Desfazer" came too late: the set's exercise is no longer in the session in progress.
    case setNotRestorable
}

/// "Corrigir treino" or "Apagar treino" on a session that cannot take it.
enum HistoryEditError: Error, Equatable {
    /// The session was deleted meanwhile.
    case sessionMissing
    /// The session is the one in progress: only finished sessions are corrected or deleted here.
    case sessionNotFinished
    /// The correction cannot be saved, for this reason.
    case invalidCorrection(SessionCorrection.Problem)
}

/// A marking of a day trained outside the app that the rules do not allow.
enum ExternalWorkoutError: Error, Equatable {
    /// The day has not come yet.
    case futureDay
    /// The day is already marked.
    case alreadyMarked
}

/// A weekly plan operation that the business rules do not allow.
enum WeeklyPlanError: Error, Equatable {
    /// A weekday outside 1 (Monday) to 7 (Sunday); for "Mover para outro dia", a day that is not later in
    /// this week.
    case invalidWeekday
    /// "Mover para outro dia" with today or the chosen day already in a swap of this week.
    case dayAlreadyMoved
    /// "Mover para outro dia" without a planned workout today.
    case nothingToMove
}

/// Saving failed. All unsaved changes of the operation were discarded.
enum SaveError: Error, Equatable {
    case saveFailed(String)
}
