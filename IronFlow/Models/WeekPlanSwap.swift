import Foundation
import SwiftData

typealias WeekPlanSwap = SchemaV9.WeekPlanSwap

extension SchemaV9 {
    /// "Mover para outro dia": the workouts of two days of one week swapped, only in that week. The weekly
    /// plan does not change; the week shows the plan with its swaps (`WeekPlanSwaps`).
    ///
    /// A swap holds while it is in its week and the weekly plan of both days is still the one it swapped
    /// (`fromWorkoutID` and `toWorkoutID`): changing the plan of one of them undoes it
    /// (`WeekPlanSwapService`), and the next week follows the plan again. A day is in at most one swap of a
    /// week: the service looks before inserting. The workouts are kept as their `id`, as in
    /// `WeeklyPlanDay`. Added in version 9, before it was released.
    @Model
    final class WeekPlanSwap {
        #Index<WeekPlanSwap>([\.weekStartKey])

        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// The Monday that starts the week, "AAAA-MM-DD" (`WeekGoals.weekStartKey(of:calendar:)`).
        var weekStartKey: String = ""
        /// The day the workout was moved from, 1 = Monday to 7 = Sunday (`TrainingDay.planWeekdays`).
        var fromWeekday: Int = 1
        /// The day it was moved to, a later day of the same week.
        var toWeekday: Int = 1
        /// The `id` of the workout the plan had on `fromWeekday` when it moved.
        var fromWorkoutID: UUID?
        /// The `id` of the workout the plan had on `toWeekday` when it moved; `nil` for a rest day.
        var toWorkoutID: UUID?

        init(weekStartKey: String, fromWeekday: Int, toWeekday: Int, fromWorkoutID: UUID?, toWorkoutID: UUID?) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.weekStartKey = weekStartKey
            self.fromWeekday = fromWeekday
            self.toWeekday = toWeekday
            self.fromWorkoutID = fromWorkoutID
            self.toWorkoutID = toWorkoutID
        }
    }
}
