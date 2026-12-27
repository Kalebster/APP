import SwiftUI

extension View {
    /// Keeps the content of a screen in a column at the middle when the window is wider than
    /// `Theme.Metrics.contentColumnWidth`, as on the open iPhone Duo; on every other iPhone nothing changes.
    /// `screenBackground()` already does it for the screens.
    ///
    /// It only makes the safe area of the screen narrower: the list still scrolls from anywhere, the background still
    /// reaches the edges, the system's bars and sheets stay as the system lays them out, and the screen is the same one
    /// when the iPhone is opened or closed, so nothing typed or scrolled is lost. It goes on the screen itself: around a
    /// `NavigationStack`, the room at the sides does not reach the list inside.
    @ViewBuilder
    func contentColumn() -> some View {
        #if DEBUG
        if Probe.has("-sem-coluna") { self } else { modifier(ContentColumn()) }
        #else
        modifier(ContentColumn())
        #endif
    }
}

private struct ContentColumn: ViewModifier {
    /// The room on each side, inside the safe area, which may be different on each side.
    @State private var sideRoom: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.horizontal, sideRoom)
            .onGeometryChange(for: CGFloat.self) { proxy in
                max(0, (proxy.size.width - Theme.Metrics.contentColumnWidth) / 2)
            } action: { room in
                sideRoom = room
            }
    }
}
