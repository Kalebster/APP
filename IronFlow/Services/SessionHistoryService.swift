import Foundation
import SwiftData

/// Business rules for the finished sessions of the history: "Corrigir treino" and "Apagar treino", from the
/// session's detail. The session in progress is `SessionService`'s and is never changed here.
///
/// Both change only that session, its performed exercises and its sets: never the planned workout, the
/// weekly plan, the exercises of the library or another session. Each is all or nothing.
@MainActor
struct SessionHistoryService {
    let context: ModelContext
    let now: @MainActor () -> Date

    init(context: ModelContext, now: @escaping @MainActor () -> Date = { AppClock.now }) {
        self.context = context
        self.now = now
    }

    /// Records `correction` in `session`: its day and duration (`SessionCorrection.timing(now:)`), its note, the type,
    /// load and repetitions of each set done, the sets and exercises taken out and the sets added; then
    /// numbers its exercises and sets again in order and records its totals again (`SessionTotals`), each
    /// exercise assisted or not as it was when the session was finished.
    ///
    /// Throws `HistoryEditError.sessionMissing` for a session deleted meanwhile,
    /// `HistoryEditError.sessionNotFinished` for the one in progress, and
    /// `HistoryEditError.invalidCorrection` when the correction cannot be saved (`SessionCorrection.problem`),
    /// without changing anything; `SaveError` when saving fails, with every change undone.
    func correct(_ session: Session, with correction: SessionCorrection) throws {
        try ensureFinished(session)
        if let problem = correction.problem {
            throw HistoryEditError.invalidCorrection(problem)
        }
        let timestamp = now()
        guard let timing = correction.timing(now: timestamp) else {
            throw HistoryEditError.invalidCorrection(.invalidDuration)
        }

        // Read and checked before anything changes, so an invalid value leaves the session as it was.
        var values: [UUID: (weightKg: Double?, reps: Int)] = [:]
        for exercise in correction.exercises {
            for entry in exercise.sets {
                guard let reps = SessionCorrection.reps(entry.repsText) else {
                    throw HistoryEditError.invalidCorrection(.invalidFields)
                }
                do {
                    let weight = try SessionCorrection.weightKg(entry.weightText)
                    values[entry.id] = (weight, reps)
                } catch {
                    throw HistoryEditError.invalidCorrection(.invalidFields)
                }
            }
        }

        if timing != correction.original {
            session.startedAt = timing.startedAt
            session.endedAt = timing.endedAt
            session.dayKey = timing.dayKey
        }
        session.note = NoteRules.stored(correction.noteText, limit: NoteRules.sessionLimit)

        let entries = Dictionary(correction.exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var kept: [SessionExercise] = []
        // The sets done of each exercise that stays, read here rather than from the relationships, which may
        // still list what was just deleted until the save.
        var done: [(wasAssisted: Bool, done: [SetLog])] = []
        for performed in session.orderedExercises {
            if correction.removedExerciseIDs.contains(performed.id) {
                // Its sets go with it.
                context.delete(performed)
                continue
            }
            guard let entry = entries[performed.id] else {
                // Not part of the correction (no set done): it stays as it is.
                done.append((performed.wasAssisted, performed.orderedSetLogs.filter(\.isCompleted)))
                kept.append(performed)
                continue
            }
            if entry.sets.isEmpty {
                // Every set done was taken out: the exercise goes, with any set not done it kept.
                context.delete(performed)
                continue
            }
            let sets = apply(entry, values: values, to: performed, at: timestamp)
            done.append((performed.wasAssisted, sets))
            kept.append(performed)
        }
        SortIndexing.renumber(kept, at: timestamp)

        session.updatedAt = timestamp
        SessionTotals(finished: done).record(in: session)
        try context.saveOrRollback()
        #if DEBUG
        ReviewProbe.note("CORRIGIU|\(session.id.uuidString)")
        #endif
    }

    /// Deletes the finished session, with its performed exercises and their sets, once the person
    /// confirmed. Nothing else points to it: the planned workout and the exercises only lose it from their
    /// lists. Throws `HistoryEditError.sessionMissing` for a session already deleted and
    /// `HistoryEditError.sessionNotFinished` for the one in progress; `SaveError` when saving fails, with
    /// nothing deleted.
    func delete(_ session: Session) throws {
        try ensureFinished(session)
        #if DEBUG
        let reviewID = session.id.uuidString
        #endif
        context.delete(session)
        try context.saveOrRollback()
        #if DEBUG
        ReviewProbe.note("APAGOU|\(reviewID)")
        #endif
    }

    // MARK: - Private

    private func ensureFinished(_ session: Session) throws {
        guard !session.isDeleted, session.modelContext != nil else { throw HistoryEditError.sessionMissing }
        guard session.endedAt != nil else { throw HistoryEditError.sessionNotFinished }
    }

    /// The sets done of `performed` become those of `entry`, in its order: the recorded ones take the values
    /// typed, the new ones are inserted as sets done, and those taken out are deleted. The sets not done
    /// stay after them, in their order. Returns its sets done, in order.
    private func apply(
        _ entry: SessionCorrection.ExerciseEntry,
        values: [UUID: (weightKg: Double?, reps: Int)],
        to performed: SessionExercise,
        at timestamp: Date
    ) -> [SetLog] {
        let logs = performed.orderedSetLogs
        let done = Dictionary(logs.filter(\.isCompleted).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var ordered: [SetLog] = []
        var used = Set<UUID>()
        for set in entry.sets {
            guard let value = values[set.id] else { continue }
            if let logID = set.logID, let log = done[logID] {
                if log.setType != set.type || log.weightKg != value.weightKg || log.reps != value.reps {
                    log.setType = set.type
                    log.weightKg = value.weightKg
                    log.reps = value.reps
                    log.updatedAt = timestamp
                }
                used.insert(logID)
                ordered.append(log)
            } else {
                let previous = ordered.last
                let log = SetLog(
                    sortIndex: ordered.count,
                    weightKg: value.weightKg,
                    reps: value.reps,
                    targetWeightKg: previous?.targetWeightKg,
                    targetRepsMin: previous?.targetRepsMin,
                    targetRepsMax: previous?.targetRepsMax,
                    setType: set.type
                )
                log.createdAt = timestamp
                log.updatedAt = timestamp
                log.isCompleted = true
                log.completedAt = previous?.completedAt ?? performed.session?.endedAt ?? timestamp
                context.insert(log)
                log.sessionExercise = performed
                ordered.append(log)
            }
        }
        for log in done.values where !used.contains(log.id) {
            context.delete(log)
        }
        SortIndexing.renumber(ordered + logs.filter { !$0.isCompleted }, at: timestamp)
        performed.updatedAt = timestamp
        return ordered
    }
}
