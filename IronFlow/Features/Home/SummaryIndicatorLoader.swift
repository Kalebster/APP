import Foundation
import SwiftData

/// Reads, for the indicators asked only, the records of their period, and returns what each shows
/// (`SummaryIndicators`). The month reads the month; the week's load and time read the week; the last
/// workout reads one session; the change of the weight reads the last 30 days; the sequence reads the
/// weeks back a few at a time and stops at the first one below the goal. Peso, Altura, Meta and TMB
/// read nothing: their data comes in `Known`.
@MainActor
struct SummaryIndicatorLoader {
    /// What the Início already holds: the latest body weight, the profile and the weekly plan's goal.
    struct Known {
        var latestWeightKg: Double?
        var profile: UserProfile?
        /// Days of the weekly plan with a workout that exists; 0 without a plan.
        var planGoal: Int
    }

    let context: ModelContext
    let now: Date
    let calendar: Calendar

    /// Weeks read at a time by the sequence.
    static let streakBatchWeeks = 8

    /// The value of each of `metrics`.
    func values(for metrics: [SummaryMetric], known: Known) throws -> [SummaryMetric: IndicatorValue] {
        var values: [SummaryMetric: IndicatorValue] = [:]
        // The load and the time of the week read the same sessions.
        var weekSessions: [Session]?
        func sessionsOfTheWeek() throws -> [Session] {
            if let weekSessions { return weekSessions }
            let week = WeekSummary.week(containing: now, calendar: calendar)
            let sessions = try finishedSessions(onDays: week.keys)
            weekSessions = sessions
            return sessions
        }

        for metric in metrics {
            switch metric {
            case .monthWorkouts:
                let monthKeys = TrainingDay.keys(of: SummaryIndicators.month(of: now, calendar: calendar), calendar: calendar)
                let count = SummaryIndicators.workoutCount(
                    sessionCount: try finishedSessionCount(onDays: monthKeys),
                    markedDays: try markedDays(onDays: monthKeys)
                )
                values[metric] = SummaryIndicators.monthWorkouts(count: count, month: calendar.component(.month, from: now))
            case .streak:
                values[metric] = try SummaryIndicators.streak(weeks: known.planGoal > 0 ? streakWeeks(currentGoal: known.planGoal) : nil)
            case .weekVolume:
                // What each session recorded, as the Histórico: an exercise changed later never changes a workout done.
                let kilograms = try sessionsOfTheWeek().reduce(0.0) { $0 + $1.volumeKg }
                values[metric] = SummaryIndicators.weekVolume(kg: kilograms)
            case .weekTime:
                let seconds = try sessionsOfTheWeek().reduce(0.0) { $0 + ($1.duration ?? 0) }
                values[metric] = SummaryIndicators.weekTime(seconds: seconds)
            case .lastWorkout:
                let last = try lastFinishedSession()
                values[metric] = SummaryIndicators.lastWorkout(
                    name: last.map { SessionFormatting.name($0.workoutNameSnapshot) },
                    startedAt: last?.startedAt,
                    now: now,
                    calendar: calendar
                )
            case .bodyWeight:
                values[metric] = SummaryIndicators.bodyWeight(known.latestWeightKg)
            case .height:
                values[metric] = SummaryIndicators.height(known.profile?.heightCm)
            case .dailyCalorieGoal:
                values[metric] = SummaryIndicators.calorieGoal(known.profile?.dailyCalorieGoalKcal)
            case .bmr:
                let inputs = BMRCalculator.inputs(profile: known.profile, weightKg: known.latestWeightKg)
                values[metric] = SummaryIndicators.bmr(BMRCalculator.estimate(inputs, now: now, calendar: calendar))
            case .weightChange:
                values[metric] = SummaryIndicators.weightChange(try weightChange())
            }
        }
        return values
    }

    // MARK: - Reading

    /// Finished sessions whose day (`Session.dayKey`) is one of `keys`: at most a few weeks.
    private func finishedSessions(onDays keys: [String]) throws -> [Session] {
        try context.fetch(FetchDescriptor<Session>(predicate: #Predicate { session in
            session.endedAt != nil && keys.contains(session.dayKey)
        }))
    }

    private func finishedSessionCount(onDays keys: [String]) throws -> Int {
        try context.fetchCount(FetchDescriptor<Session>(predicate: #Predicate { session in
            session.endedAt != nil && keys.contains(session.dayKey)
        }))
    }

    /// The days marked as trained outside the app among `keys`: at most a few weeks, looked up by the keys
    /// of their days, as the week's card does.
    private func markedDays(onDays keys: [String]) throws -> [String] {
        try context.fetch(FetchDescriptor<ExternalWorkoutDay>(predicate: #Predicate { marking in
            keys.contains(marking.day)
        }))
        .map(\.day)
    }

    /// The finished session that started last.
    private func lastFinishedSession() throws -> Session? {
        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// The change of the body weight in the last 30 days, today included.
    private func weightChange() throws -> Double? {
        let start = SummaryIndicators.last30DaysStart(now: now, calendar: calendar)
        let end = TrainingDay.dayInterval(of: now, calendar: calendar).end
        let entries = try context.fetch(FetchDescriptor<BodyWeightEntry>(predicate: #Predicate { entry in
            entry.measuredAt >= start && entry.measuredAt < end
        }))
        return SummaryIndicators.weightChange(of: entries.map { (measuredAt: $0.measuredAt, weightKg: $0.weightKg) })
    }

    /// The weeks in a row that reached their goal, read `streakBatchWeeks` at a time from the current week
    /// back, each counted like the week's ring (the days with a workout, each once), and only until the
    /// first week below its goal. The current week has `currentGoal`, the weekly plan's; every earlier week
    /// the goal it had then (`WeekGoals`).
    private func streakWeeks(currentGoal: Int) throws -> Int {
        let goals = try WeekGoals.recorded(in: context)
        var weeks: [(count: Int, goal: Int)] = []
        // The Monday of the most recent week of the next group to read.
        var newestMonday = WeekSummary.week(containing: now, calendar: calendar).start
        while true {
            guard let oldestMonday = calendar.date(byAdding: .weekOfYear, value: 1 - Self.streakBatchWeeks, to: newestMonday),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: newestMonday) else { break }
            let keys = TrainingDay.keys(of: DateInterval(start: oldestMonday, end: end), calendar: calendar)
            // The days of the group with a workout in the app or marked outside it.
            let trainedDays = Set(try finishedSessions(onDays: keys).map(\.dayKey))
                .union(try markedDays(onDays: keys))
            for offset in 0..<Self.streakBatchWeeks {
                guard let monday = calendar.date(byAdding: .weekOfYear, value: -offset, to: newestMonday) else { break }
                let week = WeekSummary.week(containing: monday, calendar: calendar)
                let goal = weeks.isEmpty
                    ? currentGoal
                    : WeekGoals.goal(ofWeekStarting: week.keys[0], records: goals, current: currentGoal)
                weeks.append((count: week.keys.count { trainedDays.contains($0) }, goal: goal))
                if !SummaryIndicators.streakContinues(weeks: weeks) {
                    return SummaryIndicators.streakLength(of: weeks)
                }
            }
            // A group without a single workout ends the sequence above (its weeks are below the goal),
            // so the loop always ends.
            guard let next = calendar.date(byAdding: .weekOfYear, value: -Self.streakBatchWeeks, to: newestMonday) else { break }
            newestMonday = next
        }
        return SummaryIndicators.streakLength(of: weeks)
    }
}
