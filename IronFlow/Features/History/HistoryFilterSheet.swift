import SwiftData
import SwiftUI

/// The names of the filter and their counts, read once, when "Filtrar treinos" is tapped: the sheet opens
/// with them, at its height, instead of growing once they arrive.
struct HistoryFilterChoice: Identifiable {
    let id = UUID()
    let options: [HistoryFilter.Option]
    /// Why the names could not be read, shown in the sheet.
    let errorMessage: String?

    /// Reads the recorded names of the finished sessions, the most recent first; only their recorded names.
    @MainActor
    static func read(in context: ModelContext) -> HistoryFilterChoice {
        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\Session.startedAt, order: .reverse), SortDescriptor(\Session.createdAt, order: .reverse)]
        )
        descriptor.propertiesToFetch = [\.workoutNameSnapshot]
        do {
            let snapshots = try context.fetch(descriptor).map(\.workoutNameSnapshot)
            return HistoryFilterChoice(options: HistoryFilter.options(snapshots: snapshots), errorMessage: nil)
        } catch {
            return HistoryFilterChoice(options: [], errorMessage: UserFacingError.message(for: error))
        }
    }
}

/// "Filtrar treinos": each name the list shows the finished sessions with (`HistoryFilter`), in the order of
/// its most recent session, with how many there are and a round mark, blue when chosen. "Mostrar 25
/// treinos" (or "Mostrar todos" with none chosen) applies the choice; "Cancelar" leaves the filter as it was,
/// and with a filter on it is "Tirar o filtro". The names and their counts come read (`HistoryFilterChoice`).
struct HistoryFilterSheet: View {
    /// The names of the filter when the sheet opened.
    let chosen: [String]
    let choice: HistoryFilterChoice
    /// Called with the names chosen, once the sheet starts closing; empty takes the filter off.
    let onApply: @MainActor ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: [String]
    @State private var hasActed = false

    @ScaledMetric(relativeTo: .subheadline) private var checkSide: CGFloat = 22
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight: CGFloat = 56

    init(chosen: [String], choice: HistoryFilterChoice, onApply: @escaping @MainActor ([String]) -> Void) {
        self.chosen = chosen
        self.choice = choice
        self.onApply = onApply
        _draft = State(initialValue: chosen)
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Filtrar treinos"),
                    explanation: Text("Mostre só alguns treinos. Vale para o resumo, o gráfico, a lista e o calendário.")
                )
                if !options.isEmpty {
                    rows
                }
                if let errorMessage = choice.errorMessage {
                    Text(verbatim: errorMessage)
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.failureSet)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                SheetButton(Text(verbatim: HistoryFilter.applyTitle(chosen: draft, options: options)), kind: .primary, usesPrototypeStyle: true) {
                    act(draft)
                }
                .accessibilityIdentifier("history.filter.apply")
                if chosen.isEmpty {
                    SheetButton(Text("Cancelar"), kind: .secondary, usesPrototypeStyle: true) {
                        dismiss()
                    }
                    .accessibilityIdentifier("history.filter.cancel")
                } else {
                    SheetButton(Text("Tirar o filtro"), kind: .secondary, usesPrototypeStyle: true) {
                        act([])
                    }
                    .accessibilityIdentifier("history.filter.remove")
                }
            }
            .sheetButtonBar()
        }
    }

    private var options: [HistoryFilter.Option] {
        choice.options
    }

    /// The names in one block, a line between them.
    private var rows: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(option)
            }
        }
        .background(Theme.Colors.screenBackground, in: shape)
        .clipShape(shape)
    }

    private func row(_ option: HistoryFilter.Option) -> some View {
        let isOn = draft.contains(option.name)
        return Button {
            draft = HistoryFilter.toggled(option.name, in: draft)
        } label: {
            HStack(spacing: 10) {
                mark(isOn: isOn)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: option.name)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: option.countText)
                        .scaledFont(11)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(minHeight: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(option.name), \(option.countText)"))
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("history.filter.option")
    }

    /// Blue with a white check when chosen; a gray ring when not, as in the prototype.
    @ViewBuilder
    private func mark(isOn: Bool) -> some View {
        if isOn {
            AppIcon(.check, size: 11)
                .foregroundStyle(.white)
                .frame(width: checkSide, height: checkSide)
                .background(Theme.Colors.accent, in: Circle())
                .accessibilityHidden(true)
        } else {
            Circle()
                .strokeBorder(Theme.Colors.checkboxBorder, lineWidth: 2)
                .frame(width: checkSide, height: checkSide)
                .accessibilityHidden(true)
        }
    }

    private func act(_ names: [String]) {
        guard !hasActed else { return }
        hasActed = true
        dismiss()
        onApply(names)
    }
}
