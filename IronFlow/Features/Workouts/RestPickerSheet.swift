import SwiftUI

/// "Descanso entre séries": the rest of one exercise of the workout. The explanation names the exercise;
/// below it, the choices in three columns (1:30 with "PADRÃO" below), "Sem timer" across the whole row,
/// and "Cancelar" at the bottom. The chosen one is on the highlight's fill. Choosing closes the sheet and
/// saves the choice.
struct RestPickerSheet: View {
    let exerciseName: String
    let selected: Int
    /// Called with the chosen rest, in seconds (0 is "Sem timer"), once the sheet starts closing.
    let onChoose: @MainActor (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Descanso entre séries"),
                    explanation: Text("\(exerciseName). O timer começa quando você marca uma série. No treino, o −15 e o +15 ajustam na hora."),
                    explanationIdentifier: "rest.explanation"
                )
                RestOptions(selected: selected, marksDefault: true) { seconds in
                    dismiss()
                    if seconds != selected {
                        onChoose(seconds)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Descanso entre séries"))
                .accessibilityIdentifier("rest.options")
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Cancelar"), kind: .secondary) {
                dismiss()
            }
            .accessibilityIdentifier("rest.cancel")
            .sheetButtonBar()
        }
    }
}

/// The times of a rest in three columns, and "Sem timer" across the whole row below them; the chosen one is on
/// the highlight's fill.
struct RestOptions: View {
    /// `nil` when none of them is the rest there is.
    let selected: Int?
    /// Whether 1:30 has "PADRÃO" below it.
    let marksDefault: Bool
    /// Called with the time tapped, in seconds (0 is "Sem timer"), also when it is the one chosen.
    let onChoose: @MainActor (Int) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var optionHeight: CGFloat = 48

    /// Three, or two with the accessibility text sizes, where "PADRÃO" would break in the middle.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 3)
    }

    var body: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(RestDuration.choices, id: \.self) { seconds in
                    option(seconds)
                }
            }
            option(RestDuration.noTimer)
        }
    }

    private func option(_ seconds: Int) -> some View {
        let isSelected = seconds == selected
        let isDefault = marksDefault && seconds == RestDuration.defaultSeconds
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            onChoose(seconds)
        } label: {
            VStack(spacing: 1) {
                Text(verbatim: RestDuration.text(seconds))
                    .scaledFont(seconds == RestDuration.noTimer ? 14 : 16, weight: .bold)
                    .monospacedDigit()
                if isDefault {
                    Text("Padrão")
                        .scaledFont(9, weight: .bold)
                        .tracking(0.6)
                        .textCase(.uppercase)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(isSelected ? Theme.Colors.highlightText : Theme.Colors.mediumText)
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: optionHeight)
            .background(isSelected ? Theme.Colors.highlightBadge : Theme.Colors.screenBackground, in: shape)
            .overlay {
                if isSelected {
                    shape.strokeBorder(Theme.Colors.highlightLine, lineWidth: 1)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: isDefault
            ? String(localized: "\(RestDuration.spokenText(seconds)), padrão")
            : RestDuration.spokenText(seconds)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("rest.option.\(seconds)")
    }
}
