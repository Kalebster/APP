import Foundation
import SwiftData

typealias Session = SchemaV10.Session

extension SchemaV10 {
    /// A performed workout. Part of the history: it keeps its own snapshots and
    /// does not depend on the planned workout still existing.
    ///
    /// Since version 9 it keeps its calendar day and time zone (so a workout never changes day when the
    /// iPhone is in another time zone) and, once finished, its totals (so the Histórico never opens every
    /// set). Indexed by day and by start, the two ways sessions are looked up.
    @Model
    final class Session {
        #Index<Session>([\.dayKey], [\.startedAt])

        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var startedAt: Date = Date.now
        /// `nil` while the session is in progress.
        var endedAt: Date?
        /// Name of the workout when the session was started.
        var workoutNameSnapshot: String = ""

        /// The planned workout this session came from; `nil` once that workout is deleted.
        var workout: Workout?

        /// The performed exercises. They belong to this session and are deleted with it.
        @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
        var exercises: [SessionExercise] = []

        /// The calendar day it started on, in the time zone it started in: "AAAA-MM-DD"
        /// (`TrainingDay.key(for:calendar:)`). It is the session's day everywhere: the week, the month,
        /// the sequence, the Histórico and the day shown. Added in version 9; the sessions of older stores
        /// get it from the time zone of the device at the migration.
        var dayKey: String = ""
        /// The identifier of the time zone it started in ("America/Sao_Paulo"). Added in version 9, as
        /// `dayKey`.
        var timeZoneIdentifier: String = ""
        /// The totals recorded when it is finished (`SessionTotals`), all 0 while it is in progress: the sets
        /// done without the warm-up sets, their repetitions, the exercises with a set done and the load
        /// lifted by the working and failure sets (Graviton left out), in kilograms. Added in version 9; the
        /// finished sessions of older stores get them at the migration.
        var doneSetCount: Int = 0
        var doneRepCount: Int = 0
        var exerciseCount: Int = 0
        var volumeKg: Double = 0
        /// The note of the workout ("dormi mal"), written when finishing and in "Corrigir treino"; `nil` without
        /// one. At most `NoteRules.sessionLimit` characters. It may speak of health: never in a log. Added in
        /// version 10.
        var note: String?

        /// A session started at `startedAt` in `timeZone`, which gives its day; by default the device's, as
        /// the app's days follow it (`TrainingDay.calendar`), changes included.
        init(startedAt: Date, workoutNameSnapshot: String, timeZone: TimeZone = TrainingDay.calendar.timeZone) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.startedAt = startedAt
            self.workoutNameSnapshot = workoutNameSnapshot
            self.dayKey = TrainingDay.key(for: startedAt, in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
        }

        var isActive: Bool {
            endedAt == nil
        }

        /// Total duration (`endedAt - startedAt`); `nil` while the session is in progress.
        var duration: TimeInterval? {
            endedAt.map { $0.timeIntervalSince(startedAt) }
        }

        /// The time zone it started in; the device's for a session without one.
        var timeZone: TimeZone {
            TimeZone(identifier: timeZoneIdentifier) ?? .current
        }

        /// A calendar of the device's kind (`TrainingDay.calendar`) in the time zone it started in: the
        /// date and time it shows are those of where it was done.
        var calendar: Calendar {
            var calendar = TrainingDay.calendar
            calendar.timeZone = timeZone
            return calendar
        }

        /// The moment that stands for it in `calendar`: when it started, or the noon of its own day when the
        /// device is now in a time zone where that moment falls on another day (`TrainingDay.shownDate`).
        func shownDate(in calendar: Calendar) -> Date {
            TrainingDay.shownDate(startedAt: startedAt, dayKey: dayKey, calendar: calendar)
        }

        /// `exercises` in performed order.
        var orderedExercises: [SessionExercise] {
            exercises.sortedByPosition()
        }
    }
}
