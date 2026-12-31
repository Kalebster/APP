import Foundation

/// The exercises done one after the other without a rest between them: a "bi-set" (2) or a "tri-set" (3).
/// Pure logic: the group of each exercise in, in the workout's order, and out.
///
/// A group is always of neighbors: exercises next to each other with the same id (`WorkoutExercise.groupID`,
/// `SessionExercise.groupID`). An id left on an exercise alone, or apart from the others with it, is no group,
/// so a workout whose order was changed and not finished (the app closed during "Ordenar") still shows only
/// what is together.
enum ExerciseGroups {
    /// The most exercises in a group.
    static let maximumSize = 3

    /// An exercise of a workout or of a session, as the groups read it.
    struct Entry: Equatable, Sendable {
        var groupID: UUID?
        /// The place it takes in the workout. In a session, an exercise replaced with sets done and the one that
        /// came in are two exercises in the same place (the same `SessionExercise.plannedExerciseID`), and count
        /// as one.
        let placeID: UUID
    }

    /// Where an exercise is in its group: "Bi-set, 1 de 2".
    struct Position: Equatable, Sendable {
        /// From 1.
        let number: Int
        /// The exercises in the group: 2 or 3.
        let count: Int
        /// Whether it is the first exercise of the group, which has the title above it, or the last. The two
        /// exercises of one place have the same number; only the first of them starts the group.
        let isFirst: Bool
        let isLast: Bool

        /// "BI-SET" or "TRI-SET", above the first exercise.
        var title: String { count == 2 ? String(localized: "BI-SET") : String(localized: "TRI-SET") }

        /// "2 exercícios seguidos, sem descanso entre eles", next to the title.
        var explanation: String { String(localized: "\(count) exercícios seguidos, sem descanso entre eles") }

        /// The notice once the exercises `names` were put together: "BI-SET: Supino Reto + Supino Inclinado",
        /// each name without what comes in parentheses, the equipment.
        func joinedNotice(names: [String]) -> String {
            let short = names.map { $0.components(separatedBy: " (")[0] }.joined(separator: " + ")
            return "\(title): \(short)"
        }

        /// What VoiceOver reads: "Bi-set, 1 de 2".
        var spokenText: String {
            count == 2 ? String(localized: "Bi-set, \(number) de 2") : String(localized: "Tri-set, \(number) de \(count)")
        }
    }

    /// The positions of the group of the exercise at `index`, or only `index` when it is in none.
    static func members(of index: Int, in entries: [Entry]) -> ClosedRange<Int> {
        guard entries.indices.contains(index), let id = entries[index].groupID else { return index...index }
        var first = index
        var last = index
        while first > 0, entries[first - 1].groupID == id { first -= 1 }
        while last < entries.count - 1, entries[last + 1].groupID == id { last += 1 }
        return size(first...last, in: entries) > 1 ? first...last : index...index
    }

    /// The place of each exercise in its group; `nil` for one in none.
    static func positions(in entries: [Entry]) -> [Position?] {
        entries.indices.map { index in
            let range = members(of: index, in: entries)
            let count = size(range, in: entries)
            guard count > 1 else { return nil }
            return Position(
                number: size(range.lowerBound...index, in: entries),
                count: count,
                isFirst: index == range.lowerBound,
                isLast: index == range.upperBound
            )
        }
    }

    /// The group of each exercise once only neighbors are together: an exercise alone has none, and a group
    /// apart in two (each with 2 or more) becomes two.
    static func normalized(_ entries: [Entry]) -> [UUID?] {
        var result = entries.map(\.groupID)
        var seen = Set<UUID>()
        var index = 0
        while index < entries.count {
            guard let id = entries[index].groupID else {
                index += 1
                continue
            }
            var last = index
            while last < entries.count - 1, entries[last + 1].groupID == id { last += 1 }
            let run = index...last
            if size(run, in: entries) < 2 {
                run.forEach { result[$0] = nil }
            } else if !seen.insert(id).inserted {
                let other = UUID()
                run.forEach { result[$0] = other }
            }
            index = last + 1
        }
        return result
    }

    // MARK: - "Juntar com o próximo" and "Separar do grupo"

    /// "Juntar com o próximo" for an exercise.
    enum JoinOption: Equatable, Sendable {
        /// Not in the menu: the last exercise, or one already together with the next.
        case none
        /// Disabled, "Até 3 exercícios juntos".
        case full
        case available
    }

    static func joinOption(at index: Int, in entries: [Entry]) -> JoinOption {
        guard entries.indices.contains(index), index < entries.count - 1 else { return .none }
        let own = members(of: index, in: entries)
        guard !own.contains(index + 1) else { return .none }
        let joined = own.lowerBound...members(of: index + 1, in: entries).upperBound
        return size(joined, in: entries) > maximumSize ? .full : .available
    }

    /// Whether the menu has "Separar do grupo".
    static func canSplit(at index: Int, in entries: [Entry]) -> Bool {
        members(of: index, in: entries).count > 1
    }

    /// The groups once the exercise at `index` and its group are together with the next one and its group;
    /// `nil` when they cannot be (`joinOption`).
    static func joined(at index: Int, in entries: [Entry]) -> [UUID?]? {
        guard joinOption(at: index, in: entries) == .available else { return nil }
        let own = members(of: index, in: entries)
        let next = members(of: index + 1, in: entries)
        let id = own.count > 1 ? entries[index].groupID : next.count > 1 ? entries[index + 1].groupID : nil
        var result = entries
        let joinedID = id ?? UUID()
        for position in own.lowerBound...next.upperBound {
            result[position].groupID = joinedID
        }
        return normalized(result)
    }

    /// The groups once the exercise at `index` leaves its group; `nil` when it is in none. The others stay
    /// together while they are neighbors: without the one in the middle of a tri-set, none is.
    static func split(at index: Int, in entries: [Entry]) -> [UUID?]? {
        guard canSplit(at: index, in: entries) else { return nil }
        var result = entries
        result[index].groupID = nil
        return normalized(result)
    }

    // MARK: - After a change of order

    /// What happened to the groups when the order changed, to tell the person.
    enum Change: Equatable, Sendable {
        case none
        /// A tri-set became a bi-set: one of its exercises is no longer next to the others.
        case becamePair
        /// No two exercises of the group are together.
        case undone

        /// The notice; `nil` when nothing changed.
        var message: String? {
            switch self {
            case .none: nil
            case .becamePair: String(localized: "O grupo virou bi-set: um exercício não está mais seguido")
            case .undone: String(localized: "O grupo foi desfeito: os exercícios não estão mais seguidos")
            }
        }
    }

    /// What `normalized` does to `entries`, in their new order. With more than one group changed, a group
    /// undone is told before one that became a bi-set.
    static func change(in entries: [Entry]) -> Change {
        let after = normalized(entries)
        var before: [UUID: Set<UUID>] = [:]
        var kept: [UUID: Set<UUID>] = [:]
        for (index, entry) in entries.enumerated() {
            guard let id = entry.groupID else { continue }
            before[id, default: []].insert(entry.placeID)
            if after[index] != nil {
                kept[id, default: []].insert(entry.placeID)
            }
        }
        var change = Change.none
        for (id, places) in before where places.count > 1 {
            let left = kept[id]?.count ?? 0
            if left == 0 { return .undone }
            if left < places.count { change = .becamePair }
        }
        return change
    }

    // MARK: - Private

    /// How many places `range` holds.
    private static func size(_ range: ClosedRange<Int>, in entries: [Entry]) -> Int {
        Set(entries[range].map(\.placeID)).count
    }
}
