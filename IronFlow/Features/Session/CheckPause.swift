import SwiftUI

/// The moment after the card of a finished exercise closes in which no ✓ answers: the rows below it move up, and the
/// second tap of a double tap would mark a set of the next exercise. Only the ✓s; everything else on the screen
/// answers at once.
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
            // The time starts once the closed card is on screen, so a slow update does not use it up.
            .task(id: pause.id) {
                guard let id = pause.id else { return }
                do {
                    try await Task.sleep(for: TapShieldDuration.current())
                } catch {
                    // Another card closed, with its own pause, or the screen left.
                    return
                }
                pause.end(id)
            }
    }
}
