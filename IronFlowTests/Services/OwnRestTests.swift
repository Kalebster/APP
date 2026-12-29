import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Descanso depois desta série": the rest of one set, in the workout and in the session in progress.
@MainActor
struct OwnRestTests {
    let harness: ServiceTestHarness
    let bench: Exercise
    let workout: Workout

    init() throws {
        harness = try ServiceTestHarness()
        bench = try harness.exercises.createCustomExercise(name: "Supino", muscleGroup: .chest)
        workout = try harness.makeWorkout(name: "Push", items: [(bench, [.reps(8, 12), .reps(8, 12), .reps(8, 12)])])
        try harness.workouts.setRestSeconds(90, of: workout.orderedExercises[0])
        harness.clock.advance(by: 60)
    }

    private var plannedSets: [PlannedSet] { workout.orderedExercises[0].orderedPlannedSets }

    @Test("The rest of a planned set changes, goes back to the exercise's, and an invalid one changes nothing")
    func plannedSet() throws {
        let set = plannedSets[1]
        #expect(set.restSeconds == nil)
        try harness.workouts.setOwnRest(180, of: set)
        #expect(set.restSeconds == 180)
        #expect(set.updatedAt == harness.clock.current)
        #expect(workout.updatedAt == harness.clock.current)
        try harness.workouts.setOwnRest(RestDuration.noTimer, of: set)
        #expect(set.restSeconds == 0)
        for invalid in [-1, RestDuration.maximumSeconds + 1] {
            #expect(throws: ValidationError.invalidRest) {
                try harness.workouts.setOwnRest(invalid, of: set)
            }
        }
        #expect(set.restSeconds == 0)
        try harness.workouts.setOwnRest(nil, of: set)
        #expect(set.restSeconds == nil)
        #expect(plannedSets.map(\.restSeconds) == [nil, nil, nil])
    }

    @Test("The session copies the rest of each set; changing either later never changes the other")
    func copiedWhenStarting() throws {
        try harness.workouts.setOwnRest(180, of: plannedSets[0])
        try harness.workouts.setOwnRest(0, of: plannedSets[1])
        let session = try harness.sessions.startSession(from: workout)
        let logs = session.orderedExercises[0].orderedSetLogs
        #expect(logs.map(\.restSeconds) == [180, 0, nil])

        try harness.workouts.setOwnRest(30, of: plannedSets[0])
        #expect(logs.map(\.restSeconds) == [180, 0, nil])
        try harness.sessions.setOwnRest(240, of: logs[2])
        try harness.sessions.setOwnRest(nil, of: logs[1])
        #expect(logs.map(\.restSeconds) == [180, nil, 240])
        #expect(plannedSets.map(\.restSeconds) == [30, 0, nil])
        #expect(throws: ValidationError.invalidRest) {
            try harness.sessions.setOwnRest(-1, of: logs[0])
        }

        // Of a finished session, nothing changes.
        try harness.sessions.completeSet(logs[0], weightKg: 40, reps: 10)
        try harness.sessions.finishSession(session)
        #expect(throws: SessionError.sessionNotActive) {
            try harness.sessions.setOwnRest(30, of: logs[0])
        }
        #expect(logs[0].restSeconds == 180)
    }

    @Test("A set added or copied has no rest of its own")
    func addedAndCopied() throws {
        for set in plannedSets {
            try harness.workouts.setOwnRest(180, of: set)
        }
        #expect(try harness.workouts.addPlannedSetCopyingLast(to: workout.orderedExercises[0]).restSeconds == nil)
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        #expect(try harness.sessions.copySet(performed.orderedSetLogs[0]).restSeconds == nil)
        try harness.sessions.setOwnRest(180, of: #require(performed.orderedSetLogs.last))
        #expect(try harness.sessions.addSetCopyingLast(to: performed).restSeconds == nil)
        #expect(performed.orderedSetLogs.map(\.restSeconds) == [180, nil, 180, 180, 180, nil])
    }

    @Test("\"Desfazer\" gives a removed set its rest back")
    func undo() throws {
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        try harness.sessions.setOwnRest(180, of: performed.orderedSetLogs[1])
        let removed = try harness.sessions.removeSet(performed.orderedSetLogs[1])
        #expect(performed.orderedSetLogs.map(\.restSeconds) == [nil, nil])
        try harness.sessions.restoreSet(removed)
        #expect(performed.orderedSetLogs.map(\.restSeconds) == [nil, 180, nil])
    }

    @Test("The rest of a set changed during the session is never in \"Atualizar o treino\"")
    func neverOfferedToThePlan() throws {
        for set in plannedSets {
            try harness.workouts.updatePlannedSet(set, values: .reps(8, 12, kg: 40))
        }
        let session = try harness.sessions.startSession(from: workout)
        let performed = session.orderedExercises[0]
        for log in performed.orderedSetLogs {
            try harness.sessions.setOwnRest(240, of: log)
            try harness.sessions.completeSet(log, weightKg: 40, reps: 10)
        }
        #expect(PlanUpdate.offer(for: session) == nil)

        // A set more is offered, and written without the rest it had.
        let extra = try harness.sessions.addSetCopyingLast(to: performed)
        try harness.sessions.setOwnRest(240, of: extra)
        try harness.sessions.completeSet(extra, weightKg: 40, reps: 10)
        let update = try #require(PlanUpdate.offer(for: session))
        try harness.workouts.applyPlanUpdate(update.changes, to: workout)
        #expect(plannedSets.map(\.restSeconds) == [nil, nil, nil, nil])
    }
}
