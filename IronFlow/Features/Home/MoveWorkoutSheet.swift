import SwiftUI

/// "Mover Push para…": the later days of this week that are in no swap, each with what it brings to today
/// ("Tem Pull: ele vem para hoje", or "Descanso: hoje fica sem treino"), and "Cancelar". Choosing a day
/// closes the sheet and swaps the two days, only this week; a second tap while it closes does nothing.
struct MoveWorkoutSheet: View {
    /// One day it can go to.
    struct Option: Identifiable, Equatable {
        /// 1 = Monday to 7 = Sunday.
        let weekday: Int
        /// "Sábado, 17".
        let title: String
        /// "Tem Pull: ele vem para hoje".
        let detail: String

        var id: Int { weekday }
    }

    /// What the sheet shows, kept from when it opened.
    struct Choice: Identifiable, Equatable {
        let id = UUID()
        /// "Push".
        let workoutName: String
        let options: [Option]
    }

    let choice: Choice
    /// Called with the chosen day once the sheet starts closing.
    let onChoose: @MainActor (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hasChosen = false

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Mover \(choice.workoutName) para…"),
                    explanation: Text("Só nesta semana. A Programação semanal não muda.")
                )
                days
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Cancelar"), kind: .secondary, usesPrototypeStyle: true) {
                dismiss()
            }
            .accessibilityIdentifier("move.cancel")
            .sheetButtonBar()
        }
    }

    /// The days in one block, a line between them.
    private var days: some View {
        VStack(spacing: 0) {
            ForEach(Array(choice.options.enumerated()), id: \.element.id) { index, option in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(option)
            }
        }
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ option: Option) -> some View {
        Button {
            guard !hasChosen else { return }
            hasChosen = true
            dismiss()
            onChoose(option.weekday)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: option.title)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: option.detail)
                        .scaledFont(11)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                AppIcon(.chevronRight, size: 12)
                    .foregroundStyle(Theme.Colors.dimText)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(option.title), \(option.detail)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("move.day.\(option.weekday)")
    }
}
