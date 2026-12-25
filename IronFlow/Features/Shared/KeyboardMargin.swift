import SwiftUI

/// The room between the end of the list and the keyboard while a value is typed, on the screens whose keyboard has
/// an OK (the session, the workout editor and "Corrigir treino"). The system brings the field to the end of the
/// list's visible part, and without the room the OK, drawn over the list, covers it. The OK takes 41 points above
/// the keyboard; the field stays 9 above it.
private let keyboardMarginHeight: CGFloat = 50

extension View {
    /// Keeps the field being typed in above the keyboard's OK, on a list whose fields have the focus while
    /// `isTyping`. The room is there only then.
    func keyboardMargin(isTyping: Bool) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: isTyping ? keyboardMarginHeight : 0)
                .allowsHitTesting(false)
        }
    }
}
