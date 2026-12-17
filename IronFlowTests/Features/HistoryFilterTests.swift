import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Filtrar treinos": the names of the sheet, by the name the list shows, and the sessions each one finds in
/// the store, with a workout renamed, a workout deleted and sessions without a workout ("Treino livre").
@MainActor
struct HistoryFilterTests {
    @Test("One name per name shown, in the order of its most recent session, with how many sessions have it")
    func options() {
        // The most recent session first: Push renamed to Peito, a free session, and an old Pull.
        let options = HistoryFilter.options(snapshots: ["Peito", "", "Push", "Push", "", "Pull", ""])
        #expect(options.map(\.name) == ["Peito", "Treino livre", "Push", "Pull"])
        #expect(options.map(\.count) == [1, 3, 2, 1])
        #expect(options.map(\.countText) == ["1 treino", "3 treinos", "2 treinos", "1 treino"])
        #expect(HistoryFilter.options(snapshots: []).isEmpty)
    }

    @Test("\"Treino livre\" is also every session recorded without a name")
    func snapshotsOfTheNames() {
        #expect(HistoryFilter.snapshots(for: ["Push"]) == ["Push"])
        #expect(HistoryFilter.snapshots(for: ["Push", "Treino livre"]) == ["Push", "Treino livre", ""])
    }

    @Test("Marking adds the name last; unmarking takes it out and keeps the others")
    func toggling() {
        var names = HistoryFilter.toggled("Push", in: [])
        names = HistoryFilter.toggled("Pull", in: names)
        #expect(names == ["Push", "Pull"])
        #expect(HistoryFilter.toggled("Push", in: names) == ["Pull"])
    }

    @Test("The texts: the button with the count of the names chosen, the strip and the empty list")
    func texts() {
        let options = HistoryFilter.options(snapshots: ["Push", "Pull", "Push", ""])
        #expect(HistoryFilter.applyTitle(chosen: ["Push"], options: options) == "Mostrar 2 treinos")
        #expect(HistoryFilter.applyTitle(chosen: ["Pull"], options: options) == "Mostrar 1 treino")
        #expect(HistoryFilter.applyTitle(chosen: ["Push", "Treino livre"], options: options) == "Mostrar 3 treinos")
        #expect(HistoryFilter.applyTitle(chosen: [], options: options) == "Mostrar todos")
        // A name no longer in the store counts nothing.
        #expect(HistoryFilter.applyTitle(chosen: ["Pernas"], options: options) == "Mostrar 0 treinos")
        #expect(HistoryFilter.stripText(["Push"]) == "Só Push")
        #expect(HistoryFilter.stripText(["Push", "Pull"]) == "Só Push, Pull")
        #expect(HistoryFilter.emptyText(["Push"]) == "Nenhum treino de Push ainda.")
    }

    @Test("In the store: a workout renamed has a name for each, a deleted one keeps its name, and the free sessions are one")
    func storeSessions() throws {
        let harness = try ServiceTestHarness()
        let bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        let push = try harness.makeWorkout(name: "Push", items: [(bench, [.reps(8, 10, kg: 100)])])

        func finished(_ workout: Workout) throws -> Session {
            harness.clock.advance(by: 86_400)
            let session = try harness.sessions.startSession(from: workout)
            try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 100, reps: 8)
            harness.clock.advance(by: 45 * 60)
            try harness.sessions.finishSession(session)
            return session
        }

        let first = try finished(push)
        try harness.workouts.rename(push, to: "Peito")
        let renamed = try finished(push)
        try harness.workouts.delete(push)
        harness.clock.advance(by: 86_400)
        let free = try harness.sessions.startFreeSession()
        let added = try harness.sessions.addExercises([bench], to: free)
        try harness.sessions.completeSet(added[0].orderedSetLogs[0], weightKg: 80, reps: 10)
        harness.clock.advance(by: 30 * 60)
        try harness.sessions.finishSession(free)
        // Not finished: never part of the Histórico.
        harness.clock.advance(by: 86_400)
        try harness.sessions.startFreeSession()

        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\Session.startedAt, order: .reverse)]
        )
        descriptor.propertiesToFetch = [\.workoutNameSnapshot]
        let options = HistoryFilter.options(snapshots: try harness.context.fetch(descriptor).map(\.workoutNameSnapshot))
        #expect(options.map(\.name) == ["Treino livre", "Peito", "Push"])
        #expect(options.map(\.count) == [1, 1, 1])

        // What the Histórico, the calendar and "Mostrar meses anteriores" look up for the names chosen.
        func sessions(of names: [String]) throws -> [UUID] {
            let snapshots = HistoryFilter.snapshots(for: names)
            return try harness.context.fetch(FetchDescriptor<Session>(
                predicate: #Predicate { $0.endedAt != nil && snapshots.contains($0.workoutNameSnapshot) },
                sortBy: [SortDescriptor(\Session.startedAt, order: .reverse)]
            )).map(\.id)
        }
        #expect(try sessions(of: ["Push"]) == [first.id])
        #expect(try sessions(of: ["Peito"]) == [renamed.id])
        #expect(try sessions(of: ["Treino livre"]) == [free.id])
        #expect(try sessions(of: ["Treino livre", "Push"]) == [free.id, first.id])
        #expect(first.workout == nil)
        #expect(renamed.workout == nil)
    }
}
