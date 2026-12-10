import SwiftUI

/// "Atualizar o treino Push?", once a session started from a planned workout is saved and something was
/// done differently: one row per change (`PlanUpdate`), all checked. "Atualizar o treino (N)" hands the
/// checked ones to `onApply`, once, as the sheet closes; "Só desta vez", or closing the sheet, changes
/// nothing. With nothing checked the button reads "Nada marcado" and is unavailable.
struct PlanUpdateSheet: View {
    let update: PlanUpdate
    /// Called with the checked changes, in their order, once the sheet starts closing.
    let onApply: @MainActor ([PlanUpdate.Change]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var unchecked = Set<Int>()
    @State private var hasApplied = false

    @ScaledMetric(relativeTo: .subheadline) private var checkSide: CGFloat = 22
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight: CGFloat = 56

    var body: some View {
        let checked = update.changes.filter { !unchecked.contains($0.id) }

        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text("Atualizar o treino \(update.workoutName)?"),
                    explanation: Text("Hoje você fez diferente do planejado. Marque o que deve valer das próximas vezes.")
                )
                rows
            }
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                SheetButton(Text(verbatim: PlanUpdate.applyTitle(checked: checked.count, total: update.changes.count)), kind: .primary, usesPrototypeStyle: true) {
                    guard !hasApplied, !checked.isEmpty else { return }
                    hasApplied = true
                    dismiss()
                    onApply(checked)
                }
                .disabled(checked.isEmpty)
                .accessibilityIdentifier("planUpdate.apply")
                SheetButton(Text("Só desta vez"), kind: .secondary, usesPrototypeStyle: true) {
                    dismiss()
                }
                .accessibilityIdentifier("planUpdate.skip")
            }
            .sheetButtonBar()
        }
    }

    /// The changes in one block, a line between them.
    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(update.changes.enumerated()), id: \.element.id) { index, change in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(change)
            }
        }
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ change: PlanUpdate.Change) -> some View {
        let isOn = !unchecked.contains(change.id)
        return Button {
            if isOn {
                unchecked.insert(change.id)
            } else {
                unchecked.remove(change.id)
            }
        } label: {
            HStack(spacing: 10) {
                checkbox(isOn: isOn)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: change.title)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: change.detail)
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
        .accessibilityLabel(Text(verbatim: "\(change.title), \(change.detail)"))
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("planUpdate.change.\(change.id)")
    }

    /// Blue with a white check when checked; a gray ring when not, as in the model.
    @ViewBuilder
    private func checkbox(isOn: Bool) -> some View {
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
}
