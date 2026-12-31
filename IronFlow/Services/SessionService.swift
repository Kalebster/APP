import Foundation
import SwiftData

/// When a session being finished ends.
enum SessionEnd: Equatable, Sendable {
    /// The moment it is finished.
    case now
    /// The moment its last set was completed, for a session left open after the workout.
    case lastCompletedSet
}

/// What "Substituir exercício" did in the session in progress.
struct SessionReplacement {
    /// The performed exercise that now holds the new exercise.
    let performed: SessionExercise
    /// Whether the sets done stayed with the old exercise and the new one came right after it, with the
    /// sets left ("… entrou nas séries que faltam"), rather than taking its place.
    let keepsDoneSets: Bool
}

/// A set removed from the session in progress, kept so "Desfazer" can put it back as it was: the same id,
/// the same place among its exercise's sets and the same values.
struct RemovedSet: Equatable, Sendable {
    let id: UUID
    /// The performed exercise it belonged to.
    let sessionExerciseID: UUID
    /// Its place among the exercise's sets, from 0.
    let index: Int
    let createdAt: Date
    let weightKg: Double?
    let reps: Int?
    let isCompleted: Bool
    let completedAt: Date?
    let targetWeightKg: Double?
    let targetRepsMin: Int?
    let targetRepsMax: Int?
    let setTypeRaw: String
    /// The planned set it came from (`SetLog.plannedSetID`), which it keeps once back.
    var plannedSetID: UUID?
    /// Its own rest (`SetLog.restSeconds`).
    var restSeconds: Int?
}

/// Business rules for performed workouts (sessions) and their sets.
///
/// At most one session is active (`endedAt == nil`). Only the active session can be
/// changed; finished sessions are history and read-only.
@MainActor
struct SessionService {
    let context: ModelContext
    let now: @MainActor () -> Date

    init(context: ModelContext, now: @escaping @MainActor () -> Date = { AppClock.now }) {
        self.context = context
        self.now = now
    }

    /// The single session in progress, if any.
    ///
    /// Throws `SessionError.multipleActiveSessions` when the store holds more than one session in
    /// progress, a state the app never creates (starting a session requires none in progress); it is
    /// reported as an inconsistency instead of silently picking one. Screens list the sessions in
    /// progress with `activeSessionsDescriptor`.
    func activeSession() throws -> Session? {
        var descriptor = FetchDescriptor<Session>(predicate: #Predicate { $0.endedAt == nil })
        descriptor.fetchLimit = 2
        let sessions = try context.fetch(descriptor)
        guard sessions.count <= 1 else { throw SessionError.multipleActiveSessions }
        return sessions.first
    }

    /// Sessions in progress, the most recently started first. Normally at most one; should the
    /// store ever hold more, the screens show the first and the next once it is finished or discarded.
    nonisolated static var activeSessionsDescriptor: FetchDescriptor<Session> {
        FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
    }

    /// Every finished session, the most recently started first.
    nonisolated static var finishedSessionsDescriptor: FetchDescriptor<Session> {
        FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
    }

    /// How many finished sessions "Treinos recentes" shows.
    nonisolated static var recentSessionsLimit: Int { 3 }

    /// How long after its last completed set a session counts as left open after the workout:
    /// finishing it then offers the time of that set as its end.
    nonisolated static var forgottenSessionThreshold: TimeInterval { 3_600 }

    /// The latest finished sessions (`endedAt != nil`), the most recently started first, at most
    /// `recentSessionsLimit`. The limit is part of the query, so no more than that is ever read.
    nonisolated static var recentSessionsDescriptor: FetchDescriptor<Session> {
        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = recentSessionsLimit
        return descriptor
    }

    /// Starts a session from a workout, copying names, muscle groups, order, groups, targets, set types and
    /// the rest of each exercise and of each set, and linking each exercise to the one of the workout it came from
    /// (`SessionExercise.plannedExerciseID`).
    /// Later changes to the workout do not affect the session.
    ///
    /// The sets start empty: the planned load is kept as the set's target and offered in its empty
    /// field, with the values of the last time (see `LastPerformance`), and checking the set records it.
    @discardableResult
    func startSession(from workout: Workout) throws -> Session {
        try ensureNoActiveSession()

        let items = workout.orderedExercises
        guard !items.isEmpty else { throw WorkoutError.workoutHasNoExercises }
        var plan: [(item: UUID, exercise: Exercise, sets: [PlannedSet], restSeconds: Int)] = []
        for item in items {
            guard let exercise = item.exercise else { throw WorkoutError.exerciseMissing }
            let sets = item.orderedPlannedSets
            guard !sets.isEmpty else { throw WorkoutError.plannedSetsMissing }
            plan.append((item.id, exercise, sets, item.restSeconds))
        }

        let timestamp = now()
        let session = Session(startedAt: timestamp, workoutNameSnapshot: workout.name)
        session.createdAt = timestamp
        session.updatedAt = timestamp
        context.insert(session)
        session.workout = workout

        // The groups as they are now, even with an order not finished in the editor.
        let groups = ExerciseGroups.normalized(items.map(\.groupEntry))
        for (exerciseIndex, entry) in plan.enumerated() {
            let performed = SessionExercise(
                sortIndex: exerciseIndex,
                exerciseNameSnapshot: entry.exercise.name,
                muscleGroupSnapshot: entry.exercise.muscleGroup
            )
            performed.createdAt = timestamp
            performed.updatedAt = timestamp
            context.insert(performed)
            performed.session = session
            performed.exercise = entry.exercise
            performed.restSeconds = entry.restSeconds
            performed.plannedExerciseID = entry.item
            performed.startExerciseID = entry.exercise.id
            performed.groupID = groups[exerciseIndex]

            for (setIndex, planned) in entry.sets.enumerated() {
                let log = makeSetLog(sortIndex: setIndex, planned: PlannedSetValues(planned), setType: planned.setType, at: timestamp)
                log.plannedSetID = planned.id
                log.restSeconds = planned.restSeconds
                log.sessionExercise = performed
            }
        }

        try context.saveOrRollback()
        return session
    }

    /// Starts a session without a planned workout ("treino livre"); exercises are added during it.
    @discardableResult
    func startFreeSession() throws -> Session {
        try ensureNoActiveSession()

        let timestamp = now()
        let session = Session(startedAt: timestamp, workoutNameSnapshot: "")
        session.createdAt = timestamp
        session.updatedAt = timestamp
        context.insert(session)
        try context.saveOrRollback()
        return session
    }

    /// Appends exercises to the active session, in the given order, each with the sets an exercise added
    /// to a workout gets (`WorkoutService.defaultPlannedSets`: three working sets of 8 to 12), empty, and no
    /// rest timer ("Sem timer"), whatever their rest in a workout.
    ///
    /// Changes only the session: the planned workout is never touched. An exercise cannot be in
    /// the session twice and an archived exercise cannot be added. All or nothing.
    @discardableResult
    func addExercises(_ exercises: [Exercise], to session: Session) throws -> [SessionExercise] {
        guard session.isActive else { throw SessionError.sessionNotActive }
        var usedIDs = Set(session.exercises.compactMap { $0.exercise?.id })
        for exercise in exercises {
            guard !exercise.isArchived else { throw WorkoutError.exerciseArchived }
            guard usedIDs.insert(exercise.id).inserted else { throw WorkoutError.exerciseAlreadyInWorkout }
        }
        guard !exercises.isEmpty else { return [] }

        let timestamp = now()
        let firstIndex = session.exercises.count
        let added = exercises.enumerated().map { offset, exercise in
            let performed = SessionExercise(
                sortIndex: firstIndex + offset,
                exerciseNameSnapshot: exercise.name,
                muscleGroupSnapshot: exercise.muscleGroup
            )
            performed.createdAt = timestamp
            performed.updatedAt = timestamp
            context.insert(performed)
            performed.session = session
            performed.exercise = exercise
            performed.restSeconds = RestDuration.noTimer
            for (setIndex, values) in WorkoutService.defaultPlannedSets.enumerated() {
                makeSetLog(sortIndex: setIndex, planned: values, setType: .working, at: timestamp).sessionExercise = performed
            }
            return performed
        }
        session.updatedAt = timestamp
        try context.saveOrRollback()
        return added
    }

    /// "+ Adicionar série": appends a set to a performed exercise of the active session, with the load, the
    /// targets and the type of its last set, no repetitions, no planned set (a set more than the plan) and no
    /// rest of its own. It follows the editor's rule (`SetType.typeOfCopy`, `setToCopy`): after a warm-up or
    /// feeder set it is a working set as the last working one, or an empty one without any. Changes only the
    /// session, never the planned workout.
    @discardableResult
    func addSetCopyingLast(to performed: SessionExercise) throws -> SetLog {
        guard let session = performed.session, session.isActive else { throw SessionError.sessionNotActive }

        let timestamp = now()
        let logs = performed.orderedSetLogs
        let log = makeSetLog(
            sortIndex: logs.count,
            copying: logs.setToCopy(type: \.setType),
            type: logs.last?.setType.typeOfCopy ?? .working,
            at: timestamp
        )
        log.sessionExercise = performed
        performed.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
        return log
    }

    /// Copies a set of the active session right below it: the same type, load, repetitions and targets, not
    /// done, no planned set (a set more than the plan) and no rest of its own. The sets after it move down.
    /// Changes only the session, never the planned workout.
    @discardableResult
    func copySet(_ log: SetLog) throws -> SetLog {
        let session = try activeSession(of: log)
        guard let performed = log.sessionExercise else { throw SessionError.sessionNotActive }

        let timestamp = now()
        var ordered = performed.orderedSetLogs
        let index = (ordered.firstIndex { $0.id == log.id } ?? ordered.count - 1) + 1
        let copy = SetLog(
            sortIndex: index,
            weightKg: log.weightKg,
            reps: log.reps,
            targetWeightKg: log.targetWeightKg,
            targetRepsMin: log.targetRepsMin,
            targetRepsMax: log.targetRepsMax,
            setType: log.setType
        )
        copy.createdAt = timestamp
        copy.updatedAt = timestamp
        context.insert(copy)
        copy.sessionExercise = performed
        ordered.insert(copy, at: index)
        SortIndexing.renumber(ordered, at: timestamp)
        performed.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
        return copy
    }

    /// Removes a set of the active session; the sets after it move up. The exercise keeps at least 1 set
    /// (`SessionError.lastSet`). Returns what "Desfazer" needs to put it back (`restoreSet`). Changes only
    /// the session, never the planned workout or the history.
    @discardableResult
    func removeSet(_ log: SetLog) throws -> RemovedSet {
        let session = try activeSession(of: log)
        guard let performed = log.sessionExercise else { throw SessionError.sessionNotActive }
        let ordered = performed.orderedSetLogs
        guard ordered.count > 1 else { throw SessionError.lastSet }

        let removed = RemovedSet(
            id: log.id,
            sessionExerciseID: performed.id,
            index: ordered.firstIndex { $0.id == log.id } ?? ordered.count - 1,
            createdAt: log.createdAt,
            weightKg: log.weightKg,
            reps: log.reps,
            isCompleted: log.isCompleted,
            completedAt: log.completedAt,
            targetWeightKg: log.targetWeightKg,
            targetRepsMin: log.targetRepsMin,
            targetRepsMax: log.targetRepsMax,
            setTypeRaw: log.setTypeRaw,
            plannedSetID: log.plannedSetID,
            restSeconds: log.restSeconds
        )
        let timestamp = now()
        SortIndexing.renumber(ordered.filter { $0.id != log.id }, at: timestamp)
        performed.updatedAt = timestamp
        session.updatedAt = timestamp
        context.delete(log)
        try context.saveOrRollback()
        return removed
    }

    /// "Desfazer": puts a removed set back in its exercise, with its id, its place (or the end, when the
    /// exercise has fewer sets now) and its values, done or not. Throws `SessionError.setNotRestorable`
    /// when its exercise is no longer in the session in progress, or the set is already there.
    @discardableResult
    func restoreSet(_ removed: RemovedSet) throws -> SetLog {
        let exerciseID = removed.sessionExerciseID
        var descriptor = FetchDescriptor<SessionExercise>(predicate: #Predicate { $0.id == exerciseID })
        descriptor.fetchLimit = 1
        guard let performed = try context.fetch(descriptor).first,
              let session = performed.session, session.isActive,
              !performed.setLogs.contains(where: { $0.id == removed.id })
        else { throw SessionError.setNotRestorable }

        let timestamp = now()
        var ordered = performed.orderedSetLogs
        let log = SetLog(
            sortIndex: removed.index,
            weightKg: removed.weightKg,
            reps: removed.reps,
            targetWeightKg: removed.targetWeightKg,
            targetRepsMin: removed.targetRepsMin,
            targetRepsMax: removed.targetRepsMax
        )
        log.id = removed.id
        log.setTypeRaw = removed.setTypeRaw
        log.plannedSetID = removed.plannedSetID
        log.restSeconds = removed.restSeconds
        log.isCompleted = removed.isCompleted
        log.completedAt = removed.completedAt
        log.createdAt = removed.createdAt
        log.updatedAt = timestamp
        context.insert(log)
        log.sessionExercise = performed
        ordered.insert(log, at: min(removed.index, ordered.count))
        SortIndexing.renumber(ordered, at: timestamp)
        performed.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
        return log
    }

    /// Removes a performed exercise and its sets from the active session; the exercises after it move
    /// up. Its group ends when only one is left in it; two others of a "tri-set" stay together. Changes only the session, never the planned workout or the history.
    func removeExercise(_ performed: SessionExercise) throws {
        guard let session = performed.session, session.isActive else { throw SessionError.sessionNotActive }

        let timestamp = now()
        let remaining = session.orderedExercises.filter { $0.id != performed.id }
        SortIndexing.renumber(remaining, at: timestamp)
        ExerciseGroups.settle(remaining, at: timestamp)
        session.updatedAt = timestamp
        context.delete(performed)
        try context.saveOrRollback()
    }

    /// "Substituir exercício" in the session in progress. Changes only the session, never the planned
    /// workout, and the sets done are never lost:
    /// - without a set done, `exercise` takes the place of the performed exercise: its sets keep their
    ///   number, their type and their target repetitions, without load (typed or planned) or repetitions,
    ///   and the rest, of the exercise and of each set, stays;
    /// - with sets done, those stay with the performed exercise (the history keeps them with it), and
    ///   `exercise` comes right after it with the sets not done, in the same way, and the same rest; the
    ///   exercises after it move one place down. Should every set be done, it comes with one empty
    ///   working set.
    ///
    /// Its group stays; with sets done, the two exercises are one place in it (`ExerciseGroups.Entry.placeID`).
    ///
    /// The rules of adding hold: an archived exercise, or one already in the session (the performed
    /// exercise's own included), is refused and nothing changes. All or nothing.
    @discardableResult
    func replaceExercise(_ performed: SessionExercise, with exercise: Exercise) throws -> SessionReplacement {
        guard let session = performed.session, session.isActive else { throw SessionError.sessionNotActive }
        guard !exercise.isArchived else { throw WorkoutError.exerciseArchived }
        guard !session.exercises.contains(where: { $0.exercise?.id == exercise.id }) else {
            throw WorkoutError.exerciseAlreadyInWorkout
        }

        let timestamp = now()
        let logs = performed.orderedSetLogs
        let done = logs.filter(\.isCompleted)
        let left = logs.filter { !$0.isCompleted }
        session.updatedAt = timestamp
        performed.updatedAt = timestamp

        guard !done.isEmpty else {
            performed.exercise = exercise
            performed.exerciseNameSnapshot = exercise.name
            performed.muscleGroupSnapshotRaw = exercise.muscleGroup.rawValue
            for log in logs {
                clearForReplacement(log, at: timestamp)
            }
            try context.saveOrRollback()
            return SessionReplacement(performed: performed, keepsDoneSets: false)
        }

        let added = SessionExercise(
            sortIndex: performed.sortIndex + 1,
            exerciseNameSnapshot: exercise.name,
            muscleGroupSnapshot: exercise.muscleGroup
        )
        added.createdAt = timestamp
        added.updatedAt = timestamp
        context.insert(added)
        added.session = session
        added.exercise = exercise
        added.restSeconds = performed.restSeconds
        // It takes the place of the planned exercise in the sets left, so finishing compares it with that one;
        // the sets left keep their planned sets.
        added.plannedExerciseID = performed.plannedExerciseID
        added.startExerciseID = performed.startExerciseID
        added.groupID = performed.groupID
        if left.isEmpty {
            makeSetLog(sortIndex: 0, copying: nil, type: .working, at: timestamp).sessionExercise = added
        } else {
            for (index, log) in left.enumerated() {
                log.sessionExercise = added
                log.sortIndex = index
                clearForReplacement(log, at: timestamp)
            }
        }
        SortIndexing.renumber(done, at: timestamp)

        var order = session.orderedExercises.filter { $0.id != added.id }
        let position = order.firstIndex { $0.id == performed.id }.map { $0 + 1 } ?? order.count
        order.insert(added, at: position)
        SortIndexing.renumber(order, at: timestamp)
        try context.saveOrRollback()
        return SessionReplacement(performed: added, keepsDoneSets: true)
    }

    /// How many of the latest finished sessions "Última vez" reads at once, before looking for an exercise.
    nonisolated static var lastPerformanceBatchSize: Int { 20 }

    /// "Última vez" for the exercises of `session`: the sets done the last time each one was performed, by
    /// exercise id (see `LastPerformance.previousSets`). The latest sessions, read at once, almost always have every
    /// exercise; the store finds the last session of each one missing there, so a long history is never read whole,
    /// even for an exercise never done.
    func lastPerformances(for session: Session, latest: Int = lastPerformanceBatchSize) throws -> [UUID: [PreviousSet]] {
        let exerciseIDs = Set(session.exercises.compactMap { $0.exercise?.id })
        guard !exerciseIDs.isEmpty else { return [:] }
        var descriptor = Self.finishedSessionsDescriptor
        descriptor.fetchLimit = latest
        let sessions = try context.fetch(descriptor)
        var found = LastPerformance.previousSets(for: exerciseIDs, in: sessions, excluding: session.id)
        // Fewer than asked for: that was the whole history.
        guard sessions.count == latest else { return found }
        for exerciseID in exerciseIDs.subtracting(found.keys) {
            found[exerciseID] = try lastPerformance(of: exerciseID, excluding: session.id)
        }
        return found
    }

    /// The sets done the last time an exercise was performed; `nil` when it never was. Almost always in the last
    /// finished session that has it; one with none of its sets done sends the search to the one before.
    private func lastPerformance(of exerciseID: UUID, excluding sessionID: UUID) throws -> [PreviousSet]? {
        var descriptor = Self.finishedSessionsDescriptor
        descriptor.predicate = #Predicate { session in
            session.endedAt != nil && session.id != sessionID && session.exercises.contains { $0.exercise?.id == exerciseID }
        }
        descriptor.fetchLimit = 1
        var offset = 0
        while true {
            descriptor.fetchOffset = offset
            guard let last = try context.fetch(descriptor).first else { return nil }
            if let sets = LastPerformance.previousSets(for: [exerciseID], in: [last], excluding: sessionID)[exerciseID] {
                return sets
            }
            offset += 1
        }
    }

    /// Changes the type of a set of the active session, done or not. Changes only the session, never
    /// the planned workout.
    func setType(_ setType: SetType, of log: SetLog) throws {
        let session = try activeSession(of: log)
        guard log.setType != setType else { return }

        let timestamp = now()
        log.setType = setType
        log.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Changes the rest after one set of the active session, in seconds (0 is "Sem timer"); `nil` gives it back
    /// the rest of its exercise. Only for this session: the planned workout never changes, not even in
    /// "Atualizar o treino".
    func setOwnRest(_ seconds: Int?, of log: SetLog) throws {
        let session = try activeSession(of: log)
        guard seconds.map(RestDuration.isValid) ?? true else { throw ValidationError.invalidRest }
        guard log.restSeconds != seconds else { return }

        let timestamp = now()
        log.restSeconds = seconds
        log.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// "Nota do treino", of the session in progress: kept as typed so far, so it is there when the sheet is
    /// opened again or the app closes; empty is no note. Discarding the session deletes it.
    func setNote(_ text: String, of session: Session) throws {
        guard session.isActive else { throw SessionError.sessionNotActive }
        let note = NoteRules.stored(text, limit: NoteRules.sessionLimit)
        guard session.note != note else { return }

        session.note = note
        session.updatedAt = now()
        try context.saveOrRollback()
    }

    /// Edits the values of a set without changing whether it is completed.
    /// A completed set must keep a repetition count.
    func updateSetValues(_ log: SetLog, weightKg: Double?, reps: Int?) throws {
        let session = try activeSession(of: log)
        try Validation.performedWeight(weightKg)
        if let reps {
            try Validation.performedReps(reps)
        } else if log.isCompleted {
            throw SessionError.repsRequired
        }

        let timestamp = now()
        log.weightKg = weightKg
        log.reps = reps
        log.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Records what was performed and marks the set as completed.
    func completeSet(_ log: SetLog, weightKg: Double?, reps: Int?) throws {
        let session = try activeSession(of: log)
        guard let reps else { throw SessionError.repsRequired }
        try Validation.performedReps(reps)
        try Validation.performedWeight(weightKg)

        let timestamp = now()
        log.weightKg = weightKg
        log.reps = reps
        if !log.isCompleted {
            log.isCompleted = true
            log.completedAt = timestamp
        }
        log.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Marks the set as not completed. The entered values are kept.
    func uncompleteSet(_ log: SetLog) throws {
        let session = try activeSession(of: log)
        guard log.isCompleted else { return }

        let timestamp = now()
        log.isCompleted = false
        log.completedAt = nil
        log.updatedAt = timestamp
        session.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// The end offered when the session is finished: the time its last set was completed, when that
    /// was more than `forgottenSessionThreshold` ago (the session was probably left open after the
    /// workout). `nil` otherwise. It is the time `finishSession(_:endingAt: .lastCompletedSet)` records.
    func suggestedEnd(for session: Session) -> Date? {
        guard session.isActive, let completion = lastCompletionTime(of: session) else { return nil }
        let timestamp = now()
        guard timestamp.timeIntervalSince(completion) > Self.forgottenSessionThreshold else { return nil }
        return endTime(of: session, at: completion, now: timestamp)
    }

    /// Ends the session, now or when its last set was completed. The end is never before the start
    /// nor after now. Only what was done is saved: the sets not completed are deleted, and so is an
    /// exercise without any set completed, which leaves its group; what is left is numbered again in order. Sessions finished
    /// before keep everything they recorded. A session without any completed set cannot be finished
    /// (it must be discarded instead). All or nothing.
    func finishSession(_ session: Session, endingAt end: SessionEnd = .now) throws {
        guard session.isActive else { throw SessionError.sessionNotActive }
        let hasCompletedSet = session.exercises.contains { performed in
            performed.setLogs.contains(where: \.isCompleted)
        }
        guard hasCompletedSet else { throw SessionError.noCompletedSets }

        let timestamp = now()
        // A completed set always has its completion time; should one ever lack it, the session ends now.
        let requested = switch end {
        case .now: timestamp
        case .lastCompletedSet: lastCompletionTime(of: session) ?? timestamp
        }
        var kept: [SessionExercise] = []
        for performed in session.orderedExercises {
            let logs = performed.orderedSetLogs
            let done = logs.filter(\.isCompleted)
            if done.isEmpty {
                // Its sets go with it.
                context.delete(performed)
                continue
            }
            if done.count < logs.count {
                for log in logs where !log.isCompleted {
                    context.delete(log)
                }
                SortIndexing.renumber(done, at: timestamp)
                performed.updatedAt = timestamp
            }
            kept.append(performed)
        }
        SortIndexing.renumber(kept, at: timestamp)
        ExerciseGroups.settle(kept, at: timestamp)
        session.endedAt = endTime(of: session, at: requested, now: timestamp)
        session.updatedAt = timestamp
        // The sets not done were deleted above and count nothing: the totals are those of what was done.
        SessionTotals(of: session).record(in: session)
        session.recordAssistedExercises()
        try context.saveOrRollback()
    }

    /// Deletes the active session and only its own data.
    func discardSession(_ session: Session) throws {
        guard session.isActive else { throw SessionError.sessionNotActive }

        context.delete(session)
        try context.saveOrRollback()
    }

    // MARK: - Private

    /// Only one session can be in progress; any session still open blocks a new one.
    private func ensureNoActiveSession() throws {
        var descriptor = Self.activeSessionsDescriptor
        descriptor.fetchLimit = 1
        guard try context.fetchCount(descriptor) == 0 else { throw SessionError.activeSessionExists }
    }

    /// A new, not completed set with the load and the targets of `previous`; empty without one.
    private func makeSetLog(sortIndex: Int, copying previous: SetLog?, type: SetType, at timestamp: Date) -> SetLog {
        let log = SetLog(
            sortIndex: sortIndex,
            weightKg: previous?.weightKg,
            reps: nil,
            targetWeightKg: previous?.targetWeightKg,
            targetRepsMin: previous?.targetRepsMin,
            targetRepsMax: previous?.targetRepsMax,
            setType: type
        )
        log.createdAt = timestamp
        log.updatedAt = timestamp
        context.insert(log)
        return log
    }

    /// A new, empty set with the targets of a planned set: the planned load is a target, offered as a
    /// suggestion, never a value done.
    private func makeSetLog(sortIndex: Int, planned: PlannedSetValues, setType: SetType, at timestamp: Date) -> SetLog {
        let log = SetLog(
            sortIndex: sortIndex,
            weightKg: nil,
            reps: nil,
            targetWeightKg: planned.weightKg,
            targetRepsMin: planned.repsMin,
            targetRepsMax: planned.repsMax,
            setType: setType
        )
        log.createdAt = timestamp
        log.updatedAt = timestamp
        context.insert(log)
        return log
    }

    /// A set not done, moved to another exercise: its number and type stay, and so do its target
    /// repetitions and its planned set; the load (typed or planned) and the repetitions go.
    private func clearForReplacement(_ log: SetLog, at timestamp: Date) {
        log.weightKg = nil
        log.reps = nil
        log.targetWeightKg = nil
        log.updatedAt = timestamp
    }

    /// When the most recently completed set of the session was completed; `nil` without one.
    private func lastCompletionTime(of session: Session) -> Date? {
        Self.lastCompletionTime(of: session)
    }

    /// When the most recently completed set of `session` was completed; `nil` without one.
    static func lastCompletionTime(of session: Session) -> Date? {
        session.exercises.flatMap(\.setLogs).compactMap { $0.isCompleted ? $0.completedAt : nil }.max()
    }

    /// `date` kept between the start of the session and now; the start when the clock is behind it.
    private func endTime(of session: Session, at date: Date, now timestamp: Date) -> Date {
        min(max(date, session.startedAt), max(timestamp, session.startedAt))
    }

    private func activeSession(of log: SetLog) throws -> Session {
        guard let session = log.sessionExercise?.session, session.isActive else {
            throw SessionError.sessionNotActive
        }
        return session
    }
}
