import SwiftUI

extension View {
    /// A tap anywhere on a field does `action`, and so does one in the space `above` and `below` it, without taking
    /// more room: the touch area grows and the drawing stays. Where another control is in that space, the one drawn
    /// on top answers.
    ///
    /// The field itself grows and gives the room back, as the buttons do. A clear view behind it, even hidden from
    /// accessibility, made the system show VoiceOver a second element with the field's name.
    func answersAround(above: CGFloat, below: CGFloat, action: @escaping @MainActor () -> Void) -> some View {
        padding(.top, above)
            .padding(.bottom, below)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .padding(.top, -above)
            .padding(.bottom, -below)
    }
}
