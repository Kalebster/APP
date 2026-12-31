import SwiftUI

extension View {
    /// The space around a field answers for it too, `above` and `below` it, without taking more room: the touch
    /// area grows and the drawing stays. Where another control is in that space, the one drawn on top answers.
    func answersAround(above: CGFloat, below: CGFloat, action: @escaping @MainActor () -> Void) -> some View {
        background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: action)
                .padding(.top, -above)
                .padding(.bottom, -below)
                .accessibilityHidden(true)
        }
    }
}
