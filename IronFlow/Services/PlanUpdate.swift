import Foundation

/// "Atualizar o treino Push?": what a session started from a planned workout did differently from it, one
/// change per row, for the plan to follow from now on. Pure logic: values in, changes out; the workout is
/// changed only by `WorkoutService.applyPlanUpdate(_:to:)`, and the history never.
///
/// Only the sets done count. For each exercise of the plan, in its order, the last exercise of the session
/// that came from it (`SessionExercise.plannedExerciseID`) with a set done:
/// - another exercise in its place ("Substituir exercício") is a swap, with the loads done;
/// - otherwise each set done with another load than the planned set in its position is a new load, and the
///   sets done past the planned ones are extra sets.
/// Then each exercise added during the session with a set done is a new exercise, with the sets done. Sets
/// skipped or removed, and exercises taken out, never change the plan. A swap to an exercise the workout
/// already has, or to an archived one, and a new exercise the workout already has or archived, are not
/// offered: the workout holds an exercise at most once and never an archived one.
struct PlanUpdate: Identifiable, Equatable {
    /// A set done, as the plan takes it.
    struct DoneSet: Equatable, Sendable {
        let setType: SetType
        let weightKg: Double?
        let reps: Int
    }

    /// A planned set's load and the one done in its position.
    struct Load: Equatable, Sendable {
        /// The position of the planned set, from 0.
        let index: Int
        let from: Double?
        let to: Double?
    }

    enum Kind: Equatable, Sendable {
        /// The planned sets at these positions take the loads done.
        case loads(itemID: UUID, loads: [Load])
        /// Sets at the end, with the type and load done and the repetitions of the last planned set.
        case extraSets(itemID: UUID, sets: [DoneSet])
        /// The exercise takes the item's place, its planned sets the loads done, in order.
        case swap(itemID: UUID, exerciseID: UUID, sets: [DoneSet])
        /// The exercise at the end, with the rest it had and the sets done (the repetitions done as the
        /// planned range).
        case newExercise(exerciseID: UUID, restSeconds: Int, sets: [DoneSet])
    }

    /// One row of the sheet: "Supino Reto (Barra): carga nova" and "Série 1 · 40 → 42,5 kg".
    struct Change: Identifiable, Equatable, Sendable {
        let id: Int
        let kind: Kind
        let title: String
        let detail: String
    }

    /// An exercise of the plan, as the comparison reads it.
    struct PlannedItem: Equatable, Sendable {
        let id: UUID
        let exerciseID: UUID?
        let name: String
        let sets: [PlannedSetValues]
    }

    /// An exercise of the session, as the comparison reads it.
    struct PerformedItem: Equatable, Sendable {
        struct LoggedSet: Equatable, Sendable {
            let isCompleted: Bool
            let setType: SetType
            let weightKg: Double?
            let reps: Int?
        }

        let plannedItemID: UUID?
        let exerciseID: UUID?
        let name: String
        /// Whether its library exercise is archived: it cannot enter the plan.
        let isArchived: Bool
        let sets: [LoggedSet]
        /// The rest between its sets in the session.
        var restSeconds: Int = RestDuration.defaultSeconds

        var doneSets: [DoneSet] {
            sets.compactMap { set in
                guard set.isCompleted, let reps = set.reps else { return nil }
                return DoneSet(setType: set.setType, weightKg: set.weightKg, reps: reps)
            }
        }
    }

    let id = UUID()
    let workoutID: UUID
    let workoutName: String
    let changes: [Change]

    // MARK: - Reading the models

    /// What `session`, about to be finished, did differently from its workout; `nil` for a free session, a
    /// workout deleted, or nothing different. Read before finishing, which keeps only the sets done.
    @MainActor
    static func offer(for session: Session) -> PlanUpdate? {
        guard let workout = session.workout else { return nil }
        let plan = workout.orderedExercises.map { item in
            PlannedItem(
                id: item.id,
                exerciseID: item.exercise?.id,
                name: item.exercise?.name ?? "",
                sets: item.orderedPlannedSets.map(PlannedSetValues.init)
            )
        }
        let performed = session.orderedExercises.map { performed in
            PerformedItem(
                plannedItemID: performed.plannedExerciseID,
                exerciseID: performed.exercise?.id,
                name: performed.exercise?.name ?? performed.exerciseNameSnapshot,
                isArchived: performed.exercise?.isArchived ?? false,
                sets: performed.orderedSetLogs.map { log in
                    PerformedItem.LoggedSet(isCompleted: log.isCompleted, setType: log.setType, weightKg: log.weightKg, reps: log.reps)
                },
                restSeconds: performed.restSeconds
            )
        }
        let changes = changes(plan: plan, performed: performed)
        guard !changes.isEmpty else { return nil }
        return PlanUpdate(workoutID: workout.id, workoutName: workout.name, changes: changes)
    }

    // MARK: - The changes

    static func changes(plan: [PlannedItem], performed: [PerformedItem]) -> [Change] {
        var kinds: [(Kind, String, String)] = []
        let planExercises = Set(plan.compactMap(\.exerciseID))
        var swappedIn = Set<UUID>()

        for item in plan {
            guard let entry = performed.last(where: { $0.plannedItemID == item.id && !$0.doneSets.isEmpty }) else { continue }
            if entry.exerciseID != item.exerciseID {
                guard let exerciseID = entry.exerciseID, !entry.isArchived, !planExercises.contains(exerciseID),
                      swappedIn.insert(exerciseID).inserted
                else { continue }
                kinds.append((
                    .swap(itemID: item.id, exerciseID: exerciseID, sets: entry.doneSets),
                    String(localized: "Trocar \(item.name)"),
                    String(localized: "por \(entry.name), com as cargas de hoje")
                ))
                continue
            }

            var loads: [Load] = []
            for (index, set) in entry.sets.enumerated() where set.isCompleted && index < item.sets.count {
                let planned = item.sets[index].weightKg
                if !sameLoad(set.weightKg, planned) {
                    loads.append(Load(index: index, from: planned, to: set.weightKg))
                }
            }
            if !loads.isEmpty {
                kinds.append((
                    .loads(itemID: item.id, loads: loads),
                    String(localized: "\(item.name): carga nova"),
                    loadsDetail(loads)
                ))
            }

            let extra = entry.sets.dropFirst(item.sets.count).compactMap { set -> DoneSet? in
                guard set.isCompleted, let reps = set.reps else { return nil }
                return DoneSet(setType: set.setType, weightKg: set.weightKg, reps: reps)
            }
            if !extra.isEmpty {
                kinds.append((
                    .extraSets(itemID: item.id, sets: extra),
                    extra.count == 1
                        ? String(localized: "\(item.name): +1 série")
                        : String(localized: "\(item.name): +\(extra.count) séries"),
                    extra.map { setText($0, unit: true) }.joined(separator: " · ")
                ))
            }
        }

        // An exercise that came from one the workout no longer has counts for nothing.
        var added = Set<UUID>()
        for entry in performed where entry.plannedItemID == nil {
            let sets = entry.doneSets
            guard !sets.isEmpty, let exerciseID = entry.exerciseID, !entry.isArchived,
                  !planExercises.contains(exerciseID), !swappedIn.contains(exerciseID), added.insert(exerciseID).inserted
            else { continue }
            let count = sets.count == 1 ? String(localized: "1 série") : String(localized: "\(sets.count) séries")
            kinds.append((
                .newExercise(exerciseID: exerciseID, restSeconds: entry.restSeconds, sets: sets),
                String(localized: "Novo no treino: \(entry.name)"),
                "\(count) · " + sets.map { setText($0, unit: false) }.joined(separator: ", ")
            ))
        }

        return kinds.enumerated().map { index, change in
            Change(id: index, kind: change.0, title: change.1, detail: change.2)
        }
    }

    // MARK: - Texts

    /// "Push atualizado · 2 mudanças", once the checked rows were written.
    static func updatedText(workoutName: String, count: Int) -> String {
        count == 1
            ? String(localized: "\(workoutName) atualizado · 1 mudança")
            : String(localized: "\(workoutName) atualizado · \(count) mudanças")
    }

    /// "Atualizar o treino (2)" with more than one row, "Atualizar o treino" with one, "Nada marcado" with none.
    static func applyTitle(checked: Int, total: Int) -> String {
        guard checked > 0 else { return String(localized: "Nada marcado") }
        return total > 1 ? String(localized: "Atualizar o treino (\(checked))") : String(localized: "Atualizar o treino")
    }

    /// "Série 1 · 40 → 42,5 kg"; "Séries 1, 2 e 3 · 40 → 42,5 kg" when they all go from and to the same
    /// load; "Séries 1 e 2 · 42,5, 45 kg" otherwise.
    static func loadsDetail(_ loads: [Load]) -> String {
        let numbers = loads.map { "\($0.index + 1)" }
        let sets = numbers.count == 1
            ? String(localized: "Série \(numbers[0])")
            : String(localized: "Séries \(numbers.dropLast().joined(separator: ", ")) e \(numbers[numbers.count - 1])")
        let first = loads[0]
        let same = loads.allSatisfy { sameLoad($0.from, first.from) && sameLoad($0.to, first.to) }
        let values = same
            ? "\(kgText(first.from)) → \(kgText(first.to)) kg"
            : loads.map { kgText($0.to) }.joined(separator: ", ") + " kg"
        return "\(sets) · \(values)"
    }

    /// A set done: "45 kg × 6" (with `unit`) or "10 × 10"; without a load, "12 reps", as in the history.
    static func setText(_ set: DoneSet, unit: Bool) -> String {
        guard let weightKg = set.weightKg, !sameLoad(weightKg, 0) else { return String(localized: "\(set.reps) reps") }
        return unit ? "\(kgText(weightKg)) kg × \(set.reps)" : "\(kgText(weightKg)) × \(set.reps)"
    }

    /// "42,5"; no load is 0, as the prototype reads an empty field.
    static func kgText(_ weightKg: Double?) -> String {
        PlannedSetFormatting.weightFieldText(weightKg ?? 0)
    }

    /// The same load to the hundredth of a kilogram, the precision of the fields; no load is 0.
    static func sameLoad(_ first: Double?, _ second: Double?) -> Bool {
        ((first ?? 0) * 100).rounded() == ((second ?? 0) * 100).rounded()
    }
}
