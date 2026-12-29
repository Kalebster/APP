import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// The history detail shows what a finished session recorded, and only that.
@MainActor
struct HistorySessionDetailTests {
    @Test("The detail shows what the session recorded: name, start, duration, volume, exercises and the sets done")
    func recordedValues() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let graph = SampleGraph.insert(into: container.mainContext)
        SessionTotals(of: graph.session).record(in: graph.session)
        try container.mainContext.save()

        let detail = HistorySessionDetail(graph.session)

        #expect(detail.name == "Push")
        #expect(detail.startedAt == SampleGraph.sessionStart)
        #expect(detail.duration == 3_600)
        #expect(detail.volumeKg == 200)
        #expect(detail.exercises.map(\.id) == [graph.benchPerformed.id, graph.curlPerformed.id])
        #expect(detail.exercises.map(\.name) == ["Supino Reto", "Rosca Direta"])
        #expect(detail.exercises.map(\.isAssisted) == [false, false])

        // Only the sets done: the second set of the bench press was not done.
        let bench = detail.exercises[0].sets
        #expect(bench == [ExerciseHistory.SetRecord(number: 1, type: .working, weightKg: 20, reps: 10)])
        let curl = detail.exercises[1].sets
        #expect(curl == [ExerciseHistory.SetRecord(number: 1, type: .working, weightKg: nil, reps: 12)])

        // What VoiceOver reads: the number, the type and the set as the row shows it.
        #expect(bench[0].detailAccessibilityText == "Série 1, Válida: 20 kg × 10")
        #expect(curl[0].detailAccessibilityText == "Série 1, Válida: 12 reps")

        // The cards at the top.
        #expect(detail.durationTile == HistoryTile(value: "1", unit: "h 00", caption: "de treino", spoken: "1 hora de treino"))
        #expect(detail.volumeTile == HistoryTile(value: "200", unit: "kg", caption: "de volume", spoken: "200 kg de volume"))
    }

    @Test("The detail shows the note of the session, and none without one")
    func note() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let graph = SampleGraph.insert(into: container.mainContext)
        #expect(HistorySessionDetail(graph.session).note == nil)

        graph.session.note = "Dormi mal"
        #expect(HistorySessionDetail(graph.session).note == "Dormi mal")
    }

    @Test("The date of the detail is that of where the session was done, as its day in the Histórico")
    func dateInTheSessionTimeZone() throws {
        let saoPaulo = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = saoPaulo
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 23, minute: 30)))
        let container = try ModelContainerFactory.makeInMemory()
        let session = Session(startedAt: start, workoutNameSnapshot: "Push", timeZone: saoPaulo)
        session.endedAt = start.addingTimeInterval(3_600)
        container.mainContext.insert(session)
        try container.mainContext.save()

        let detail = HistorySessionDetail(session)

        #expect(session.dayKey == "2026-03-10")
        #expect(detail.calendar.timeZone == saoPaulo)
        let now = start.addingTimeInterval(86_400 * 30)
        #expect(SessionFormatting.dateText(detail.startedAt, now: now, calendar: detail.calendar) == "10 de março, 23:30")
    }

    @Test("Renaming the workout and the exercise, archiving the exercise and deleting the workout change nothing in the detail")
    func independentOfPlanAndLibrary() throws {
        let harness = try ServiceTestHarness()
        let curl = try harness.exercises.createCustomExercise(name: "Rosca Direta", muscleGroup: .biceps)
        let workout = try harness.makeWorkout(name: "Braço", items: [(curl, [.reps(10, 12, kg: 12.5), .reps(8, 10, kg: 15)])])
        harness.clock.advance(by: 60)
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 12.5, reps: 11)
        harness.clock.advance(by: 45 * 60)
        try harness.sessions.finishSession(session)
        let before = HistorySessionDetail(session)

        try harness.workouts.rename(workout, to: "Bíceps")
        try harness.exercises.update(curl, with: ExerciseDraft(name: "Rosca Martelo", group: .forearms, equipment: .equipment(.dumbbell), primary: [.forearms]))
        try harness.exercises.archive(curl)
        try harness.workouts.delete(workout)

        // The plan and the library really changed.
        #expect(curl.name == "Rosca Martelo")
        #expect(curl.muscleGroup == .forearms)
        #expect(curl.isArchived)
        #expect(try count(Workout.self, in: harness.context) == 0)

        let stored = try #require(try fetchSession(id: session.id, in: harness.context))
        let after = HistorySessionDetail(stored)
        #expect(after == before)
        #expect(after.name == "Braço")
        #expect(after.duration == TimeInterval(45 * 60))
        #expect(after.volumeKg == 137.5)
        #expect(after.exercises.map(\.name) == ["Rosca Direta"])
        // Only the set done was saved: the second, not done, was not.
        #expect(after.exercises.first?.sets == [ExerciseHistory.SetRecord(number: 1, type: .working, weightKg: 12.5, reps: 11)])
    }

    @Test("Exercises and sets done follow their recorded order, numbered from 1 among the sets done, with their type")
    func recordedOrder() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let session = Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Costas")
        session.endedAt = SampleGraph.sessionEnd
        context.insert(session)
        let types: [SetType] = [.warmup, .working, .working, .failure]
        // Stored in neither the recorded order nor its reverse, so the order of insertion explains nothing.
        for (sortIndex, name) in [(1, "Remada Curvada"), (2, "Pulldown"), (0, "Barra Fixa")] {
            let performed = SessionExercise(sortIndex: sortIndex, exerciseNameSnapshot: name, muscleGroupSnapshot: .back)
            context.insert(performed)
            performed.session = session
            for setIndex in [3, 0, 2, 1] {
                let log = SetLog(sortIndex: setIndex, weightKg: Double(10 * (setIndex + 1)), reps: setIndex + 1, setType: types[setIndex])
                context.insert(log)
                log.sessionExercise = performed
                // The second set was not done.
                log.isCompleted = setIndex != 1
            }
        }
        try context.save()

        let detail = HistorySessionDetail(session)

        #expect(detail.exercises.map(\.name) == ["Barra Fixa", "Remada Curvada", "Pulldown"])
        for exercise in detail.exercises {
            #expect(exercise.sets.map(\.number) == [1, 2, 3])
            #expect(exercise.sets.map(\.type) == [.warmup, .working, .failure])
            #expect(exercise.sets.map(\.reps) == [1, 3, 4])
        }
        #expect(detail.exercises[0].sets.map(\.detailAccessibilityText) == [
            "Série 1, Aquecimento: 10 kg × 1",
            "Série 2, Válida: 30 kg × 3",
            "Série 3, Falha: 40 kg × 4",
        ])
    }

    @Test("A session without a name is a Treino livre, and an exercise without a set done is left out")
    func emptyRecords() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let free = Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "")
        free.endedAt = SampleGraph.sessionEnd
        context.insert(free)
        let withoutSets = Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Push")
        withoutSets.endedAt = SampleGraph.sessionEnd
        context.insert(withoutSets)
        let empty = SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Supino Reto", muscleGroupSnapshot: .chest)
        context.insert(empty)
        empty.session = withoutSets
        let notDone = SessionExercise(sortIndex: 1, exerciseNameSnapshot: "Crucifixo", muscleGroupSnapshot: .chest)
        context.insert(notDone)
        notDone.session = withoutSets
        let log = SetLog(sortIndex: 0, weightKg: 20, reps: 10)
        context.insert(log)
        log.sessionExercise = notDone
        try context.save()

        let freeDetail = HistorySessionDetail(free)
        #expect(freeDetail.name == "Treino livre")
        #expect(freeDetail.exercises.isEmpty)

        let detail = HistorySessionDetail(withoutSets)
        #expect(detail.name == "Push")
        #expect(detail.exercises.isEmpty)
    }

    @Test("A Graviton exercise is marked, since its kg is the help of the machine, as it was when the session was finished")
    func assistedExercise() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let assisted = Exercise(name: "Barra Fixa (Graviton)", muscleGroup: .back, isCustom: false, libraryKey: "assisted-pull-up")
        context.insert(assisted)
        let session = Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Pull")
        session.endedAt = SampleGraph.sessionEnd
        context.insert(session)
        let performed = SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Barra Fixa (Graviton)", muscleGroupSnapshot: .back)
        context.insert(performed)
        performed.session = session
        performed.exercise = assisted
        let log = SetLog(sortIndex: 0, weightKg: 25, reps: 8)
        context.insert(log)
        log.sessionExercise = performed
        log.isCompleted = true
        // As finishing the session records them.
        SessionTotals(of: session).record(in: session)
        session.recordAssistedExercises()
        try context.save()

        let detail = HistorySessionDetail(session)

        #expect(detail.exercises.map(\.isAssisted) == [true])
        #expect(detail.exercises[0].sets == [ExerciseHistory.SetRecord(number: 1, type: .working, weightKg: 25, reps: 8)])
        // Its kg never count in the volume.
        #expect(detail.volumeKg == 0)

        // The exercise deleted afterwards: the session still says it was assisted.
        context.delete(assisted)
        try context.save()
        #expect(performed.exercise == nil)
        #expect(HistorySessionDetail(session).exercises.map(\.isAssisted) == [true])
    }

    @Test("The duration's card in minutes or hours, none without an end, and the volume's card in kg")
    func tiles() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let session = Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Pernas")
        context.insert(session)
        session.volumeKg = 8_120
        try context.save()

        #expect(HistorySessionDetail(session).durationTile == nil)
        #expect(HistorySessionDetail(session).volumeTile == HistoryTile(value: "8.120", unit: "kg", caption: "de volume", spoken: "8.120 kg de volume"))

        session.endedAt = SampleGraph.sessionStart.addingTimeInterval(55 * 60)
        #expect(HistorySessionDetail(session).durationTile == HistoryTile(value: "55", unit: "min", caption: "de treino", spoken: "55 minutos de treino"))

        session.endedAt = SampleGraph.sessionStart.addingTimeInterval(62 * 60 + 20)
        #expect(HistorySessionDetail(session).durationTile == HistoryTile(value: "1", unit: "h 02", caption: "de treino", spoken: "1 hora e 2 minutos de treino"))
    }
}
