import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// The session in progress: the sets done, the current exercise and set, the load lifted, the targets
/// and the closed card of a finished exercise.
@MainActor
struct SessionProgressTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainerFactory.makeInMemory()
    }

    /// A set kept in the in-memory store.
    private func set(
        done: Bool = false,
        weight: Double? = nil,
        reps: Int? = nil,
        min: Int? = nil,
        max: Int? = nil,
        type: SetType = .working
    ) -> SetLog {
        let log = SetLog(sortIndex: 0, weightKg: weight, reps: reps, targetRepsMin: min, targetRepsMax: max, setType: type)
        log.isCompleted = done
        container.mainContext.insert(log)
        return log
    }

    /// The progress of a session whose exercises have `sets`, none in a group.
    private func progress(_ sets: [[SetLog]]) -> SessionProgress {
        SessionProgress(SessionOutline(exercises: sets.map { _ in SessionExercise(sortIndex: 0, exerciseNameSnapshot: "", muscleGroupSnapshot: .chest) }, sets: sets))
    }

    @Test("The sets done, the current exercise and its first set not done")
    func setsDoneAndCurrent() {
        let first = [set(done: true), set(done: true)]
        let secondSets = [set(done: true), set(), set()]
        let third = [set(), set()]
        let progress = self.progress([first, secondSets, third])

        #expect(progress.completedSets == 3)
        #expect(progress.totalSets == 7)
        #expect(progress.exerciseCount == 3)
        #expect(progress.currentExerciseIndex == 1)
        #expect(progress.currentSetID == secondSets[1].id)
        #expect(progress.setsText == "3 de 7 séries")
        #expect(progress.exerciseText == "Exercício 2 de 3")
        #expect(abs(progress.fraction - 3.0 / 7.0) < 0.0001)
    }

    @Test("A set not done in an earlier exercise makes that exercise the current one")
    func currentIsTheFirstExerciseWithASetNotDone() {
        let first = [set(done: true), set()]
        let second = [set(), set()]
        let progress = self.progress([first, second])

        #expect(progress.currentExerciseIndex == 0)
        #expect(progress.currentSetID == first[1].id)
    }

    @Test("With every set done, the last exercise; without exercises, no exercise text")
    func everythingDoneAndNothingToDo() {
        let done = progress([[set(done: true)], [set(done: true), set(done: true)]])
        #expect(done.currentExerciseIndex == nil)
        #expect(done.currentSetID == nil)
        #expect(done.setsText == "3 de 3 séries")
        #expect(done.exerciseText == "Exercício 2 de 2")
        #expect(done.fraction == 1)

        let empty = progress([])
        #expect(empty.setsText == "0 de 0 séries")
        #expect(empty.exerciseText == nil)
        #expect(empty.fraction == 0)

        // An exercise without sets is never the current one.
        let noSets = progress([[], [set()]])
        #expect(noSets.currentExerciseIndex == 1)
        #expect(progress([[set()]]).setsText == "0 de 1 série")
    }

    @Test("The load lifted counts load × repetitions of the sets done that have a load")
    func volume() {
        let sets = [
            set(done: true, weight: 60, reps: 10),
            set(done: true, weight: 22.5, reps: 8),
            set(done: true, weight: nil, reps: 12),
            set(done: false, weight: 100, reps: 10),
        ]
        #expect(SessionProgress.volumeKg(of: sets) == 780)
        #expect(SessionProgress.volumeKg(of: []) == 0)
        #expect(SessionFormatting.volumeText(2_440) == "2.440 kg levantados")
        #expect(SessionFormatting.volumeText(780.4) == "780 kg levantados")
        #expect(SessionFormatting.volumeText(0) == "0 kg levantados")
    }

    /// A set done of `exercise`, through the performed exercise of a session, as the app keeps it.
    private func set(of exercise: Exercise, weight: Double?, reps: Int) -> SetLog {
        let performed = SessionExercise(sortIndex: 0, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: exercise.muscleGroup)
        container.mainContext.insert(performed)
        performed.exercise = exercise
        let log = set(done: true, weight: weight, reps: reps)
        log.sessionExercise = performed
        return log
    }

    @Test("The sets of the Graviton exercises, whose kg is the help of the machine, stay out of the load lifted")
    func gravitonOutOfTheLoadLifted() {
        let bench = Exercise(name: "Supino Reto (Barra)", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
        let assistedPullUp = Exercise(name: "Barra Fixa (Graviton)", muscleGroup: .back, isCustom: false, libraryKey: "assisted-pull-up")
        let assistedDips = Exercise(name: "Tríceps na Paralela (Graviton)", muscleGroup: .triceps, isCustom: false, libraryKey: "assisted-dips")
        // A custom exercise never counts as Graviton, even with a key of one.
        let custom = Exercise(name: "Minha Barra", muscleGroup: .back, isCustom: true, libraryKey: "assisted-pull-up")
        for exercise in [bench, assistedPullUp, assistedDips, custom] {
            container.mainContext.insert(exercise)
        }
        let sets = [
            set(of: bench, weight: 60, reps: 10),
            set(of: assistedPullUp, weight: 25, reps: 8),
            set(of: assistedDips, weight: 30, reps: 10),
            set(of: custom, weight: 20, reps: 5),
        ]
        #expect(SessionProgress.volumeKg(of: sets) == 60 * 10 + 20 * 5)
        #expect(SessionProgress.volumeKg(of: [sets[1], sets[2]]) == 0)

        // The same total in "Concluir treino?" and in "Treino salvo".
        let summary = SessionFinishSummary(sets: sets, startedAt: .now, now: .now, suggestedEnd: nil)
        #expect(summary.volumeKg == 700)
        #expect(SessionFinishSummary.savedText(doneSets: summary.doneSets, volumeKg: summary.volumeKg) == "Treino salvo · 4 séries · 700 kg")
    }

    @Test("An exercise of the user's own on a Graviton stays out of the load lifted, as the library's")
    func customGravitonOutOfTheLoadLifted() {
        let custom = Exercise(name: "Minha Barra Graviton", muscleGroup: .back, isCustom: true)
        custom.equipment = .machine
        custom.machineType = .graviton
        let lever = Exercise(name: "Minha Puxada", muscleGroup: .back, isCustom: true)
        lever.equipment = .machine
        lever.machineType = .lever
        for exercise in [custom, lever] {
            container.mainContext.insert(exercise)
        }
        let sets = [set(of: custom, weight: 25, reps: 8), set(of: lever, weight: 40, reps: 10)]
        #expect(SessionProgress.volumeKg(of: sets) == 400)

        // Changing the kind of machine changes the count.
        custom.machineType = .plates
        #expect(SessionProgress.volumeKg(of: sets) == 600)
    }

    @Test("Warm-up and feeder sets stay out of the load lifted; working and failure sets count; every set counts as a set")
    func volumeByType() {
        let sets = [
            set(done: true, weight: 40, reps: 15, type: .warmup),
            set(done: true, weight: 50, reps: 6, type: .feeder),
            set(done: true, weight: 60, reps: 10, type: .working),
            set(done: true, weight: 55, reps: 12, type: .failure),
            set(done: false, weight: 60, reps: 10, type: .working),
        ]
        #expect(SessionProgress.volumeKg(of: sets) == 60 * 10 + 55 * 12)
        #expect(SessionProgress.volumeKg(of: Array(sets.prefix(2))) == 0)

        let progress = self.progress([sets])
        #expect(progress.completedSets == 4)
        #expect(progress.totalSets == 5)
        #expect(progress.setsText == "4 de 5 séries")
    }

    @Test("An exercise is finished when it has sets and all are done")
    func finished() {
        #expect(SessionProgress.isFinished([set(done: true), set(done: true)]))
        #expect(!SessionProgress.isFinished([set(done: true), set()]))
        #expect(!SessionProgress.isFinished([]))
    }

    @Test("The targets go from the lowest minimum to the highest maximum")
    func targets() {
        #expect(SessionProgress.targetText(of: [set(min: 8, max: 12), set(min: 6, max: 10)]) == "meta 6–12 reps")
        #expect(SessionProgress.targetText(of: [set(min: 10, max: 10)]) == "meta 10 reps")
        #expect(SessionProgress.targetText(of: [set(max: 12)]) == "meta 12 reps")
        #expect(SessionProgress.targetText(of: [set(), set()]) == nil)
    }

    @Test("The targets come from the working and failure sets; from all sets when there are none")
    func targetsByType() {
        // The sets of the workout editor's model: warm-up 12–15, feeder 5–6, working 8–10 twice, failure 8–12.
        let sets = [
            set(min: 12, max: 15, type: .warmup),
            set(min: 5, max: 6, type: .feeder),
            set(min: 8, max: 10, type: .working),
            set(min: 8, max: 10, type: .working),
            set(min: 8, max: 12, type: .failure),
        ]
        #expect(SessionProgress.targetText(of: sets) == "meta 8–12 reps")
        #expect(SessionProgress.targetText(of: [set(min: 6, max: 8, type: .warmup), set(min: 10, max: 10, type: .working)]) == "meta 10 reps")
        #expect(SessionProgress.targetText(of: [set(min: 12, max: 15, type: .failure)]) == "meta 12–15 reps")
        // Only warm-up and feeder sets: all of them, as before set types.
        #expect(SessionProgress.targetText(of: Array(sets.prefix(2))) == "meta 5–15 reps")
        #expect(SessionProgress.targetText(of: [set(type: .warmup)]) == nil)
    }

    @Test("The closed card repeats the load only when it changes")
    func doneSummary() {
        let sets = [
            set(done: true, weight: 60, reps: 10),
            set(done: true, weight: 60, reps: 10),
            set(done: true, weight: 60, reps: 9),
            set(done: true, weight: 62.5, reps: 8),
        ]
        #expect(SessionProgress.doneSummary(of: sets) == "60 kg × 10 · 10 · 9 · 62,5 kg × 8")
        // Without a load, only the repetitions.
        #expect(SessionProgress.doneSummary(of: [set(done: true, reps: 12), set(done: true, reps: 10)]) == "12 · 10")
    }

    @Test("The closed card shows only the working and failure sets done; with neither, nothing")
    func doneSummaryOfTheWork() {
        let sets = [
            set(done: true, weight: 20, reps: 15, type: .warmup),
            set(done: true, weight: 40, reps: 5, type: .feeder),
            set(done: true, weight: 60, reps: 10, type: .working),
            set(done: false, weight: 60, reps: nil, type: .working),
            set(done: true, weight: 50, reps: 12, type: .failure),
        ]
        #expect(SessionProgress.doneSummary(of: sets) == "60 kg × 10 · 50 kg × 12")
        #expect(SessionProgress.doneSummary(of: Array(sets.prefix(2))) == "")
    }
}
