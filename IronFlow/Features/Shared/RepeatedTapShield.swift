import SwiftUI

/// Keeps the second tap of a double tap from reaching what comes to the place of a button that left the
/// screen when it was tapped ("Desfazer" of a swap of days, and the row that moves up to where it was).
/// Only the button's own area is protected, for a moment (`TapShieldDuration`): a tap anywhere else works at
/// once, and nothing delays the first tap. The button is a `VanishingButton`; the screen it is on, or the one
/// that holds it, has `repeatedTapShield()`.
@MainActor
@Observable
final class RepeatedTapShield {
    struct Cover: Equatable, Identifiable {
        let id = UUID()
        /// The area of the button, in the window's coordinates.
        let area: CGRect
    }

    /// The area protected now; `nil` almost always.
    private(set) var cover: Cover?

    func protect(_ area: CGRect) {
        guard !area.isEmpty else { return }
        cover = Cover(area: area)
    }

    /// After a choice in a ⋯ that changes the list: the menu is the system's and does not tell where its item was,
    /// so for that moment the whole screen takes no tap.
    func protectScreen() {
        cover = Cover(area: CGRect(x: -10_000, y: -10_000, width: 20_000, height: 20_000))
    }

    /// The time of the area `id` is over; a newer one stays.
    func release(_ id: Cover.ID) {
        if cover?.id == id {
            cover = nil
        }
    }
}

extension View {
    /// Protects the places of the `VanishingButton`s in this view, over everything in it. A `fullScreenCover`
    /// opens over it, so what it shows needs its own. Buttons inside a `ScrollView` have theirs on its content:
    /// over the `ScrollView`, the protected area would also keep a drag from scrolling it.
    func repeatedTapShield() -> some View {
        modifier(RepeatedTapShieldModifier())
    }
}

private struct RepeatedTapShieldModifier: ViewModifier {
    @State private var shield = RepeatedTapShield()

    func body(content: Content) -> some View {
        content
            .overlay {
                RepeatedTapShieldLayer(shield: shield)
            }
            .environment(shield)
    }
}

/// Takes the touches of the protected area and does nothing with them; draws nothing, and VoiceOver does not
/// see it. A view of its own, so the area that comes and goes never draws the screen again.
private struct RepeatedTapShieldLayer: View {
    let shield: RepeatedTapShield

    var body: some View {
        if let cover = shield.cover {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                Color.clear
                    .contentShape(Path(cover.area.offsetBy(dx: -origin.x, dy: -origin.y)))
                    .onTapGesture {}
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            // The time starts once the area is on screen, so a slow update does not use it up.
            .task(id: cover.id) {
                do {
                    try await Task.sleep(for: TapShieldDuration.current())
                } catch {
                    // Another button was tapped, and its area took the place of this one.
                    return
                }
                shield.release(cover.id)
            }
        }
    }
}

/// A button that leaves the screen, or moves, when it is tapped, with something else that can be tapped
/// coming to its place: its area takes no touch for a moment after the tap (`RepeatedTapShield`). Otherwise
/// a `Button` like any other: its style, padding and accessibility go outside.
struct VanishingButton<Label: View>: View {
    /// Where the button is, kept out of the view's state: scrolling moves it without drawing anything.
    private final class Place {
        var area: CGRect = .zero
    }

    private let action: @MainActor () -> Void
    private let label: Label

    @Environment(RepeatedTapShield.self) private var shield: RepeatedTapShield?
    @State private var place = Place()

    init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button {
            shield?.protect(place.area)
            action()
        } label: {
            label
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { area in
            place.area = area
        }
    }
}
