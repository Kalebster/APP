import Foundation
import SwiftData

/// The goal of each week (`WeekGoal`): written for the current week when the weekly plan changes, and read
/// by the "Sequência", which counts every past week with the goal it had then.
enum WeekGoals {
    /// The key of the Monday that starts the week of `date` in `calendar`.
    static func weekStartKey(of date: Date, calendar: Calendar) -> String {
        TrainingDay.key(for: WeekSummary.week(containing: date, calendar: calendar).start, calendar: calendar)
    }

    /// Writes the goal of the week of `now`, from the weekly plan as it is in `context` (its pending
    /// changes included): the days with a workout that exists. Inserts the week's record, or updates it when
    /// the goal changed; nothing is written when it is the same. Does not save: the caller saves it with the
    /// change of the plan.
    static func recordCurrentWeek(in context: ModelContext, now: Date, calendar: Calendar) throws {
        let plan = try context.fetch(FetchDescriptor<WeeklyPlanDay>()).filter { !$0.isDeleted }
        let workoutIDs = Set(plan.map(\.workoutID))
        let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { workoutIDs.contains($0.id) }))
        let days = WeeklyPlanSummary.plannedDayCount(plan: plan, workouts: workouts.filter { !$0.isDeleted })
        let key = weekStartKey(of: now, calendar: calendar)
        let found = try context.fetch(FetchDescriptor<WeekGoal>(predicate: #Predicate { $0.weekStartKey == key }))
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        if let kept = found.first {
            if kept.days != days {
                kept.days = days
                kept.updatedAt = now
            }
            for extra in found.dropFirst() {
                context.delete(extra)
            }
        } else {
            let record = WeekGoal(weekStartKey: key, days: days)
            record.createdAt = now
            record.updatedAt = now
            context.insert(record)
        }
    }

    /// `recordCurrentWeek`, after the plan was changed in `context`: if it fails, the change of the plan is
    /// undone too, so nothing of the failed operation is left to a later save.
    static func recordCurrentWeekOrRollBack(in context: ModelContext, now: Date, calendar: Calendar) throws {
        do {
            try recordCurrentWeek(in: context, now: now, calendar: calendar)
        } catch {
            context.rollback()
            throw error
        }
    }

    /// The goals recorded, the oldest week first.
    static func recorded(in context: ModelContext) throws -> [(weekStartKey: String, days: Int)] {
        try context.fetch(FetchDescriptor<WeekGoal>(sortBy: [SortDescriptor(\.weekStartKey)]))
            .map { (weekStartKey: $0.weekStartKey, days: $0.days) }
    }

    /// The goal of the week that starts on `weekStartKey`, from `records` (the oldest week first): that of
    /// the latest record of that week or before it; for a week before every record, that of the first one;
    /// `current` without records.
    static func goal(ofWeekStarting weekStartKey: String, records: [(weekStartKey: String, days: Int)], current: Int) -> Int {
        guard let first = records.first else { return current }
        return records.last { $0.weekStartKey <= weekStartKey }?.days ?? first.days
    }
}
