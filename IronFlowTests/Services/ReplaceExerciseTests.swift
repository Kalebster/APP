import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Substituir exercício": in the workout editor (`WorkoutService.replaceExercise`) and in the session in
/// progress (`SessionService.replaceExercise`), with and without sets done, the rules of adding, and what
/// the history keeps.
@MainActor
struct ReplaceExerciseTests {
    let harness: ServiceTestHarness
    let bench: Exercise
    let incline: Exercise
    let dumbbellBench: Exercise
    let curl: Exercise
    let workout: Workout

    init() throws {
        harness = try ServiceTestHarness()
        bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        incline = try harness.insertSystemExercise(name: "Supino Inclinado (Halteres)", muscleGroup: .chest, libraryKey: "incline-dumbbell")
        dumbbellBench = try harness.insertSystemExercise(name: "Supino Reto (Halteres)", muscleGroup: .chest, libraryKey: "dumbbell-bench")
        curl = try harness.exercises.createCustomExercise(name: "Rosca Direta", muscleGroup: .biceps)
        workout = try harness.makeWorkout(name: "Push", items: [
            (bench, [.reps(8, 10, kg: 60), .reps(8, 10, kg: 60), .reps(6, 8, kg: 70)]),
            (incline, [.reps(8, 12, kg: 22)]),
            (curl, [.reps(10, 12)]),
        ])
        try harness.workouts.setType(.warmup, of: workout.orderedExercises[0].orderedPlannedSets[0])
        try harness.workouts.setRestSeconds(120, of: workout.orderedExercises[0])
        harness.clock.advance(by: 60)
    }

    /// The exercises of the workout's or the session's items, in order.
    private func ids(_ items: [WorkoutExercise]) -> [UUID?] {
        items.map { $0.exercise?.id }
    }

    private func ids(_ items: [SessionExercise]) -> [UUID?] {
        items.map { $0.exercise?.id }
    }

    private func ids(_ exercises: Exercise...) -> [UUID?] {
        exercises.map(\.id)
    }

    // MARK: - Editor

    @Test("In the editor, the new exercise takes the same position with the same planned sets and rest")
    func editorKeepsPositionAndSets() throws {
        let item = workout.orderedExercises[0]
        let setIDs = item.orderedPlannedSets.map(\.id)

        try harness.workouts.replaceExercise(of: item, with: dumbbellBench)

        let items = workout.orderedExercises
        #expect(ids(items) == ids(dumbbellBench, incline, curl))
        #expect(items.map(\.sortIndex) == [0, 1, 2])
        #expect(items[0].id == item.id)
        let sets = items[0].orderedPlannedSets
        #expect(sets.map(\.id) == setIDs)
        #expect(sets.map(\.weightKg) == [60, 60, 70])
        #expect(sets.map(\.repsMin) == [8, 8, 6])
        #expect(sets.map(\.setType) == [.warmup, .working, .working])
        #expect(items[0].restSeconds == 120)
        #expect(workout.updatedAt == harness.clock.current)
        #expect(harness.context.hasChanges == false)
    }

    @Test("In the editor, the exercise itself, one already in the workout and an archived one are refused, and nothing changes")
    func editorRefuses() throws {
        let item = workout.orderedExercises[0]
        let archived = try harness.exercises.createCustomExercise(name: "Supino Velho", muscleGroup: .chest)
        try harness.exercises.archive(archived)
        let before = try storeCounts(in: harness.context)

        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.workouts.replaceExercise(of: item, with: bench) }
        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.workouts.replaceExercise(of: item, with: incline) }
        #expect(throws: WorkoutError.exerciseArchived) { try harness.workouts.replaceExercise(of: item, with: archived) }

        #expect(item.exercise?.id == bench.id)
        #expect(try storeCounts(in: harness.context) == before)
        #expect(harness.context.hasChanges == false)
    }

    @Test("In the editor, a second tap with the same exercise does not replace twice")
    func editorTwiceReplacesOnce() throws {
        let item = workout.orderedExercises[0]
        try harness.workouts.replaceExercise(of: item, with: dumbbellBench)

        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.workouts.replaceExercise(of: item, with: dumbbellBench) }
        #expect(ids(workout.orderedExercises) == ids(dumbbellBench, incline, curl))
    }

    @Test("In the editor, the history of sessions already done keeps its exercise")
    func editorKeepsHistory() throws {
        let session = try harness.sessions.startSession(from: workout)
        // The first set is a warm-up; a session with only warm-ups of the exercise is left out of its history.
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[1], weightKg: 60, reps: 10)
        try harness.sessions.finishSession(session)

        try harness.workouts.replaceExercise(of: workout.orderedExercises[0], with: dumbbellBench)

        #expect(ids(session.orderedExercises) == ids(bench))
        #expect(session.orderedExercises[0].exerciseNameSnapshot == "Supino Reto (Barra)")
        #expect(try ExerciseHistoryLoader(context: harness.context).history(of: bench).entries.count == 1)
    }

    @Test("In the editor, an exercise of the user's own created in the picker replaces as well")
    func editorWithCreatedExercise() throws {
        let created = try harness.exercises.createCustomExercise(name: "Supino na Máquina Nova", muscleGroup: .chest)

        try harness.workouts.replaceExercise(of: workout.orderedExercises[0], with: created)

        #expect(ids(workout.orderedExercises) == ids(created, incline, curl))
    }

    // MARK: - Session without sets done

    @Test("In the session, without a set done, the new exercise takes the place: number, type, target repetitions and rest stay; loads and repetitions go")
    func sessionInPlace() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        // A load typed but not done goes too.
        try harness.sessions.updateSetValues(performed.orderedSetLogs[1], weightKg: 62.5, reps: 9)
        harness.clock.advance(by: 30)

        let replacement = try harness.sessions.replaceExercise(performed, with: dumbbellBench)

        #expect(replacement.keepsDoneSets == false)
        #expect(replacement.performed.id == performed.id)
        let exercises = session.orderedExercises
        #expect(ids(exercises) == ids(dumbbellBench, incline, curl))
        #expect(exercises.map(\.sortIndex) == [0, 1, 2])
        #expect(exercises[0].exerciseNameSnapshot == "Supino Reto (Halteres)")
        #expect(exercises[0].muscleGroupSnapshot == .chest)
        #expect(exercises[0].restSeconds == 120)
        let logs = exercises[0].orderedSetLogs
        #expect(logs.map(\.sortIndex) == [0, 1, 2])
        #expect(logs.map(\.setType) == [.warmup, .working, .working])
        #expect(logs.map(\.targetRepsMin) == [8, 8, 6])
        #expect(logs.map(\.targetRepsMax) == [10, 10, 8])
        let allEmpty = logs.allSatisfy { $0.weightKg == nil && $0.reps == nil && $0.targetWeightKg == nil && !$0.isCompleted }
        #expect(allEmpty)
        #expect(session.updatedAt == harness.clock.current)
        #expect(harness.context.hasChanges == false)
    }

    @Test("In the session, the planned workout does not change")
    func sessionKeepsThePlan() throws {
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 12)

        try harness.sessions.replaceExercise(session.orderedExercises[1], with: dumbbellBench)
        try harness.sessions.replaceExercise(session.orderedExercises[0], with: curlReplacement())

        let items = workout.orderedExercises
        #expect(ids(items) == ids(bench, incline, curl))
        #expect(items[0].orderedPlannedSets.map(\.weightKg) == [60, 60, 70])
        #expect(items[0].orderedPlannedSets.map(\.setType) == [.warmup, .working, .working])
        #expect(items[0].restSeconds == 120)
    }

    @Test("In the session, the exercise itself, one already in the session, an archived one and a finished session are refused, and nothing changes")
    func sessionRefuses() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        let archived = try harness.exercises.createCustomExercise(name: "Supino Velho", muscleGroup: .chest)
        try harness.exercises.archive(archived)
        let before = try storeCounts(in: harness.context)

        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.sessions.replaceExercise(performed, with: bench) }
        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.sessions.replaceExercise(performed, with: curl) }
        #expect(throws: WorkoutError.exerciseArchived) { try harness.sessions.replaceExercise(performed, with: archived) }
        #expect(try storeCounts(in: harness.context) == before)
        #expect(performed.exercise?.id == bench.id)

        try harness.sessions.completeSet(performed.orderedSetLogs[0], weightKg: 40, reps: 12)
        try harness.sessions.finishSession(session)
        #expect(throws: SessionError.sessionNotActive) { try harness.sessions.replaceExercise(performed, with: dumbbellBench) }
        #expect(performed.exercise?.id == bench.id)
    }

    @Test("In the session, a second tap with the same exercise does not replace twice")
    func sessionTwiceReplacesOnce() throws {
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 12)
        let replacement = try harness.sessions.replaceExercise(session.orderedExercises[0], with: dumbbellBench)
        let counts = try storeCounts(in: harness.context)

        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.sessions.replaceExercise(session.orderedExercises[0], with: dumbbellBench) }
        #expect(throws: WorkoutError.exerciseAlreadyInWorkout) { try harness.sessions.replaceExercise(replacement.performed, with: dumbbellBench) }
        #expect(ids(session.orderedExercises) == ids(bench, dumbbellBench, incline, curl))
        #expect(try storeCounts(in: harness.context) == counts)
    }

    @Test("In the session, an exercise of the user's own created in the picker replaces as well")
    func sessionWithCreatedExercise() throws {
        let session = try harness.sessions.startSession(from: workout)
        let created = try harness.exercises.createCustomExercise(name: "Supino na Máquina Nova", muscleGroup: .chest)

        try harness.sessions.replaceExercise(session.orderedExercises[0], with: created)

        #expect(ids(session.orderedExercises) == ids(created, incline, curl))
        #expect(session.orderedExercises[0].exerciseNameSnapshot == "Supino na Máquina Nova")
    }

    @Test("Each exercise of a session started from a workout is linked to the planned one, with the exercise the plan had there, and each set to its planned set; the one that replaces it takes the links; an added one and a free session have none")
    func sessionLinksToThePlan() throws {
        let items = workout.orderedExercises
        let startExercises = items.map { $0.exercise?.id }
        let plannedSets: [[UUID?]] = items.map { $0.orderedPlannedSets.map(\.id) }
        let session = try harness.sessions.startSession(from: workout)
        #expect(session.orderedExercises.map(\.plannedExerciseID) == items.map(\.id))
        #expect(session.orderedExercises.map(\.startExerciseID) == startExercises)
        #expect(session.orderedExercises.map { $0.orderedSetLogs.map(\.plannedSetID) } == plannedSets)

        // In place, without a set done: the same performed exercise, with its link.
        try harness.sessions.replaceExercise(session.orderedExercises[1], with: dumbbellBench)
        // With a set done: the new one, right after, takes the link of the old one.
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 12)
        let replacement = try harness.sessions.replaceExercise(session.orderedExercises[0], with: curlReplacement())
        let added = try harness.sessions.addExercises([try harness.exercises.createCustomExercise(name: "Crucifixo Novo", muscleGroup: .chest)], to: session)

        #expect(replacement.performed.plannedExerciseID == items[0].id)
        #expect(session.orderedExercises.map(\.plannedExerciseID) == [items[0].id, items[0].id, items[1].id, items[2].id, nil])
        #expect(added.map(\.plannedExerciseID) == [nil])
        // The exercise the plan had there at the start stays, whatever took its place.
        #expect(session.orderedExercises.map(\.startExerciseID) == [startExercises[0], startExercises[0], startExercises[1], startExercises[2], nil])
        // The set done stays with its planned set; the sets left take theirs to the new exercise.
        let setLinks = session.orderedExercises.map { $0.orderedSetLogs.map(\.plannedSetID) }
        #expect(setLinks[0] == [plannedSets[0][0]])
        #expect(setLinks[1] == Array(plannedSets[0].dropFirst()))
        #expect(setLinks[2] == plannedSets[1])
        #expect(setLinks[4].allSatisfy { $0 == nil })

        try harness.sessions.discardSession(session)
        let free = try harness.sessions.startFreeSession()
        let freeAdded = try harness.sessions.addExercises([bench], to: free)
        #expect(freeAdded.map(\.plannedExerciseID) == [nil])
    }

    // MARK: - Session with sets done

    @Test("With sets done, they stay with the old exercise and the new one comes right after it with the sets left, without loads, and the rest")
    func sessionAfterDoneSets() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        let logs = performed.orderedSetLogs
        // The first and the third done: the second is the one left.
        try harness.sessions.completeSet(logs[0], weightKg: 40, reps: 12)
        try harness.sessions.completeSet(logs[2], weightKg: 70, reps: 7)
        try harness.sessions.updateSetValues(logs[1], weightKg: 65, reps: nil)
        harness.clock.advance(by: 30)

        let replacement = try harness.sessions.replaceExercise(performed, with: dumbbellBench)

        #expect(replacement.keepsDoneSets)
        let exercises = session.orderedExercises
        #expect(ids(exercises) == ids(bench, dumbbellBench, incline, curl))
        #expect(exercises.map(\.sortIndex) == [0, 1, 2, 3])
        #expect(exercises[1].id == replacement.performed.id)

        let old = exercises[0]
        #expect(old.exerciseNameSnapshot == "Supino Reto (Barra)")
        #expect(old.orderedSetLogs.map(\.id) == [logs[0].id, logs[2].id])
        #expect(old.orderedSetLogs.map(\.sortIndex) == [0, 1])
        #expect(old.orderedSetLogs.map(\.weightKg) == [40, 70])
        let oldAllDone = old.orderedSetLogs.allSatisfy { $0.isCompleted }
        #expect(oldAllDone)

        let new = exercises[1]
        #expect(new.exerciseNameSnapshot == "Supino Reto (Halteres)")
        #expect(new.muscleGroupSnapshot == .chest)
        #expect(new.restSeconds == 120)
        #expect(new.orderedSetLogs.map(\.sortIndex) == [0])
        #expect(new.orderedSetLogs.map(\.setType) == [.working])
        #expect(new.orderedSetLogs.map(\.targetRepsMin) == [8])
        let newAllEmpty = new.orderedSetLogs.allSatisfy { $0.weightKg == nil && $0.reps == nil && $0.targetWeightKg == nil && !$0.isCompleted }
        #expect(newAllEmpty)
        #expect(harness.context.hasChanges == false)
    }

    @Test("With every set done, the new exercise comes with one empty working set, with no planned set")
    func sessionEverySetDone() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[1]
        try harness.sessions.completeSet(performed.orderedSetLogs[0], weightKg: 22, reps: 10)

        let replacement = try harness.sessions.replaceExercise(performed, with: dumbbellBench)

        #expect(replacement.keepsDoneSets)
        #expect(ids(session.orderedExercises) == ids(bench, incline, dumbbellBench, curl))
        #expect(replacement.performed.orderedSetLogs.count == 1)
        #expect(replacement.performed.orderedSetLogs[0].setType == .working)
        #expect(replacement.performed.orderedSetLogs[0].isCompleted == false)
        #expect(replacement.performed.orderedSetLogs[0].plannedSetID == nil)
    }

    @Test("Finished, the session keeps both exercises, each with its own sets; the history, records and Última vez of each count only its sets")
    func historyKeepsBoth() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        // The warm-up and the first working set: a session with only warm-ups of the exercise is left out
        // of its history.
        try harness.sessions.completeSet(performed.orderedSetLogs[0], weightKg: 40, reps: 12)
        try harness.sessions.completeSet(performed.orderedSetLogs[1], weightKg: 60, reps: 10)
        let replacement = try harness.sessions.replaceExercise(performed, with: dumbbellBench)
        let newLogs = replacement.performed.orderedSetLogs
        #expect(newLogs.count == 1)
        try harness.sessions.completeSet(newLogs[0], weightKg: 26, reps: 10)
        try harness.sessions.finishSession(session)

        // The sets not done of the others are not saved; the two exercises stay, in order.
        #expect(ids(session.orderedExercises) == ids(bench, dumbbellBench))
        #expect(session.orderedExercises.map { $0.orderedSetLogs.count } == [2, 1])

        let loader = ExerciseHistoryLoader(context: harness.context)
        let benchHistory = try loader.history(of: bench)
        #expect(benchHistory.entries.map { $0.sets.map(\.weightKg) } == [[40, 60]])
        let dumbbellHistory = try loader.history(of: dumbbellBench)
        #expect(dumbbellHistory.entries.map { $0.sets.map(\.weightKg) } == [[26]])
        #expect(dumbbellHistory.best(in: dumbbellHistory.entries)?.set.weightKg == 26)

        let next = try harness.sessions.startSession(from: workout)
        let last = try harness.sessions.lastPerformances(for: next)
        let benchLast = [PreviousSet(weightKg: 40, reps: 12, setType: .warmup), PreviousSet(weightKg: 60, reps: 10)]
        #expect(last[bench.id] == benchLast)
        let freeSession = try startFreeSessionWith(dumbbellBench, after: next)
        #expect(try harness.sessions.lastPerformances(for: freeSession)[dumbbellBench.id]?.map(\.weightKg) == [26])
    }

    // MARK: - Helpers

    /// An exercise of the user's own that is in no workout, to replace with.
    private func curlReplacement() throws -> Exercise {
        try harness.exercises.createCustomExercise(name: "Rosca Martelo", muscleGroup: .biceps)
    }

    /// Discards `session` and starts a free session with `exercise`.
    private func startFreeSessionWith(_ exercise: Exercise, after session: Session) throws -> Session {
        try harness.sessions.discardSession(session)
        let free = try harness.sessions.startFreeSession()
        try harness.sessions.addExercises([exercise], to: free)
        return free
    }
}
