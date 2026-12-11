import Foundation

extension Session {
    /// Links its exercises and their sets to the plan they came from, for the sessions in progress at the
    /// migration to the version with the links:
    /// - an exercise without a link gets the exercise of its workout with the same library exercise
    ///   (`SessionExercise.plannedExerciseID`; a workout holds an exercise at most once), and that library
    ///   exercise as the one the plan had when the session started (`startExerciseID`);
    /// - the sets created with the session (`SetLog.plannedSetID`) each get, in this order: the planned set
    ///   in their place with the same planned load and repetitions as their targets; else the first planned
    ///   set left with them (sets removed during the session moved the others up); else the planned sets
    ///   left, in order (the plan's load or repetitions changed during the session). A set with no planned
    ///   set left came from one the plan no longer has: it gets an id no planned set has, so finishing does
    ///   not offer it as a set more than the plan.
    /// An exercise the workout no longer has, or one added during the session, stays without links, and so
    /// does a set added during it.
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
            let logs = performed.orderedSetLogs.filter { $0.plannedSetID == nil && $0.createdAt == startedAt }
            let links = Self.plannedSets(for: logs, in: item.orderedPlannedSets)
            for (log, plannedSet) in zip(logs, links) {
                log.plannedSetID = plannedSet?.id ?? UUID()
            }
        }
    }

    /// For each of `logs` (the sets created with the session, in order), the planned set of `plannedSets`
    /// it came from, or `nil` when none is left; each planned set at most once.
    private static func plannedSets(for logs: [SetLog], in plannedSets: [PlannedSet]) -> [PlannedSet?] {
        var links = [PlannedSet?](repeating: nil, count: logs.count)
        var used = Set<UUID>()
        // In their place, with the same targets.
        for (index, log) in logs.enumerated() where plannedSets.indices.contains(index) {
            let plannedSet = plannedSets[index]
            if hasTargets(of: plannedSet, log) {
                links[index] = plannedSet
                used.insert(plannedSet.id)
            }
        }
        // The first left with the same targets.
        for (index, log) in logs.enumerated() where links[index] == nil {
            if let plannedSet = plannedSets.first(where: { !used.contains($0.id) && hasTargets(of: $0, log) }) {
                links[index] = plannedSet
                used.insert(plannedSet.id)
            }
        }
        // The ones left, in order.
        var left = plannedSets.filter { !used.contains($0.id) }.makeIterator()
        for index in logs.indices where links[index] == nil {
            links[index] = left.next()
        }
        return links
    }

    /// Whether `log` holds the load and repetitions of `plannedSet` as its targets, as when the session started.
    private static func hasTargets(of plannedSet: PlannedSet, _ log: SetLog) -> Bool {
        log.targetWeightKg == plannedSet.weightKg
            && log.targetRepsMin == plannedSet.repsMin
            && log.targetRepsMax == plannedSet.repsMax
    }
}
