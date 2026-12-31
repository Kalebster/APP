import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Bi-set" and "tri-set" in the workout and in the session in progress: joining, leaving, a new order,
/// removing, replacing, starting and finishing.
@MainActor
struct GroupedExercisesTests {
    let harness: ServiceTestHarness
    let exercises: [Exercise]
    let other: Exercise
    /// A, B, C and D, with 2 sets each.
    let workout: Workout

    init() throws {
        harness = try ServiceTestHarness()
        let harness = harness
        exercises = try ["A", "B", "C", "D"].map { try harness.exercises.createCustomExercise(name: $0, muscleGroup: .chest) }
        other = try harness.exercises.createCustomExercise(name: "Outro", muscleGroup: .back)
        workout = try harness.makeWorkout(name: "Push", items: exercises.map { ($0, [.reps(8, 12), .reps(8, 12)]) })
        harness.clock.advance(by: 60)
    }

    /// The groups of the workout as letters: "aab-".
    private func groups(_ items: [some ExerciseGrouped]) -> String {
        var names: [UUID: Character] = [:]
        return String(items.map { item in
            guard let id = item.groupID else { return "-" }
            if names[id] == nil {
                names[id] = Character(UnicodeScalar(UInt8(97 + names.count)))
            }
            return names[id] ?? "?"
        })
    }

    private var planned: String { groups(workout.orderedExercises) }

    /// Joins the exercises at `indexes` with the next.
    private func join(_ indexes: Int...) throws {
        for index in indexes {
            try #require(try harness.workouts.joinWithNext(workout.orderedExercises[index]))
        }
    }

    private func names(_ session: Session) -> String {
        session.orderedExercises.map(\.exerciseNameSnapshot).joined(separator: " ")
    }

    private func complete(_ exercise: Int, _ set: Int, of session: Session) throws -> SetLog {
        let log = session.orderedExercises[exercise].orderedSetLogs[set]
        try harness.sessions.completeSet(log, weightKg: 20, reps: 10)
        return log
    }

    // MARK: - The workout

    @Test("Joining makes a bi-set, then a tri-set; a fourth is refused; a second tap does nothing")
    func joining() throws {
        #expect(planned == "----")
        try join(0)
        #expect(planned == "aa--")
        #expect(workout.updatedAt == harness.clock.current)
        // The second tap of a double tap.
        let updated = workout.updatedAt
        harness.clock.advance(by: 1)
        #expect(try !harness.workouts.joinWithNext(workout.orderedExercises[0]))
        #expect(planned == "aa--")
        #expect(workout.updatedAt == updated)

        try join(1)
        #expect(planned == "aaa-")
        #expect(try !harness.workouts.joinWithNext(workout.orderedExercises[2]))
        #expect(planned == "aaa-")
        // The last one has no next.
        #expect(try !harness.workouts.joinWithNext(workout.orderedExercises[3]))
    }

    @Test("Leaving a tri-set by an end keeps the bi-set, leaving a bi-set ends it; a second tap does nothing")
    func leaving() throws {
        try join(0, 1)
        #expect(try harness.workouts.leaveGroup(workout.orderedExercises[0]))
        #expect(planned == "-aa-")
        #expect(try !harness.workouts.leaveGroup(workout.orderedExercises[0]))
        #expect(planned == "-aa-")
        #expect(try harness.workouts.leaveGroup(workout.orderedExercises[2]))
        #expect(planned == "----")
    }

    @Test("While the order changes the group waits; finished, it ends when the exercises are apart")
    func order() throws {
        try join(0)
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 3)
        #expect(planned == "a-a-")
        // Back together before finishing: nothing happened.
        try harness.workouts.moveExercises(in: workout, fromOffsets: [2], toOffset: 1)
        #expect(planned == "aa--")
        #expect(try harness.workouts.settleGroups(in: workout) == .none)
        #expect(planned == "aa--")

        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 4)
        #expect(planned == "a--a")
        #expect(try harness.workouts.settleGroups(in: workout) == .undone)
        #expect(planned == "----")
        #expect(try harness.workouts.settleGroups(in: workout) == .none)
    }

    @Test("A tri-set with one exercise moved away becomes a bi-set; a group moved whole stays")
    func orderOfATriSet() throws {
        try join(0, 1)
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 4)
        #expect(try harness.workouts.settleGroups(in: workout) == .becamePair)
        #expect(planned == "aa--")
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0, 1], toOffset: 4)
        #expect(try harness.workouts.settleGroups(in: workout) == .none)
        #expect(planned == "--aa")
    }

    @Test("Removing one of a bi-set ends it; the two others of a tri-set stay together")
    func removing() throws {
        try join(0, 1)
        try harness.workouts.removeExercise(workout.orderedExercises[1])
        #expect(planned == "aa-")
        try harness.workouts.removeExercise(workout.orderedExercises[0])
        #expect(planned == "--")
    }

    @Test("Removing the exercise between two that an order not finished took apart does not put them together")
    func removingAfterAnOrderNotFinished() throws {
        try join(0)
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 3)
        #expect(planned == "a-a-")
        try harness.workouts.removeExercise(workout.orderedExercises[1])
        #expect(planned == "---")
    }

    @Test("An exercise of the person's own deleted from the library leaves its group, and does not put together the two around it")
    func deletingTheExercise() throws {
        try join(0, 1)
        let first = try #require(workout.orderedExercises[0].exercise)
        try harness.exercises.remove(first, confirmedWorkoutIDs: [workout.id])
        #expect(planned == "aa-")
        let second = try #require(workout.orderedExercises[0].exercise)
        try harness.exercises.remove(second, confirmedWorkoutIDs: [workout.id])
        #expect(planned == "--")
    }

    @Test("Deleting from the library the exercise between two that an order not finished took apart does not put them together")
    func deletingAfterAnOrderNotFinished() throws {
        try join(0)
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 3)
        #expect(planned == "a-a-")
        let between = try #require(workout.orderedExercises[1].exercise)
        try harness.exercises.remove(between, confirmedWorkoutIDs: [workout.id])
        #expect(planned == "---")
    }

    @Test("Replacing keeps the group")
    func replacing() throws {
        try join(0)
        try harness.workouts.replaceExercise(of: workout.orderedExercises[1], with: other)
        #expect(planned == "aa--")
        #expect(workout.orderedExercises[1].exercise?.name == "Outro")
    }

    // MARK: - The session

    @Test("The session copies the groups that are together; changing the plan later never changes it, nor the other way round")
    func starting() throws {
        try join(0, 2)
        let session = try harness.sessions.startSession(from: workout)
        #expect(groups(session.orderedExercises) == "aabb")

        try harness.workouts.leaveGroup(workout.orderedExercises[0])
        #expect(groups(session.orderedExercises) == "aabb")
        try harness.sessions.removeExercise(session.orderedExercises[3])
        #expect(groups(session.orderedExercises) == "aa-")
        #expect(planned == "--aa")
    }

    @Test("Started in the middle of an order, only the exercises still together are a group")
    func startingWithAnOrderNotFinished() throws {
        try join(0, 1)
        try harness.workouts.moveExercises(in: workout, fromOffsets: [0], toOffset: 4)
        let session = try harness.sessions.startSession(from: workout)
        #expect(groups(session.orderedExercises) == "aa--")
        #expect(ExerciseGroups.positions(in: session.orderedExercises.map(\.groupEntry)).map { $0?.title } == ["BI-SET", "BI-SET", nil, nil])
    }

    @Test("In the session, an exercise removed from a tri-set leaves a bi-set, and from a bi-set none")
    func removingInTheSession() throws {
        try join(0, 1)
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.removeExercise(session.orderedExercises[1])
        #expect(groups(session.orderedExercises) == "aa-")
        try harness.sessions.removeExercise(session.orderedExercises[1])
        #expect(groups(session.orderedExercises) == "--")
    }

    @Test("Replaced without a set done, the new exercise takes the group; an exercise added later is in none")
    func replacingInTheSession() throws {
        try join(0)
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.replaceExercise(session.orderedExercises[0], with: other)
        #expect(names(session) == "Outro B C D")
        #expect(groups(session.orderedExercises) == "aa--")
        let added = try harness.exercises.createCustomExercise(name: "Novo", muscleGroup: .back)
        try harness.sessions.addExercises([added], to: session)
        #expect(groups(session.orderedExercises) == "aa---")
    }

    @Test("Replaced with sets done, the old and the new are one place of the group, also after the app closes and opens")
    func replacingWithSetsDone() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let url = directory.appending(path: "IronFlow.store")

        func checkRounds(_ session: Session) throws {
            #expect(names(session) == "A Outro B C D")
            #expect(groups(session.orderedExercises) == "aaa--")
            let positions = ExerciseGroups.positions(in: session.orderedExercises.map(\.groupEntry))
            #expect(positions.map { $0?.spokenText } == ["Bi-set, 1 de 2", "Bi-set, 1 de 2", "Bi-set, 2 de 2", nil, nil])
        }

        do {
            let disk = ServiceTestHarness(container: try ModelContainerFactory.makePersistent(at: url))
            let stored = try ["A", "B", "C", "D"].map { try disk.exercises.createCustomExercise(name: $0, muscleGroup: .chest) }
            let new = try disk.exercises.createCustomExercise(name: "Outro", muscleGroup: .back)
            let plan = try disk.makeWorkout(name: "Push", items: stored.map { ($0, [.reps(8, 12), .reps(8, 12)]) })
            try disk.workouts.setRestSeconds(60, of: plan.orderedExercises[0])
            try disk.workouts.setRestSeconds(120, of: plan.orderedExercises[1])
            try disk.workouts.joinWithNext(plan.orderedExercises[0])
            let session = try disk.sessions.startSession(from: plan)
            try disk.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 20, reps: 10)
            try disk.sessions.replaceExercise(session.orderedExercises[0], with: new)
            try checkRounds(session)
        }

        let reopened = ServiceTestHarness(container: try ModelContainerFactory.makePersistent(at: url))
        let session = try #require(try reopened.sessions.activeSession())
        try checkRounds(session)
        // One set done in the place of A: the round goes on with B, then back to the new exercise.
        var outline = SessionOutline(session)
        #expect(outline.current == SessionOutline.Position(exercise: 2, set: 0))
        let ofB = session.orderedExercises[2].orderedSetLogs[0]
        try reopened.sessions.completeSet(ofB, weightKg: 20, reps: 10)
        outline = SessionOutline(session)
        #expect(outline.current == SessionOutline.Position(exercise: 1, set: 0))
        #expect(RestRule.seconds(after: ofB.id, in: outline) == 120)
        let ofNew = session.orderedExercises[1].orderedSetLogs[0]
        try reopened.sessions.completeSet(ofNew, weightKg: 20, reps: 10)
        outline = SessionOutline(session)
        #expect(outline.current == SessionOutline.Position(exercise: 2, set: 1))
        #expect(RestRule.seconds(after: ofNew.id, in: outline) == 0)
    }

    @Test("Corrigir treino: an exercise taken out of a bi-set leaves none, and of a tri-set leaves a bi-set")
    func correcting() throws {
        let history = SessionHistoryService(context: harness.context, now: harness.clock.now)
        func finished() throws -> Session {
            let session = try harness.sessions.startSession(from: workout)
            for exercise in 0..<4 {
                _ = try complete(exercise, 0, of: session)
            }
            try harness.sessions.finishSession(session)
            harness.clock.advance(by: 60)
            return session
        }
        func take(_ index: Int, outOf session: Session) throws {
            var correction = SessionCorrection(session)
            correction.removeExercise(id: correction.exercises[index].id)
            try history.correct(session, with: correction)
        }
        try join(0)
        let biSet = try finished()
        #expect(groups(biSet.orderedExercises) == "aa--")
        try take(1, outOf: biSet)
        #expect(names(biSet) == "A C D")
        #expect(groups(biSet.orderedExercises) == "---")

        // The one in the middle: the two others are together, and stay so.
        try join(1)
        let triSet = try finished()
        #expect(groups(triSet.orderedExercises) == "aaa-")
        try take(1, outOf: triSet)
        #expect(names(triSet) == "A C D")
        #expect(groups(triSet.orderedExercises) == "aa-")
        // Its last set taken out takes the exercise out too.
        var correction = SessionCorrection(triSet)
        correction.removeSet(id: correction.exercises[0].sets[0].id, fromExercise: correction.exercises[0].id)
        try history.correct(triSet, with: correction)
        #expect(names(triSet) == "C D")
        #expect(groups(triSet.orderedExercises) == "--")
        // The plan is as it was.
        #expect(planned == "aaa-")
    }

    @Test("Finishing leaves out of the group the exercise without a set done")
    func finishing() throws {
        try join(0, 1)
        let session = try harness.sessions.startSession(from: workout)
        _ = try complete(0, 0, of: session)
        _ = try complete(2, 0, of: session)
        try harness.sessions.finishSession(session)
        #expect(names(session) == "A C")
        #expect(groups(session.orderedExercises) == "aa")

        let second = try harness.sessions.startSession(from: workout)
        _ = try complete(0, 0, of: second)
        try harness.sessions.finishSession(second)
        #expect(groups(second.orderedExercises) == "-")
        // The workout keeps its group.
        #expect(planned == "aaa-")
    }
}
