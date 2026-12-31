import SwiftUI

/// A notice of a change that can be undone ("Série 2 apagada"). Each one is new, so the same text shown
/// twice is shown again.
struct UndoMessage: Equatable, Identifiable {
    let id = UUID()
    let text: String

    init(_ text: String) {
        self.text = text
    }

    /// What VoiceOver reads: the text alone would not say that there is a button.
    var announcement: String { String(localized: "\(text). Dá para desfazer.") }
}

extension View {
    /// Shows `message` with "Desfazer" at the top of the screen, `top` points below the top of the view
    /// (of its safe area), for 5 s, or 20 s with VoiceOver (`ToastDuration.undo`), and then clears it. Unlike the
    /// other notices it takes touches, on its capsule only. VoiceOver reads it as an announcement, which says that
    /// it can be undone. "Desfazer" clears the notice before calling `onUndo`, so a double tap undoes once, and the second tap does not reach what was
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
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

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
                AccessibilityNotification.Announcement(current.announcement).post()
                do {
                    try await Task.sleep(for: ToastDuration.undo(withVoiceOver: isVoiceOverOn))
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
    /// 14 between the two and 6 around the button, as in the model. With the large text sizes, where the two do
    /// not fit side by side, the button goes below the whole text.
    private func bar(_ message: UndoMessage) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                text(of: message)
                    .lineLimit(1)
                undoButton(of: message)
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(Theme.Colors.setFieldBackground, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))

            VStack(alignment: .leading, spacing: 10) {
                text(of: message)
                    .fixedSize(horizontal: false, vertical: true)
                undoButton(of: message)
            }
            .padding(16)
            .background(Theme.Colors.setFieldBackground, in: Self.tallShape)
            .overlay(Self.tallShape.strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("undo")
    }

    /// The corners of the capsule at the default text size.
    private static let tallShape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    private func text(of message: UndoMessage) -> some View {
        Text(verbatim: message.text)
            .scaledFont(13, weight: .semibold)
            .foregroundStyle(Theme.Colors.brightText)
            .accessibilityIdentifier("undo.text")
    }

    private func undoButton(of message: UndoMessage) -> some View {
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
}
