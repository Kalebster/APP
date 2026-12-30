import Foundation

/// The session in progress as the rest and the current set read it: its exercises and their sets, in order,
/// with what is done. Values only, so the rules below are tested without a screen or a store.
struct SessionOutline: Equatable, Sendable {
    struct SetEntry: Equatable, Sendable {
        let id: UUID
        let isDone: Bool
        let type: SetType
        /// The set's own rest, in seconds; `nil` is its exercise's.
        let restSeconds: Int?
    }

    struct ExerciseEntry: Equatable, Sendable {
        let group: ExerciseGroups.Entry
        /// The rest of the exercise, in seconds; 0 is "Sem timer".
        let restSeconds: Int
        let sets: [SetEntry]
    }

    /// A set, by the positions of its exercise in the session and of the set in the exercise, from 0.
    struct Position: Equatable, Sendable {
        let exercise: Int
        let set: Int
    }

    let exercises: [ExerciseEntry]

    /// The set to do next, which the app highlights, scrolls to and names in the notice of the end of the
    /// rest: the next of the first exercise with one, or of its group. A round of a "bi-set" or "tri-set" that
    /// started goes on first, even with an exercise before the group not done. `nil` when every set is done.
    var current: Position? {
        let first = exercises.indices.first { exercises[$0].group.groupID != nil && isRoundOpen(at: $0) }
            ?? exercises.firstIndex { exercise in exercise.sets.contains { !$0.isDone } }
        return first.flatMap(next(inTheGroupOf:))
    }

    /// The next set of the exercise at `index`, or of its group, which goes round: that of the exercise with
    /// fewer sets done, the first of them when they have the same. `nil` when all of them are done.
    func next(inTheGroupOf index: Int) -> Position? {
        let members = ExerciseGroups.members(of: index, in: groups)
        let unfinished = members.filter { exercises[$0].sets.contains { !$0.isDone } }
        // `min` answers the first of those with the same.
        guard let exercise = unfinished.min(by: { doneSets(ofThePlaceOf: $0, in: members) < doneSets(ofThePlaceOf: $1, in: members) }) else {
            return nil
        }
        return exercises[exercise].sets.firstIndex { !$0.isDone }.map { Position(exercise: exercise, set: $0) }
    }

    /// Whether the round of the exercise at `index` goes on: another exercise of its group has a set to do and
    /// fewer sets done.
    func isRoundOpen(at index: Int) -> Bool {
        let members = ExerciseGroups.members(of: index, in: groups)
        let place = exercises[index].group.placeID
        let done = doneSets(ofThePlaceOf: index, in: members)
        return members.contains { other in
            exercises[other].group.placeID != place
                && exercises[other].sets.contains { !$0.isDone }
                && doneSets(ofThePlaceOf: other, in: members) < done
        }
    }

    var groups: [ExerciseGroups.Entry] {
        exercises.map(\.group)
    }

    /// The sets done in the place of the exercise at `index`: its own, and those of the exercise it replaced
    /// (or that replaced it) during the session.
    private func doneSets(ofThePlaceOf index: Int, in members: ClosedRange<Int>) -> Int {
        let place = exercises[index].group.placeID
        return members.reduce(0) { total, member in
            guard exercises[member].group.placeID == place else { return total }
            return total + exercises[member].sets.count(where: \.isDone)
        }
    }
}

/// The rest after a set is checked. The only place that decides it: the rest bar, the notice with the app
/// closed and the tests read it from here.
enum RestRule {
    /// The rest before a rest-pause, whatever the rest of its exercise.
    static let restPauseSeconds = 15

    /// The rest after the set `setID`, just checked, in seconds; 0 is no rest. In this order:
    /// 1. every set of the session done: none;
    /// 2. in the middle of a round of a "bi-set" or "tri-set": none;
    /// 3. before a drop set: none;
    /// 4. before a rest-pause: 15 s;
    /// 5. the set's own rest;
    /// 6. the rest of its exercise.
    ///
    /// "Before" looks at the next set: at the end of a round, the group's, of any of its exercises; elsewhere,
    /// the one right below, of the same exercise. The first set of another exercise, outside the group, never
    /// changes the rest.
    static func seconds(after setID: UUID, in outline: SessionOutline) -> Int {
        guard outline.current != nil else { return 0 }
        for (index, exercise) in outline.exercises.enumerated() {
            guard let set = exercise.sets.firstIndex(where: { $0.id == setID }) else { continue }
            guard !outline.isRoundOpen(at: index) else { return 0 }
            switch nextSet(after: SessionOutline.Position(exercise: index, set: set), in: outline)?.type {
            case .dropSet: return 0
            case .restPause: return restPauseSeconds
            case .warmup, .feeder, .working, .failure, nil: return exercise.sets[set].restSeconds ?? exercise.restSeconds
            }
        }
        return 0
    }

    /// The set after the one at `position`, not done, whose type says the rest; `nil` when none does.
    private static func nextSet(after position: SessionOutline.Position, in outline: SessionOutline) -> SessionOutline.SetEntry? {
        let members = ExerciseGroups.members(of: position.exercise, in: outline.groups)
        if members.count > 1 {
            return outline.next(inTheGroupOf: position.exercise).map { outline.exercises[$0.exercise].sets[$0.set] }
        }
        let sets = outline.exercises[position.exercise].sets
        guard sets.indices.contains(position.set + 1), !sets[position.set + 1].isDone else { return nil }
        return sets[position.set + 1]
    }
}

// MARK: - Reading the models

extension SessionOutline {
    /// The exercises of a session with their sets, both in order. An exercise replaced with sets done and the
    /// one that came in have the same place.
    init(exercises: [SessionExercise], sets: [[SetLog]]) {
        self.exercises = zip(exercises, sets).map { performed, logs in
            ExerciseEntry(
                group: performed.groupEntry,
                restSeconds: performed.restSeconds,
                sets: logs.map { SetEntry(id: $0.id, isDone: $0.isCompleted, type: $0.setType, restSeconds: $0.restSeconds) }
            )
        }
    }

    init(_ session: Session) {
        let exercises = session.orderedExercises
        self.init(exercises: exercises, sets: exercises.map(\.orderedSetLogs))
    }
}
