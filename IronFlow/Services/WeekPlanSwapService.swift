import Foundation
import SwiftData

/// Business rules for "Mover para outro dia": today's planned workout and the workout (or the rest) of a
/// later day of the week swap places, only in this week (`WeekPlanSwap`). The weekly plan does not change,
/// and the next week follows it again.
///
/// A day is in at most one swap of a week: the service looks before inserting. Changing the plan of a day
/// undoes the swaps of this week with that day (`undoSwaps(of:in:now:calendar:)`, called by
/// `WeeklyPlanService` in the same save); a swap whose days no longer have the plan it swapped (a workout
/// deleted) no longer holds (`WeekPlanSwaps.holding`) and is removed with the next move.
@MainActor
struct WeekPlanSwapService {
    let context: ModelContext
    let now: @MainActor () -> Date
    let calendar: Calendar

    init(context: ModelContext, now: @escaping @MainActor () -> Date = { AppClock.now }, calendar: Calendar = TrainingDay.calendar) {
        self.context = context
        self.now = now
        self.calendar = calendar
    }

    /// The swaps of this week that hold, the oldest first.
    func currentSwaps() throws -> [WeekPlanSwap] {
        let date = now()
        let key = WeekGoals.weekStartKey(of: date, calendar: calendar)
        let swaps = try context.fetch(FetchDescriptor<WeekPlanSwap>(predicate: #Predicate { $0.weekStartKey == key }))
        let plan = try context.fetch(FetchDescriptor<WeeklyPlanDay>())
        return WeekPlanSwaps.holding(swaps, weekStartKey: key, plan: plan)
    }

    /// Moves today's planned workout to `weekday`, a later day of this week, whose workout (or rest) comes
    /// to today, only this week. Today must have a planned workout that exists (`nothingToMove`), and
    /// neither day may already be in a swap of the week (`dayAlreadyMoved`). The swaps of other weeks, and
    /// those of this week that no longer hold, are removed in the same save.
    @discardableResult
    func moveToday(to weekday: Int) throws -> WeekPlanSwap {
        let date = now()
        let today = TrainingDay.planWeekday(of: date, calendar: calendar)
        guard TrainingDay.planWeekdays.contains(weekday), weekday > today else { throw WeeklyPlanError.invalidWeekday }

        let key = WeekGoals.weekStartKey(of: date, calendar: calendar)
        let plan = try context.fetch(FetchDescriptor<WeeklyPlanDay>())
        let all = try context.fetch(FetchDescriptor<WeekPlanSwap>())
        let holding = WeekPlanSwaps.holding(all, weekStartKey: key, plan: plan)
        guard WeekPlanSwaps.swap(of: today, in: holding) == nil, WeekPlanSwaps.swap(of: weekday, in: holding) == nil else {
            throw WeeklyPlanError.dayAlreadyMoved
        }
        guard let movedID = WeeklyPlanSummary.scheduledWorkoutID(plan: plan, weekday: today) else {
            throw WeeklyPlanError.nothingToMove
        }
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.id == movedID })
        descriptor.fetchLimit = 1
        guard try context.fetchCount(descriptor) > 0 else { throw WeeklyPlanError.nothingToMove }

        let kept = Set(holding.map(\.id))
        for stale in all where !kept.contains(stale.id) {
            context.delete(stale)
        }
        let swap = WeekPlanSwap(
            weekStartKey: key,
            fromWeekday: today,
            toWeekday: weekday,
            fromWorkoutID: movedID,
            toWorkoutID: WeeklyPlanSummary.scheduledWorkoutID(plan: plan, weekday: weekday)
        )
        swap.createdAt = date
        swap.updatedAt = date
        context.insert(swap)
        try context.saveOrRollback()
        return swap
    }

    /// "Desfazer a troca de dia": both days follow the plan again this week. A swap already undone (a second
    /// tap) changes nothing; returns whether it was undone now.
    @discardableResult
    func undo(swapID: UUID) throws -> Bool {
        var descriptor = FetchDescriptor<WeekPlanSwap>(predicate: #Predicate { $0.id == swapID })
        descriptor.fetchLimit = 1
        guard let swap = try context.fetch(descriptor).first else { return false }
        context.delete(swap)
        try context.saveOrRollback()
        return true
    }

    /// The plan of `weekday` changed: the swaps of the week of `now` with that day are undone. Does not save:
    /// the caller saves them with the change of the plan.
    static func undoSwaps(of weekday: Int, in context: ModelContext, now: Date, calendar: Calendar) throws {
        let key = WeekGoals.weekStartKey(of: now, calendar: calendar)
        let swaps = try context.fetch(FetchDescriptor<WeekPlanSwap>(predicate: #Predicate {
            $0.weekStartKey == key && ($0.fromWeekday == weekday || $0.toWeekday == weekday)
        }))
        for swap in swaps {
            context.delete(swap)
        }
    }
}
