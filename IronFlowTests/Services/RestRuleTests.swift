import Foundation
import Testing
@testable import IronFlow

/// The rest after a set, one test for each rule in the order they apply, and the set the app goes to next.
struct RestRuleTests {
    /// An exercise of the outline: its rest, its group, its place and its sets, each a type, whether it is done
    /// and its own rest.
    private struct Item {
        var rest = 90
        var group: UUID?
        var place = UUID()
        var sets: [(type: SetType, done: Bool, rest: Int?)]

        init(rest: Int = 90, group: UUID? = nil, place: UUID = UUID(), _ sets: [(SetType, Bool, Int?)]) {
            self.rest = rest
            self.group = group
            self.place = place
            self.sets = sets.map { (type: $0.0, done: $0.1, rest: $0.2) }
        }

        /// `count` working sets, the first `done` of them done.
        init(rest: Int = 90, group: UUID? = nil, place: UUID = UUID(), done: Int, of count: Int) {
            self.init(rest: rest, group: group, place: place, (0..<count).map { (.working, $0 < done, nil) })
        }
    }

    private func outline(_ items: Item...) -> SessionOutline {
        SessionOutline(exercises: items.map { item in
            SessionOutline.ExerciseEntry(
                group: ExerciseGroups.Entry(groupID: item.group, placeID: item.place),
                restSeconds: item.rest,
                sets: item.sets.map { SessionOutline.SetEntry(id: UUID(), isDone: $0.done, type: $0.type, restSeconds: $0.rest) }
            )
        })
    }

    /// The rest after the set `set` of the exercise `exercise`.
    private func rest(after exercise: Int, _ set: Int, in outline: SessionOutline) -> Int {
        RestRule.seconds(after: outline.exercises[exercise].sets[set].id, in: outline)
    }

    // MARK: - The rules, in order

    @Test("After the last set of the session there is no rest, whatever its own rest")
    func lastSetOfTheSession() {
        #expect(rest(after: 0, 1, in: outline(Item([(.working, true, nil), (.working, true, 180)]))) == 0)
        let group = UUID()
        #expect(rest(after: 1, 0, in: outline(Item(group: group, done: 1, of: 1), Item(group: group, done: 1, of: 1))) == 0)
    }

    @Test("In the middle of a round there is no rest, even when the set has its own or the next is a rest-pause")
    func middleOfARound() {
        let group = UUID()
        #expect(rest(after: 0, 0, in: outline(Item(group: group, done: 1, of: 3), Item(group: group, done: 0, of: 3))) == 0)
        #expect(rest(after: 0, 0, in: outline(
            Item(group: group, [(.working, true, 180), (.restPause, false, nil)]),
            Item(group: group, [(.restPause, false, nil), (.working, false, nil)])
        )) == 0)
        // The second of a tri-set.
        #expect(rest(after: 1, 0, in: outline(
            Item(group: group, done: 1, of: 2), Item(group: group, done: 1, of: 2), Item(group: group, done: 0, of: 2)
        )) == 0)
    }

    @Test("Before a drop set there is no rest, even when the set has its own")
    func beforeADropSet() {
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, nil), (.dropSet, false, nil)]))) == 0)
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, 180), (.dropSet, false, nil)]))) == 0)
    }

    @Test("Before a rest-pause the rest is 15 s, whatever the set's own and the exercise's, \"Sem timer\" included")
    func beforeARestPause() {
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, nil), (.restPause, false, nil)]))) == 15)
        #expect(rest(after: 0, 0, in: outline(Item(rest: 0, [(.working, true, 180), (.restPause, false, nil)]))) == 15)
    }

    @Test("The set's own rest comes before the exercise's, \"Sem timer\" included")
    func ownRest() {
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, 180), (.working, false, nil)]))) == 180)
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, 0), (.working, false, nil)]))) == 0)
        #expect(rest(after: 0, 0, in: outline(Item(rest: 0, [(.working, true, 45), (.working, false, nil)]))) == 45)
    }

    @Test("Otherwise the rest is the exercise's; \"Sem timer\" is none")
    func exerciseRest() {
        #expect(rest(after: 0, 0, in: outline(Item(rest: 120, done: 1, of: 3))) == 120)
        #expect(rest(after: 0, 0, in: outline(Item(rest: 0, done: 1, of: 3))) == 0)
        // From the last set of an exercise to the next exercise.
        #expect(rest(after: 0, 1, in: outline(Item(rest: 120, done: 2, of: 2), Item(rest: 60, done: 0, of: 2))) == 120)
    }

    // MARK: - What "the next" is

    @Test("Outside a group, the first set of the next exercise never changes the rest")
    func nextExerciseDoesNotChangeTheRest() {
        for type in [SetType.dropSet, .restPause] {
            #expect(rest(after: 0, 0, in: outline(Item(rest: 120, done: 1, of: 1), Item([(type, false, nil)]))) == 120)
        }
        // From a group to what comes after it.
        let group = UUID()
        #expect(rest(after: 1, 0, in: outline(
            Item(group: group, done: 1, of: 1), Item(rest: 60, group: group, done: 1, of: 1), Item([(.dropSet, false, nil)])
        )) == 60)
    }

    @Test("A drop set already done does not count as the next")
    func nextAlreadyDone() {
        #expect(rest(after: 0, 0, in: outline(Item([(.working, true, nil), (.dropSet, true, nil), (.working, false, nil)]))) == 90)
    }

    @Test("At the end of a round the rest is that of the exercise of the last set done, or the set's own")
    func endOfARound() {
        let group = UUID()
        #expect(rest(after: 1, 0, in: outline(Item(rest: 30, group: group, done: 1, of: 3), Item(rest: 150, group: group, done: 1, of: 3))) == 150)
        #expect(rest(after: 1, 0, in: outline(
            Item(rest: 30, group: group, done: 1, of: 3),
            Item(rest: 150, group: group, [(.working, true, 45), (.working, false, nil)])
        )) == 45)
        // Done in the other order, the last one done is the first exercise.
        #expect(rest(after: 0, 0, in: outline(Item(rest: 30, group: group, done: 1, of: 3), Item(rest: 150, group: group, done: 1, of: 3))) == 30)
    }

    @Test("At the end of a round, the next is the set the app goes to, of any exercise of the group")
    func nextAtTheEndOfARound() {
        let group = UUID()
        func afterTheRound(next: SetType, below: SetType) -> Int {
            rest(after: 1, 0, in: outline(
                Item(group: group, [(.working, true, nil), (next, false, nil)]),
                Item(group: group, [(.working, true, nil), (below, false, nil)])
            ))
        }
        #expect(afterTheRound(next: .dropSet, below: .working) == 0)
        #expect(afterTheRound(next: .restPause, below: .working) == 15)
        #expect(afterTheRound(next: .working, below: .dropSet) == 90)
    }

    @Test("With an exercise not done before the group, the next at the end of a round is still the group's")
    func nextWithAnExerciseLeftBehind() {
        let group = UUID()
        func afterTheRound(_ next: SetType) -> Int {
            rest(after: 2, 0, in: outline(
                Item(done: 0, of: 3),
                Item(group: group, [(.working, true, nil), (next, false, nil)]),
                Item(group: group, [(.working, true, nil), (.working, false, nil)])
            ))
        }
        #expect(afterTheRound(.dropSet) == 0)
        #expect(afterTheRound(.restPause) == 15)
        #expect(afterTheRound(.working) == 90)
    }

    @Test("Once an exercise of the group ends, the other goes on with the usual rest")
    func oneEndsBefore() {
        let group = UUID()
        let outline = outline(Item(group: group, done: 2, of: 2), Item(rest: 150, group: group, done: 3, of: 4))
        #expect(rest(after: 1, 2, in: outline) == 150)
        #expect(outline.current == SessionOutline.Position(exercise: 1, set: 3))
    }

    @Test("An unknown set has no rest")
    func unknownSet() {
        #expect(RestRule.seconds(after: UUID(), in: outline(Item(done: 0, of: 2))) == 0)
    }

    // MARK: - The current set

    @Test("Without a group, the current set is the first not done")
    func currentWithoutAGroup() {
        #expect(outline(Item(done: 2, of: 2), Item(done: 1, of: 3)).current == SessionOutline.Position(exercise: 1, set: 1))
        #expect(outline(Item(done: 1, of: 2), Item(done: 0, of: 3)).current == SessionOutline.Position(exercise: 0, set: 1))
        #expect(outline(Item(done: 2, of: 2)).current == nil)
        #expect(outline().current == nil)
    }

    @Test("A tri-set goes round: the first set of each, then the second")
    func currentGoesRound() {
        let group = UUID()
        func current(_ done: Int...) -> Int? {
            outline(Item(group: group, done: done[0], of: 2), Item(group: group, done: done[1], of: 2), Item(group: group, done: done[2], of: 2)).current?.exercise
        }
        #expect(current(0, 0, 0) == 0)
        #expect(current(1, 0, 0) == 1)
        #expect(current(1, 1, 0) == 2)
        #expect(current(1, 1, 1) == 0)
        #expect(current(2, 1, 1) == 1)
        #expect(current(2, 2, 1) == 2)
        #expect(current(2, 2, 2) == nil)
        // Done out of order, it goes to the one behind.
        #expect(current(2, 0, 0) == 1)
        #expect(current(2, 1, 0) == 2)
    }

    @Test("With an exercise not done before the group, a round started goes on to its end; only then does that exercise come")
    func currentBeforeTheGroup() {
        let group = UUID()
        func current(_ first: Int, _ second: Int) -> SessionOutline.Position? {
            outline(Item(done: 0, of: 1), Item(group: group, done: first, of: 2), Item(group: group, done: second, of: 2)).current
        }
        #expect(current(0, 0) == SessionOutline.Position(exercise: 0, set: 0))
        #expect(current(1, 0) == SessionOutline.Position(exercise: 2, set: 0))
        #expect(current(1, 1) == SessionOutline.Position(exercise: 0, set: 0))
        #expect(current(2, 1) == SessionOutline.Position(exercise: 2, set: 1))
        #expect(current(2, 2) == SessionOutline.Position(exercise: 0, set: 0))
        // One of them ended before the other: no round is waiting.
        let ended = outline(Item(done: 0, of: 1), Item(group: group, done: 1, of: 1), Item(group: group, done: 2, of: 4))
        #expect(ended.current == SessionOutline.Position(exercise: 0, set: 0))
    }

    // MARK: - Replaced during the session

    @Test("An exercise replaced with sets done and the one that came in are one place: their sets done add up")
    func replacedInAGroup() {
        let group = UUID()
        let place = UUID()
        // 2 sets done of the first, then replaced: 1 done with the new one, 1 to do. The other has 2 done of 4.
        let middle = outline(
            Item(group: group, place: place, done: 2, of: 2),
            Item(rest: 60, group: group, place: place, done: 1, of: 2),
            Item(rest: 150, group: group, done: 2, of: 4)
        )
        #expect(middle.current == SessionOutline.Position(exercise: 2, set: 2))
        #expect(rest(after: 1, 0, in: middle) == 0)

        let end = outline(
            Item(group: group, place: place, done: 2, of: 2),
            Item(rest: 60, group: group, place: place, done: 1, of: 2),
            Item(rest: 150, group: group, done: 3, of: 4)
        )
        #expect(end.current == SessionOutline.Position(exercise: 1, set: 1))
        #expect(rest(after: 2, 2, in: end) == 150)
    }

    @Test("With the other exercise removed, the replaced one and the new one are no group: the usual rest")
    func replacedAlone() {
        let group = UUID()
        let place = UUID()
        let outline = outline(Item(group: group, place: place, done: 1, of: 1), Item(rest: 60, group: group, place: place, done: 1, of: 3))
        #expect(rest(after: 1, 0, in: outline) == 60)
        #expect(outline.current == SessionOutline.Position(exercise: 1, set: 1))
    }
}
