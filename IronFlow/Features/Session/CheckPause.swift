import SwiftUI

/// The moment in which no ✓ answers, after one that moves the rows: the card of a finished exercise closes, or the
/// list goes to the next exercise of the group. The second tap of a double tap would mark or unmark another set.
/// Only the ✓s; everything else on the screen answers at once.
@MainActor
@Observable
final class CheckPause {
    private(set) var id: UUID?

    var isOn: Bool { id != nil }

    func start() {
        id = UUID()
    }

    /// The time of the pause `id` is over; a newer one goes on.
    func end(_ id: UUID) {
        if self.id == id {
            self.id = nil
        }
    }
}

/// Ends the pause. A view of its own, so the pause never draws the session again; it draws nothing.
struct CheckPauseTimer: View {
    let pause: CheckPause

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            // The time starts once the change is on screen, so a slow update does not use it up.
            .task(id: pause.id) {
                guard let id = pause.id else { return }
                do {
                    try await Task.sleep(for: TapShieldDuration.current())
                } catch {
                    // A newer pause, with its own time, or the screen left.
                    return
                }
                pause.end(id)
            }
    }
}
