import SwiftUI

extension View {
    /// Keeps the content of a screen in a column at the middle when the window is wider than
    /// `Theme.Metrics.contentColumnWidth`, as on the open iPhone Duo; on every other iPhone nothing changes. For the
    /// navigation stack of a tab and for the full-screen covers. It only makes the safe area narrower: the
    /// background still reaches the edges, the system's bars and sheets stay as the system lays them out, and the
    /// screen is the same one when the iPhone is opened or closed, so nothing typed or scrolled is lost.
    func contentColumn() -> some View {
        modifier(ContentColumn())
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
