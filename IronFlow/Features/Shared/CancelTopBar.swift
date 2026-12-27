import SwiftUI

/// The top of the exercise picker and of the exercise form, as in the prototype: "Cancelar" on the left and the title
/// centered on a 36-point row, 8 below the top of the screen. "Cancelar" keeps 44 points of touch.
///
/// It stays in place while the screen scrolls, so, like the session's header, it does not grow past the first
/// accessibility text size, and with those sizes the title goes below "Cancelar": side by side, the title was left
/// one letter of width and filled the whole screen. A long press on "Cancelar" shows it larger (Large Content Viewer).
struct CancelTopBar: View {
    let title: String
    let titleIdentifier: String
    let cancelIdentifier: String
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    cancelButton
                    titleText
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)
            } else {
                HStack(spacing: 8) {
                    cancelButton
                    titleText
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    // The space of "Cancelar" is kept on the other side too, so the title stays centered.
                    cancelButton
                        .hidden()
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .frame(minHeight: 36)
        .padding(.top, 8)
        .background(Theme.Colors.screenBackground)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var titleText: some View {
        Text(verbatim: title)
            .scaledFont(16, weight: .heavy)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(titleIdentifier)
    }

    private var cancelButton: some View {
        Button(action: onCancel) {
            Text("Cancelar")
                .scaledFont(15)
                .foregroundStyle(Theme.Colors.lightAccent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        // The 44 points of touch take no more room than the 36-point row.
        .padding(.vertical, -4)
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier(cancelIdentifier)
    }
}
