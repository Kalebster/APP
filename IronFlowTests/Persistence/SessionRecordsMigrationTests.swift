import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// What the migration from version 8 to version 9 fills in (`SessionRecordsMigration`), on a store of version 9
/// as that stage sees it: the frozen version 9 classes, with nothing recorded yet.
@MainActor
struct SessionRecordsMigrationTests {
    let container: ModelContainer
    let bench: SchemaV9.Exercise
    let assisted: SchemaV9.Exercise
    let push: SchemaV9.Workout

    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Schema(versionedSchema: SchemaV9.self),
            configurations: [ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true, cloudKitDatabase: .none)]
        )
        bench = SchemaV9.Exercise(name: "Supino Reto", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
        assisted = SchemaV9.Exercise(name: "Barra Fixa no Graviton", muscleGroup: .back, isCustom: true)
        assisted.equipmentRaw = Equipment.machine.rawValue
        assisted.machineTypeRaw = MachineType.graviton.rawValue
        push = SchemaV9.Workout(name: "Push")
        container.mainContext.insert(bench)
        container.mainContext.insert(assisted)
        container.mainContext.insert(push)
    }

    /// A session of "Push" with both exercises and `sets` in each: the type, the load, the repetitions and
    /// whether it is done.
    private func insertSession(startedAt: Date, isFinished: Bool, sets: [(SetType, Double, Int, Bool)]) -> SchemaV9.Session {
        let session = SchemaV9.Session(startedAt: startedAt, workoutNameSnapshot: "Push")
        context.insert(session)
        session.workout = push
        session.endedAt = isFinished ? startedAt.addingTimeInterval(3_600) : nil
        for (index, exercise) in [bench, assisted].enumerated() {
            let performed = SchemaV9.SessionExercise(sortIndex: index, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: .chest)
            context.insert(performed)
            performed.session = session
            performed.exercise = exercise
            for (position, values) in sets.enumerated() {
                let log = SchemaV9.SetLog(sortIndex: position, weightKg: values.1, reps: values.2, setType: values.0)
                context.insert(log)
                log.sessionExercise = performed
                log.isCompleted = values.3
            }
        }
        return session
    }

    @Test("Every session gets its day and time zone, the finished ones their totals and the current week the goal of the plan")
    func fillsTheRecords() throws {
        var saoPaulo = Calendar(identifier: .gregorian)
        saoPaulo.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        // 23:30 of the 14th in São Paulo is already the 15th in UTC.
        let late = try #require(saoPaulo.date(from: DateComponents(year: 2026, month: 10, day: 14, hour: 23, minute: 30)))
        let now = try #require(saoPaulo.date(from: DateComponents(year: 2026, month: 10, day: 16, hour: 12)))
        // The warm-up counts for nothing, the feeder for the sets but not the kg, a set not done for nothing, the
        // Graviton for the sets but not the kg.
        let sets: [(SetType, Double, Int, Bool)] = [
            (.warmup, 20, 15, true), (.feeder, 30, 6, true), (.working, 40, 8, true), (.failure, 42.5, 6, true), (.working, 40, 8, false),
        ]
        let finished = insertSession(startedAt: late, isFinished: true, sets: sets)
        let active = insertSession(startedAt: now.addingTimeInterval(-600), isFinished: false, sets: sets)
        context.insert(SchemaV4.WeeklyPlanDay(weekday: 2, workoutID: push.id))
        context.insert(SchemaV4.WeeklyPlanDay(weekday: 5, workoutID: push.id))
        // A day with a workout that no longer exists is not a goal day.
        context.insert(SchemaV4.WeeklyPlanDay(weekday: 6, workoutID: UUID()))
        try context.save()

        try SessionRecordsMigration.fill(context, now: now, calendar: saoPaulo)

        #expect(finished.dayKey == "2026-10-14")
        #expect(finished.timeZoneIdentifier == "America/Sao_Paulo")
        #expect(finished.doneSetCount == 6)
        #expect(finished.doneRepCount == 2 * (6 + 8 + 6))
        #expect(finished.exerciseCount == 2)
        // 40 kg × 8 and 42,5 kg × 6, worked out before: inside the expectation, Xcode 26.6 gives up on its types.
        let volume: Double = 575
        #expect(finished.volumeKg == volume)
        #expect(active.dayKey == "2026-10-16")
        #expect(active.timeZoneIdentifier == "America/Sao_Paulo")
        #expect(active.doneSetCount == 0 && active.doneRepCount == 0 && active.exerciseCount == 0 && active.volumeKg == 0)
        let goals = try context.fetch(FetchDescriptor<SchemaV9.WeekGoal>())
        #expect(goals.map(\.weekStartKey) == ["2026-10-12"])
        #expect(goals.map(\.days) == [2])
        #expect(!context.hasChanges)
    }

    @Test("The exercises of a finished session record whether they are assisted; an active session's wait for its end")
    func recordsAssisted() throws {
        let start = SampleGraph.sessionStart
        let finished = insertSession(startedAt: start, isFinished: true, sets: [(.working, 40, 8, true)])
        let active = insertSession(startedAt: start.addingTimeInterval(86_400), isFinished: false, sets: [(.working, 40, 8, true)])
        try context.save()

        try SessionRecordsMigration.fill(context)

        #expect(finished.exercises.sortedByIndex.map(\.wasAssisted) == [false, true])
        #expect(active.exercises.sortedByIndex.map(\.wasAssisted) == [false, false])
        #expect(!context.hasChanges)
    }

    @Test("A session in progress is linked to its plan, even with the plan changed during it: each set to the planned set it came from")
    func linksTheSessionInProgress() throws {
        let item = SchemaV9.WorkoutExercise(sortIndex: 0)
        context.insert(item)
        item.workout = push
        item.exercise = bench
        // During the session the plan's first set went from 40 to 50 kg and its third, 45 kg, left it.
        let planned = [50.0, 40.0].enumerated().map { index, kg in
            let set = SchemaV9.PlannedSet(sortIndex: index, weightKg: kg, repsMin: 8, repsMax: 10)
            context.insert(set)
            set.workoutExercise = item
            return set
        }
        let start = SampleGraph.sessionStart
        let active = insertSession(startedAt: start, isFinished: false, sets: [(.working, 40, 8, true), (.working, 40, 8, false), (.working, 45, 6, false), (.working, 45, 6, false)])
        let performed = active.exercises.sortedByIndex
        let logs = performed[0].setLogs.sorted { $0.sortIndex < $1.sortIndex }
        for log in logs.prefix(3) {
            // Created with the session; the last one was added during it.
            log.createdAt = start
            (log.targetWeightKg, log.targetRepsMin, log.targetRepsMax) = (log.weightKg, 8, 10)
        }
        try context.save()

        try SessionRecordsMigration.fill(context)

        #expect(performed[0].plannedExerciseID == item.id)
        #expect(performed[0].startExerciseID == bench.id)
        // The first by order (its load changed), the second in its place.
        #expect(logs[0].plannedSetID == planned[0].id)
        #expect(logs[1].plannedSetID == planned[1].id)
        // The third came from a planned set the plan no longer has: an id no planned set has.
        let gone = try #require(logs[2].plannedSetID)
        #expect(!planned.map(\.id).contains(gone))
        #expect(logs[3].plannedSetID == nil)
        // The workout does not have the other exercise: no link.
        #expect(performed[1].plannedExerciseID == nil)
        #expect(performed[1].startExerciseID == nil)
        #expect(performed[1].setLogs.allSatisfy { $0.plannedSetID == nil })
    }

    @Test("A version 8 store with a session in progress whose plan changed: finishing it as it was planned offers nothing")
    func offersNothingAfterTheMigration() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        do {
            let store = try makeStore(of: SchemaV8.self, at: storeURL)
            let context = store.mainContext
            let bench = SchemaV8.Exercise(name: "Supino Reto (Barra)", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
            context.insert(bench)
            let workout = SchemaV8.Workout(name: "Push")
            context.insert(workout)
            let item = SchemaV8.WorkoutExercise(sortIndex: 0)
            context.insert(item)
            item.workout = workout
            item.exercise = bench
            for (index, kg) in [50.0, 40.0].enumerated() {
                let set = SchemaV8.PlannedSet(sortIndex: index, weightKg: kg, repsMin: 8, repsMax: 10)
                context.insert(set)
                set.workoutExercise = item
            }
            let session = SchemaV8.Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Push")
            context.insert(session)
            session.workout = workout
            let performed = SchemaV8.SessionExercise(sortIndex: 0, exerciseNameSnapshot: bench.name, muscleGroupSnapshot: .chest)
            context.insert(performed)
            performed.session = session
            performed.exercise = bench
            // The three sets it started with, all done as they were planned.
            for (index, kg) in [40.0, 40.0, 45.0].enumerated() {
                let log = SchemaV8.SetLog(sortIndex: index, weightKg: kg, reps: 10, targetWeightKg: kg, targetRepsMin: 8, targetRepsMax: 10)
                context.insert(log)
                log.createdAt = session.startedAt
                log.sessionExercise = performed
                log.isCompleted = true
                log.completedAt = session.startedAt.addingTimeInterval(300)
            }
            try context.save()
        }

        let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
        let session = try #require(try migrated.mainContext.fetch(FetchDescriptor<Session>()).first)
        #expect(session.orderedExercises[0].plannedExerciseID == session.workout?.orderedExercises[0].id)
        // Not even the set that left the plan.
        #expect(PlanUpdate.offer(for: session) == nil)
    }
}

private extension [SchemaV9.SessionExercise] {
    var sortedByIndex: [SchemaV9.SessionExercise] { sorted { $0.sortIndex < $1.sortIndex } }
}
