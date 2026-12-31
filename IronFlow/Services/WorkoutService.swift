import Foundation
import SwiftData

/// Business rules for planned workouts, their exercises and planned sets.
///
/// An exercise appears at most once in a workout, every workout item keeps at least one
/// planned set, and `sortIndex` values stay 0...n-1.
@MainActor
struct WorkoutService {
    /// Planned sets every exercise starts with when added to a workout: 3 working sets of 8–12 reps, no load.
    static let defaultPlannedSets = Array(repeating: PlannedSetValues(weightKg: nil, repsMin: 8, repsMax: 12), count: 3)

    let context: ModelContext
    let now: @MainActor () -> Date

    init(context: ModelContext, now: @escaping @MainActor () -> Date = { AppClock.now }) {
        self.context = context
        self.now = now
    }

    // MARK: - Workout

    @discardableResult
    func createWorkout(name: String) throws -> Workout {
        try createWorkout(name: name, exercises: [])
    }

    /// Creates a workout that already has `exercises`, in the given order, each with `defaultPlannedSets`
    /// ("Criar treino novo" of "Adicionar a um treino"). All or nothing, in one save: if any exercise breaks a
    /// rule of `addExercises`, no workout is created.
    @discardableResult
    func createWorkout(name: String, exercises: [Exercise]) throws -> Workout {
        let validName = try Validation.name(name)
        try Self.checkAddable(exercises, to: [])

        let timestamp = now()
        let workout = Workout(name: validName)
        workout.createdAt = timestamp
        workout.updatedAt = timestamp
        context.insert(workout)
        appendItems(exercises, to: workout, at: timestamp)
        try context.saveOrRollback()
        return workout
    }

    /// Renames the plan. Sessions keep the name they were started with.
    func rename(_ workout: Workout, to name: String) throws {
        let validName = try Validation.name(name)

        workout.name = validName
        workout.updatedAt = now()
        try context.saveOrRollback()
    }

    /// Deletes the plan (its items and planned sets) and the days of the weekly plan that point to
    /// it, with the goal of the current week, in the same save. Sessions are history and are kept: they
    /// only lose the link to the workout.
    func delete(_ workout: Workout) throws {
        let id = workout.id
        let plannedDays = try context.fetch(FetchDescriptor<WeeklyPlanDay>(predicate: #Predicate { $0.workoutID == id }))
        for day in plannedDays {
            context.delete(day)
        }
        context.delete(workout)
        if !plannedDays.isEmpty {
            // The plan lost days: the goal of the current week changes with it.
            try WeekGoals.recordCurrentWeekOrRollBack(in: context, now: now(), calendar: TrainingDay.calendar)
        }
        try context.saveOrRollback()
    }

    // MARK: - Exercises

    /// Appends the exercises in the given order, each with `defaultPlannedSets` and "Sem timer".
    ///
    /// The only way to add exercises to a workout, so its rules hold everywhere: an exercise
    /// cannot be added twice to the same workout and an archived exercise cannot be added.
    /// All or nothing: if any exercise breaks a rule, nothing is changed.
    @discardableResult
    func addExercises(_ exercises: [Exercise], to workout: Workout) throws -> [WorkoutExercise] {
        try Self.checkAddable(exercises, to: Set(workout.exercises.compactMap { $0.exercise?.id }))
        guard !exercises.isEmpty else { return [] }

        let timestamp = now()
        let items = appendItems(exercises, to: workout, at: timestamp)
        workout.updatedAt = timestamp
        try context.saveOrRollback()
        return items
    }

    /// The rules of adding exercises to a workout that has `usedIDs`: none archived, none twice.
    private static func checkAddable(_ exercises: [Exercise], to usedIDs: Set<UUID>) throws {
        var usedIDs = usedIDs
        for exercise in exercises {
            guard !exercise.isArchived else { throw WorkoutError.exerciseArchived }
            guard usedIDs.insert(exercise.id).inserted else { throw WorkoutError.exerciseAlreadyInWorkout }
        }
    }

    /// The items of `exercises` at the end of the workout, each with `defaultPlannedSets` and no rest timer
    /// ("Sem timer") until one is chosen. Not saved here.
    @discardableResult
    private func appendItems(_ exercises: [Exercise], to workout: Workout, at timestamp: Date) -> [WorkoutExercise] {
        let firstIndex = workout.exercises.count
        return exercises.enumerated().map { offset, exercise in
            let item = WorkoutExercise(sortIndex: firstIndex + offset)
            item.restSeconds = RestDuration.noTimer
            item.createdAt = timestamp
            item.updatedAt = timestamp
            context.insert(item)
            item.workout = workout
            item.exercise = exercise
            for (setIndex, values) in Self.defaultPlannedSets.enumerated() {
                makePlannedSet(sortIndex: setIndex, values: values, setType: .working, at: timestamp).workoutExercise = item
            }
            return item
        }
    }

    /// "Substituir exercício" in the editor: `exercise` takes the item's place, in the same position, with
    /// the same planned sets, rest and group. Only this workout changes; the sessions already done keep their
    /// exercises. The rules of adding hold: an archived exercise, or one already in the workout (the
    /// item's own included), is refused and nothing changes.
    func replaceExercise(of item: WorkoutExercise, with exercise: Exercise) throws {
        guard let workout = item.workout else { throw WorkoutError.exerciseMissing }
        try Self.checkAddable([exercise], to: Set(workout.exercises.compactMap { $0.exercise?.id }))

        let timestamp = now()
        item.exercise = exercise
        item.updatedAt = timestamp
        workout.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Removes the item and its planned sets, then renumbers the remaining items. Its group ends when only one
    /// is left in it, and the two others of a "tri-set", neighbors now, stay together.
    func removeExercise(_ item: WorkoutExercise) throws {
        let timestamp = now()
        if let workout = item.workout {
            let items = workout.orderedExercises
            // Before too: exercises that were not together do not become a group by losing the one between them.
            ExerciseGroups.settle(items, at: timestamp)
            let remaining = items.filter { $0.id != item.id }
            SortIndexing.renumber(remaining, at: timestamp)
            ExerciseGroups.settle(remaining, at: timestamp)
            workout.updatedAt = timestamp
        }
        context.delete(item)
        try context.saveOrRollback()
    }

    /// Reorders the workout's items, like SwiftUI's `onMove`. The groups wait: only once the order is finished
    /// (`settleGroups`) does it end those it took apart.
    func moveExercises(in workout: Workout, fromOffsets source: IndexSet, toOffset destination: Int) throws {
        let reordered = try SortIndexing.moved(workout.orderedExercises, fromOffsets: source, toOffset: destination)

        let timestamp = now()
        SortIndexing.renumber(reordered, at: timestamp)
        workout.updatedAt = timestamp
        try context.saveOrRollback()
    }

    // MARK: - "Bi-set" and "tri-set"

    /// "Juntar com o próximo": puts the item and its group together with the next one and its group. Nothing
    /// changes, and it returns `false`, when it is the last one, is already with the next (a second tap) or the
    /// group would have more than `ExerciseGroups.maximumSize`.
    @discardableResult
    func joinWithNext(_ item: WorkoutExercise) throws -> Bool {
        try changeGroup(of: item, to: ExerciseGroups.joined)
    }

    /// "Separar do grupo": takes the item out of its group; the others stay together while they are neighbors.
    /// Nothing changes, and it returns `false`, when it is in none (a second tap).
    @discardableResult
    func leaveGroup(_ item: WorkoutExercise) throws -> Bool {
        try changeGroup(of: item, to: ExerciseGroups.split)
    }

    private func changeGroup(of item: WorkoutExercise, to groups: (Int, [ExerciseGroups.Entry]) -> [UUID?]?) throws -> Bool {
        guard let workout = item.workout else { throw WorkoutError.exerciseMissing }
        let items = workout.orderedExercises
        guard let index = items.firstIndex(where: { $0.id == item.id }),
              let changed = groups(index, items.map(\.groupEntry))
        else { return false }

        let timestamp = now()
        ExerciseGroups.assign(changed, to: items, at: timestamp)
        workout.updatedAt = timestamp
        try context.saveOrRollback()
        return true
    }

    /// The order was finished: only the exercises still next to each other stay together. Returns what happened
    /// to the groups, for the notice.
    @discardableResult
    func settleGroups(in workout: Workout) throws -> ExerciseGroups.Change {
        let items = workout.orderedExercises
        let change = ExerciseGroups.change(in: items.map(\.groupEntry))
        let timestamp = now()
        if ExerciseGroups.settle(items, at: timestamp) {
            workout.updatedAt = timestamp
            try context.saveOrRollback()
        }
        return change
    }

    // MARK: - Planned sets

    @discardableResult
    func addPlannedSet(to item: WorkoutExercise, values: PlannedSetValues, setType: SetType = .working) throws -> PlannedSet {
        try values.validate()

        let timestamp = now()
        let plannedSet = makePlannedSet(sortIndex: item.plannedSets.count, values: values, setType: setType, at: timestamp)
        plannedSet.workoutExercise = item
        item.workout?.updatedAt = timestamp
        try context.saveOrRollback()
        return plannedSet
    }

    /// "+ Adicionar série": appends a planned set with the values and the type of the item's last set. After a
    /// warm-up or feeder set it is a working set with the values of the last working set, or those of an
    /// exercise just added without any (`SetType.typeOfCopy`, `setToCopy`). It never has a rest of its own.
    @discardableResult
    func addPlannedSetCopyingLast(to item: WorkoutExercise) throws -> PlannedSet {
        let sets = item.orderedPlannedSets
        guard let last = sets.last else { throw WorkoutError.plannedSetsMissing }
        let values = sets.setToCopy(type: \.setType).map { PlannedSetValues($0) } ?? Self.defaultPlannedSets[0]
        return try addPlannedSet(to: item, values: values, setType: last.setType.typeOfCopy)
    }

    func updatePlannedSet(_ plannedSet: PlannedSet, values: PlannedSetValues) throws {
        try values.validate()

        let timestamp = now()
        plannedSet.weightKg = values.weightKg
        plannedSet.repsMin = values.repsMin
        plannedSet.repsMax = values.repsMax
        plannedSet.updatedAt = timestamp
        plannedSet.workoutExercise?.workout?.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Changes the type of a planned set. Sessions started before keep the type they copied.
    func setType(_ setType: SetType, of plannedSet: PlannedSet) throws {
        guard plannedSet.setType != setType else { return }

        let timestamp = now()
        plannedSet.setType = setType
        plannedSet.updatedAt = timestamp
        plannedSet.workoutExercise?.workout?.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Changes the rest between sets of an exercise of the workout, in seconds (0 is "Sem timer").
    /// Sessions started before keep the rest they copied.
    func setRestSeconds(_ seconds: Int, of item: WorkoutExercise) throws {
        guard RestDuration.isValid(seconds) else { throw ValidationError.invalidRest }
        guard item.restSeconds != seconds else { return }

        let timestamp = now()
        item.restSeconds = seconds
        item.updatedAt = timestamp
        item.workout?.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Changes the rest after one planned set, in seconds (0 is "Sem timer"); `nil` gives it back the rest of
    /// its exercise. Sessions started before keep the rest they copied.
    func setOwnRest(_ seconds: Int?, of plannedSet: PlannedSet) throws {
        guard seconds.map(RestDuration.isValid) ?? true else { throw ValidationError.invalidRest }
        guard plannedSet.restSeconds != seconds else { return }

        let timestamp = now()
        plannedSet.restSeconds = seconds
        plannedSet.updatedAt = timestamp
        plannedSet.workoutExercise?.workout?.updatedAt = timestamp
        try context.saveOrRollback()
    }

    /// Removes a planned set and renumbers the others. The last set cannot be removed:
    /// remove the whole exercise from the workout instead.
    func removePlannedSet(_ plannedSet: PlannedSet) throws {
        let timestamp = now()
        if let item = plannedSet.workoutExercise {
            guard item.plannedSets.count > 1 else { throw WorkoutError.lastPlannedSet }
            let remaining = item.orderedPlannedSets.filter { $0.id != plannedSet.id }
            SortIndexing.renumber(remaining, at: timestamp)
            item.workout?.updatedAt = timestamp
        }
        context.delete(plannedSet)
        try context.saveOrRollback()
    }

    /// Reorders an item's planned sets, like SwiftUI's `onMove`.
    func movePlannedSets(in item: WorkoutExercise, fromOffsets source: IndexSet, toOffset destination: Int) throws {
        let reordered = try SortIndexing.moved(item.orderedPlannedSets, fromOffsets: source, toOffset: destination)

        let timestamp = now()
        SortIndexing.renumber(reordered, at: timestamp)
        item.workout?.updatedAt = timestamp
        try context.saveOrRollback()
    }

    // MARK: - Updating the plan after a session

    /// "Atualizar o treino": writes the checked changes of a session (`PlanUpdate`) in the workout, in one
    /// save, and returns how many were written. Each is checked against the workout as it is now: a change
    /// whose exercise or set the workout no longer has, or whose exercise it already has (or is archived),
    /// is left out. Only the workout changes; the sessions keep what they recorded. All or nothing: every
    /// value is checked before anything changes, and a value the plan cannot hold is reported.
    @discardableResult
    func applyPlanUpdate(_ changes: [PlanUpdate.Change], to workout: Workout) throws -> Int {
        var usedIDs = Set(workout.exercises.compactMap { $0.exercise?.id })
        let prepared = try changes.compactMap { try prepare($0.kind, in: workout, usedIDs: &usedIDs) }
        guard !prepared.isEmpty else { return 0 }

        let timestamp = now()
        var nextIndex = workout.exercises.count
        for change in prepared {
            switch change {
            case .loads(let loads):
                for (plannedSet, weightKg) in loads {
                    plannedSet.weightKg = weightKg
                    plannedSet.updatedAt = timestamp
                }
            case .extraSets(let item, let sets):
                let firstIndex = item.plannedSets.count
                for (offset, set) in sets.enumerated() {
                    makePlannedSet(sortIndex: firstIndex + offset, values: set.values, setType: set.type, at: timestamp)
                        .workoutExercise = item
                }
                item.updatedAt = timestamp
            case .swap(let item, let exercise, let loads):
                item.exercise = exercise
                item.updatedAt = timestamp
                for (plannedSet, weightKg) in loads {
                    plannedSet.weightKg = weightKg
                    plannedSet.updatedAt = timestamp
                }
            case .newExercise(let exercise, let restSeconds, let sets):
                let item = WorkoutExercise(sortIndex: nextIndex)
                nextIndex += 1
                item.restSeconds = restSeconds
                item.createdAt = timestamp
                item.updatedAt = timestamp
                context.insert(item)
                item.workout = workout
                item.exercise = exercise
                for (index, set) in sets.enumerated() {
                    makePlannedSet(sortIndex: index, values: set.values, setType: set.type, at: timestamp).workoutExercise = item
                }
            }
        }
        workout.updatedAt = timestamp
        try context.saveOrRollback()
        return prepared.count
    }

    /// A change of `applyPlanUpdate(_:to:)` with its values checked and its records found, ready to write.
    private enum PreparedPlanChange {
        case loads([(PlannedSet, Double?)])
        case extraSets(WorkoutExercise, [(values: PlannedSetValues, type: SetType)])
        case swap(WorkoutExercise, Exercise, [(PlannedSet, Double?)])
        case newExercise(Exercise, restSeconds: Int, [(values: PlannedSetValues, type: SetType)])
    }

    /// Checks one change against the workout as it is: `nil` when the workout can no longer take it; throws
    /// for a value the plan cannot hold. Changes nothing. `usedIDs` are the exercises of the workout, with
    /// those the changes before it bring in.
    private func prepare(_ kind: PlanUpdate.Kind, in workout: Workout, usedIDs: inout Set<UUID>) throws -> PreparedPlanChange? {
        let findItem = { (id: UUID) in workout.exercises.first { $0.id == id } }
        switch kind {
        case .loads(let itemID, let loads):
            guard let item = findItem(itemID) else { return nil }
            let changed = try Self.planned(loads.map { (plannedSetID: $0.plannedSetID, weightKg: $0.to) }, in: item)
            return changed.isEmpty ? nil : .loads(changed)

        case .extraSets(let itemID, let doneSets):
            guard let item = findItem(itemID), let last = item.orderedPlannedSets.last, !doneSets.isEmpty else { return nil }
            let sets = try doneSets.map { done in
                let values = PlannedSetValues(weightKg: done.weightKg, repsMin: last.repsMin, repsMax: last.repsMax)
                try values.validate()
                return (values: values, type: done.setType)
            }
            return .extraSets(item, sets)

        case .swap(let itemID, let exerciseID, let setLoads):
            guard let item = findItem(itemID), let exercise = try libraryExercise(exerciseID),
                  !exercise.isArchived, !usedIDs.contains(exercise.id)
            else { return nil }
            let loads = try Self.planned(setLoads.map { (plannedSetID: $0.plannedSetID, weightKg: $0.weightKg) }, in: item)
            if let old = item.exercise?.id {
                usedIDs.remove(old)
            }
            usedIDs.insert(exercise.id)
            return .swap(item, exercise, loads)

        case .newExercise(let exerciseID, let restSeconds, let doneSets):
            guard !doneSets.isEmpty, let exercise = try libraryExercise(exerciseID),
                  !exercise.isArchived, !usedIDs.contains(exercise.id)
            else { return nil }
            guard RestDuration.isValid(restSeconds) else { throw ValidationError.invalidRest }
            let sets = try doneSets.map { done in
                let values = PlannedSetValues(weightKg: done.weightKg, repsMin: done.reps, repsMax: done.reps)
                try values.validate()
                return (values: values, type: done.setType)
            }
            usedIDs.insert(exercise.id)
            return .newExercise(exercise, restSeconds: restSeconds, sets)
        }
    }

    /// The planned sets of `item` the loads name, each with its new load once valid. A set the item no
    /// longer has is left out.
    private static func planned(_ loads: [(plannedSetID: UUID, weightKg: Double?)], in item: WorkoutExercise) throws
        -> [(PlannedSet, Double?)] {
        let sets = Dictionary(item.plannedSets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return try loads.compactMap { load in
            guard let plannedSet = sets[load.plannedSetID] else { return nil }
            return try checked(plannedSet, weightKg: load.weightKg)
        }
    }

    /// `plannedSet` with the load `weightKg`, once its values with that load are valid.
    private static func checked(_ plannedSet: PlannedSet, weightKg: Double?) throws -> (PlannedSet, Double?) {
        var values = PlannedSetValues(plannedSet)
        values.weightKg = weightKg
        try values.validate()
        return (plannedSet, weightKg)
    }

    /// The library exercise with `id`, or `nil` once it is deleted.
    private func libraryExercise(_ id: UUID) throws -> Exercise? {
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    // MARK: - Private

    private func makePlannedSet(sortIndex: Int, values: PlannedSetValues, setType: SetType, at timestamp: Date) -> PlannedSet {
        let plannedSet = PlannedSet(
            sortIndex: sortIndex,
            weightKg: values.weightKg,
            repsMin: values.repsMin,
            repsMax: values.repsMax,
            setType: setType
        )
        plannedSet.createdAt = timestamp
        plannedSet.updatedAt = timestamp
        context.insert(plannedSet)
        return plannedSet
    }
}
