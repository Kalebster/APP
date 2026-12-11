import Foundation
import SwiftData

/// Business rules for the weekly plan: the workout of each day of the week, or a rest day.
///
/// A weekday holds at most one record. The rule is kept here, by looking before inserting, and not
/// by a uniqueness constraint in the store, which would replace a record silently. The same workout
/// can be planned on several days. Every change also writes the goal of the current week (`WeekGoals`)
/// and undoes the swaps of this week with the day changed (`WeekPlanSwapService`), in the same save.
@MainActor
struct WeeklyPlanService {
    let context: ModelContext
    let now: @MainActor () -> Date

    init(context: ModelContext, now: @escaping @MainActor () -> Date = { AppClock.now }) {
        self.context = context
        self.now = now
    }

    /// Plans `workout` for `weekday` (1 = Monday to 7 = Sunday), replacing the workout of that day.
    /// Planning the workout the day already has changes nothing. Should the store hold more than one
    /// record of the weekday, the oldest is kept and the others are removed.
    @discardableResult
    func setWorkout(_ workout: Workout, for weekday: Int) throws -> WeeklyPlanDay {
        guard TrainingDay.planWeekdays.contains(weekday) else { throw WeeklyPlanError.invalidWeekday }

        let found = try records(of: weekday)
        guard let kept = found.first else {
            let timestamp = now()
            let record = WeeklyPlanDay(weekday: weekday, workoutID: workout.id)
            record.createdAt = timestamp
            record.updatedAt = timestamp
            context.insert(record)
            try undoSwapsOrRollBack(of: weekday, now: timestamp)
            try WeekGoals.recordCurrentWeekOrRollBack(in: context, now: timestamp, calendar: TrainingDay.calendar)
            try context.saveOrRollback()
            return record
        }
        guard kept.workoutID != workout.id || found.count > 1 else { return kept }

        if kept.workoutID != workout.id {
            kept.workoutID = workout.id
            kept.updatedAt = now()
            try undoSwapsOrRollBack(of: weekday, now: now())
        }
        for extra in found.dropFirst() {
            context.delete(extra)
        }
        try WeekGoals.recordCurrentWeekOrRollBack(in: context, now: now(), calendar: TrainingDay.calendar)
        try context.saveOrRollback()
        return kept
    }

    /// Makes `weekday` a rest day. A day without a workout is left as it is.
    func clear(weekday: Int) throws {
        guard TrainingDay.planWeekdays.contains(weekday) else { throw WeeklyPlanError.invalidWeekday }

        let found = try records(of: weekday)
        guard !found.isEmpty else { return }
        for record in found {
            context.delete(record)
        }
        try undoSwapsOrRollBack(of: weekday, now: now())
        try WeekGoals.recordCurrentWeekOrRollBack(in: context, now: now(), calendar: TrainingDay.calendar)
        try context.saveOrRollback()
    }

    // MARK: - Private

    /// The plan of `weekday` changed: this week's swaps with that day are undone. If that fails, the change
    /// of the plan is undone too.
    private func undoSwapsOrRollBack(of weekday: Int, now: Date) throws {
        do {
            try WeekPlanSwapService.undoSwaps(of: weekday, in: context, now: now, calendar: TrainingDay.calendar)
        } catch {
            context.rollback()
            throw error
        }
    }

    /// The records of `weekday`, the oldest first.
    private func records(of weekday: Int) throws -> [WeeklyPlanDay] {
        try context.fetch(FetchDescriptor<WeeklyPlanDay>(predicate: #Predicate { $0.weekday == weekday }))
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }
}
