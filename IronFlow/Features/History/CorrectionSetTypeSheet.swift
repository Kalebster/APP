import SwiftUI

/// "Série N" of "Corrigir treino": the four set types, each with its name and what it means, the chosen
/// one with a light check, then "Tirar esta série" in red and "Cancelar". Choosing a type changes it in the
/// correction and closes the sheet; nothing is saved until "Salvar". Each acts once, even when tapped twice.
struct CorrectionSetTypeSheet: View {
    let number: Int
    let selected: SetType
    /// Called with the type chosen once the sheet starts closing.
    let onChoose: @MainActor (SetType) -> Void
    /// "Tirar esta série", called once the sheet starts closing.
    let onRemove: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hasActed = false

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(Text("Série \(number)"))
                types
            }
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                SheetButton(Text("Tirar esta série"), kind: .destructive, usesPrototypeStyle: true) {
                    act(onRemove)
                }
                .accessibilityIdentifier("history.correct.type.remove")
                SheetButton(Text("Cancelar"), kind: .secondary, usesPrototypeStyle: true) {
                    dismiss()
                }
                .accessibilityIdentifier("history.correct.type.cancel")
            }
            .sheetButtonBar()
        }
    }

    /// The types in one block, a line between them.
    private var types: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(Array(SetType.allCases.enumerated()), id: \.element) { index, type in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                row(type)
            }
        }
        .background(Theme.Colors.screenBackground, in: shape)
        .clipShape(shape)
    }

    private func row(_ type: SetType) -> some View {
        let isSelected = type == selected
        return Button {
            if isSelected {
                dismiss()
            } else {
                act { onChoose(type) }
            }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(type.displayName)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(type.explanation)
                        .scaledFont(11)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                AppIcon(.check, size: 14)
                    .foregroundStyle(Theme.Colors.brightText)
                    .opacity(isSelected ? 1 : 0)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(String(localized: type.displayName)), \(String(localized: type.explanation))"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("history.correct.type.\(type.rawValue)")
    }

    private func act(_ action: @MainActor () -> Void) {
        guard !hasActed else { return }
        hasActed = true
        dismiss()
        action()
    }
}
