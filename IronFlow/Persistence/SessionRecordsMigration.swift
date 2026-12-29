import Foundation
import SwiftData

/// What the migration from version 8 to version 9 fills in, once the new attributes exist: every session
/// gets the day and the time zone of the device (as the app counted its day until then), every finished
/// session its totals and whether each of its exercises is assisted, every exercise of a session in progress
/// started from a workout the exercise of that workout it came from, and its sets the planned sets they came
/// from, and the current week the goal of the weekly plan of that day. Nothing is removed, and nothing else
/// changes.
///
/// Frozen with version 9: it runs on a store that has just become one, before the next stages, so it only
/// reads and writes the models of `SchemaV9`, named explicitly, and keeps the rules version 9 had, never the
/// app's (`SessionTotals`, `SetType`), which change with the later versions.
enum SessionRecordsMigration {
    static func fill(_ context: ModelContext, now: Date = AppClock.now, calendar: Calendar = TrainingDay.calendar) throws {
        let timeZone = calendar.timeZone
        for session in try context.fetch(FetchDescriptor<SchemaV9.Session>()) {
            session.dayKey = TrainingDay.key(for: session.startedAt, in: timeZone)
            session.timeZoneIdentifier = timeZone.identifier
            if session.endedAt == nil {
                linkToPlan(session)
            } else {
                recordTotals(of: session)
            }
        }
        try recordGoal(ofTheWeekOf: now, in: context, calendar: calendar)
        try context.save()
    }

    // MARK: - Finished sessions

    /// The keys of the set types of version 8 with a rule of their own; a working set, a failure set and an
    /// unknown key count for everything.
    private static let warmupKey = "warmup"
    private static let feederKey = "feeder"

    /// Records the totals of a finished session and whether each of its exercises is assisted: the sets done
    /// without the warm-up sets, their repetitions, the exercises with a set done of any type, and the load
    /// lifted by the sets done that are neither warm-up nor feeder sets, the assisted exercises left out.
    private static func recordTotals(of session: SchemaV9.Session) {
        var doneSetCount = 0
        var doneRepCount = 0
        var exerciseCount = 0
        var volumeKg = 0.0
        for performed in session.exercises {
            let isAssisted = isAssisted(performed.exercise)
            performed.wasAssisted = isAssisted
            let done = performed.setLogs.filter(\.isCompleted)
            guard !done.isEmpty else { continue }
            exerciseCount += 1
            for log in done {
                if log.setTypeRaw != warmupKey {
                    doneSetCount += 1
                    doneRepCount += max(0, log.reps ?? 0)
                }
                guard !isAssisted, log.setTypeRaw != warmupKey, log.setTypeRaw != feederKey,
                      let weightKg = log.weightKg, let reps = log.reps else { continue }
                volumeKg += weightKg * Double(reps)
            }
        }
        session.doneSetCount = doneSetCount
        session.doneRepCount = doneRepCount
        session.exerciseCount = exerciseCount
        session.volumeKg = volumeKg
    }

    /// Whether the exercise is done on a Graviton, whose kg is the help: one of the user's own by its choices, a
    /// built-in one by the library.
    private static func isAssisted(_ exercise: SchemaV9.Exercise?) -> Bool {
        guard let exercise else { return false }
        if exercise.isCustom {
            return exercise.equipmentRaw == Equipment.machine.rawValue && exercise.machineTypeRaw == MachineType.graviton.rawValue
        }
        return exercise.libraryKey.flatMap { DefaultExerciseMuscles.byKey[$0] }?.machine == .graviton
    }

    // MARK: - The session in progress

    /// Links the exercises of a session in progress and their sets to the plan they came from:
    /// - an exercise gets the exercise of its workout with the same library exercise (`plannedExerciseID`; a
    ///   workout holds an exercise at most once), and that library exercise as the one the plan had when the
    ///   session started (`startExerciseID`);
    /// - the sets created with the session (`plannedSetID`) each get, in this order: the planned set in their
    ///   place with the same planned load and repetitions as their targets; else the first planned set left with
    ///   them (sets removed during the session moved the others up); else the planned sets left, in order (the
    ///   plan's load or repetitions changed during the session). A set with no planned set left came from one the
    ///   plan no longer has: it gets an id no planned set has, so finishing does not offer it as a set more than
    ///   the plan.
    /// An exercise the workout no longer has, or one added during the session, stays without links, and so does a
    /// set added during it.
    private static func linkToPlan(_ session: SchemaV9.Session) {
        guard let workout = session.workout else { return }
        var items: [UUID: SchemaV9.WorkoutExercise] = [:]
        for item in workout.exercises {
            if let exerciseID = item.exercise?.id, items[exerciseID] == nil {
                items[exerciseID] = item
            }
        }
        for performed in session.exercises where performed.plannedExerciseID == nil {
            guard let exerciseID = performed.exercise?.id, let item = items[exerciseID] else { continue }
            performed.plannedExerciseID = item.id
            performed.startExerciseID = exerciseID
            let logs = performed.setLogs.sortedByPosition().filter { $0.plannedSetID == nil && $0.createdAt == session.startedAt }
            for (log, plannedSet) in zip(logs, plannedSets(for: logs, in: item.plannedSets.sortedByPosition())) {
                log.plannedSetID = plannedSet?.id ?? UUID()
            }
        }
    }

    /// For each of `logs` (the sets created with the session, in order), the planned set of `plannedSets`
    /// it came from, or `nil` when none is left; each planned set at most once.
    private static func plannedSets(for logs: [SchemaV9.SetLog], in plannedSets: [SchemaV9.PlannedSet]) -> [SchemaV9.PlannedSet?] {
        var links = [SchemaV9.PlannedSet?](repeating: nil, count: logs.count)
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
    private static func hasTargets(of plannedSet: SchemaV9.PlannedSet, _ log: SchemaV9.SetLog) -> Bool {
        log.targetWeightKg == plannedSet.weightKg
            && log.targetRepsMin == plannedSet.repsMin
            && log.targetRepsMax == plannedSet.repsMax
    }

    // MARK: - The goal of the week

    /// Records the goal of the week of `now`: the weekdays of the plan with a workout that exists. The table is
    /// new in version 9, so there is no record of the week yet.
    private static func recordGoal(ofTheWeekOf now: Date, in context: ModelContext, calendar: Calendar) throws {
        let plan = try context.fetch(FetchDescriptor<SchemaV4.WeeklyPlanDay>())
        let workoutIDs = Set(try context.fetch(FetchDescriptor<SchemaV9.Workout>()).map(\.id))
        let days = (1...7).filter { weekday in
            // The oldest record of a day, as the app reads it.
            let day = plan.filter { $0.weekday == weekday }
                .min { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
            return day.map { workoutIDs.contains($0.workoutID) } ?? false
        }.count
        let record = SchemaV9.WeekGoal(weekStartKey: WeekGoals.weekStartKey(of: now, calendar: calendar), days: days)
        record.createdAt = now
        record.updatedAt = now
        context.insert(record)
    }
}

extension SchemaV9.PlannedSet: PositionOrdered {}
extension SchemaV9.SetLog: PositionOrdered {}
