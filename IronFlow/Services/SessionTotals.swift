import Foundation

/// What a finished session records (`Session.doneSetCount`, `doneRepCount`, `exerciseCount` and
/// `volumeKg`), so the Histórico reads its totals without opening its sets: computed from its sets once,
/// when it is finished (`SessionService.finishSession`), and at the migration for the sessions finished
/// before version 9.
struct SessionTotals: Equatable, Sendable {
    /// The sets done, without the warm-up sets ("Séries feitas, sem contar o aquecimento").
    var doneSetCount = 0
    /// The repetitions of those sets.
    var doneRepCount = 0
    /// The exercises with a set done, of any type.
    var exerciseCount = 0
    /// The load lifted, in kilograms: load × repetitions of the working and failure sets done, the Graviton
    /// exercises left out (`SessionProgress.volumeKg`).
    var volumeKg: Double = 0

    init(doneSetCount: Int = 0, doneRepCount: Int = 0, exerciseCount: Int = 0, volumeKg: Double = 0) {
        self.doneSetCount = doneSetCount
        self.doneRepCount = doneRepCount
        self.exerciseCount = exerciseCount
        self.volumeKg = volumeKg
    }

    /// The totals of the sets of `session`.
    init(of session: Session) {
        var sets: [SetLog] = []
        for performed in session.exercises {
            let done = performed.setLogs.filter(\.isCompleted)
            guard !done.isEmpty else { continue }
            exerciseCount += 1
            for log in done where log.setType != .warmup {
                doneSetCount += 1
                doneRepCount += max(0, log.reps ?? 0)
            }
            sets += done
        }
        volumeKg = SessionProgress.volumeKg(of: sets)
    }

    /// The totals of the sets done of a finished session's exercises, each assisted or not as it was
    /// recorded when the session was finished (`SessionExercise.wasAssisted`), not as the library says now:
    /// what "Corrigir treino" records again (`SessionHistoryService.correct(_:with:)`). `exercises` holds,
    /// for each exercise, whether it was assisted and its sets done.
    init(finished exercises: [(wasAssisted: Bool, done: [SetLog])]) {
        for exercise in exercises where !exercise.done.isEmpty {
            exerciseCount += 1
            for log in exercise.done {
                if log.setType != .warmup {
                    doneSetCount += 1
                    doneRepCount += max(0, log.reps ?? 0)
                }
                guard !exercise.wasAssisted, log.setType.countsTowardLiftedLoad,
                      let weightKg = log.weightKg, let reps = log.reps else { continue }
                volumeKg += weightKg * Double(reps)
            }
        }
    }

    /// The totals `session` recorded.
    init(recordedIn session: Session) {
        self.init(
            doneSetCount: session.doneSetCount,
            doneRepCount: session.doneRepCount,
            exerciseCount: session.exerciseCount,
            volumeKg: session.volumeKg
        )
    }

    /// Records these totals in `session`.
    func record(in session: Session) {
        session.doneSetCount = doneSetCount
        session.doneRepCount = doneRepCount
        session.exerciseCount = exerciseCount
        session.volumeKg = volumeKg
    }
}

extension Session {
    /// Records in each of its exercises whether it is assisted now (`SessionExercise.wasAssisted`): when the
    /// session is finished (`SessionService.finishSession`), and at the migration for the sessions finished
    /// before version 9.
    func recordAssistedExercises() {
        for performed in exercises {
            performed.wasAssisted = DefaultExerciseMuscles.isAssisted(performed.exercise)
        }
    }
}
