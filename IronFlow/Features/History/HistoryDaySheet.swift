import SwiftUI

/// What a day tapped in the calendar opens, once the calendar has closed.
enum HistoryCalendarOutcome: Equatable {
    /// The day's only session (of the filter).
    case open(UUID)
    /// The day's sessions, to choose from.
    case choose(HistoryDayChoice)
}

/// A day of the calendar with more than one session (of the filter): its sessions, the most recent first.
struct HistoryDayChoice: Identifiable, Equatable, Sendable {
    let dayKey: String
    let records: [HistoryRecord]

    var id: String { dayKey }
}

/// "15 de outubro": the sessions of a day of the calendar, each with its name, "55 min · 8,1 t" and a
/// chevron, and "Fechar". Choosing one closes the sheet and opens its detail.
struct HistoryDaySheet: View {
    let choice: HistoryDayChoice
    /// Called with the session chosen, once the sheet starts closing.
    let onChoose: @MainActor (UUID) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hasChosen = false

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(Text(verbatim: HistoryYear.dayTitle(dayKey: choice.dayKey)))
                sessions
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Fechar"), kind: .secondary, usesPrototypeStyle: true) {
                dismiss()
            }
            .accessibilityIdentifier("history.day.close")
            .sheetButtonBar()
        }
    }

    /// The sessions in one block, a line between them.
    private var sessions: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(Array(choice.records.enumerated()), id: \.element.id) { index, record in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(record)
            }
        }
        .background(Theme.Colors.screenBackground, in: shape)
        .clipShape(shape)
    }

    private func row(_ record: HistoryRecord) -> some View {
        let summary = HistorySummary.rowSummary(record)
        return Button {
            guard !hasChosen else { return }
            hasChosen = true
            onChoose(record.id)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: record.name)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: summary)
                        .scaledFont(11)
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                AppIcon(.chevronRight, size: 12)
                    .foregroundStyle(Theme.Colors.dimText)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(record.name), \(summary)"))
        .accessibilityHint(Text("Abre o detalhe do treino."))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("history.day.session")
    }
}
