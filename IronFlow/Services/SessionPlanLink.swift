import Foundation

extension Session {
    /// Links its exercises and their sets to the plan they came from, for the sessions in progress at the
    /// migration to the version with the links:
    /// - an exercise without a link gets the exercise of its workout with the same library exercise
    ///   (`SessionExercise.plannedExerciseID`; a workout holds an exercise at most once), and that library
    ///   exercise as the one the plan had when the session started (`startExerciseID`);
    /// - the sets created with the session, in order, each get the next planned set of that exercise with
    ///   the same planned load and repetitions (`SetLog.plannedSetID`).
    /// An exercise the workout no longer has, or one added during the session, stays without links, and so
    /// does a set added during it or without such a planned set.
    func linkToPlan() {
        guard let workout else { return }
        var items: [UUID: WorkoutExercise] = [:]
        for item in workout.exercises {
            if let exerciseID = item.exercise?.id, items[exerciseID] == nil {
                items[exerciseID] = item
            }
        }
        for performed in exercises where performed.plannedExerciseID == nil {
            guard let exerciseID = performed.exercise?.id, let item = items[exerciseID] else { continue }
            performed.plannedExerciseID = item.id
            performed.startExerciseID = exerciseID
            var planned = item.orderedPlannedSets[...]
            for log in performed.orderedSetLogs where log.plannedSetID == nil && log.createdAt == startedAt {
                guard let index = planned.firstIndex(where: { Self.hasTargets(of: $0, log) }) else { continue }
                log.plannedSetID = planned[index].id
                planned = planned[(index + 1)...]
            }
        }
    }

    /// Whether `log` holds the load and repetitions of `plannedSet` as its targets, as when the session started.
    private static func hasTargets(of plannedSet: PlannedSet, _ log: SetLog) -> Bool {
        log.targetWeightKg == plannedSet.weightKg
            && log.targetRepsMin == plannedSet.repsMin
            && log.targetRepsMax == plannedSet.repsMax
    }
}
