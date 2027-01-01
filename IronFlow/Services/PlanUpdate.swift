import Foundation

/// "Atualizar o treino Push?": what a session started from a planned workout did differently from it, one
/// change per row, for the plan to follow from now on. Pure logic: values in, changes out; the workout is
/// changed only by `WorkoutService.applyPlanUpdate(_:to:)`, and the history never.
///
/// Only the sets done count, each by the planned set it came from (`SetLog.plannedSetID`), and the session
/// is compared with the plan as it was when it started, so what was changed in the plan meanwhile never comes
/// back as a change. For each exercise of the plan, in its order, the last exercise of the session that came
/// from it (`SessionExercise.plannedExerciseID`) with a set done, unless the plan has another exercise
/// there now than when the session started (`startExerciseID`):
/// - another exercise than that one is a swap ("Substituir exercício"): the planned sets done with it take
///   the loads done, its sets added after the swap the planned sets left, and those still left no load;
/// - otherwise each set done with another load than its planned set had at the start, and than it has now,
///   is a new load, and the sets done that came from no planned set (copied, or added with "+ série") are
///   extra sets.
/// Then each exercise added during the session with a set done is a new exercise, with the sets done. Sets
/// skipped or removed, planned sets the plan no longer has and exercises taken out never change the plan. A
/// swap to an exercise the workout already has, or to an archived one, and a new exercise the workout
/// already has or archived, are not offered: the workout holds an exercise at most once and never an
/// archived one.
struct PlanUpdate: Identifiable, Equatable {
    /// A set done, as the plan takes it.
    struct DoneSet: Equatable, Sendable {
        let setType: SetType
        let weightKg: Double?
        let reps: Int
    }

    /// A planned set's load in the plan now and the one done for it.
    struct Load: Equatable, Sendable {
        /// The planned set (`PlannedSet.id`).
        let plannedSetID: UUID
        /// Its position in the plan, from 0: "Série 1".
        let index: Int
        let from: Double?
        let to: Double?
    }

    /// The load done for a planned set, in a swap.
    struct SetLoad: Equatable, Sendable {
        /// The planned set (`PlannedSet.id`).
        let plannedSetID: UUID
        let weightKg: Double?
    }

    enum Kind: Equatable, Sendable {
        /// The planned sets take the loads done.
        case loads(itemID: UUID, loads: [Load])
        /// Sets at the end, with the type and load done and the repetitions of the last planned set.
        case extraSets(itemID: UUID, sets: [DoneSet])
        /// The exercise takes the item's place, and the planned sets done with it the loads done.
        case swap(itemID: UUID, exerciseID: UUID, loads: [SetLoad])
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
        /// A planned set and its load now.
        struct PlannedLoad: Equatable, Sendable {
            let id: UUID
            let weightKg: Double?
        }

        let id: UUID
        let exerciseID: UUID?
        let name: String
        /// Its planned sets, in order.
        let sets: [PlannedLoad]
    }

    /// An exercise of the session, as the comparison reads it.
    struct PerformedItem: Equatable, Sendable {
        struct LoggedSet: Equatable, Sendable {
            let isCompleted: Bool
            let setType: SetType
            let weightKg: Double?
            let reps: Int?
            /// The planned set it came from; `nil` for a set more than the plan.
            var plannedSetID: UUID?
            /// The load its planned set had when the session started (the set's target).
            var plannedWeightKg: Double?
        }

        let plannedItemID: UUID?
        /// The library exercise the plan had in its place when the session started.
        var startExerciseID: UUID?
        let exerciseID: UUID?
        let name: String
        /// Whether its library exercise is archived: it cannot enter the plan.
        let isArchived: Bool
        let sets: [LoggedSet]
        /// The rest between its sets in the session.
        var restSeconds: Int = RestDuration.defaultSeconds

        var doneSets: [DoneSet] {
            sets.compactMap(Self.doneSet)
        }

        /// The sets done that came from no planned set.
        var extraSets: [DoneSet] {
            sets.filter { $0.plannedSetID == nil }.compactMap(Self.doneSet)
        }

        private static func doneSet(_ set: LoggedSet) -> DoneSet? {
            guard set.isCompleted, let reps = set.reps else { return nil }
            return DoneSet(setType: set.setType, weightKg: set.weightKg, reps: reps)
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
                sets: item.orderedPlannedSets.map { PlannedItem.PlannedLoad(id: $0.id, weightKg: $0.weightKg) }
            )
        }
        let performed = session.orderedExercises.map { performed in
            PerformedItem(
                plannedItemID: performed.plannedExerciseID,
                startExerciseID: performed.startExerciseID,
                exerciseID: performed.exercise?.id,
                name: performed.exercise?.name ?? performed.exerciseNameSnapshot,
                isArchived: performed.exercise?.isArchived ?? false,
                sets: performed.orderedSetLogs.map { log in
                    PerformedItem.LoggedSet(
                        isCompleted: log.isCompleted,
                        setType: log.setType,
                        weightKg: log.weightKg,
                        reps: log.reps,
                        plannedSetID: log.plannedSetID,
                        plannedWeightKg: log.targetWeightKg
                    )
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
            // Where each planned set is now; a planned set the plan no longer has counts for nothing.
            var positions: [UUID: Int] = [:]
            for (index, plannedSet) in item.sets.enumerated() where positions[plannedSet.id] == nil {
                positions[plannedSet.id] = index
            }
            let startExerciseID = entry.startExerciseID ?? item.exerciseID
            // The plan has another exercise there since the session started: what was done was for another one.
            guard item.exerciseID == startExerciseID else { continue }

            if entry.exerciseID != startExerciseID {
                // Swapped in the session, to an exercise the plan does not have already.
                guard let exerciseID = entry.exerciseID, !entry.isArchived,
                      !planExercises.contains(exerciseID), swappedIn.insert(exerciseID).inserted
                else { continue }
                let loads = swapLoads(entry.sets, plan: item.sets)
                kinds.append((
                    .swap(itemID: item.id, exerciseID: exerciseID, loads: loads),
                    String(localized: "Trocar \(item.name)"),
                    String(localized: "por \(entry.name), com as cargas de hoje")
                ))
                continue
            }

            var loads: [Load] = []
            var seen = Set<UUID>()
            for set in entry.sets where set.isCompleted {
                guard let id = set.plannedSetID, let index = positions[id], seen.insert(id).inserted else { continue }
                // Done as planned at the start, or as the plan has it now: nothing to change. The row shows the
                // load the plan has now, the one the change replaces.
                let now = item.sets[index].weightKg
                guard !sameLoad(set.weightKg, set.plannedWeightKg), !sameLoad(set.weightKg, now) else { continue }
                loads.append(Load(plannedSetID: id, index: index, from: now, to: set.weightKg))
            }
            loads.sort { $0.index < $1.index }
            if !loads.isEmpty {
                kinds.append((
                    .loads(itemID: item.id, loads: loads),
                    String(localized: "\(item.name): carga nova"),
                    loadsDetail(loads)
                ))
            }

            let extra = entry.extraSets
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

    /// The loads of a swap: each planned set done with the exercise that came in takes its load; the sets
    /// done with it that came from no planned set (added after the swap) take the planned sets left, in
    /// order. The planned sets still left stay without a load: theirs was for the exercise that left.
    static func swapLoads(_ sets: [PerformedItem.LoggedSet], plan: [PlannedItem.PlannedLoad]) -> [SetLoad] {
        let planned = Set(plan.map(\.id))
        var loads: [UUID: SetLoad] = [:]
        for set in sets where set.isCompleted {
            guard let id = set.plannedSetID, planned.contains(id), loads[id] == nil else { continue }
            loads[id] = SetLoad(plannedSetID: id, weightKg: set.weightKg)
        }
        var left = plan.map(\.id).filter { loads[$0] == nil }.makeIterator()
        for set in sets where set.isCompleted && set.plannedSetID == nil {
            guard let id = left.next() else { break }
            loads[id] = SetLoad(plannedSetID: id, weightKg: set.weightKg)
        }
        return plan.map { loads[$0.id] ?? SetLoad(plannedSetID: $0.id, weightKg: nil) }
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
    /// load; "Séries 1 e 2 · 42,5, 45 kg" otherwise. No load is "—": "Série 2 · — → 20 kg".
    static func loadsDetail(_ loads: [Load]) -> String {
        let numbers = loads.map { "\($0.index + 1)" }
        let sets = numbers.count == 1
            ? String(localized: "Série \(numbers[0])")
            : String(localized: "Séries \(numbers.dropLast().joined(separator: ", ")) e \(numbers[numbers.count - 1])")
        let first = loads[0]
        let same = loads.allSatisfy { sameLoad($0.from, first.from) && sameLoad($0.to, first.to) }
        let values = same
            ? "\(loadText(first.from)) → \(loadText(first.to)) kg"
            : loads.map { loadText($0.to) }.joined(separator: ", ") + " kg"
        return "\(sets) · \(values)"
    }

    /// A set done: "45 kg × 6" (with `unit`) or "10 × 10"; without a load, "12 reps", as in the history.
    static func setText(_ set: DoneSet, unit: Bool) -> String {
        guard let weightKg = set.weightKg, !sameLoad(weightKg, 0) else { return String(localized: "\(set.reps) reps") }
        return unit ? "\(loadText(weightKg)) kg × \(set.reps)" : "\(loadText(weightKg)) × \(set.reps)"
    }

    /// "42,5"; no load (empty or 0) is "—", as in the "ÚLTIMA" column.
    static func loadText(_ weightKg: Double?) -> String {
        guard let weightKg, !sameLoad(weightKg, 0) else { return "—" }
        return PlannedSetFormatting.weightFieldText(weightKg)
    }

    /// The same load to the hundredth of a kilogram, the precision of the fields; no load is 0.
    static func sameLoad(_ first: Double?, _ second: Double?) -> Bool {
        ((first ?? 0) * 100).rounded() == ((second ?? 0) * 100).rounded()
    }
}
