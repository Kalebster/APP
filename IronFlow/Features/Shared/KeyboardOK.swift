import SwiftUI

/// The keyboard's OK and its room, on the screens where a value is typed in a list (the session, the workout editor
/// and "Corrigir treino"). The system brings the field to the end of the list's visible part, which ends above the OK.
///
/// The app draws the OK itself, as the system draws the one of a keyboard toolbar and in the same place. With the
/// toolbar, from the third time the keyboard opened on, iOS 27.2 left the field 48 points lower (the height of its
/// bar), behind the OK.
private enum KeyboardOKMetrics {
    static let width: CGFloat = 56
    static let height: CGFloat = 48
    static let textSize: CGFloat = 17
    /// Between the end of the list and the OK. The system brings only the line being typed to the end of the list, and
    /// what the field has below that line stays under it: up to 13 points, and 37 at the largest text size. So the field
    /// ends at least 9 above the OK.
    static let gap: CGFloat = 22
    static let accessibilityGap: CGFloat = 46
}

extension View {
    /// Keeps the field being typed in above the keyboard's OK, on a list whose fields have the focus while
    /// `isTyping`; `onOK` takes the focus from them. The OK and its room are there only then.
    func keyboardOK(isTyping: Bool, onOK: @escaping @MainActor () -> Void) -> some View {
        modifier(KeyboardOK(isTyping: isTyping, onOK: onOK))
    }
}

private struct KeyboardOK: ViewModifier {
    let isTyping: Bool
    let onOK: @MainActor () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: height)
                .allowsHitTesting(false)
                .overlay(alignment: .bottomTrailing) {
                    if isTyping {
                        button
                    }
                }
        }
    }

    private var height: CGFloat {
        guard isTyping else { return 0 }
        return KeyboardOKMetrics.height + (dynamicTypeSize.isAccessibilitySize ? KeyboardOKMetrics.accessibilityGap : KeyboardOKMetrics.gap)
    }

    /// Like the system's bars, it does not grow with the text: a long press shows it larger.
    private var button: some View {
        Button {
            ProvaLog.write("OK: action")
            onOK()
        } label: {
            Text("OK")
                .font(.system(size: KeyboardOKMetrics.textSize))
                .foregroundStyle(.tint)
                .frame(width: KeyboardOKMetrics.width, height: KeyboardOKMetrics.height)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("keyboard.ok")
        .onAppear { ProvaLog.write("OK: appears") }
        .onDisappear { ProvaLog.write("OK: leaves") }
        // The system's margin: 16, or 20 on the widest iPhones.
        .scenePadding(.trailing)
    }
}
