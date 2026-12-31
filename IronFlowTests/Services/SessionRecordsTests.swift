import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// What version 9 records so the Histórico and the "Sequência" never read every set: the totals of a
/// finished session and the goal of each week. What the migration fills in for the records of before is in
/// `SessionRecordsMigrationTests`.
@MainActor
struct SessionRecordsTests {
    let harness: ServiceTestHarness
    let bench: Exercise
    let assisted: Exercise
    let push: Workout
    let pull: Workout

    init() throws {
        harness = try ServiceTestHarness()
        bench = try harness.insertSystemExercise(name: "Supino Reto", muscleGroup: .chest, libraryKey: "bench-press")
        assisted = try harness.exercises.createCustomExercise(name: "Barra Fixa no Graviton", muscleGroup: .back)
        assisted.equipment = .machine
        assisted.machineType = .graviton
        push = try harness.makeWorkout(name: "Push", items: [
            (bench, [.reps(8, 10, kg: 20), .reps(6, 8, kg: 22.25), .reps(6, 8, kg: 22.25)]),
            (assisted, [.reps(10, 12, kg: 30)]),
        ])
        pull = try harness.workouts.createWorkout(name: "Pull")
        harness.clock.advance(by: 60)
    }

    private var calendar: Calendar { TrainingDay.calendar }

    private func goals() throws -> [WeekGoal] {
        try harness.context.fetch(FetchDescriptor<WeekGoal>(sortBy: [SortDescriptor(\.weekStartKey)]))
    }

    // MARK: - Totals

    @Test("Finishing records the totals of what was done: the warm-up counts for nothing, the Graviton for the sets but not the load, a set not done for nothing")
    func finishRecordsTotals() throws {
        let session = try harness.sessions.startSession(from: push)
        #expect(session.dayKey == TrainingDay.key(for: harness.clock.current, calendar: calendar))
        #expect(session.timeZoneIdentifier == TimeZone.current.identifier)
        let benchSets = session.orderedExercises[0].orderedSetLogs
        try harness.sessions.setType(.warmup, of: benchSets[0])
        try harness.sessions.completeSet(benchSets[0], weightKg: 20, reps: 15)
        try harness.sessions.completeSet(benchSets[1], weightKg: 40, reps: 8)
        try harness.sessions.setType(.failure, of: benchSets[2])
        try harness.sessions.completeSet(benchSets[2], weightKg: 42.5, reps: 6)
        try harness.sessions.completeSet(session.orderedExercises[1].orderedSetLogs[0], weightKg: 30, reps: 12)
        // In progress, nothing is recorded yet.
        #expect(SessionTotals(recordedIn: session) == SessionTotals())

        harness.clock.advance(by: 600)
        try harness.sessions.finishSession(session)

        // 40 × 8 + 42.5 × 6.
        #expect(SessionTotals(recordedIn: session) == SessionTotals(doneSetCount: 3, doneRepCount: 8 + 6 + 12, exerciseCount: 2, volumeKg: 575))
        #expect(SessionTotals(of: session) == SessionTotals(recordedIn: session))
    }

    @Test("A set without load adds its repetitions but no load; an exercise without a set done is not counted")
    func totalsOfWhatWasDone() throws {
        let session = try harness.sessions.startSession(from: push)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: nil, reps: 10)
        harness.clock.advance(by: 600)
        try harness.sessions.finishSession(session)

        #expect(SessionTotals(recordedIn: session) == SessionTotals(doneSetCount: 1, doneRepCount: 10, exerciseCount: 1, volumeKg: 0))
    }

    @Test("Finishing records whether each exercise was assisted; in progress, none is, and a change of the exercise afterwards changes nothing")
    func finishRecordsAssisted() throws {
        let session = try harness.sessions.startSession(from: push)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 8)
        try harness.sessions.completeSet(session.orderedExercises[1].orderedSetLogs[0], weightKg: 30, reps: 12)
        #expect(session.orderedExercises.map(\.wasAssisted) == [false, false])

        harness.clock.advance(by: 600)
        try harness.sessions.finishSession(session)

        #expect(session.orderedExercises.map(\.wasAssisted) == [false, true])
        assisted.machineType = nil
        try harness.context.save()
        #expect(session.orderedExercises.map(\.wasAssisted) == [false, true])
    }

    // MARK: - Goal of each week

    @Test("Changing the weekly plan records the goal of the current week, in the same save; the same goal writes nothing")
    func planChangesRecordTheWeek() throws {
        let plan = WeeklyPlanService(context: harness.context, now: harness.clock.now)
        let week = WeekGoals.weekStartKey(of: harness.clock.current, calendar: calendar)
        #expect(try goals().isEmpty)

        try plan.setWorkout(push, for: 1)
        #expect(try goals().map(\.weekStartKey) == [week])
        #expect(try goals().map(\.days) == [1])
        #expect(!harness.context.hasChanges)

        harness.clock.advance(by: 60)
        try plan.setWorkout(pull, for: 3)
        #expect(try goals().map(\.days) == [2])
        #expect(try goals().first?.updatedAt == harness.clock.current)

        // Another workout on a planned day: still two days, so the record is not written again.
        let written = try #require(try goals().first?.updatedAt)
        harness.clock.advance(by: 60)
        try plan.setWorkout(pull, for: 1)
        #expect(try goals().map(\.days) == [2])
        #expect(try goals().first?.updatedAt == written)

        // A rest day lowers it.
        try plan.clear(weekday: 3)
        #expect(try goals().map(\.days) == [1])
    }

    @Test("Each week has its own record; an earlier week keeps the goal it had")
    func eachWeekHasItsRecord() throws {
        let plan = WeeklyPlanService(context: harness.context, now: harness.clock.now)
        try plan.setWorkout(push, for: 1)
        try plan.setWorkout(pull, for: 3)
        let firstWeek = WeekGoals.weekStartKey(of: harness.clock.current, calendar: calendar)

        harness.clock.advance(by: 7 * 86_400)
        try plan.clear(weekday: 3)
        let secondWeek = WeekGoals.weekStartKey(of: harness.clock.current, calendar: calendar)

        #expect(firstWeek < secondWeek)
        #expect(try goals().map(\.weekStartKey) == [firstWeek, secondWeek])
        #expect(try goals().map(\.days) == [2, 1])
        #expect(try WeekGoals.recorded(in: harness.context).map(\.days) == [2, 1])
    }

    @Test("Deleting a planned workout lowers the goal of the current week; deleting one not planned writes nothing")
    func deletingAPlannedWorkout() throws {
        let plan = WeeklyPlanService(context: harness.context, now: harness.clock.now)
        try plan.setWorkout(push, for: 1)
        try plan.setWorkout(pull, for: 3)
        let unplanned = try harness.workouts.createWorkout(name: "Pernas")
        let written = try #require(try goals().first?.updatedAt)

        harness.clock.advance(by: 60)
        try harness.workouts.delete(unplanned)
        #expect(try goals().first?.updatedAt == written)

        try harness.workouts.delete(pull)
        #expect(try goals().map(\.days) == [1])
        #expect(try goals().first?.updatedAt == harness.clock.current)
    }

    @Test("Two records of the same week, which the app never writes, become one: the oldest, with the goal of now")
    func duplicatesBecomeOne() throws {
        let week = WeekGoals.weekStartKey(of: harness.clock.current, calendar: calendar)
        let older = WeekGoal(weekStartKey: week, days: 5)
        older.createdAt = harness.clock.current.addingTimeInterval(-120)
        let newer = WeekGoal(weekStartKey: week, days: 4)
        newer.createdAt = harness.clock.current.addingTimeInterval(-60)
        harness.context.insert(older)
        harness.context.insert(newer)
        try harness.context.save()

        try WeeklyPlanService(context: harness.context, now: harness.clock.now).setWorkout(push, for: 1)

        #expect(try goals().map(\.id) == [older.id])
        #expect(try goals().map(\.days) == [1])
    }

    @Test("The goal of a week: that of the latest record of that week or before it; before every record, the first one; without records, today's")
    func goalOfAWeek() {
        let records = [(weekStartKey: "2026-09-28", days: 2), (weekStartKey: "2026-10-12", days: 4)]
        #expect(WeekGoals.goal(ofWeekStarting: "2026-10-12", records: records, current: 3) == 4)
        #expect(WeekGoals.goal(ofWeekStarting: "2026-10-19", records: records, current: 3) == 4)
        #expect(WeekGoals.goal(ofWeekStarting: "2026-10-05", records: records, current: 3) == 2)
        #expect(WeekGoals.goal(ofWeekStarting: "2026-09-28", records: records, current: 3) == 2)
        #expect(WeekGoals.goal(ofWeekStarting: "2026-09-21", records: records, current: 3) == 2)
        #expect(WeekGoals.goal(ofWeekStarting: "2026-10-05", records: [], current: 3) == 3)
    }

    @Test("A week starts on Monday: Sunday belongs to the week before")
    func weekStartKey() throws {
        var saoPaulo = Calendar(identifier: .gregorian)
        saoPaulo.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        saoPaulo.firstWeekday = 1
        let sunday = try #require(saoPaulo.date(from: DateComponents(year: 2026, month: 10, day: 18, hour: 23, minute: 59)))
        let monday = try #require(saoPaulo.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: 0)))
        #expect(WeekGoals.weekStartKey(of: sunday, calendar: saoPaulo) == "2026-10-12")
        #expect(WeekGoals.weekStartKey(of: monday, calendar: saoPaulo) == "2026-10-19")
    }
}
