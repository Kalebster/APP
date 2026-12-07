import Foundation
import Observation

/// The values typed in the fields of the session's sets and not saved yet, by set id. Each set has an
/// entry of its own, observed on its own: a keystroke updates only the row of its set, not the screen,
/// the cards or the other rows. Kept by the session screen, never by a row, so the values of a row that
/// scrolls out of sight are still saved.
@MainActor
final class SetDrafts {
    /// The typed values of one set.
    @MainActor
    @Observable
    final class Entry {
        var draft: SetDraft?
    }

    /// One entry per set read or typed in, kept even once empty: a row goes on watching the entry it read.
    private var entries: [UUID: Entry] = [:]

    /// The typed values of a set, or `nil` when nothing was typed since they were last saved.
    subscript(id: UUID) -> SetDraft? {
        get { entry(for: id).draft }
        set { entry(for: id).draft = newValue }
    }

    /// The sets with typed values.
    var ids: [UUID] {
        entries.compactMap { $0.value.draft == nil ? nil : $0.key }
    }

    /// Takes out the typed values of a set: returns them and leaves the set with none.
    func removeValue(forKey id: UUID) -> SetDraft? {
        guard let entry = entries[id], let draft = entry.draft else { return nil }
        entry.draft = nil
        return draft
    }

    /// Forgets the values typed in these sets.
    func removeValues(forKeys ids: Set<UUID>) {
        for id in ids {
            entries[id]?.draft = nil
        }
    }

    /// Forgets every typed value.
    func removeAll() {
        for entry in entries.values where entry.draft != nil {
            entry.draft = nil
        }
    }

    private func entry(for id: UUID) -> Entry {
        if let entry = entries[id] {
            return entry
        }
        let entry = Entry()
        entries[id] = entry
        return entry
    }
}
