import Foundation

/// The rules of the note of an exercise and of the note of a workout. Pure logic. A note may speak of health:
/// its text never goes to a log, a notice or an error.
enum NoteRules {
    /// The most characters of an exercise's note.
    static let exerciseLimit = 200
    /// The most characters of a workout's note.
    static let sessionLimit = 500

    /// `text` as typed, cut at `limit`: a field takes nothing after it, as when a long text is pasted.
    static func typed(_ text: String, limit: Int) -> String {
        String(text.prefix(limit))
    }

    /// `text` as it is kept: without the spaces and lines around it, at most `limit` characters; `nil` when
    /// nothing is left, which is no note.
    static func stored(_ text: String, limit: Int) -> String? {
        let trimmed = typed(text.trimmingCharacters(in: .whitespacesAndNewlines), limit: limit)
        return trimmed.isEmpty ? nil : trimmed
    }
}
