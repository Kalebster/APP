import SwiftUI

/// "Personalizar resumo do período": the nine indicators in two groups, Totais and Médias, each with its
/// name, what it counts and the order it was chosen in. Up to `HistorySummary.maxMetrics` are chosen,
/// shown in the Histórico in that order; with that many, the others are dimmed and unavailable. Every tap
/// is kept right away in the app preferences, so the Histórico follows it at once.
struct HistoryCustomizeSheet: View {
    @Binding var storedMetrics: String?

    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .subheadline) private var badgeSide: CGFloat = 26

    var body: some View {
        let selection = HistorySummary.metrics(fromStored: storedMetrics)

        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Personalizar resumo do período"),
                    explanation: Text("Escolha até \(HistorySummary.maxMetrics). Eles aparecem no Histórico na ordem em que você marcar.")
                )
                .padding(.bottom, 6)
                ForEach(HistoryMetric.Group.allCases, id: \.self) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        SheetSectionTitle(LocalizedStringKey(String(localized: group.title)))
                        rows(HistoryMetric.allCases.filter { $0.group == group }, selection: selection)
                    }
                }
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Pronto"), kind: .primary) {
                dismiss()
            }
            .accessibilityIdentifier("history.customize.done")
            .sheetButtonBar()
        }
    }

    /// The indicators of a group in one block, a line between them.
    private func rows(_ metrics: [HistoryMetric], selection: [HistoryMetric]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(metrics.enumerated()), id: \.element) { index, metric in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(metric, selection: selection)
            }
        }
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ metric: HistoryMetric, selection: [HistoryMetric]) -> some View {
        let position = selection.firstIndex(of: metric)
        let isAvailable = position != nil || selection.count < HistorySummary.maxMetrics
        return Button {
            storedMetrics = HistorySummary.storedValue(for: HistorySummary.toggled(metric, in: selection))
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.title)
                        .scaledFont(15, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(metric.explanation)
                        .scaledFont(11)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                orderMark(position)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .opacity(isAvailable ? 1 : 0.4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Unavailable with four chosen: VoiceOver says so, as the button reads its own state.
        .disabled(!isAvailable)
        .accessibilityLabel(Text(verbatim: "\(String(localized: metric.title)), \(String(localized: metric.explanation))"))
        .accessibilityValue(Text(verbatim: position.map { "\($0 + 1)º" } ?? ""))
        .accessibilityAddTraits(position != nil ? .isSelected : [])
        .accessibilityIdentifier("history.customize.\(metric.rawValue)")
    }

    /// The order the indicator was chosen in, in a blue circle; an empty circle when it is not chosen.
    @ViewBuilder
    private func orderMark(_ position: Int?) -> some View {
        if let position {
            Text(verbatim: "\(position + 1)")
                .scaledFont(12, weight: .heavy)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .frame(width: badgeSide, height: badgeSide)
                .background(Color.accentColor, in: Circle())
        } else {
            Circle()
                .strokeBorder(Theme.Colors.dashedBorder, lineWidth: 1.5)
                .frame(width: badgeSide, height: badgeSide)
        }
    }
}
