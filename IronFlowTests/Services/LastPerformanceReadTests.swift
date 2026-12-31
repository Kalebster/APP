import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Última vez" reads the latest sessions and finds in the store only the exercises missing there: what it reads must be what reading every finished
/// session gives (`LastPerformance.previousSets`), on histories drawn with a fixed seed.
@MainActor
struct LastPerformanceReadTests {
    private struct Generator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private let harness: ServiceTestHarness
    private let library: [Exercise]

    init() throws {
        let harness = try ServiceTestHarness()
        self.harness = harness
        library = try (0..<8).map {
            try harness.insertSystemExercise(name: "Exercício \($0)", muscleGroup: .chest, libraryKey: "exercise-\($0)")
        }
    }

    /// Reads every finished session, as the app did before.
    private func readingEverything(for session: Session) throws -> [UUID: [PreviousSet]] {
        LastPerformance.previousSets(
            for: Set(session.exercises.compactMap { $0.exercise?.id }),
            in: try harness.context.fetch(SessionService.finishedSessionsDescriptor),
            excluding: session.id
        )
    }

    /// A finished session with these exercises, some of their sets done, inserted as it is: the services never
    /// leave a set not done in one, but an old store may have it.
    private func insertSession(
        _ exercises: [Exercise],
        startedAt: Date,
        createdAt: Date,
        using random: inout Generator
    ) throws {
        let session = Session(startedAt: startedAt, workoutNameSnapshot: "Treino")
        session.createdAt = createdAt
        harness.context.insert(session)
        session.endedAt = startedAt.addingTimeInterval(3_600)
        for (position, exercise) in exercises.enumerated() {
            let performed = SessionExercise(sortIndex: position, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: .chest)
            harness.context.insert(performed)
            performed.session = session
            performed.exercise = exercise
            for index in 0..<Int.random(in: 1...4, using: &random) {
                let log = SetLog(
                    sortIndex: index,
                    weightKg: Bool.random(using: &random) ? Double(Int.random(in: 1...200, using: &random)) / 2 : nil,
                    reps: Int.random(in: 1...20, using: &random),
                    setType: SetType.allCases.randomElement(using: &random) ?? .working
                )
                harness.context.insert(log)
                log.sessionExercise = performed
                log.isCompleted = Int.random(in: 0..<3, using: &random) > 0
            }
        }
        try harness.context.save()
    }

    /// A session done through the services, with one exercise replaced after some of its sets.
    private func doSessionWithAReplacement(using random: inout Generator) throws {
        let chosen = library.shuffled(using: &random)
        let session = try harness.sessions.startFreeSession()
        try harness.sessions.addExercises(Array(chosen.prefix(3)), to: session)
        let replaced = session.orderedExercises[1]
        try harness.sessions.addSetCopyingLast(to: replaced)
        for performed in session.orderedExercises {
            let sets = performed.orderedSetLogs
            for log in performed.id == replaced.id ? Array(sets.dropLast()) : sets {
                try harness.sessions.completeSet(log, weightKg: Double(Int.random(in: 1...100, using: &random)), reps: Int.random(in: 1...20, using: &random))
            }
        }
        let new = try harness.sessions.replaceExercise(replaced, with: chosen[3])
        #expect(new.keepsDoneSets)
        try harness.sessions.completeSet(new.performed.orderedSetLogs[0], weightKg: 30, reps: 9)
        harness.clock.advance(by: 1_800)
        try harness.sessions.finishSession(session)
    }

    /// Corrects a finished session in one of the ways "Corrigir treino" has: other values, an exercise taken out,
    /// another day.
    private func correctASession(using random: inout Generator) throws {
        let sessions = try harness.context.fetch(SessionService.finishedSessionsDescriptor)
        guard let session = sessions.randomElement(using: &random) else { return }
        var correction = SessionCorrection(session)
        // None of its sets done: there is nothing to correct in it.
        guard correction.problem == nil else { return }
        switch Int.random(in: 0..<3, using: &random) {
        case 0 where correction.exercises.count > 1:
            correction.removeExercise(id: correction.exercises[0].id)
        case 1:
            let day = session.startedAt.addingTimeInterval(-Double(Int.random(in: 1...20, using: &random)) * 86_400)
            correction.dayKey = TrainingDay.key(for: day, in: correction.timeZone)
        default:
            for exercise in correction.exercises.indices {
                for set in correction.exercises[exercise].sets.indices {
                    correction.exercises[exercise].sets[set].weightText = "\(Int.random(in: 1...200, using: &random))"
                    correction.exercises[exercise].sets[set].repsText = "\(Int.random(in: 1...20, using: &random))"
                }
            }
        }
        try SessionHistoryService(context: harness.context, now: harness.clock.now).correct(session, with: correction)
    }

    @Test("The last time is the same as reading the whole history: two sessions at the same time, one with an exercise replaced, one corrected", arguments: Array(UInt64(1)...30))
    func sameAsReadingEverything(seed: UInt64) throws {
        var random = Generator(state: seed)
        for _ in 0..<12 {
            harness.clock.advance(by: 86_400)
            let start = harness.clock.current
            switch Int.random(in: 0..<4, using: &random) {
            case 0:
                try doSessionWithAReplacement(using: &random)
            case 1:
                // Two at the same time: the one created last is the last one, whichever was stored first.
                let created = [start, start.addingTimeInterval(60)].shuffled(using: &random)
                for createdAt in created {
                    try insertSession(Array(library.shuffled(using: &random).prefix(4)), startedAt: start, createdAt: createdAt, using: &random)
                }
            case 2:
                // The same exercise twice, as an old store may have it.
                let chosen = library.shuffled(using: &random)
                try insertSession([chosen[0], chosen[1], chosen[0]], startedAt: start, createdAt: start, using: &random)
            default:
                try insertSession(Array(library.shuffled(using: &random).prefix(3)), startedAt: start, createdAt: start, using: &random)
            }
            if Bool.random(using: &random) {
                try correctASession(using: &random)
            }
        }
        let current = try harness.sessions.startFreeSession()
        let neverDone = try harness.exercises.createCustomExercise(name: "Nunca feito", muscleGroup: .back)
        try harness.sessions.addExercises(library + [neverDone], to: current)

        // However many of the latest sessions are read before the store looks for the exercises missing there.
        for latest in [1, 5, SessionService.lastPerformanceBatchSize] {
            let last = try harness.sessions.lastPerformances(for: current, latest: latest)
            #expect(last == (try readingEverything(for: current)))
            #expect(!last.isEmpty)
            #expect(last[neverDone.id] == nil)
        }
    }
}
