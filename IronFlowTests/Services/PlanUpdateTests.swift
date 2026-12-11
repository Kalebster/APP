import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// "Atualizar o treino Push?": what a session did differently from its workout, and writing the checked
/// changes in the workout without touching the history.
@MainActor
struct PlanUpdateTests {
    let harness: ServiceTestHarness
    let bench: Exercise
    let incline: Exercise
    let dips: Exercise
    let fly: Exercise
    let workout: Workout

    init() throws {
        harness = try ServiceTestHarness()
        bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        incline = try harness.insertSystemExercise(name: "Supino Inclinado (Halteres)", muscleGroup: .chest, libraryKey: "incline-dumbbell")
        dips = try harness.insertSystemExercise(name: "Paralelas", muscleGroup: .triceps, libraryKey: "dips")
        fly = try harness.insertSystemExercise(name: "Crucifixo (Máquina)", muscleGroup: .chest, libraryKey: "machine-fly")
        workout = try harness.makeWorkout(name: "Push", items: [
            (bench, [.reps(8, 10, kg: 40), .reps(8, 10, kg: 40), .reps(6, 8, kg: 45)]),
            (incline, [.reps(10, 12, kg: 20)]),
        ])
    }

    private func start() throws -> Session {
        try harness.sessions.startSession(from: workout)
    }

    /// The `index`th exercise of the session.
    private func performed(_ index: Int, of session: Session) -> SessionExercise {
        session.orderedExercises[index]
    }

    /// Completes the set at `index` of `performed` with `kg` and `reps`.
    private func complete(_ performed: SessionExercise, set index: Int, kg: Double?, reps: Int) throws {
        try harness.sessions.completeSet(performed.orderedSetLogs[index], weightKg: kg, reps: reps)
    }

    private var plan: [WorkoutExercise] { workout.orderedExercises }

    @Test("Doing the plan as it is offers nothing; nor does a free session")
    func nothingDifferent() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 2, kg: 45, reps: 6)
        #expect(PlanUpdate.offer(for: session) == nil)

        try harness.sessions.discardSession(session)
        let free = try harness.sessions.startFreeSession()
        let added = try harness.sessions.addExercises([dips], to: free)
        try complete(added[0], set: 0, kg: 10, reps: 12)
        #expect(PlanUpdate.offer(for: free) == nil)
    }

    @Test("A set done with another load is a new load; a set not done counts for nothing")
    func newLoad() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 42.5, reps: 10)
        try harness.sessions.updateSetValues(performed(0, of: session).orderedSetLogs[1], weightKg: 50, reps: 8)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.workoutID == workout.id)
        #expect(update.workoutName == "Push")
        #expect(update.changes.map(\.title) == ["Supino Reto (Barra): carga nova"])
        #expect(update.changes.map(\.detail) == ["Série 1 · 40 → 42,5 kg"])
        let load = PlanUpdate.Load(plannedSetID: plan[0].orderedPlannedSets[0].id, index: 0, from: 40, to: 42.5)
        #expect(update.changes[0].kind == .loads(itemID: plan[0].id, loads: [load]))
    }

    @Test("Several new loads: one row, the same change once, different changes each with its load")
    func severalLoads() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 42.5, reps: 10)
        try complete(performed(0, of: session), set: 1, kg: 42.5, reps: 9)
        #expect(try #require(PlanUpdate.offer(for: session)).changes.map(\.detail) == ["Séries 1 e 2 · 40 → 42,5 kg"])

        try complete(performed(0, of: session), set: 2, kg: 47.5, reps: 6)
        #expect(try #require(PlanUpdate.offer(for: session)).changes.map(\.detail) == ["Séries 1, 2 e 3 · 42,5, 42,5, 47,5 kg"])
    }

    @Test("Sets done past the plan are extra sets; the exercises are offered in the plan's order")
    func extraSets() throws {
        let session = try start()
        let first = performed(0, of: session)
        try harness.sessions.addSetCopyingLast(to: first)
        try harness.sessions.addSetCopyingLast(to: first)
        try complete(first, set: 3, kg: 45, reps: 6)
        try complete(first, set: 4, kg: 40, reps: 8)
        try complete(performed(1, of: session), set: 0, kg: 22.5, reps: 12)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.title) == [
            "Supino Reto (Barra): +2 séries",
            "Supino Inclinado (Halteres): carga nova",
        ])
        #expect(update.changes[0].detail == "45 kg × 6 · 40 kg × 8")
        #expect(update.changes[0].kind == .extraSets(itemID: plan[0].id, sets: [
            PlanUpdate.DoneSet(setType: .working, weightKg: 45, reps: 6),
            PlanUpdate.DoneSet(setType: .working, weightKg: 40, reps: 8),
        ]))
        #expect(update.changes.map(\.id) == [0, 1])
    }

    @Test("Another exercise in a planned one's place is a swap, with the loads done")
    func swap() throws {
        let session = try start()
        let replaced = try harness.sessions.replaceExercise(performed(1, of: session), with: fly)
        try complete(replaced.performed, set: 0, kg: 35, reps: 12)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.title) == ["Trocar Supino Inclinado (Halteres)"])
        #expect(update.changes.map(\.detail) == ["por Crucifixo (Máquina), com as cargas de hoje"])
        #expect(update.changes[0].kind == .swap(itemID: plan[1].id, exerciseID: fly.id, loads: [
            PlanUpdate.SetLoad(plannedSetID: plan[1].orderedPlannedSets[0].id, weightKg: 35),
        ]))
    }

    @Test("Swapped after a set done: the exercise that came in the sets left is the one offered, and only the planned sets done with it take its loads")
    func swapAfterASetDone() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        let replaced = try harness.sessions.replaceExercise(performed(0, of: session), with: fly)
        #expect(replaced.keepsDoneSets)
        try complete(replaced.performed, set: 0, kg: 30, reps: 12)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.title) == ["Trocar Supino Reto (Barra)"])
        // The set done with Crucifixo is the plan's second: the first was done with Supino.
        let planned = plan[0].orderedPlannedSets
        #expect(update.changes[0].kind == .swap(itemID: plan[0].id, exerciseID: fly.id, loads: [
            PlanUpdate.SetLoad(plannedSetID: planned[1].id, weightKg: 30),
        ]))

        try harness.sessions.finishSession(session)
        #expect(try harness.workouts.applyPlanUpdate(update.changes, to: workout) == 1)
        #expect(plan[0].exercise?.id == fly.id)
        #expect(plan[0].orderedPlannedSets.map(\.weightKg) == [40, 30, 45])
    }

    @Test("A set removed in the session changes nothing; the sets after it are compared with their own planned sets")
    func removedSet() throws {
        let session = try start()
        try harness.sessions.removeSet(performed(0, of: session).orderedSetLogs[0])
        // Now the first set is the plan's second (40 kg) and the second the plan's third (45 kg).
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 1, kg: 45, reps: 6)
        #expect(PlanUpdate.offer(for: session) == nil)

        try harness.sessions.updateSetValues(performed(0, of: session).orderedSetLogs[1], weightKg: 47.5, reps: 6)
        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.detail) == ["Série 3 · 45 → 47,5 kg"])
        let load = PlanUpdate.Load(plannedSetID: plan[0].orderedPlannedSets[2].id, index: 2, from: 45, to: 47.5)
        #expect(update.changes[0].kind == .loads(itemID: plan[0].id, loads: [load]))
    }

    @Test("A set copied in the session is an extra set, not a new load of the sets after it")
    func copiedSet() throws {
        let session = try start()
        let first = performed(0, of: session)
        try harness.sessions.copySet(first.orderedSetLogs[0])
        // The copy is the second set; the plan's second and third are now the third and fourth.
        try complete(first, set: 0, kg: 40, reps: 10)
        try complete(first, set: 1, kg: 40, reps: 10)
        try complete(first, set: 2, kg: 40, reps: 9)
        try complete(first, set: 3, kg: 45, reps: 6)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.title) == ["Supino Reto (Barra): +1 série"])
        #expect(update.changes.map(\.detail) == ["40 kg × 10"])
        #expect(update.changes[0].kind == .extraSets(itemID: plan[0].id, sets: [
            PlanUpdate.DoneSet(setType: .working, weightKg: 40, reps: 10),
        ]))
    }

    @Test("What was changed in the plan during the session does not come back as a change")
    func planChangedDuringTheSession() throws {
        let session = try start()
        let planned = plan[0].orderedPlannedSets
        try harness.workouts.updatePlannedSet(planned[0], values: .reps(8, 10, kg: 50))
        try harness.workouts.updatePlannedSet(planned[1], values: .reps(8, 10, kg: 42.5))
        try harness.workouts.updatePlannedSet(planned[2], values: .reps(6, 8, kg: 50))
        // Done as planned at the start, and as the plan has it now: neither is a new load.
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 1, kg: 42.5, reps: 10)
        // Neither: a new load, shown from the load the plan has now, the one it replaces.
        try complete(performed(0, of: session), set: 2, kg: 47.5, reps: 6)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.detail) == ["Série 3 · 50 → 47,5 kg"])
        try harness.sessions.finishSession(session)
        #expect(try harness.workouts.applyPlanUpdate(update.changes, to: workout) == 1)
        #expect(plan[0].orderedPlannedSets.map(\.weightKg) == [50, 42.5, 47.5])
    }

    @Test("Swapped once every planned set was done: the sets done with the exercise that came in take the planned sets, in order")
    func swapAfterEverySetDone() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 1, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 2, kg: 45, reps: 6)
        let replaced = try harness.sessions.replaceExercise(performed(0, of: session), with: fly)
        // Its one set came from no planned set: it was added with the swap.
        #expect(replaced.performed.orderedSetLogs.map(\.plannedSetID) == [nil])
        try complete(replaced.performed, set: 0, kg: 20, reps: 12)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.detail) == ["por Crucifixo (Máquina), com as cargas de hoje"])
        let planned = plan[0].orderedPlannedSets
        #expect(update.changes[0].kind == .swap(itemID: plan[0].id, exerciseID: fly.id, loads: [
            PlanUpdate.SetLoad(plannedSetID: planned[0].id, weightKg: 20),
        ]))
        try harness.sessions.finishSession(session)
        #expect(try harness.workouts.applyPlanUpdate(update.changes, to: workout) == 1)
        #expect(plan[0].exercise?.id == fly.id)
        #expect(plan[0].orderedPlannedSets.map(\.weightKg) == [20, 40, 45])
    }

    @Test("A session in progress at the migration from version 8 is linked to its plan, even with the plan changed during it")
    func linkedAtTheMigration() throws {
        let session = try start()
        // As a session of version 8: no links.
        for performed in session.exercises {
            performed.plannedExerciseID = nil
            performed.startExerciseID = nil
            for log in performed.setLogs {
                log.plannedSetID = nil
            }
        }
        let planned = plan[0].orderedPlannedSets
        // During it, the plan's first set went to 50 kg and its third left the plan.
        try harness.workouts.updatePlannedSet(planned[0], values: .reps(8, 10, kg: 50))
        try harness.workouts.removePlannedSet(planned[2])

        session.linkToPlan()

        #expect(session.orderedExercises.map(\.plannedExerciseID) == plan.map { $0.id as UUID? })
        #expect(session.orderedExercises.map(\.startExerciseID) == [bench.id, incline.id])
        let links = performed(0, of: session).orderedSetLogs.map(\.plannedSetID)
        try #require(links.count == 3)
        // The first by order (its load changed), the second in its place.
        #expect(links[0] == planned[0].id)
        #expect(links[1] == planned[1].id)
        // The third came from a planned set the plan no longer has.
        let gone = try #require(links[2])
        #expect(!plan.flatMap(\.plannedSets).map(\.id).contains(gone))
        #expect(performed(1, of: session).orderedSetLogs.map(\.plannedSetID) == plan[1].orderedPlannedSets.map { $0.id as UUID? })

        // Done as planned at the start: nothing to offer, not even the set that left the plan.
        try complete(performed(0, of: session), set: 0, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 1, kg: 40, reps: 10)
        try complete(performed(0, of: session), set: 2, kg: 45, reps: 6)
        #expect(PlanUpdate.offer(for: session) == nil)
    }

    @Test("An exercise swapped or a planned set removed in the plan during the session gives nothing")
    func planExerciseSwappedDuringTheSession() throws {
        let session = try start()
        // Incline is Crucifixo in the plan now: what the session did with Incline, or swapped it for, was for another exercise.
        try harness.workouts.replaceExercise(of: plan[1], with: fly)
        try harness.workouts.removePlannedSet(plan[0].orderedPlannedSets[2])
        try complete(performed(0, of: session), set: 2, kg: 50, reps: 6)
        try complete(performed(1, of: session), set: 0, kg: 22.5, reps: 12)
        #expect(PlanUpdate.offer(for: session) == nil)

        let replaced = try harness.sessions.replaceExercise(performed(1, of: session), with: dips)
        try complete(replaced.performed, set: 0, kg: 10, reps: 12)
        #expect(PlanUpdate.offer(for: session) == nil)
        #expect(session.orderedExercises.map(\.startExerciseID) == [bench.id, incline.id, incline.id])
    }

    @Test("An exercise added with sets done is new in the workout, with them")
    func newExercise() throws {
        let session = try start()
        let added = try harness.sessions.addExercises([dips], to: session)
        try harness.sessions.addSetCopyingLast(to: added[0])
        try complete(added[0], set: 0, kg: nil, reps: 12)
        try complete(added[0], set: 1, kg: 10, reps: 10)

        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.map(\.title) == ["Novo no treino: Paralelas"])
        // A set without a load is written as in the history.
        #expect(update.changes.map(\.detail) == ["2 séries · 12 reps, 10 × 10"])
        let sets: [PlanUpdate.DoneSet] = [
            PlanUpdate.DoneSet(setType: .working, weightKg: nil, reps: 12),
            PlanUpdate.DoneSet(setType: .working, weightKg: 10, reps: 10),
        ]
        let kind = PlanUpdate.Kind.newExercise(exerciseID: dips.id, restSeconds: RestDuration.defaultSeconds, sets: sets)
        #expect(update.changes[0].kind == kind)
    }

    @Test("Added without a set done, removed, or archived, an exercise changes nothing")
    func whatDoesNotCount() throws {
        let session = try start()
        try harness.sessions.addExercises([dips], to: session)
        try harness.sessions.removeExercise(performed(1, of: session))
        #expect(PlanUpdate.offer(for: session) == nil)

        // Pure values: an archived exercise, or one the plan already has, is never offered, added or swapped in.
        let setID = UUID()
        let first = PlanUpdate.PlannedItem(id: UUID(), exerciseID: bench.id, name: "Supino", sets: [])
        let second = PlanUpdate.PlannedItem(id: UUID(), exerciseID: incline.id, name: "Inclinado", sets: [.init(id: setID, weightKg: 20)])
        let done = [PlanUpdate.PerformedItem.LoggedSet(isCompleted: true, setType: .working, weightKg: 40, reps: 10)]
        let linked = [PlanUpdate.PerformedItem.LoggedSet(
            isCompleted: true, setType: .working, weightKg: 40, reps: 10, plannedSetID: setID, plannedWeightKg: 20
        )]
        let archived = PlanUpdate.PerformedItem(plannedItemID: nil, exerciseID: UUID(), name: "Velho", isArchived: true, sets: done)
        let again = PlanUpdate.PerformedItem(plannedItemID: nil, exerciseID: bench.id, name: "Supino", isArchived: false, sets: done)
        let swappedToAPlanned = PlanUpdate.PerformedItem(
            plannedItemID: second.id, startExerciseID: incline.id, exerciseID: bench.id, name: "Supino", isArchived: false, sets: linked
        )
        let swappedToAnArchived = PlanUpdate.PerformedItem(
            plannedItemID: second.id, startExerciseID: incline.id, exerciseID: UUID(), name: "Velho", isArchived: true, sets: linked
        )
        #expect(PlanUpdate.changes(plan: [first, second], performed: [swappedToAPlanned, archived, again]).isEmpty)
        #expect(PlanUpdate.changes(plan: [first, second], performed: [swappedToAnArchived]).isEmpty)
    }

    @Test("Updating writes only the changes checked, in one save; the history keeps what was done")
    func apply() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 42.5, reps: 10)
        try harness.sessions.addSetCopyingLast(to: performed(0, of: session))
        try complete(performed(0, of: session), set: 3, kg: 45, reps: 6)
        let replaced = try harness.sessions.replaceExercise(performed(1, of: session), with: fly)
        try complete(replaced.performed, set: 0, kg: 35, reps: 12)
        let added = try harness.sessions.addExercises([dips], to: session)
        try complete(added[0], set: 0, kg: 10, reps: 12)
        // The rest it had in the session goes with it.
        added[0].restSeconds = 120
        let update = try #require(PlanUpdate.offer(for: session))
        #expect(update.changes.count == 4)
        try harness.sessions.finishSession(session)
        let history = session.orderedExercises.map { $0.orderedSetLogs.map { [$0.weightKg, $0.reps.map(Double.init)] } }
        harness.clock.advance(by: 60)

        let count = try harness.workouts.applyPlanUpdate(update.changes, to: workout)

        #expect(count == 4)
        #expect(harness.context.hasChanges == false)
        #expect(workout.updatedAt == harness.clock.current)
        let items = workout.orderedExercises
        #expect(items.map { $0.exercise?.name } == ["Supino Reto (Barra)", "Crucifixo (Máquina)", "Paralelas"])
        // The new load in set 1, and the extra set at the end with the planned repetitions of the last set.
        #expect(items[0].orderedPlannedSets.map(\.weightKg) == [42.5, 40, 45, 45])
        #expect(items[0].orderedPlannedSets.map(\.repsMin) == [8, 8, 6, 6])
        #expect(items[0].orderedPlannedSets.map(\.repsMax) == [10, 10, 8, 8])
        // The swap keeps the item, with the load done.
        #expect(items[1].id == plan[1].id)
        #expect(items[1].orderedPlannedSets.map(\.weightKg) == [35])
        #expect(items[1].orderedPlannedSets.map(\.repsMin) == [10])
        // The new exercise with the set done.
        #expect(items[2].orderedPlannedSets.map(\.weightKg) == [10])
        #expect(items[2].orderedPlannedSets.map(\.repsMin) == [12])
        #expect(items[2].orderedPlannedSets.map(\.repsMax) == [12])
        #expect(items[2].restSeconds == 120)
        #expect(items.map(\.sortIndex) == [0, 1, 2])
        // The history is the same.
        #expect(session.orderedExercises.map { $0.orderedSetLogs.map { [$0.weightKg, $0.reps.map(Double.init)] } } == history)
        #expect(session.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto (Barra)", "Crucifixo (Máquina)", "Paralelas"])
    }

    @Test("Only the checked changes are written; a change the workout can no longer take is left out")
    func applyChecked() throws {
        let session = try start()
        try complete(performed(0, of: session), set: 0, kg: 42.5, reps: 10)
        let added = try harness.sessions.addExercises([dips], to: session)
        try complete(added[0], set: 0, kg: 10, reps: 12)
        let update = try #require(PlanUpdate.offer(for: session))
        try harness.sessions.finishSession(session)

        // Paralelas entered the workout meanwhile: only the load is written.
        try harness.workouts.addExercises([dips], to: workout)
        #expect(try harness.workouts.applyPlanUpdate(update.changes, to: workout) == 1)
        #expect(workout.orderedExercises.count == 3)
        #expect(workout.orderedExercises[0].orderedPlannedSets.map(\.weightKg) == [42.5, 40, 45])

        #expect(try harness.workouts.applyPlanUpdate([], to: workout) == 0)
    }

    @Test("A value the plan cannot hold is reported and nothing changes")
    func allOrNothing() throws {
        let item = plan[0]
        let planned = item.orderedPlannedSets
        let before = try storeCounts(in: harness.context)
        let changes = [
            PlanUpdate.Change(id: 0, kind: .loads(itemID: item.id, loads: [
                PlanUpdate.Load(plannedSetID: planned[0].id, index: 0, from: 40, to: 42.5),
            ]), title: "", detail: ""),
            PlanUpdate.Change(id: 1, kind: .loads(itemID: item.id, loads: [
                PlanUpdate.Load(plannedSetID: planned[1].id, index: 1, from: 40, to: 100_000),
            ]), title: "", detail: ""),
        ]

        #expect(throws: ValidationError.self) {
            try harness.workouts.applyPlanUpdate(changes, to: workout)
        }
        #expect(item.orderedPlannedSets.map(\.weightKg) == [40, 40, 45])
        #expect(harness.context.hasChanges == false)
        #expect(try storeCounts(in: harness.context) == before)
    }

    @Test("The texts of the sheet and of the notice")
    func texts() {
        #expect(PlanUpdate.applyTitle(checked: 1, total: 1) == "Atualizar o treino")
        #expect(PlanUpdate.applyTitle(checked: 2, total: 3) == "Atualizar o treino (2)")
        #expect(PlanUpdate.applyTitle(checked: 0, total: 3) == "Nada marcado")
        #expect(PlanUpdate.updatedText(workoutName: "Push", count: 1) == "Push atualizado · 1 mudança")
        #expect(PlanUpdate.updatedText(workoutName: "Push", count: 3) == "Push atualizado · 3 mudanças")
        #expect(PlanUpdate.loadText(nil) == "—")
        #expect(PlanUpdate.loadText(0) == "—")
        #expect(PlanUpdate.loadText(1250.5) == "1250,5")
        // A planned set without a load, as in the "ÚLTIMA" column; the logic still counts it as 0.
        #expect(PlanUpdate.loadsDetail([PlanUpdate.Load(plannedSetID: UUID(), index: 1, from: nil, to: 20)]) == "Série 2 · — → 20 kg")
        #expect(PlanUpdate.loadsDetail([PlanUpdate.Load(plannedSetID: UUID(), index: 0, from: 0, to: 20)]) == "Série 1 · — → 20 kg")
        #expect(PlanUpdate.loadsDetail([
            PlanUpdate.Load(plannedSetID: UUID(), index: 0, from: nil, to: 20),
            PlanUpdate.Load(plannedSetID: UUID(), index: 1, from: 0, to: 20),
        ]) == "Séries 1 e 2 · — → 20 kg")
        #expect(PlanUpdate.sameLoad(nil, 0))
        #expect(!PlanUpdate.sameLoad(40, 40.25))
        #expect(PlanUpdate.setText(PlanUpdate.DoneSet(setType: .working, weightKg: 42.5, reps: 8), unit: true) == "42,5 kg × 8")
        #expect(PlanUpdate.setText(PlanUpdate.DoneSet(setType: .working, weightKg: 42.5, reps: 8), unit: false) == "42,5 × 8")
        #expect(PlanUpdate.setText(PlanUpdate.DoneSet(setType: .working, weightKg: nil, reps: 12), unit: true) == "12 reps")
        #expect(PlanUpdate.setText(PlanUpdate.DoneSet(setType: .working, weightKg: 0, reps: 12), unit: false) == "12 reps")
    }
}
