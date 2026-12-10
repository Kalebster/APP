import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Mover para outro dia": moving today's planned workout to a later day of this week, the swaps a week can
/// hold, undoing, and the plan that undoes them.
@MainActor
struct WeekPlanSwapServiceTests {
    let harness: ServiceTestHarness
    let clock: TestClock
    let service: WeekPlanSwapService
    let plan: WeeklyPlanService
    let push: Workout
    let pull: Workout
    let legs: Workout

    /// Friday, 16 October 2026, at noon, in the device's time zone; the week starts on Monday the 12th.
    static func friday(in calendar: Calendar = TrainingDay.calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 16, hour: 12)))
    }

    init() throws {
        harness = try ServiceTestHarness()
        clock = TestClock(start: try Self.friday())
        service = WeekPlanSwapService(context: harness.context, now: clock.now)
        plan = WeeklyPlanService(context: harness.context, now: clock.now)
        push = try harness.workouts.createWorkout(name: "Push")
        pull = try harness.workouts.createWorkout(name: "Pull")
        legs = try harness.workouts.createWorkout(name: "Legs")
        // Push on Monday and Friday, Pull on Wednesday and Saturday, Legs on Thursday; Sunday is a rest day.
        try plan.setWorkout(push, for: 1)
        try plan.setWorkout(pull, for: 3)
        try plan.setWorkout(legs, for: 4)
        try plan.setWorkout(push, for: 5)
        try plan.setWorkout(pull, for: 6)
    }

    private func storedSwaps() throws -> [WeekPlanSwap] {
        try harness.context.fetch(FetchDescriptor<WeekPlanSwap>())
    }

    private func storedPlan() throws -> [Int: UUID] {
        Dictionary(uniqueKeysWithValues: try harness.context.fetch(FetchDescriptor<WeeklyPlanDay>()).map { ($0.weekday, $0.workoutID) })
    }

    /// The workout of `weekday` this week, with the swaps that hold.
    private func scheduled(_ weekday: Int) throws -> UUID? {
        let plan = try harness.context.fetch(FetchDescriptor<WeeklyPlanDay>())
        return WeekPlanSwaps.scheduledWorkoutID(plan: plan, swaps: try service.currentSwaps(), weekday: weekday)
    }

    @Test("Moving today's workout swaps it with the later day, only this week; the plan does not change")
    func moveToAWorkoutDay() throws {
        let before = try storedPlan()
        clock.advance(by: 60)

        let swap = try service.moveToday(to: 6)

        #expect(swap.weekStartKey == "2026-10-12")
        #expect(swap.fromWeekday == 5)
        #expect(swap.toWeekday == 6)
        #expect(swap.fromWorkoutID == push.id)
        #expect(swap.toWorkoutID == pull.id)
        #expect(swap.createdAt == clock.current)
        #expect(swap.updatedAt == clock.current)
        #expect(harness.context.hasChanges == false)
        #expect(try storedSwaps().map(\.id) == [swap.id])
        #expect(try storedPlan() == before)
        #expect(try scheduled(5) == pull.id)
        #expect(try scheduled(6) == push.id)
        #expect(try scheduled(1) == push.id)
    }

    @Test("Moving to a rest day leaves today without a workout")
    func moveToARestDay() throws {
        let swap = try service.moveToday(to: 7)

        #expect(swap.toWorkoutID == nil)
        #expect(try scheduled(5) == nil)
        #expect(try scheduled(7) == push.id)
    }

    @Test("Only a later day of this week can be chosen; nothing is stored otherwise")
    func invalidDays() throws {
        for weekday in [0, 1, 4, 5, 8] {
            #expect(throws: WeeklyPlanError.invalidWeekday) {
                try service.moveToday(to: weekday)
            }
        }
        #expect(try storedSwaps().isEmpty)
        #expect(harness.context.hasChanges == false)
    }

    @Test("Without a workout planned for today there is nothing to move")
    func nothingToMove() throws {
        try plan.clear(weekday: 5)
        #expect(throws: WeeklyPlanError.nothingToMove) {
            try service.moveToday(to: 6)
        }

        // A deleted workout leaves the plan, so its day has nothing to move either.
        try plan.setWorkout(legs, for: 5)
        try harness.workouts.delete(legs)
        #expect(throws: WeeklyPlanError.nothingToMove) {
            try service.moveToday(to: 6)
        }
        #expect(try storedSwaps().isEmpty)
    }

    @Test("A week holds several swaps, each day in one; a day already in a swap is refused")
    func severalSwaps() throws {
        // On Wednesday, Pull goes to Sunday.
        clock.advance(by: -2 * 86_400)
        let wednesday = try service.moveToday(to: 7)
        #expect(try scheduled(3) == nil)

        // On Thursday, Legs cannot go to Sunday, already in a swap, but goes to Saturday.
        clock.advance(by: 86_400)
        #expect(throws: WeeklyPlanError.dayAlreadyMoved) {
            try service.moveToday(to: 7)
        }
        let thursday = try service.moveToday(to: 6)

        // On Friday, Push has only Sunday and Saturday after it, both in swaps.
        clock.advance(by: 86_400)
        #expect(throws: WeeklyPlanError.dayAlreadyMoved) {
            try service.moveToday(to: 6)
        }
        #expect(Set(try service.currentSwaps().map(\.id)) == [wednesday.id, thursday.id])
        #expect(try scheduled(4) == pull.id)
        #expect(try scheduled(6) == legs.id)
        #expect(try scheduled(7) == pull.id)
        #expect(WeekPlanSwaps.daysToMoveTo(from: 5, swaps: try service.currentSwaps()).isEmpty)
    }

    @Test("Today, the day another swap brought a workout to, cannot move again until it is undone")
    func movedDayCannotMoveAgain() throws {
        clock.advance(by: -86_400)
        try service.moveToday(to: 5)
        clock.advance(by: 86_400)

        #expect(throws: WeeklyPlanError.dayAlreadyMoved) {
            try service.moveToday(to: 7)
        }
        #expect(try storedSwaps().count == 1)
    }

    @Test("The swaps of other weeks, and those that no longer hold, are removed with the next move")
    func staleSwapsAreRemoved() throws {
        let lastWeek = WeekPlanSwap(weekStartKey: "2026-10-05", fromWeekday: 5, toWeekday: 6, fromWorkoutID: push.id, toWorkoutID: pull.id)
        // Monday's Push no longer on Monday: the swap does not hold.
        let changed = WeekPlanSwap(weekStartKey: "2026-10-12", fromWeekday: 1, toWeekday: 2, fromWorkoutID: legs.id, toWorkoutID: nil)
        harness.context.insert(lastWeek)
        harness.context.insert(changed)
        try harness.context.save()
        #expect(try service.currentSwaps().isEmpty)

        let swap = try service.moveToday(to: 7)

        #expect(try storedSwaps().map(\.id) == [swap.id])
    }

    @Test("Desfazer puts both days back on the plan; a second tap changes nothing")
    func undo() throws {
        let swap = try service.moveToday(to: 6)
        let counts = try storeCounts(in: harness.context)

        #expect(try service.undo(swapID: swap.id))
        #expect(try storedSwaps().isEmpty)
        #expect(try scheduled(5) == push.id)
        #expect(try scheduled(6) == pull.id)
        #expect(harness.context.hasChanges == false)

        #expect(try service.undo(swapID: swap.id) == false)
        var expected = counts
        expected["WeekPlanSwap"] = 0
        #expect(try storeCounts(in: harness.context) == expected)
    }

    @Test("Changing the plan of a day in a swap undoes it; the plan of another day, or the same workout again, keeps it")
    func planChangesUndoTheSwap() throws {
        try service.moveToday(to: 6)

        try plan.setWorkout(legs, for: 2)
        try plan.setWorkout(pull, for: 6)
        try plan.clear(weekday: 7)
        #expect(try storedSwaps().count == 1)

        try plan.setWorkout(legs, for: 6)
        #expect(try storedSwaps().isEmpty)
        #expect(harness.context.hasChanges == false)

        try plan.setWorkout(pull, for: 6)
        try service.moveToday(to: 7)
        try plan.clear(weekday: 5)
        #expect(try storedSwaps().isEmpty)
        #expect(try scheduled(7) == nil)

        // A day that becomes planned undoes the swap with its rest too.
        try plan.setWorkout(push, for: 5)
        try service.moveToday(to: 7)
        try plan.setWorkout(legs, for: 7)
        #expect(try storedSwaps().isEmpty)
    }

    @Test("Deleting a moved workout leaves the swap without effect: the days follow the plan")
    func deletedWorkout() throws {
        try service.moveToday(to: 6)
        try harness.workouts.delete(push)

        #expect(try service.currentSwaps().isEmpty)
        #expect(try scheduled(6) == pull.id)
        #expect(try scheduled(5) == nil)
    }

    @Test("The next week follows the plan again")
    func nextWeek() throws {
        try service.moveToday(to: 6)
        clock.advance(by: 7 * 86_400)

        #expect(try service.currentSwaps().isEmpty)
        #expect(try scheduled(5) == push.id)
        #expect(try scheduled(6) == pull.id)

        // And its own move clears the old week's swap.
        try service.moveToday(to: 7)
        #expect(try storedSwaps().map(\.weekStartKey) == ["2026-10-19"])
    }

    @Test("The swaps stay after the store is closed and opened again")
    func persistence() throws {
        let friday = try Self.friday()
        var swapID: UUID?
        try roundTripThroughDisk { context in
            let plan = WeeklyPlanService(context: context, now: { friday })
            let workouts = WorkoutService(context: context, now: { friday })
            let push = try workouts.createWorkout(name: "Push")
            try plan.setWorkout(push, for: 5)
            swapID = try WeekPlanSwapService(context: context, now: { friday }).moveToday(to: 7).id
        } read: { context in
            let swaps = try WeekPlanSwapService(context: context, now: { friday }).currentSwaps()
            let id = try #require(swapID)
            #expect(swaps.map(\.id) == [id])
            #expect(swaps.first?.toWeekday == 7)
        }
    }
}
