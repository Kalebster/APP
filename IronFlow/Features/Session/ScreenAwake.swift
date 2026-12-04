import Foundation

/// "Manter a tela ligada": with a session in progress and the app on screen, the screen stays on until
/// 1 hour has passed without a set marked (counted from the session's start before the first), the time
/// after which a session counts as forgotten; marking a set keeps it on again. Pure logic.
enum ScreenAwake {
    /// How long the screen stays on without a set marked.
    static var limit: TimeInterval { SessionService.forgottenSessionThreshold }

    /// When the screen may dim again: `limit` after the last set marked, or after the start.
    static func keepsOnUntil(lastCompletion: Date?, startedAt: Date) -> Date {
        (lastCompletion ?? startedAt).addingTimeInterval(limit)
    }

    /// Whether the screen stays on now: the option on, the app on screen and a session in progress
    /// (`until` is `nil` without one) that has not gone `limit` without a set marked.
    static func isOn(isWanted: Bool, isOnScreen: Bool, until: Date?, now: Date) -> Bool {
        guard isWanted, isOnScreen, let until else { return false }
        return now < until
    }
}
