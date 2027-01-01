import SwiftUI

/// A month of the list TREINOS: its name, "12 treinos · 11 h 18 · 80,6 t" and the chevron, which turns
/// when the month is open; open, its sessions below it, a line between them. A tap on the month opens or
/// closes it; a tap on a session opens its detail.
struct HistoryMonthCard: View {
    let month: HistoryMonth
    /// The sessions of the listed months, by id, for the rows' links and exercises.
    let sessions: [UUID: Session]
    let isOpen: Bool
    let calendar: Calendar
    let onToggle: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            head
            if isOpen {
                ForEach(month.records) { record in
                    // A line under the month and between the sessions; none for a session not read.
                    if let session = sessions[record.id] {
                        separator
                        NavigationLink(value: session) {
                            HistorySessionRow(record: record, exerciseNames: HistorySummary.exerciseNames(of: session), calendar: calendar)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("history.session")
                    }
                }
            }
        }
        .cardStyle(padding: EdgeInsets(), cornerRadius: 17)
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    private var head: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: month.title)
                        .scaledFont(15, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: month.summary)
                        .scaledFont(12, lineHeight: HistorySessionRow.smallLineHeight)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // As in the prototype's rows: 20 kept free before the chevron.
                .padding(.trailing, 20)
                AppIcon(.chevronDown, size: 14)
                    .foregroundStyle(Theme.Colors.dimText)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isOpen)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(month.title), \(month.summary)"))
        .accessibilityValue(isOpen ? Text("Aberto") : Text("Fechado"))
        .accessibilityHint(isOpen ? Text("Fecha o mês.") : Text("Abre o mês."))
        // The element made from the button's content is a button only when it says so.
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("history.month")
    }

    private var separator: some View {
        Theme.Colors.rowSeparator
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// A session of an open month: its name and day, "55 min · 8,1 t" and its exercises on one line, and a
/// chevron. With the accessibility text sizes, the exercises wrap instead of being cut.
private struct HistorySessionRow: View {
    /// The line of the rows' 12-point texts: 15 points, as the prototype's WebKit gives them (14,3 on iOS),
    /// so the rows and the months are as tall as there.
    static let smallLineHeight: CGFloat = 1.25

    let record: HistoryRecord
    let exerciseNames: String
    let calendar: Calendar

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let summary = HistorySummary.rowSummary(record)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: record.name)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: HistorySummary.rowDateText(dayKey: record.dayKey, calendar: calendar))
                        .scaledFont(12)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize()
                }
                Text(verbatim: summary)
                    .scaledFont(12, lineHeight: Self.smallLineHeight)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.secondaryText)
                if !exerciseNames.isEmpty {
                    Text(verbatim: exerciseNames)
                        .scaledFont(12, lineHeight: Self.smallLineHeight)
                        .foregroundStyle(Theme.Colors.dimText)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                }
            }
            .padding(.trailing, 20)
            AppIcon(.chevronRight, size: 12)
                .foregroundStyle(Theme.Colors.dimText)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [
            record.name,
            HistorySummary.spokenRowDate(dayKey: record.dayKey, calendar: calendar),
            summary,
            exerciseNames,
        ].filter { !$0.isEmpty }.joined(separator: ", ")))
        .accessibilityHint(Text("Abre o detalhe do treino."))
    }
}
