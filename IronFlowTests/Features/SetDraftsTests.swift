import Foundation
import Observation
import Synchronization
import Testing
@testable import IronFlow

@MainActor
struct SetDraftsTests {
    private let first = UUID()
    private let second = UUID()
    private let typed = SetDraft(weight: "100", reps: "12")

    @Test("The values typed in each set are kept apart, and a set with none gives nil")
    func keptBySet() {
        let drafts = SetDrafts()
        #expect(drafts[first] == nil)
        drafts[first] = typed
        #expect(drafts[first] == typed)
        #expect(drafts[second] == nil)
        #expect(drafts.ids == [first])
    }

    @Test("Taking out a set's values returns them once and leaves the set with none")
    func removeValue() {
        let drafts = SetDrafts()
        drafts[first] = typed
        #expect(drafts.removeValue(forKey: first) == typed)
        #expect(drafts.removeValue(forKey: first) == nil)
        #expect(drafts.removeValue(forKey: second) == nil)
        #expect(drafts[first] == nil)
        #expect(drafts.ids.isEmpty)
    }

    @Test("Forgetting the values of some sets keeps the others; forgetting all leaves none")
    func forget() {
        let drafts = SetDrafts()
        let third = UUID()
        drafts[first] = typed
        drafts[second] = typed
        drafts[third] = typed
        drafts.removeValues(forKeys: [first, second])
        #expect(drafts.ids == [third])
        #expect(drafts[third] == typed)
        drafts.removeAll()
        #expect(drafts.ids.isEmpty)
    }

    @Test("A keystroke in one set changes only what watches that set, so only its row is drawn again")
    func observedBySet() {
        let drafts = SetDrafts()
        let changes = Changes()
        watch(first, of: drafts, as: "first", in: changes)
        watch(second, of: drafts, as: "second", in: changes)

        drafts[first] = typed
        #expect(changes.names == ["first"])

        // Forgetting the typed values changes the rows of those sets too.
        watch(first, of: drafts, as: "first again", in: changes)
        drafts.removeValues(forKeys: [first])
        #expect(changes.names == ["first", "first again"])
    }

    private func watch(_ id: UUID, of drafts: SetDrafts, as name: String, in changes: Changes) {
        withObservationTracking {
            _ = drafts[id]
        } onChange: {
            changes.insert(name)
        }
    }
}

/// The watchers that were told of a change, written from the observation's change handler.
private final class Changes: Sendable {
    private let changed = Mutex<Set<String>>([])

    func insert(_ name: String) {
        changed.withLock { _ = $0.insert(name) }
    }

    var names: Set<String> {
        changed.withLock { $0 }
    }
}
