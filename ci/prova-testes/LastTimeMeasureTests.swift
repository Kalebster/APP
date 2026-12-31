import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// Only in the branch prova-correcoes: how long "Última vez" takes, as the review measured it.
@MainActor
struct LastTimeMeasureTests {
    /// In a file the CI shows: what a test prints is not in the log when the tests run in a clone of the simulator.
    private static func report(_ line: String) {
        print(line)
        try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
        let url = URL(filePath: "/tmp/ironflow-prova/medida.log")
        let before = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (before + line + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    /// 3 years of 4 workouts a week, of 8 workouts in turn, each with 10 exercises of 4 sets: 80 exercises done.
    private static func makeHistory(at url: URL) throws {
        let container = try ModelContainerFactory.makePersistent(at: url)
        let context = container.mainContext
        try ExerciseLibrarySeeder(context: context).seed()
        let exercises = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { !$0.isCustom })).sorted { $0.name < $1.name }
        let today = TrainingDay.calendar.startOfDay(for: .now)
        let count = 3 * 52 * 4
        for index in 0..<count {
            let start = today.addingTimeInterval(-Double((count - index) * 7 / 4) * 86_400 + 18 * 3_600)
            let session = Session(startedAt: start, workoutNameSnapshot: "Treino \(index % 8)")
            context.insert(session)
            session.endedAt = start.addingTimeInterval(3_600)
            for position in 0..<10 {
                let exercise = exercises[(index % 8) * 10 + position]
                let row = SessionExercise(sortIndex: position, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: exercise.muscleGroup)
                context.insert(row)
                row.session = session
                row.exercise = exercise
                for set in 0..<4 {
                    let log = SetLog(sortIndex: set, weightKg: 40, reps: 10, setType: .working)
                    context.insert(log)
                    log.sessionExercise = row
                    log.isCompleted = true
                    log.completedAt = start.addingTimeInterval(Double(position * 600 + set * 120))
                }
            }
        }
        try context.save()
    }

    @Test("MEDIDA: the reads of a long and varied history")
    func reads() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let url = directory.appending(path: "IronFlow.store")
        try Self.makeHistory(at: url)
        let clock = ContinuousClock()

        func median(_ name: String, _ work: (ModelContext) throws -> Void) throws {
            var first: [Duration] = [], again: [Duration] = []
            for _ in 0..<3 {
                let container = try ModelContainerFactory.makePersistent(at: url)
                var start = clock.now
                try work(container.mainContext)
                first.append(start.duration(to: clock.now))
                start = clock.now
                try work(container.mainContext)
                again.append(start.duration(to: clock.now))
            }
            Self.report("MEDIDA|\(name)|primeira vez \(first.sorted()[1])|de novo \(again.sorted()[1])")
        }
        try median("Aba Exercícios, 80 exercícios feitos: última data") { _ = try ExerciseLastDone.read(in: $0) }

        // A session in progress with exercises all done, and one with an exercise never done.
        do {
            let container = try ModelContainerFactory.makePersistent(at: url)
            let context = container.mainContext
            let library = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { !$0.isCustom })).sorted { $0.name < $1.name }
            for (name, picks) in [("Feitos", [70, 71, 72]), ("Um nunca feito", [70, 71, 85]), ("Um feito há 7 treinos", [0, 1, 2])] {
                let session = Session(startedAt: .now, workoutNameSnapshot: name)
                context.insert(session)
                for (position, pick) in picks.enumerated() {
                    let row = SessionExercise(sortIndex: position, exerciseNameSnapshot: library[pick].name, muscleGroupSnapshot: library[pick].muscleGroup)
                    context.insert(row)
                    row.session = session
                    row.exercise = library[pick]
                }
            }
            try context.save()
        }
        for name in ["Feitos", "Um feito há 7 treinos", "Um nunca feito"] {
            try median("Última vez, \(name)") { context in
                let session = try #require(try context.fetch(FetchDescriptor<Session>(predicate: #Predicate { $0.workoutNameSnapshot == name })).first)
                let read = try SessionService(context: context).lastPerformances(for: session)
                #expect(read.count == (name == "Um nunca feito" ? 2 : 3))
            }
        }
    }
}
