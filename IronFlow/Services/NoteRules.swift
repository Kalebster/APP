import Foundation

/// The rules of the note of an exercise and of the note of a workout. Pure logic. A note may speak of health:
/// its text never goes to a log, a notice or an error.
enum NoteRules {
    /// The most characters of an exercise's note.
    static let exerciseLimit = 200
    /// The most characters of a workout's note.
    static let sessionLimit = 500

    /// What a field that had `previous` holds once `text` was typed or pasted in it: of what came in, only what fits
    /// in `limit`. What was already written stays, wherever the new text was put.
    static func typed(_ text: String, over previous: String, limit: Int) -> String {
        guard text.count > limit else { return text }
        let start = zip(text, previous).prefix { $0 == $1 }.count
        let end = zip(text.dropFirst(start).reversed(), previous.dropFirst(start).reversed()).prefix { $0 == $1 }.count
        let entered = text.dropFirst(start).dropLast(end).prefix(max(0, limit - start - end))
        return String((text.prefix(start) + entered + text.suffix(end)).prefix(limit))
    }

    /// `text` as it is kept: without the spaces and lines around it, at most `limit` characters; `nil` when
    /// nothing is left, which is no note.
    static func stored(_ text: String, limit: Int) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit)
        return trimmed.isEmpty ? nil : String(trimmed)
    }
}
