import Foundation

/// A finished session as its history detail shows it.
///
/// Built only from what the session recorded: its name, its totals, its note, its exercise snapshots and the sets
/// done. The planned workout and the library exercise are never read for what is shown (only to know
/// whether an exercise is a Graviton, whose kg is the help), so renaming, archiving or deleting them
/// changes nothing here. Plain values: the screen holding them cannot reach the store.
struct HistorySessionDetail: Equatable, Sendable {
    /// A performed exercise with a set done, in the recorded order.
    struct ExerciseRecord: Equatable, Identifiable, Sendable {
        let id: UUID
        let name: String
        /// A Graviton: its kg is the help of the machine.
        let isAssisted: Bool
        /// The sets done, in order, numbered among them, with their type, load and repetitions, as the
        /// history of an exercise shows them.
        let sets: [ExerciseHistory.SetRecord]
    }

    /// The session's name; a session without a planned workout is a "Treino livre".
    let name: String
    let startedAt: Date
    /// The session's calendar, in the time zone it started in: the date shows the day of the Histórico.
    let calendar: Calendar
    let duration: TimeInterval?
    /// The load lifted: kg × repetitions of the working and failure sets done, the Graviton left out
    /// (`SessionTotals.volumeKg`, recorded when the session was finished).
    let volumeKg: Double
    /// "Nota do treino"; `nil` without one.
    let note: String?
    let exercises: [ExerciseRecord]

    init(_ session: Session) {
        name = SessionFormatting.name(session.workoutNameSnapshot)
        startedAt = session.startedAt
        calendar = session.calendar
        duration = session.duration
        volumeKg = session.volumeKg
        note = session.note
        exercises = session.orderedExercises.compactMap { performed in
            let done = performed.orderedSetLogs.filter(\.isCompleted)
            guard !done.isEmpty else { return nil }
            return ExerciseRecord(
                id: performed.id,
                name: performed.exerciseNameSnapshot,
                isAssisted: performed.wasAssisted,
                sets: done.enumerated().map { index, log in
                    ExerciseHistory.SetRecord(number: index + 1, type: log.setType, weightKg: log.weightKg, reps: log.reps)
                }
            )
        }
    }
}

extension HistorySessionDetail {
    /// The duration's card: "55" "min" or "1" "h 02", "de treino".
    var durationTile: HistoryTile? {
        guard let duration else { return nil }
        let minutes = max(1, Int((max(0, duration) / 60).rounded()))
        let caption = String(localized: "de treino")
        let spoken = "\(SessionFormatting.spokenDurationText(duration)) \(caption)"
        if minutes < 60 {
            return HistoryTile(value: "\(minutes)", unit: "min", caption: caption, spoken: spoken)
        }
        let unit = String(localized: "h \(String(format: "%02ld", minutes % 60))")
        return HistoryTile(value: "\(minutes / 60)", unit: unit, caption: caption, spoken: spoken)
    }

    /// The volume's card: "8.120" "kg", "de volume".
    var volumeTile: HistoryTile {
        let number = SessionFormatting.kilogramsText(volumeKg)
        return HistoryTile(value: number, unit: "kg", caption: String(localized: "de volume"), spoken: String(localized: "\(number) kg de volume"))
    }
}

extension ExerciseHistory.SetRecord {
    /// What VoiceOver reads for a set of the detail: "Série 2, Válida: 62 kg × 10".
    var detailAccessibilityText: String {
        String(localized: "Série \(number), \(String(localized: type.displayName)): \(ExerciseHistoryFormatting.setText(self))")
    }
}
