import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Corrigir treino" and "Apagar treino": only the finished session and its sets change, all or nothing,
/// the totals are recorded again, and nothing else of the app (the planned workout, the weekly plan, the
/// goals, the exercises, the other sessions) changes or keeps pointing to a deleted session.
@MainActor
struct SessionHistoryServiceTests {
    let harness: ServiceTestHarness
    let history: SessionHistoryService
    let bench: Exercise
    let row: Exercise
    let assisted: Exercise
    let push: Workout

    init() throws {
        harness = try ServiceTestHarness()
        history = SessionHistoryService(context: harness.context, now: harness.clock.now)
        bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        row = try harness.exercises.createCustomExercise(name: "Remada Baixa", muscleGroup: .back)
        assisted = try harness.exercises.createCustomExercise(name: "Barra Fixa no Graviton", muscleGroup: .back)
        assisted.equipment = .machine
        assisted.machineType = .graviton
        push = try harness.makeWorkout(name: "Push", items: [
            (bench, [.reps(8, 10, kg: 100), .reps(6, 8, kg: 90)]),
            (row, [.reps(10, 12, kg: 60)]),
            (assisted, [.reps(8, 10, kg: 30)]),
        ])
        harness.clock.advance(by: 60)
    }

    /// A session of Push done through the services: bench 100 × 8 and 90 × 6 (failure), row 60 × 12 and
    /// the Graviton 30 × 10, finished 50 minutes later.
    private func finishedPush() throws -> Session {
        let session = try harness.sessions.startSession(from: push)
        let exercises = session.orderedExercises
        let benchSets = exercises[0].orderedSetLogs
        try harness.sessions.completeSet(benchSets[0], weightKg: 100, reps: 8)
        try harness.sessions.setType(.failure, of: benchSets[1])
        try harness.sessions.completeSet(benchSets[1], weightKg: 90, reps: 6)
        try harness.sessions.completeSet(exercises[1].orderedSetLogs[0], weightKg: 60, reps: 12)
        try harness.sessions.completeSet(exercises[2].orderedSetLogs[0], weightKg: 30, reps: 10)
        harness.clock.advance(by: 50 * 60)
        try harness.sessions.finishSession(session)
        harness.clock.advance(by: 3_600)
        return session
    }

    /// Everything of the plan, as values, to show it did not change.
    private func planSnapshot() -> [String] {
        push.orderedExercises.flatMap { item in
            ["\(item.exercise?.name ?? "-") \(item.sortIndex) \(item.updatedAt.timeIntervalSinceReferenceDate)"]
                + item.orderedPlannedSets.map { "\($0.id) \($0.weightKg ?? -1) \($0.repsMin)-\($0.repsMax) \($0.updatedAt.timeIntervalSinceReferenceDate)" }
        } + [push.name, "\(push.updatedAt.timeIntervalSinceReferenceDate)"]
    }

    // MARK: - Corrigir

    @Test("Correcting changes the values, the type, takes out and adds sets, and records the totals again")
    func correctSets() throws {
        let session = try finishedPush()
        let other = try finishedPush()
        let plan = planSnapshot()
        let otherTotals = SessionTotals(recordedIn: other)
        let volumeBefore: Double = 100 * 8 + 90 * 6 + 60 * 12
        #expect(SessionTotals(recordedIn: session) == SessionTotals(doneSetCount: 4, doneRepCount: 36, exerciseCount: 3, volumeKg: volumeBefore))

        var correction = SessionCorrection(session)
        let benchEntry = correction.exercises[0]
        correction.exercises[0].sets[0].weightText = "102,5"
        correction.exercises[0].sets[0].repsText = "9"
        correction.setType(.working, ofSet: benchEntry.sets[1].id, inExercise: benchEntry.id)
        correction.addSet(toExercise: benchEntry.id)
        correction.removeSet(id: correction.exercises[1].sets[0].id, fromExercise: correction.exercises[1].id)
        harness.clock.advance(by: 60)
        try history.correct(session, with: correction)

        // The row lost its only set, so it left the session; the Graviton stays out of the load.
        let exercises = session.orderedExercises
        #expect(exercises.map(\.exerciseNameSnapshot) == ["Supino Reto (Barra)", "Barra Fixa no Graviton"])
        #expect(exercises.map(\.sortIndex) == [0, 1])
        let sets = exercises[0].orderedSetLogs
        #expect(sets.map(\.weightKg) == [102.5, 90, 90])
        #expect(sets.map(\.reps) == [9, 6, 6])
        #expect(sets.map(\.setType) == [.working, .working, .working])
        #expect(sets.map(\.isCompleted) == [true, true, true])
        #expect(sets.map(\.sortIndex) == [0, 1, 2])
        #expect(sets[2].plannedSetID == nil)
        let volumeAfter: Double = 102.5 * 9 + 90 * 6 * 2
        #expect(SessionTotals(recordedIn: session) == SessionTotals(doneSetCount: 4, doneRepCount: 31, exerciseCount: 2, volumeKg: volumeAfter))
        #expect(session.updatedAt == harness.clock.current)

        // Saved, and nothing else changed: the plan, the exercises and the other session.
        #expect(harness.context.hasChanges == false)
        #expect(planSnapshot() == plan)
        #expect(SessionTotals(recordedIn: other) == otherTotals)
        #expect(other.orderedExercises.count == 3)
        #expect(try count(Exercise.self, in: harness.context) == 3)
        #expect(row.isArchived == false)
    }

    @Test("The Graviton stays out of the load as it was recorded when the session was finished, whatever the exercise is now")
    func correctKeepsTheRecordedAssistance() throws {
        let session = try finishedPush()
        // Changed after the session: it is no longer a Graviton.
        assisted.machineType = nil
        try harness.context.save()

        var correction = SessionCorrection(session)
        correction.exercises[2].sets[0].weightText = "25"
        try history.correct(session, with: correction)

        #expect(session.orderedExercises[2].wasAssisted)
        let volume: Double = 100 * 8 + 90 * 6 + 60 * 12
        #expect(session.volumeKg == volume)
    }

    @Test("Taking an exercise out deletes it with its sets, and only it")
    func correctRemovesAnExercise() throws {
        let session = try finishedPush()
        let removed = session.orderedExercises[1]
        let removedSetIDs = removed.setLogs.map(\.id)
        var correction = SessionCorrection(session)
        correction.removeExercise(id: removed.id)
        try history.correct(session, with: correction)

        #expect(session.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto (Barra)", "Barra Fixa no Graviton"])
        let logs = try harness.context.fetch(FetchDescriptor<SetLog>())
        #expect(logs.allSatisfy { !removedSetIDs.contains($0.id) })
        // The exercise of the library stays, without that session.
        #expect(row.sessionExercises.isEmpty)
        #expect(session.exerciseCount == 2)
    }

    @Test("Another day and another duration move the session; its day is the one of its time zone")
    func correctTiming() throws {
        let session = try finishedPush()
        let start = session.startedAt
        let timeZone = session.timeZone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let threeDaysBefore = try #require(calendar.date(byAdding: .day, value: -3, to: start))
        var correction = SessionCorrection(session)
        correction.dayKey = TrainingDay.key(for: threeDaysBefore, in: timeZone)
        correction.durationText = "65"
        try history.correct(session, with: correction)

        #expect(session.startedAt == threeDaysBefore)
        #expect(session.endedAt == threeDaysBefore.addingTimeInterval(65 * 60))
        #expect(session.dayKey == TrainingDay.key(for: threeDaysBefore, in: timeZone))
    }

    @Test("A session recorded with more than 600 minutes is corrected keeping its duration, which is checked only when changed")
    func correctALongSession() throws {
        let session = try finishedPush()
        let start = session.startedAt
        session.endedAt = start.addingTimeInterval(750 * 60)
        harness.clock.advance(by: 12 * 3_600)
        try harness.context.save()

        var correction = SessionCorrection(session)
        #expect(correction.durationText == "750")
        correction.exercises[0].sets[0].repsText = "9"
        try history.correct(session, with: correction)
        #expect(session.startedAt == start)
        #expect(session.endedAt == start.addingTimeInterval(750 * 60))
        #expect(session.orderedExercises[0].orderedSetLogs[0].reps == 9)

        var longer = SessionCorrection(session)
        longer.durationText = "751"
        #expect(throws: HistoryEditError.invalidCorrection(.invalidDuration)) { try history.correct(session, with: longer) }
        #expect(session.endedAt == start.addingTimeInterval(750 * 60))
    }

    @Test("A correction that cannot be saved is refused and changes nothing")
    func invalidCorrection() throws {
        let session = try finishedPush()
        let before = try storeCounts(in: harness.context)
        let totals = SessionTotals(recordedIn: session)
        let updatedAt = session.updatedAt

        var tooMany = SessionCorrection(session)
        tooMany.exercises[0].sets[0].repsText = "101"
        #expect(throws: HistoryEditError.invalidCorrection(.invalidFields)) { try history.correct(session, with: tooMany) }

        var tooHeavy = SessionCorrection(session)
        tooHeavy.exercises[0].sets[0].weightText = "1000,5"
        #expect(throws: HistoryEditError.invalidCorrection(.invalidFields)) { try history.correct(session, with: tooHeavy) }

        var tooLong = SessionCorrection(session)
        tooLong.durationText = "601"
        #expect(throws: HistoryEditError.invalidCorrection(.invalidDuration)) { try history.correct(session, with: tooLong) }

        var empty = SessionCorrection(session)
        for exercise in empty.exercises {
            empty.removeExercise(id: exercise.id)
        }
        #expect(throws: HistoryEditError.invalidCorrection(.noSets)) { try history.correct(session, with: empty) }

        #expect(harness.context.hasChanges == false)
        #expect(try storeCounts(in: harness.context) == before)
        #expect(SessionTotals(recordedIn: session) == totals)
        #expect(session.updatedAt == updatedAt)
        #expect(session.orderedExercises[0].orderedSetLogs.map(\.reps) == [8, 6])
    }

    @Test("The session in progress is never corrected or deleted here")
    func sessionInProgress() throws {
        let session = try harness.sessions.startSession(from: push)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 100, reps: 8)
        let correction = SessionCorrection(session)
        #expect(throws: HistoryEditError.sessionNotFinished) { try history.correct(session, with: correction) }
        #expect(throws: HistoryEditError.sessionNotFinished) { try history.delete(session) }
        #expect(session.isActive)
    }

    @Test("A correction of the history reaches the exercise's history")
    func correctionReachesTheExerciseHistory() throws {
        let session = try finishedPush()
        var correction = SessionCorrection(session)
        correction.exercises[0].sets[0].weightText = "110"
        try history.correct(session, with: correction)

        let entries = try ExerciseHistoryLoader(context: harness.context).history(of: bench).entries
        #expect(entries.count == 1)
        #expect(entries.first?.sets.map(\.weightKg) == [110, 90])
    }

    // MARK: - Apagar

    @Test("Deleting takes the session, its exercises and its sets, once; a second tap finds nothing to delete")
    func deleteOnce() throws {
        let session = try finishedPush()
        let other = try finishedPush()
        let plan = planSnapshot()
        let before = try storeCounts(in: harness.context)
        let id = session.id

        try history.delete(session)
        #expect(throws: HistoryEditError.sessionMissing) { try history.delete(session) }
        var correction = SessionCorrection(other)
        correction.exercises[0].sets[0].repsText = "7"
        #expect(throws: HistoryEditError.sessionMissing) { try history.correct(session, with: correction) }

        let after = try storeCounts(in: harness.context)
        #expect(after["Session"] == (before["Session"] ?? 0) - 1)
        #expect(after["SessionExercise"] == (before["SessionExercise"] ?? 0) - 3)
        #expect(after["SetLog"] == (before["SetLog"] ?? 0) - 4)
        for model in ["Exercise", "Workout", "WorkoutExercise", "PlannedSet", "WeeklyPlanDay", "ExternalWorkoutDay", "UserProfile", "BodyWeightEntry", "WeekPlanSwap"] {
            #expect(after[model] == before[model], "\(model)")
        }
        #expect(try fetchSession(id: id, in: harness.context) == nil)
        #expect(planSnapshot() == plan)
        #expect(other.orderedExercises.count == 3)
        #expect(try ExerciseHistoryLoader(context: harness.context).history(of: bench).entries.map(\.id) == [other.id])
    }

    @Test("Nothing keeps pointing to a deleted session: the plan, the weekly plan, the goals, the swaps and the exercises lose it")
    func nothingPointsToADeletedSession() throws {
        // The weekly plan with Push today, its goal recorded and a swap of this week.
        let weekly = WeeklyPlanService(context: harness.context, now: harness.clock.now)
        let today = TrainingDay.planWeekday(of: harness.clock.current, calendar: TrainingDay.calendar)
        try weekly.setWorkout(push, for: today)
        try WeekGoals.recordCurrentWeek(in: harness.context, now: harness.clock.current, calendar: TrainingDay.calendar)
        try harness.context.save()

        let session = try finishedPush()
        let performedIDs = Set(session.exercises.map(\.id))
        let setIDs = Set(session.exercises.flatMap(\.setLogs).map(\.id))
        // What links the session to its plan, before: the workout lists it, and its exercises and sets keep
        // the plan's ids.
        #expect(push.sessions.contains { $0.id == session.id })
        #expect(session.exercises.allSatisfy { $0.plannedExerciseID != nil })
        let goalsBefore = try harness.context.fetch(FetchDescriptor<WeekGoal>()).map { "\($0.weekStartKey) \($0.days)" }
        let planBefore = try harness.context.fetch(FetchDescriptor<WeeklyPlanDay>()).map { "\($0.weekday) \($0.workoutID)" }

        try history.delete(session)

        // The planned workout and the exercises no longer list it nor its exercises (nullify).
        #expect(!push.sessions.contains { $0.id == session.id })
        for exercise in [bench, row, assisted] {
            #expect(exercise.sessionExercises.allSatisfy { !performedIDs.contains($0.id) })
        }
        // Its exercises and sets are gone (cascade), with the plan's ids they kept: nothing links to the plan.
        let leftExercises = try harness.context.fetch(FetchDescriptor<SessionExercise>())
        let leftSets = try harness.context.fetch(FetchDescriptor<SetLog>())
        #expect(leftExercises.allSatisfy { !performedIDs.contains($0.id) })
        #expect(leftSets.allSatisfy { !setIDs.contains($0.id) })
        // The weekly plan and the goals keep only workout ids and counts, never a session: unchanged.
        #expect(try harness.context.fetch(FetchDescriptor<WeekGoal>()).map { "\($0.weekStartKey) \($0.days)" } == goalsBefore)
        #expect(try harness.context.fetch(FetchDescriptor<WeeklyPlanDay>()).map { "\($0.weekday) \($0.workoutID)" } == planBefore)

        // The same, read again from the store with a new context.
        let fresh = ModelContext(harness.container)
        let id = session.id
        #expect(try fresh.fetch(FetchDescriptor<Session>(predicate: #Predicate { $0.id == id })).isEmpty)
        let workoutID = push.id
        let storedPush = try #require(try fresh.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.id == workoutID })).first)
        #expect(storedPush.sessions.isEmpty)
        #expect(try fresh.fetchCount(FetchDescriptor<SessionExercise>()) == 0)
        #expect(try fresh.fetchCount(FetchDescriptor<SetLog>()) == 0)
        #expect(try fresh.fetchCount(FetchDescriptor<PlannedSet>()) == 4)
    }

    @Test("Deleting or moving a session changes the workouts of the month and the sequence of the Início")
    func deletingChangesTheIndicators() throws {
        // Push every day of the plan, goal 1 a week; one session in each of the last 3 weeks.
        let weekly = WeeklyPlanService(context: harness.context, now: harness.clock.now)
        let calendar = TrainingDay.calendar
        try weekly.setWorkout(push, for: TrainingDay.planWeekday(of: harness.clock.current, calendar: calendar))
        var sessions: [Session] = []
        for weeksBack in [2, 1, 0] {
            let day = try #require(calendar.date(byAdding: .weekOfYear, value: -weeksBack, to: harness.clock.current))
            let session = Session(startedAt: day, workoutNameSnapshot: "Push")
            harness.context.insert(session)
            session.endedAt = day.addingTimeInterval(3_000)
            sessions.append(session)
        }
        try harness.context.save()
        let now = harness.clock.current.addingTimeInterval(4_000)

        func values() throws -> [SummaryMetric: IndicatorValue] {
            try SummaryIndicatorLoader(context: harness.context, now: now, calendar: calendar)
                .values(for: [.streak], known: .init(latestWeightKg: nil, profile: nil, planGoal: 1))
        }
        #expect(try values()[.streak]?.value == "3 sem.")

        // The session of last week leaves: the sequence stops at this week.
        try history.delete(sessions[1])
        #expect(try values()[.streak]?.value == "1 sem.")

        // The session of two weeks ago moves to last week: two weeks in a row again.
        var correction = SessionCorrection(sessions[0])
        let lastWeek = try #require(calendar.date(byAdding: .weekOfYear, value: 1, to: sessions[0].startedAt))
        correction.dayKey = TrainingDay.key(for: lastWeek, in: sessions[0].timeZone)
        // A session without sets cannot be saved: give it one.
        #expect(correction.problem == .noSets)
        let performed = SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Supino Reto (Barra)", muscleGroupSnapshot: .chest)
        harness.context.insert(performed)
        performed.session = sessions[0]
        let log = SetLog(sortIndex: 0, weightKg: 100, reps: 8)
        harness.context.insert(log)
        log.sessionExercise = performed
        log.isCompleted = true
        try harness.context.save()
        var withSet = SessionCorrection(sessions[0])
        withSet.dayKey = correction.dayKey
        try history.correct(sessions[0], with: withSet)
        #expect(try values()[.streak]?.value == "2 sem.")
    }
}
