import SwiftUI

/// The room between the end of the list and the keyboard while a value is typed, on the screens whose keyboard has
/// an OK (the session, the workout editor and "Corrigir treino"). The system brings the field to the end of the
/// list's visible part, and without the room the OK, drawn over the list, covers it.
///
/// The OK takes 41 points above the keyboard at every text size; the field grows with the text around what the
/// system keeps in sight, so the accessibility sizes need more room. At the default size the field stays 9 or more
/// above the OK. From the third time the keyboard opens on, iOS 27.2 leaves the field 48 points lower, whatever the
/// room here (ROTEIRO, Pendências).
private enum KeyboardMarginHeight {
    static let standard: CGFloat = 50
    static let accessibility: CGFloat = 74
}

extension View {
    /// Keeps the field being typed in above the keyboard's OK, on a list whose fields have the focus while
    /// `isTyping`. The room is there only then.
    func keyboardMargin(isTyping: Bool) -> some View {
        modifier(KeyboardMargin(isTyping: isTyping))
    }
}

private struct KeyboardMargin: ViewModifier {
    let isTyping: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: height)
                .allowsHitTesting(false)
        }
    }

    private var height: CGFloat {
        guard isTyping else { return 0 }
        return dynamicTypeSize.isAccessibilitySize ? KeyboardMarginHeight.accessibility : KeyboardMarginHeight.standard
    }
}
