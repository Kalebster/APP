import SwiftUI

/// The room between the field being typed in and the keyboard, on the screens whose keyboard has an OK (the
/// session, the workout editor and "Corrigir treino"): their list ends this much above the keyboard. The system
/// brings the field to the end of the list's visible part, and without the room the OK, over the list on the
/// keyboard's bar, covers it. There only while a field has the focus: it leaves along with the keyboard, at its
/// pace, because all at once the list would jump by the whole of it.
private struct KeyboardMargin: View {
    /// The OK takes 41 points above the keyboard; the field stays 9 above it.
    static let height: CGFloat = Probe.isOld ? 16 : 50

    let isTyping: Bool

    var body: some View {
        Color.clear
            .frame(height: isTyping ? Self.height : 0)
            .animation(isTyping || Probe.isMarginAtOnce ? nil : .smooth(duration: 0.35), value: isTyping)
            .allowsHitTesting(false)
    }
}

extension View {
    /// Keeps the field being typed in above the keyboard's OK, on a list whose fields have the focus while
    /// `isTyping`.
    func keyboardMargin(isTyping: Bool) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            KeyboardMargin(isTyping: isTyping)
        }
    }
}
