import Foundation
import Testing
@testable import IronFlow

/// "Mover para outro dia" in the week: which swaps hold, the week with them, the days today's workout can
/// go to, the ⋯ of "Treino de hoje" and the texts.
@MainActor
struct WeekPlanSwapsTests {
    /// 12 October 2026 is a Monday.
    private let week = "2026-10-12"
    private let push = UUID()
    private let pull = UUID()
    private let legs = UUID()

    /// Push on Monday and Friday, Pull on Wednesday and Saturday, Legs on Thursday.
    private var plan: [WeeklyPlanDay] {
        [
            WeeklyPlanDay(weekday: 1, workoutID: push),
            WeeklyPlanDay(weekday: 3, workoutID: pull),
            WeeklyPlanDay(weekday: 4, workoutID: legs),
            WeeklyPlanDay(weekday: 5, workoutID: push),
            WeeklyPlanDay(weekday: 6, workoutID: pull),
        ]
    }

    private func swap(
        _ from: Int,
        _ to: Int,
        moved: UUID?,
        other: UUID?,
        week: String? = nil,
        createdAt: TimeInterval = 0
    ) -> WeekPlanSwap {
        let swap = WeekPlanSwap(weekStartKey: week ?? self.week, fromWeekday: from, toWeekday: to, fromWorkoutID: moved, toWorkoutID: other)
        swap.createdAt = Date(timeIntervalSinceReferenceDate: 800_000_000 + createdAt)
        return swap
    }

    private func name(_ id: UUID) -> String? {
        [push: "Push", pull: "Pull", legs: "Legs"][id]
    }

    @Test("A swap holds in its week while both days keep the plan it swapped")
    func holding() {
        let plan = plan
        let fridayToSaturday = swap(5, 6, moved: push, other: pull)
        let fridayToSunday = swap(5, 7, moved: push, other: nil)
        #expect(WeekPlanSwaps.holding([fridayToSaturday], weekStartKey: week, plan: plan).map(\.id) == [fridayToSaturday.id])
        #expect(WeekPlanSwaps.holding([fridayToSunday], weekStartKey: week, plan: plan).map(\.id) == [fridayToSunday.id])

        // Another week, or the plan of a day changed since: it no longer holds.
        #expect(WeekPlanSwaps.holding([swap(5, 6, moved: push, other: pull, week: "2026-10-05")], weekStartKey: week, plan: plan).isEmpty)
        #expect(WeekPlanSwaps.holding([swap(5, 6, moved: legs, other: pull)], weekStartKey: week, plan: plan).isEmpty)
        #expect(WeekPlanSwaps.holding([swap(5, 6, moved: push, other: nil)], weekStartKey: week, plan: plan).isEmpty)
        #expect(WeekPlanSwaps.holding([swap(5, 7, moved: push, other: legs)], weekStartKey: week, plan: plan).isEmpty)

        // Days outside the week, or the same day twice, never hold.
        #expect(WeekPlanSwaps.holding([swap(5, 8, moved: push, other: nil)], weekStartKey: week, plan: plan).isEmpty)
        #expect(WeekPlanSwaps.holding([swap(0, 5, moved: nil, other: push)], weekStartKey: week, plan: plan).isEmpty)
        #expect(WeekPlanSwaps.holding([swap(5, 5, moved: push, other: push)], weekStartKey: week, plan: plan).isEmpty)
    }

    @Test("A day is in one swap: of two with the same day, the oldest holds; swaps of other days all hold")
    func oneSwapPerDay() {
        let older = swap(5, 7, moved: push, other: nil, createdAt: 0)
        let newer = swap(4, 7, moved: legs, other: nil, createdAt: 60)
        let other = swap(1, 2, moved: push, other: nil, createdAt: 30)
        let held = WeekPlanSwaps.holding([newer, other, older], weekStartKey: week, plan: plan)
        #expect(held.map(\.id) == [older.id, other.id])
    }

    @Test("The week with its swaps: each day of a swap takes the other's workout, or its rest")
    func weekWithSwaps() {
        let plan = plan
        let swaps = [swap(5, 7, moved: push, other: nil), swap(3, 6, moved: pull, other: pull)]
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: swaps, weekday: 5) == nil)
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: swaps, weekday: 7) == push)
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: swaps, weekday: 3) == pull)
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: swaps, weekday: 6) == pull)
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: swaps, weekday: 1) == push)
        #expect(WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: [], weekday: 5) == push)

        #expect(WeekPlanSwaps.swap(of: 7, in: swaps)?.fromWeekday == 5)
        #expect(WeekPlanSwaps.swap(of: 2, in: swaps) == nil)
    }

    @Test("The dots of Sua semana follow the swaps, and only workouts that exist count")
    func plannedWeekdays() {
        let workouts = [Workout(name: "Push"), Workout(name: "Pull")]
        let pushID = workouts[0].id
        let pullID = workouts[1].id
        let plan = [
            WeeklyPlanDay(weekday: 1, workoutID: pushID),
            WeeklyPlanDay(weekday: 5, workoutID: pushID),
            WeeklyPlanDay(weekday: 6, workoutID: pullID),
            // Deleted: not a planned day.
            WeeklyPlanDay(weekday: 2, workoutID: UUID()),
        ]
        #expect(WeekPlanSwaps.plannedWeekdays(plan: plan, swaps: [], workouts: workouts) == [1, 5, 6])
        let toSunday = WeekPlanSwap(weekStartKey: week, fromWeekday: 5, toWeekday: 7, fromWorkoutID: pushID, toWorkoutID: nil)
        #expect(WeekPlanSwaps.plannedWeekdays(plan: plan, swaps: [toSunday], workouts: workouts) == [1, 6, 7])
    }

    @Test("Today's workout goes to a later day of the week that is in no swap; Sunday has none left")
    func daysToMoveTo() {
        #expect(WeekPlanSwaps.daysToMoveTo(from: 5, swaps: []) == [6, 7])
        #expect(WeekPlanSwaps.daysToMoveTo(from: 1, swaps: []) == [2, 3, 4, 5, 6, 7])
        #expect(WeekPlanSwaps.daysToMoveTo(from: 7, swaps: []).isEmpty)
        let swaps = [swap(3, 6, moved: pull, other: pull)]
        #expect(WeekPlanSwaps.daysToMoveTo(from: 5, swaps: swaps) == [7])
        #expect(WeekPlanSwaps.daysToMoveTo(from: 5, swaps: swaps + [swap(4, 7, moved: legs, other: nil)]).isEmpty)
    }

    @Test("The texts of the notice, the card, the sheet and the Programação semanal")
    func texts() {
        #expect(WeekPlanSwaps.movedText(workoutName: "Push", to: 6) == "Push foi para sábado")
        #expect(WeekPlanSwaps.movedAwayText(workoutName: "Push", to: 6, todayName: nil) == "Push foi para sábado. Nada programado para hoje.")
        #expect(WeekPlanSwaps.movedAwayText(workoutName: "Push", to: 6, todayName: "Pull") == "Push foi para sábado. Hoje: Pull.")
        #expect(WeekPlanSwaps.optionTitle(weekday: 6, dayNumber: 17) == "Sábado, 17")
        #expect(WeekPlanSwaps.optionTitle(weekday: 2, dayNumber: 13) == "Terça, 13")
        #expect(WeekPlanSwaps.optionDetail(otherWorkoutName: nil) == "Descanso: hoje fica sem treino")
        #expect(WeekPlanSwaps.optionDetail(otherWorkoutName: "Pull") == "Tem Pull: ele vem para hoje")
        #expect(WeekPlanSwaps.noticeText(movedName: "Push", otherName: nil, from: 5, to: 6) == "Push vai de sexta para sábado.")
        #expect(WeekPlanSwaps.noticeText(movedName: "Push", otherName: "Pull", from: 5, to: 6)
            == "Push vai de sexta para sábado, e Pull vem para sexta.")
    }

    @Test("The ⋯ of Treino de hoje: Mover para outro dia, or Desfazer once today is in a swap")
    func todayMove() {
        let nothing = TodayMove.resolve(today: 5, swaps: [], workoutName: name)
        #expect(nothing.swapID == nil)
        #expect(nothing.daysToMoveTo == [6, 7])
        #expect(nothing.canMove)
        #expect(nothing.movedAwayText == nil)

        // Today's workout went to Saturday: today is Saturday's rest.
        let toSaturday = swap(5, 6, moved: push, other: nil)
        let moved = TodayMove.resolve(today: 5, swaps: [toSaturday], workoutName: name)
        #expect(moved.swapID == toSaturday.id)
        #expect(moved.movedAwayText == "Push foi para sábado. Nada programado para hoje.")
        #expect(moved.daysToMoveTo == [7])

        // Saturday's Pull came to today.
        let withPull = swap(5, 6, moved: push, other: pull)
        #expect(TodayMove.resolve(today: 5, swaps: [withPull], workoutName: name).movedAwayText == "Push foi para sábado. Hoje: Pull.")

        // On Saturday, the day it went to: Desfazer, and the usual line.
        let onSaturday = TodayMove.resolve(today: 6, swaps: [withPull], workoutName: name)
        #expect(onSaturday.swapID == withPull.id)
        #expect(onSaturday.movedAwayText == nil)

        // Sunday, or every later day in a swap: nowhere to go.
        #expect(!TodayMove.resolve(today: 7, swaps: [], workoutName: name).canMove)
        #expect(!TodayMove.resolve(today: 4, swaps: [swap(1, 5, moved: push, other: push), swap(2, 6, moved: nil, other: pull), swap(3, 7, moved: pull, other: nil)], workoutName: name).canMove)
    }

    @Test("The ⋯ shows with today's workout still to do, or on the rest day left by a swap")
    func showsMenu() {
        let free = TodayMove.resolve(today: 5, swaps: [], workoutName: name)
        let moved = TodayMove.resolve(today: 5, swaps: [swap(5, 6, moved: push, other: nil)], workoutName: name)
        let scheduled = TodayWorkoutState.scheduled(workoutID: push, name: "Push")
        #expect(free.showsMenu(in: scheduled))
        #expect(moved.showsMenu(in: scheduled))
        #expect(!free.showsMenu(in: .nothingPlanned))
        #expect(moved.showsMenu(in: .nothingPlanned))
        for state in [
            TodayWorkoutState.inProgress(name: "Push", startedAt: .now),
            .scheduledCompleted(name: "Push", duration: 60),
            .noWorkouts,
        ] {
            #expect(!free.showsMenu(in: state))
            #expect(!moved.showsMenu(in: state))
        }
    }

    @Test("Once today's workout moved, the card says where, in place of the line under its title")
    func movedAwayContent() {
        let rest = TodayWorkoutContent(state: .nothingPlanned, movedAwayText: "Push foi para sábado. Nada programado para hoje.")
        #expect(rest.badge == "Livre")
        #expect(rest.title == "Descanso hoje")
        #expect(rest.subtitle == "Push foi para sábado. Nada programado para hoje.")
        #expect(rest.accessibilityText == "Descanso hoje. Push foi para sábado. Nada programado para hoje.")

        let pull = TodayWorkoutContent(
            state: .scheduled(workoutID: pull, name: "Pull"),
            summary: "5 exercícios · 16 séries",
            muscleGroups: ["Costas", "Bíceps"],
            movedAwayText: "Push foi para sábado. Hoje: Pull."
        )
        #expect(pull.badge == "Programado")
        #expect(pull.subtitle == "Push foi para sábado. Hoje: Pull.")
        #expect(pull.chips == ["Costas", "Bíceps"])
        #expect(pull.accessibilityText == "Pull, programado para hoje, Push foi para sábado. Hoje: Pull., Costas · Bíceps")
    }
}
