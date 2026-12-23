import SwiftUI

/// A notice of a change that can be undone ("Série 2 apagada"). Each one is new, so the same text shown
/// twice is shown again.
struct UndoMessage: Equatable, Identifiable {
    let id = UUID()
    let text: String

    init(_ text: String) {
        self.text = text
    }
}

extension View {
    /// Shows `message` with "Desfazer" at the top of the screen, `top` points below the top of the view
    /// (of its safe area), for 5 s (`ToastDuration.undo`), and then clears it. Unlike the other notices it
    /// takes touches, on its capsule only. VoiceOver reads it as an announcement. "Desfazer" clears the
    /// notice before calling `onUndo`, so a double tap undoes once, and the second tap does not reach what was
    /// under it (`VanishingButton`).
    func undoToast(_ message: Binding<UndoMessage?>, top: CGFloat = 14, onUndo: @escaping @MainActor () -> Void) -> some View {
        modifier(UndoToastModifier(message: message, top: top, onUndo: onUndo))
    }
}

private struct UndoToastModifier: ViewModifier {
    @Binding var message: UndoMessage?
    let top: CGFloat
    let onUndo: @MainActor () -> Void

    @ScaledMetric(relativeTo: .footnote) private var buttonHeight: CGFloat = 32

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let message {
                    bar(message)
                        .padding(.horizontal, Theme.Metrics.screenPadding)
                        .padding(.top, top)
                        .transition(.opacity)
                        .id(message.id)
                }
            }
            .task(id: message?.id) {
                guard let current = message else { return }
                AccessibilityNotification.Announcement(current.text).post()
                do {
                    try await Task.sleep(for: ToastDuration.undo())
                } catch {
                    // A newer notice replaced it, or "Desfazer" was tapped.
                    return
                }
                withAnimation {
                    if message?.id == current.id {
                        message = nil
                    }
                }
            }
    }

    /// The text and the white "Desfazer", in a capsule as the other notices: 16 points before the text,
    /// 14 between the two and 6 around the button, as in the model.
    private func bar(_ message: UndoMessage) -> some View {
        HStack(spacing: 14) {
            Text(verbatim: message.text)
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(Theme.Colors.brightText)
                .lineLimit(1)
            VanishingButton {
                guard self.message?.id == message.id else { return }
                self.message = nil
                onUndo()
            } label: {
                Text("Desfazer")
                    .scaledFont(13, weight: .bold)
                    .foregroundStyle(Theme.Colors.primaryButtonText)
                    .padding(.horizontal, 14)
                    .frame(minHeight: buttonHeight)
                    .background(Theme.Colors.primaryButton, in: Capsule())
                    // The 6 points around it answer too, for a 44-point touch area.
                    .padding(6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-6)
            .accessibilityIdentifier("undo.button")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(Theme.Colors.setFieldBackground, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("undo")
    }
}
