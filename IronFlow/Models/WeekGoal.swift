import Foundation
import SwiftData

typealias WeekGoal = SchemaV9.WeekGoal

extension SchemaV9 {
    /// The goal of a week as it was that week: the days of the weekly plan with a workout. Kept so the
    /// "Sequência" counts every past week with the goal it had then, not today's.
    ///
    /// Written for the current week each time the weekly plan changes (`WeekGoals.recordCurrentWeek`), and
    /// at the migration to version 9, from the plan of that day. A week without a record has the goal of
    /// the latest record before it; the weeks before the first record have the goal of the first one. A week
    /// has at most one record: the writer looks before inserting. There is no uniqueness constraint on
    /// `weekStartKey`, because a constraint would make the store replace a record silently. Added in
    /// version 9.
    @Model
    final class WeekGoal {
        #Index<WeekGoal>([\.weekStartKey])

        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// The Monday that starts the week, "AAAA-MM-DD" (`TrainingDay.key(for:calendar:)`).
        var weekStartKey: String = ""
        /// The days of the goal: the days of the weekly plan with a workout that exists; 0 without a plan.
        var days: Int = 0

        init(weekStartKey: String, days: Int) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.weekStartKey = weekStartKey
            self.days = days
        }
    }
}
