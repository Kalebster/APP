import Foundation
import SwiftData

/// What the migration from version 8 to version 9 fills in, once the new attributes exist: every session
/// gets the day and the time zone of the device (as the app counted its day until then), every finished
/// session its totals (`SessionTotals`) and whether each of its exercises is assisted
/// (`Session.recordAssistedExercises`), every exercise of a session in progress started from a workout the
/// exercise of that workout it came from, and its sets the planned sets they came from (`Session.linkToPlan`),
/// and the current week the goal of the weekly plan of that day (`WeekGoals`). Nothing is removed, and nothing else changes.
enum SessionRecordsMigration {
    static func fill(_ context: ModelContext, now: Date = AppClock.now, calendar: Calendar = TrainingDay.calendar) throws {
        let timeZone = calendar.timeZone
        for session in try context.fetch(FetchDescriptor<Session>()) {
            session.dayKey = TrainingDay.key(for: session.startedAt, in: timeZone)
            session.timeZoneIdentifier = timeZone.identifier
            if session.isActive {
                session.linkToPlan()
            } else {
                SessionTotals(of: session).record(in: session)
                session.recordAssistedExercises()
            }
        }
        try WeekGoals.recordCurrentWeek(in: context, now: now, calendar: calendar)
        try context.save()
    }
}
