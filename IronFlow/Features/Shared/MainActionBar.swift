import SwiftUI

/// The bottom of the exercise picker and of the exercise form, as in the prototype: a thin line, what is still missing
/// (when there is something) and the white button across the screen.
///
/// It stays in place while the screen scrolls, so, like the top row (`CancelTopBar`), it does not grow past the first
/// accessibility text size: at the largest one, with the keyboard open on a small iPhone, it left no room for the field
/// being typed in. A long press on the button shows its title larger (Large Content Viewer).
struct MainActionBar: View {
    let title: Text
    /// "Falta: nome e grupo."
    var note: String?
    var noteIdentifier = ""
    let isEnabled: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Theme.Colors.rowSeparator
                .frame(height: 1)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                if let note {
                    Text(verbatim: note)
                        .scaledFont(12, lineHeight: 16.0 / 12)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(noteIdentifier)
                }
                Button(action: action) {
                    MainActionLabel(title: title)
                }
                // Unavailable, the whole white button at 35 %, as in the prototype.
                .buttonStyle(PrototypeButtonStyle())
                .disabled(!isEnabled)
                .accessibilityShowsLargeContentViewer()
                .accessibilityIdentifier(identifier)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        // Opaque, so what scrolls never shows through the button.
        .background(Theme.Colors.screenBackground)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// A view of its own, so its height follows the text size the bar stops at.
private struct MainActionLabel: View {
    let title: Text
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 46

    var body: some View {
        title
            .scaledFont(15, weight: .bold)
            .foregroundStyle(Theme.Colors.primaryButtonText)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.Colors.primaryButton, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .contentShape(Rectangle())
    }
}
