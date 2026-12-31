import SwiftUI

/// "Descanso depois da série N": the rest of one set, instead of its exercise's. "Padrão do exercício" with
/// the exercise's time, then the choices of "Descanso entre séries", and "Cancelar" at the bottom. Choosing
/// closes the sheet and saves the choice, once even when tapped twice.
struct OwnRestSheet: View {
    let rest: OwnRest
    /// Called with the chosen rest, in seconds (0 is "Sem timer", `nil` the exercise's), once the sheet starts
    /// closing.
    let onChoose: @MainActor (Int?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hasActed = false
    @ScaledMetric(relativeTo: .body) private var defaultHeight: CGFloat = 52

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Descanso depois da série \(rest.number)"),
                    explanation: Text("Só desta série. As outras continuam com o descanso do exercício (\(rest.exerciseText))."),
                    explanationIdentifier: "ownRest.explanation"
                )
                VStack(spacing: 8) {
                    defaultOption
                    RestOptions(selected: rest.seconds, marksDefault: false, onChoose: choose)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Tempo de descanso desta série"))
                .accessibilityIdentifier("ownRest.options")
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Cancelar"), kind: .secondary) {
                dismiss()
            }
            .accessibilityIdentifier("ownRest.cancel")
            .sheetButtonBar()
        }
    }

    /// "Padrão do exercício" and its time, outlined and with a check while the set has no rest of its own.
    private var defaultOption: some View {
        let isSelected = rest.seconds == nil
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            choose(nil)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Padrão do exercício")
                        .scaledFont(15, weight: .semibold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: RestDuration.text(rest.exerciseSeconds))
                        .scaledFont(12)
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    AppIcon(.check, size: 14)
                        .foregroundStyle(Theme.Colors.brightText)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .frame(minHeight: defaultHeight)
            .background(Theme.Colors.screenBackground, in: shape)
            .overlay {
                if isSelected {
                    shape.strokeBorder(Theme.Colors.brightText, lineWidth: 1.5)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(PrototypeButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Padrão do exercício, \(RestDuration.spokenText(rest.exerciseSeconds))"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("ownRest.default")
    }

    private func choose(_ seconds: Int?) {
        guard !hasActed else { return }
        hasActed = true
        dismiss()
        onChoose(seconds)
    }
}

/// "Descanso depois desta série" in the set type sheet: what it is, what it is now, and the › that opens
/// "Descanso depois da série N".
struct OwnRestRow: View {
    let rest: OwnRest
    let action: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 56

    var body: some View {
        // The value beside the title, or below it with the accessibility text sizes, so neither is cut.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
        Button(action: action) {
            HStack(spacing: 10) {
                AppIcon(.clock, size: 12)
                    .foregroundStyle(Theme.Colors.mediumText)
                layout {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Descanso depois desta série")
                            .scaledFont(15, weight: .semibold)
                            .foregroundStyle(Theme.Colors.brightText)
                        Text(verbatim: rest.explanation)
                            .scaledFont(12)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: rest.valueText)
                        .scaledFont(14, weight: .semibold)
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.brightText)
                        .fixedSize()
                }
                AppIcon(.chevronRight, size: 12)
                    .foregroundStyle(Theme.Colors.mediumText)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(minHeight: height)
            .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PrototypeButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Descanso depois desta série"))
        .accessibilityValue(Text(verbatim: rest.spokenValue))
        .accessibilityHint(Text(verbatim: rest.explanation))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("setType.rest")
    }
}
