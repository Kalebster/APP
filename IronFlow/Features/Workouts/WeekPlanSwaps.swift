import Foundation

/// "Mover para outro dia" in the week: the weekly plan with the swaps of the current week (`WeekPlanSwap`),
/// as the Início, the Treinos tab and the Programação semanal show it, and their texts. Pure logic: no UI
/// and no store access.
///
/// A swap holds while it is in its week and the plan of both days is still the one it swapped; a day is in
/// at most one swap. The Programação semanal shows the plan itself, with a notice for each swap; the other
/// screens show the week with its swaps: today's workout, its "HOJE" and the days of "Sua semana".
enum WeekPlanSwaps {
    /// The swaps of the week starting on `weekStartKey` that hold, the oldest first: of that week, between
    /// two days of the plan, with the plan of both days as when they were made. A day in two of them (which
    /// the service never creates) keeps the oldest.
    static func holding(_ swaps: [WeekPlanSwap], weekStartKey: String, plan: [WeeklyPlanDay]) -> [WeekPlanSwap] {
        var days = Set<Int>()
        var result: [WeekPlanSwap] = []
        let ordered = swaps.sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        for swap in ordered where swap.weekStartKey == weekStartKey {
            let from = swap.fromWeekday
            let to = swap.toWeekday
            guard TrainingDay.planWeekdays.contains(from), TrainingDay.planWeekdays.contains(to), from != to,
                  !days.contains(from), !days.contains(to),
                  WeeklyPlanSummary.scheduledWorkoutID(plan: plan, weekday: from) == swap.fromWorkoutID,
                  WeeklyPlanSummary.scheduledWorkoutID(plan: plan, weekday: to) == swap.toWorkoutID
            else { continue }
            days.formUnion([from, to])
            result.append(swap)
        }
        return result
    }

    /// The swaps of the week of `now` that hold.
    static func current(_ swaps: [WeekPlanSwap], plan: [WeeklyPlanDay], now: Date, calendar: Calendar) -> [WeekPlanSwap] {
        holding(swaps, weekStartKey: WeekGoals.weekStartKey(of: now, calendar: calendar), plan: plan)
    }

    /// The swap `weekday` is in, if any.
    static func swap(of weekday: Int, in swaps: [WeekPlanSwap]) -> WeekPlanSwap? {
        swaps.first { $0.fromWeekday == weekday || $0.toWeekday == weekday }
    }

    /// The `id` of the workout of `weekday` this week: the plan's, or the other day's when the day is in a
    /// swap (`nil` when that day was a rest day). `swaps` are those that hold (`holding`).
    static func scheduledWorkoutID(plan: [WeeklyPlanDay], swaps: [WeekPlanSwap], weekday: Int) -> UUID? {
        if let swap = swaps.first(where: { $0.fromWeekday == weekday }) {
            return swap.toWorkoutID
        }
        if let swap = swaps.first(where: { $0.toWeekday == weekday }) {
            return swap.fromWorkoutID
        }
        return WeeklyPlanSummary.scheduledWorkoutID(plan: plan, weekday: weekday)
    }

    /// The weekdays with a workout that exists this week, with the swaps: the dots of "Sua semana".
    static func plannedWeekdays(plan: [WeeklyPlanDay], swaps: [WeekPlanSwap], workouts: [Workout]) -> Set<Int> {
        let ids = Set(workouts.map(\.id))
        return Set(TrainingDay.planWeekdays.filter { weekday in
            scheduledWorkoutID(plan: plan, swaps: swaps, weekday: weekday).map(ids.contains) ?? false
        })
    }

    /// The days today's workout can go to: the later days of the week that are in no swap.
    static func daysToMoveTo(from today: Int, swaps: [WeekPlanSwap]) -> [Int] {
        guard today < TrainingDay.planWeekdays.upperBound else { return [] }
        return ((today + 1)...TrainingDay.planWeekdays.upperBound).filter { swap(of: $0, in: swaps) == nil }
    }

    // MARK: - Texts

    /// "sábado": the day as it reads inside a sentence.
    static func dayInSentence(_ weekday: Int) -> String {
        WeeklyPlanSummary.shortDayName(weekday).lowercased()
    }

    /// "Push foi para sábado": the notice once it moved.
    static func movedText(workoutName: String, to weekday: Int) -> String {
        String(localized: "\(workoutName) foi para \(dayInSentence(weekday))")
    }

    /// Under the title of "Treino de hoje" once today's workout went to another day: "Push foi para sábado.
    /// Hoje: Pull." or "Push foi para sábado. Nada programado para hoje."
    static func movedAwayText(workoutName: String, to weekday: Int, todayName: String?) -> String {
        let moved = movedText(workoutName: workoutName, to: weekday)
        guard let todayName else {
            return String(localized: "\(moved). Nada programado para hoje.")
        }
        return String(localized: "\(moved). Hoje: \(todayName).")
    }

    /// A day of "Mover Push para…": "Sábado, 17".
    static func optionTitle(weekday: Int, dayNumber: Int) -> String {
        "\(WeeklyPlanSummary.shortDayName(weekday)), \(dayNumber)"
    }

    /// What a day of "Mover Push para…" brings to today: "Tem Pull: ele vem para hoje", or "Descanso: hoje
    /// fica sem treino" on a rest day.
    static func optionDetail(otherWorkoutName: String?) -> String {
        guard let otherWorkoutName else {
            return String(localized: "Descanso: hoje fica sem treino")
        }
        return String(localized: "Tem \(otherWorkoutName): ele vem para hoje")
    }

    /// The notice of a swap in the Programação semanal, under "Nesta semana": "Push vai de sexta para
    /// sábado." or, when the other day had a workout, "Push vai de sexta para sábado, e Pull vem para sexta."
    static func noticeText(movedName: String, otherName: String?, from: Int, to: Int) -> String {
        let fromDay = dayInSentence(from)
        let toDay = dayInSentence(to)
        guard let otherName else {
            return String(localized: "\(movedName) vai de \(fromDay) para \(toDay).")
        }
        return String(localized: "\(movedName) vai de \(fromDay) para \(toDay), e \(otherName) vem para \(fromDay).")
    }
}
