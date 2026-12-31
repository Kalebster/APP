import Foundation
import Testing
@testable import IronFlow

/// "Bi-set" and "tri-set": who is together, joining, leaving and what a new order does.
struct ExerciseGroupsTests {
    private static let first = UUID()
    private static let second = UUID()

    /// Exercises by letter: "a" is in the first group, "b" in the second, "-" in none.
    private func entries(_ groups: String) -> [ExerciseGroups.Entry] {
        groups.map { letter in
            ExerciseGroups.Entry(groupID: letter == "a" ? Self.first : letter == "b" ? Self.second : nil, placeID: UUID())
        }
    }

    /// The groups as letters, in the order they appear: "aa-bb".
    private func letters(_ groups: [UUID?]?) -> String? {
        guard let groups else { return nil }
        var names: [UUID: Character] = [:]
        return String(groups.map { id in
            guard let id else { return "-" }
            if names[id] == nil {
                names[id] = Character(UnicodeScalar(UInt8(97 + names.count)))
            }
            return names[id] ?? "?"
        })
    }

    @Test("A group is of neighbors: an exercise alone, or apart from the others, is in none")
    func membersAreNeighbors() {
        #expect(ExerciseGroups.members(of: 1, in: entries("-aa-")) == 1...2)
        #expect(ExerciseGroups.members(of: 2, in: entries("-aaa")) == 1...3)
        #expect(ExerciseGroups.members(of: 0, in: entries("a-a")) == 0...0)
        #expect(ExerciseGroups.members(of: 0, in: entries("aabb")) == 0...1)
        #expect(ExerciseGroups.members(of: 9, in: entries("aa")) == 9...9)
    }

    @Test("Each exercise says its group and its place in it")
    func positions() {
        let positions = ExerciseGroups.positions(in: entries("-aabbb"))
        #expect(positions[0] == nil)
        #expect(positions[1] == ExerciseGroups.Position(number: 1, count: 2, isFirst: true, isLast: false))
        #expect(positions[2] == ExerciseGroups.Position(number: 2, count: 2, isFirst: false, isLast: true))
        #expect(positions[4] == ExerciseGroups.Position(number: 2, count: 3, isFirst: false, isLast: false))
        #expect(positions[1]?.title == "BI-SET")
        #expect(positions[1]?.explanation == "2 exercícios seguidos, sem descanso entre eles")
        #expect(positions[1]?.spokenText == "Bi-set, 1 de 2")
        #expect(positions[4]?.title == "TRI-SET")
        #expect(positions[4]?.explanation == "3 exercícios seguidos, sem descanso entre eles")
        #expect(positions[4]?.spokenText == "Tri-set, 2 de 3")
        #expect(ExerciseGroups.positions(in: entries("a-a")) == [nil, nil, nil])
    }

    @Test("An exercise replaced with sets done and the new one count as one of the group")
    func replacedPair() {
        let place = UUID()
        let replaced = ExerciseGroups.Entry(groupID: Self.first, placeID: place)
        let other = ExerciseGroups.Entry(groupID: Self.first, placeID: UUID())
        let positions = ExerciseGroups.positions(in: [replaced, replaced, other])
        #expect(positions.map { $0?.number } == [1, 1, 2])
        #expect(positions.map { $0?.count } == [2, 2, 2])
        #expect(positions.map { $0?.isFirst } == [true, false, false])
        #expect(positions.map { $0?.isLast } == [false, false, true])
        // Without the other one, they are no group.
        #expect(ExerciseGroups.positions(in: [replaced, replaced]) == [nil, nil])
        #expect(ExerciseGroups.normalized([replaced, replaced]) == [nil, nil])
    }

    @Test("Only neighbors stay together; a group apart in two pairs becomes two")
    func normalized() {
        #expect(letters(ExerciseGroups.normalized(entries("aa-bbb"))) == "aa-bbb")
        #expect(letters(ExerciseGroups.normalized(entries("a-a"))) == "---")
        #expect(letters(ExerciseGroups.normalized(entries("aa-a"))) == "aa--")
        #expect(letters(ExerciseGroups.normalized(entries("aa-aa"))) == "aa-bb")
        #expect(letters(ExerciseGroups.normalized(entries("abab"))) == "----")
        #expect(ExerciseGroups.normalized(entries("aa-")) == [Self.first, Self.first, nil])
        #expect(ExerciseGroups.normalized([]) == [])
    }

    // MARK: - Joining

    @Test("\"Juntar com o próximo\": not on the last one nor inside the group, disabled over 3")
    func joinOption() {
        func option(_ index: Int, _ groups: String) -> ExerciseGroups.JoinOption {
            ExerciseGroups.joinOption(at: index, in: entries(groups))
        }
        #expect(option(0, "--") == .available)
        #expect(option(1, "--") == .none)
        #expect(option(0, "-") == .none)
        #expect(option(0, "aa-") == .none)
        #expect(option(1, "aa-") == .available)
        #expect(option(0, "-aa") == .available)
        #expect(option(2, "aaa-") == .full)
        #expect(option(0, "-aaa") == .full)
        #expect(option(1, "aabb") == .full)
        // Stale ids that are not together do not count.
        #expect(option(0, "a-a") == .available)
        #expect(option(5, "aa") == .none)
    }

    @Test("Joining puts the two groups together")
    func joined() {
        #expect(letters(ExerciseGroups.joined(at: 0, in: entries("---"))) == "aa-")
        #expect(letters(ExerciseGroups.joined(at: 1, in: entries("aa-"))) == "aaa")
        #expect(ExerciseGroups.joined(at: 1, in: entries("aa-")) == [Self.first, Self.first, Self.first])
        #expect(letters(ExerciseGroups.joined(at: 0, in: entries("-aa"))) == "aaa")
        #expect(letters(ExerciseGroups.joined(at: 1, in: entries("--bb"))) == "-aaa")
        #expect(ExerciseGroups.joined(at: 2, in: entries("aaa-")) == nil)
        #expect(ExerciseGroups.joined(at: 0, in: entries("aa")) == nil)
        // An id left apart does not come back with the join.
        #expect(letters(ExerciseGroups.joined(at: 0, in: entries("a-a"))) == "aa-")
    }

    // MARK: - Leaving

    @Test("Leaving a bi-set ends it; an end of a tri-set leaves a bi-set; the middle ends it")
    func split() {
        #expect(letters(ExerciseGroups.split(at: 0, in: entries("aa-"))) == "---")
        #expect(letters(ExerciseGroups.split(at: 0, in: entries("aaa"))) == "-aa")
        #expect(letters(ExerciseGroups.split(at: 2, in: entries("aaa"))) == "aa-")
        #expect(letters(ExerciseGroups.split(at: 1, in: entries("aaa"))) == "---")
        #expect(ExerciseGroups.split(at: 2, in: entries("aa-")) == nil)
        #expect(ExerciseGroups.canSplit(at: 0, in: entries("aa")))
        #expect(!ExerciseGroups.canSplit(at: 0, in: entries("a-a")))
    }

    // MARK: - A new order

    @Test("A new order says when a group ended or became a bi-set")
    func change() {
        #expect(ExerciseGroups.change(in: entries("-aa")) == .none)
        #expect(ExerciseGroups.change(in: entries("aaa")) == .none)
        #expect(ExerciseGroups.change(in: entries("a-a")) == .undone)
        #expect(ExerciseGroups.change(in: entries("aa-a")) == .becamePair)
        #expect(ExerciseGroups.change(in: entries("a-a-a")) == .undone)
        // A tri-set became a bi-set and a bi-set ended: the one that ended is told.
        #expect(ExerciseGroups.change(in: entries("aab-ab")) == .undone)
        #expect(ExerciseGroups.change(in: entries("aabba")) == .becamePair)
        // An id left on one exercise was no group before.
        #expect(ExerciseGroups.change(in: entries("a--")) == .none)
        #expect(ExerciseGroups.Change.none.message == nil)
        #expect(ExerciseGroups.Change.undone.message == "O grupo foi desfeito: os exercícios não estão mais seguidos")
        #expect(ExerciseGroups.Change.becamePair.message == "O grupo virou bi-set: um exercício não está mais seguido")
    }
}
