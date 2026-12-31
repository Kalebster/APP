import SwiftUI
import UIKit

/// The space between two exercise cards of the workout editor, below each card's last row.
let editorCardGap: CGFloat = 12
/// The space below the card of an exercise in the editor: less when the next is of its group.
func editorCardGap(after group: ExerciseGroups.Position?) -> CGFloat {
    group?.isLast == false ? 6 : editorCardGap
}
/// The margin inside an exercise card of the workout editor, as in the model: 4 more than the session's
/// 8, so the icon starts 12 after the card's edge, the set number 14, and the last field ends 12 before
/// its right edge.
let editorCardInset: CGFloat = 12

/// The first row of an exercise card in the workout editor: the equipment icon (the 4 squares of "Outro"
/// for an exercise of the user's own without one), the name, "Grupo · Foco", "Arquivado" when the exercise was archived, and the ⋯ menu with
/// "Ver exercício", "Substituir exercício", "Ordenar exercícios", "Juntar com o próximo", "Separar do grupo",
/// "Adicionar nota" and "Remover do treino". The question before removing opens from
/// the ⋯ itself, so it points to the exercise it is about.
struct EditorExerciseHeader: View {
    let item: WorkoutExercise
    let canReorder: Bool
    /// Its place in its "bi-set" or "tri-set"; `nil` outside a group.
    let group: ExerciseGroups.Position?
    /// "Juntar com o próximo".
    let joinOption: ExerciseGroups.JoinOption
    /// Whether the question "Remover … ?" is open for this exercise.
    @Binding var isConfirmingRemoval: Bool
    /// The exercise's name in the question, taken when it was asked.
    let removalName: String
    /// "Ver exercício": opens the exercise screen; offered while the exercise exists.
    let onShowExercise: @MainActor () -> Void
    /// "Substituir exercício": opens the picker to replace it.
    let onSwap: @MainActor () -> Void
    let onReorder: @MainActor () -> Void
    let onJoin: @MainActor () -> Void
    /// "Separar do grupo", offered in a group.
    let onSplit: @MainActor () -> Void
    /// "Adicionar nota" or "Editar nota": opens "Nota do exercício".
    let onNote: @MainActor () -> Void
    /// Asks before removing: sets `isConfirmingRemoval`.
    let onRemove: @MainActor () -> Void
    /// Removes the exercise, once confirmed.
    let onConfirmRemoval: @MainActor () -> Void
    /// "Ordenar segurando": half a second on the icon and the name lifts the exercise.
    let hold: EditorHoldGesture

    @ScaledMetric(relativeTo: .body) private var menuSide: CGFloat = 30

    var body: some View {
        let exercise = item.exercise
        let entry = EditorExerciseInfo.libraryEntry(of: exercise)
        HStack(spacing: 10) {
            // The top of the card that a touch and hold lifts: everything but the ⋯.
            HStack(spacing: 10) {
                EditorExerciseTile(exercise: exercise)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: EditorExerciseInfo.name(of: exercise))
                        .scaledFont(14, weight: .heavy)
                        .fixedSize(horizontal: false, vertical: true)
                    if let exercise {
                        Text(EditorExerciseInfo.detail(group: exercise.muscleGroup, focus: entry?.focus))
                            .scaledFont(10)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if exercise?.isArchived == true {
                    Text("Arquivado")
                        .scaledFont(10, weight: .semibold)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Theme.Colors.unplannedDayBackground, in: Capsule())
                }
            }
            .contentShape(Rectangle())
            .gesture(hold)
            Menu {
                if exercise != nil {
                    Button("Ver exercício", systemImage: "info.circle", action: onShowExercise)
                }
                Button("Substituir exercício", systemImage: ExerciseSwap.menuSymbol, action: onSwap)
                if canReorder {
                    Button("Ordenar exercícios", systemImage: "arrow.up.arrow.down", action: onReorder)
                }
                groupItems
                if let exercise {
                    ExerciseNoteMenuItem(exercise: exercise, action: onNote)
                }
                Button("Remover do treino", systemImage: "trash", role: .destructive, action: onRemove)
            } label: {
                AppIcon(.more, size: 16)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .frame(width: menuSide, height: menuSide)
                    .frame(width: max(44, menuSide), height: max(44, menuSide))
                    .contentShape(Rectangle())
            }
            .padding(min(0, (menuSide - 44) / 2))
            .accessibilityLabel(Text("Opções de \(EditorExerciseInfo.name(of: exercise))"))
            .accessibilityIdentifier("workout.exercise.menu")
            // On the ⋯ itself, so the confirmation points to the exercise it came from.
            .confirmationDialog(
                Text("Remover \(removalName)?"),
                isPresented: $isConfirmingRemoval,
                titleVisibility: .visible
            ) {
                Button("Remover do treino", role: .destructive, action: onConfirmRemoval)
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("As séries planejadas dele também saem deste treino. O histórico não muda.")
            }
        }
        .padding(.top, 10)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout.exercise")
        .accessibilityLabel(Text(verbatim: EditorExerciseInfo.accessibilityText(of: item, group: group)))
    }

    /// "Juntar com o próximo", disabled with "Até 3 exercícios juntos" under it when the group would be larger,
    /// and "Separar do grupo".
    @ViewBuilder
    private var groupItems: some View {
        switch joinOption {
        case .none:
            EmptyView()
        case .available:
            Button("Juntar com o próximo", systemImage: "link", action: onJoin)
        case .full:
            Button(action: onJoin) {
                Label("Juntar com o próximo", systemImage: "link")
                Text("Até \(ExerciseGroups.maximumSize) exercícios juntos")
            }
            .disabled(true)
        }
        if group != nil {
            Button("Separar do grupo", systemImage: "personalhotspot.slash", action: onSplit)
        }
    }
}

/// The equipment icon in light gray on the dark gray square: the library's, the one an exercise of the
/// user's own chose (the 4 squares of "Outro" without one), or the dumbbells for an exercise that no longer
/// exists. 32 points at the default text size; it grows with the
/// text up to the largest standard size and stops there, so with the accessibility sizes the exercise's
/// name keeps the room it needs beside it.
struct EditorExerciseTile: View {
    let exercise: Exercise?

    var body: some View {
        Square(exercise: exercise, equipment: exercise.flatMap(DefaultExerciseMuscles.equipment(of:)))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
    }

    /// The tile itself. Its sizes follow the text size it is given, which the tile limits above.
    private struct Square: View {
        let exercise: Exercise?
        let equipment: Equipment?

        @ScaledMetric(relativeTo: .body) private var side: CGFloat = 32
        @ScaledMetric(relativeTo: .body) private var iconSide: CGFloat = 17

        var body: some View {
            Group {
                if exercise != nil {
                    EquipmentIcon(equipment: equipment)
                        .frame(width: iconSide, height: iconSide)
                } else {
                    Image(.eqHalteres)
                        .renderingMode(.template)
                        .resizable()
                        .frame(width: iconSide, height: iconSide)
                }
            }
            .foregroundStyle(Theme.Colors.lightAccent)
            .frame(width: side, height: side)
            .background(Theme.Colors.iconTileBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
    }
}

/// What the editor shows about an exercise of the workout. Pure logic.
enum EditorExerciseInfo {
    /// The built-in exercise's library entry, for its equipment and focus; `nil` for a custom exercise.
    static func libraryEntry(of exercise: Exercise?) -> DefaultExercise? {
        guard let exercise, !exercise.isCustom, let key = exercise.libraryKey else { return nil }
        return DefaultExerciseLibrary.byKey[key]
    }

    /// The exercise's name, or "Exercício removido" once it was deleted.
    static func name(of exercise: Exercise?) -> String {
        exercise?.name ?? String(localized: "Exercício removido")
    }

    /// "Peito" in gray and " · Peitoral médio" darker; only the group without a focus.
    static func detail(group: MuscleGroup, focus: String?) -> AttributedString {
        var text = AttributedString(String(localized: group.displayName))
        text.foregroundColor = Theme.Colors.secondaryText
        if let focus {
            var focusText = AttributedString(" · \(focus)")
            focusText.foregroundColor = Theme.Colors.dimText
            text += focusText
        }
        return text
    }

    /// "Supino Reto com Barra, Peito, Peitoral médio, 5 séries"; "Arquivado" when it was archived, and
    /// "Bi-set, 1 de 2" in a group.
    static func accessibilityText(of item: WorkoutExercise, group: ExerciseGroups.Position? = nil) -> String {
        var parts = [name(of: item.exercise)]
        if let exercise = item.exercise {
            parts.append(String(localized: exercise.muscleGroup.displayName))
            if let focus = libraryEntry(of: exercise)?.focus {
                parts.append(focus)
            }
            if exercise.isArchived {
                parts.append(String(localized: "Arquivado"))
            }
        }
        parts.append(setCountText(item.plannedSets.count))
        if let group {
            parts.append(group.spokenText)
        }
        return parts.joined(separator: ", ")
    }

    /// "5 séries", "1 série".
    static func setCountText(_ count: Int) -> String {
        String(localized: "\(count) séries")
    }
}

/// Column widths of the planned set rows and their header, in points of the default text size; they
/// grow with the text. The load and the repetitions share the rest of the row.
enum PlannedSetRowMetrics {
    static let numberWidth: CGFloat = 30
    static let spacing: CGFloat = 6
}

/// The header of the planned set columns: "#", "KG" and "REPS". With the accessibility text sizes only
/// "KG", since the repetitions go to a second line.
struct PlannedSetColumns: View {
    /// Whether the exercise's note is above them, which is nearer than its header.
    let isBelowNote: Bool

    @ScaledMetric(relativeTo: .caption) private var numberWidth = PlannedSetRowMetrics.numberWidth
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: PlannedSetRowMetrics.spacing) {
            Text(verbatim: "#")
                .frame(width: numberWidth)
            Text(verbatim: "kg")
                .frame(maxWidth: .infinity)
            if !dynamicTypeSize.isAccessibilitySize {
                Text("Reps")
                    .frame(maxWidth: .infinity)
            }
        }
        .scaledFont(8, weight: .bold)
        .tracking(1)
        .textCase(.uppercase)
        .foregroundStyle(Theme.Colors.futureDayText)
        .lineLimit(1)
        // 7 below the exercise's header, or 5 below its note, and 6 above the first field, as in the model.
        .padding(.top, isBelowNote ? 5 - ExerciseNoteButton.bottom : 7)
        .padding(.bottom, 3)
        .accessibilityHidden(true)
    }
}

/// One planned set in the editor: its number in the colors of its type (a tap opens the set type sheet),
/// the load and the repetitions, minimum "a" maximum. In one line, or in two with the accessibility
/// text sizes; with a rest of its own, "Descanso 3:00" below them. The typed values are kept by the editor
/// (`text`), never here.
///
/// 39 points from one set to the next leave no room for 44 to the touch, so all of the space answers: a field takes
/// the 3 points above it and the 4 below; "Descanso 3:00", the 34 between two fields.
struct PlannedSetRow: View {
    let number: Int
    let plannedSet: PlannedSet
    /// Whether the set above has a rest of its own, whose line answers down to this set's fields.
    let isBelowRestLine: Bool
    /// Whether "+ Adicionar série", which answers on its own 44 points, comes below.
    let isLast: Bool
    let text: @MainActor (PlannedSetField) -> Binding<String>
    let focusedField: FocusState<PlannedSetField?>.Binding
    let onChooseType: @MainActor () -> Void
    /// Opens "Descanso depois da série N", from the line of a set with its own rest.
    let onChooseRest: @MainActor () -> Void

    @ScaledMetric(relativeTo: .caption) private var numberWidth = PlannedSetRowMetrics.numberWidth
    @ScaledMetric(relativeTo: .body) private var fieldHeight: CGFloat = 32
    @ScaledMetric(relativeTo: .caption) private var restHeight: CGFloat = 24
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let hasRestLine = plannedSet.restSeconds != nil
        return VStack(spacing: 0) {
            values
            if let seconds = plannedSet.restSeconds {
                restLine(seconds)
                    .zIndex(-1)
            }
        }
        // 39 from one set to the next, as in the model: the field of 32, 2 above and below it, and the 3
        // between the rows of the card. Those 3 are in the row of a rest line above, which answers there: a touch
        // never goes from a row to the next.
        .padding(.top, spaceAbove)
        .padding(.bottom, hasRestLine ? spaceBelowRestLine : 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout.set")
    }

    private var spaceAbove: CGFloat { isBelowRestLine ? 0 : 3 }

    private var spaceBelowRestLine: CGFloat { isLast ? 4 : 7 }

    /// "⏱ Descanso 3:00" or "⏱ Sem timer depois desta série", 3 below the fields and 7 above the next ones, as in
    /// the model. It answers on all of that; behind the fields too, which answer where both are.
    private func restLine(_ seconds: Int) -> some View {
        Button(action: onChooseRest) {
            HStack(spacing: 5) {
                AppIcon(.clock, size: 12)
                Text(verbatim: OwnRest.tagText(seconds))
                    .scaledFont(12)
                    .monospacedDigit()
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(Theme.Colors.secondaryText)
            .frame(maxWidth: .infinity, minHeight: restHeight, alignment: .leading)
            // 52 from the card's edge: the number's column and the space after it.
            .padding(.leading, numberWidth + PlannedSetRowMetrics.spacing + 4)
            .padding(.top, 3 + 13)
            .padding(.bottom, spaceBelowRestLine)
            .contentShape(Rectangle())
        }
        .buttonStyle(PrototypeButtonStyle())
        .padding(.top, -13)
        .padding(.bottom, -spaceBelowRestLine)
        .accessibilityLabel(Text("Série \(number): descanso \(RestDuration.spokenText(seconds))"))
        .accessibilityHint(Text("Toque para mudar"))
        .accessibilityIdentifier("workout.set.rest")
    }

    private var values: some View {
        let id = plannedSet.id
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: PlannedSetRowMetrics.spacing) {
                    HStack(spacing: PlannedSetRowMetrics.spacing) {
                        numberButton
                        field(.weight(id), prompt: "kg", keyboard: .decimalPad, label: Text("Carga da série \(number)"), identifier: "workout.set.weight")
                    }
                    HStack(spacing: PlannedSetRowMetrics.spacing) {
                        Color.clear
                            .frame(width: numberWidth, height: 1)
                        reps
                    }
                }
            } else {
                HStack(spacing: PlannedSetRowMetrics.spacing) {
                    numberButton
                    field(.weight(id), prompt: "kg", keyboard: .decimalPad, label: Text("Carga da série \(number)"), identifier: "workout.set.weight")
                    reps
                }
            }
        }
    }

    /// The number in the colors of the set's type; a tap opens the set type sheet. It answers on 44 points, wider
    /// than its column.
    private var numberButton: some View {
        Button(action: onChooseType) {
            SetNumberSquare(number: number, type: plannedSet.setType, side: 26, fontSize: 12)
                .frame(width: max(44, numberWidth))
                .frame(minHeight: max(44, fieldHeight))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, min(0, (fieldHeight - 44) / 2))
        .padding(.horizontal, min(0, (numberWidth - 44) / 2))
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Série \(number)")), \(String(localized: plannedSet.setType.displayName))"))
        .accessibilityHint(Text("Escolhe o tipo da série ou a remove."))
        .accessibilityIdentifier("workout.set.type")
    }

    /// Minimum "a" maximum.
    private var reps: some View {
        let id = plannedSet.id
        return HStack(spacing: 4) {
            field(.repsMin(id), prompt: String(localized: "mín"), keyboard: .numberPad, label: Text("Mínimo de repetições da série \(number)"), identifier: "workout.set.min")
            Text("a")
                .scaledFont(11)
                .foregroundStyle(Theme.Colors.dimText)
                .accessibilityHidden(true)
            field(.repsMax(id), prompt: String(localized: "máx"), keyboard: .numberPad, label: Text("Máximo de repetições da série \(number)"), identifier: "workout.set.max")
        }
        .frame(maxWidth: .infinity)
    }

    private func field(_ field: PlannedSetField, prompt: String, keyboard: UIKeyboardType, label: Text, identifier: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return TextField(text: text(field), prompt: Text(verbatim: prompt).foregroundStyle(Theme.Colors.suggestionText)) {
            label
        }
            .keyboardType(keyboard)
            .focused(focusedField, equals: field)
            .scaledFont(14, weight: .bold)
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.Colors.brightText)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: fieldHeight)
            .background(Theme.Colors.setFieldBackground, in: shape)
            // The whole fill answers: a tap beside the text (the padding, above and below it) gives the
            // field the focus. A rectangle, as in the session's fields: with the fill's rounded shape,
            // the last 4 points on the right gave the focus to the next field (measured).
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField.wrappedValue = field
            }
            // In one line only: in two, the fields are taller than 44.
            .answersAround(
                above: dynamicTypeSize.isAccessibilitySize ? 0 : spaceAbove,
                below: dynamicTypeSize.isAccessibilitySize || plannedSet.restSeconds != nil ? 0 : 4
            ) {
                focusedField.wrappedValue = field
            }
            .accessibilityLabel(label)
            .accessibilityIdentifier(identifier)
    }
}

/// The last row of an exercise card: "+ Adicionar série", a copy of the last set, and on the right the
/// exercise's rest ("Descanso 1:30"), which opens "Descanso entre séries". The + sits next to the text,
/// and both answer 44 points tall: the card ends 41 below the last set, as in the model, and the touch
/// area goes on 3 points into the space below the card.
struct EditorAddSetRow: View {
    let restSeconds: Int
    /// The space from the card to the next one (`editorCardGap(after:)`).
    let gap: CGFloat
    /// Whether the rest was just chosen: its capsule shows a light gray outline for a moment.
    let isRestHighlighted: Bool
    let onRest: @MainActor () -> Void
    let action: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Side by side; with the accessibility text sizes, which leave no room for both, one below the other.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            addButton
            RestCapsuleButton(seconds: restSeconds, isHighlighted: isRestHighlighted, action: onRest)
                .padding(.bottom, 6)
        }
        // The card ends 3 points above the touch area's end.
        .padding(.bottom, gap - 3)
    }

    private var addButton: some View {
        Button(action: action) {
            Label {
                Text("Adicionar série")
            } icon: {
                AppIcon(.plus, size: 12)
            }
            .labelStyle(TightLabelStyle(spacing: 6))
            .scaledFont(12, weight: .semibold)
            .foregroundStyle(Theme.Colors.lightAccent)
            // The text 23 below the last set's field and the card's end 22 below the text's middle.
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("workout.addSet")
    }
}

/// "⏱ Descanso 1:30" (or "Sem timer" in gray), a capsule 28 points tall at the default text size that
/// answers on 44. After a new rest is chosen it shows a light gray outline for 0,9 s (set by the editor;
/// without the fade when Reduce Motion is on).
struct RestCapsuleButton: View {
    let seconds: Int
    let isHighlighted: Bool
    let action: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 28

    var body: some View {
        let hasTimer = seconds > 0
        Button(action: action) {
            Label {
                Text(verbatim: hasTimer
                    ? String(localized: "Descanso \(RestDuration.text(seconds))")
                    : RestDuration.text(seconds))
            } icon: {
                AppIcon(.clock, size: 12)
            }
            .labelStyle(TightLabelStyle(spacing: 5))
            .scaledFont(12, weight: .bold)
            .monospacedDigit()
            .lineLimit(1)
            // Only at the largest text size on the narrowest iPhones, where it is some points wider than the card.
            .minimumScaleFactor(0.75)
            .foregroundStyle(hasTimer ? Theme.Colors.mediumText : Theme.Colors.dimText)
            .padding(.horizontal, 11)
            .frame(minHeight: height)
            .background(Theme.Colors.unplannedDayBackground, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(Theme.Colors.lightAccent, lineWidth: 1)
                    .opacity(isHighlighted ? 1 : 0)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isHighlighted)
            .padding(.vertical, max(0, 44 - height) / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -max(0, 44 - height) / 2)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        .accessibilityLabel(Text(verbatim: String(localized: "Descanso entre séries: \(RestDuration.spokenText(seconds))")))
        .accessibilityHint(Text("Toque para mudar"))
        .accessibilityIdentifier("workout.rest")
    }
}

/// An exercise while the exercises are reordered: its icon, its name, how many sets it has, and ↑ ↓,
/// as in the model. The ↑ of the first and the ↓ of the last are unavailable. The list also moves the
/// row with a touch and hold anywhere on it, without the iOS drag handle.
struct EditorOrderingRow: View {
    let item: WorkoutExercise
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onMoveUp: @MainActor () -> Void
    let onMoveDown: @MainActor () -> Void

    var body: some View {
        let exercise = item.exercise
        let name = EditorExerciseInfo.name(of: exercise)
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                EditorExerciseTile(exercise: exercise)
                // 1 between the name and the count, as in the model.
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: name)
                        .scaledFont(14, weight: .heavy)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: EditorExerciseInfo.setCountText(item.plannedSets.count))
                        .scaledFont(11)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(name), \(EditorExerciseInfo.setCountText(item.plannedSets.count))"))
            .accessibilityIdentifier("workout.ordering.exercise")

            EditorOrderingButton(
                icon: .menuArrowUp,
                label: Text("Subir \(name)"),
                identifier: "workout.ordering.up",
                isEnabled: canMoveUp,
                action: onMoveUp
            )
            EditorOrderingButton(
                icon: .menuArrowDown,
                label: Text("Descer \(name)"),
                identifier: "workout.ordering.down",
                isEnabled: canMoveDown,
                action: onMoveDown
            )
        }
        .padding(.vertical, 8)
    }
}

/// ↑ or ↓ of an exercise being reordered: a 36-point square, its 18-point arrow, answering on 44 points.
/// It grows with the text up to the largest standard size, like the exercise's tile.
private struct EditorOrderingButton: View {
    let icon: ImageResource
    let label: Text
    let identifier: String
    let isEnabled: Bool
    let action: @MainActor () -> Void

    var body: some View {
        Square(icon: icon, label: label, identifier: identifier, isEnabled: isEnabled, action: action)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private struct Square: View {
        let icon: ImageResource
        let label: Text
        let identifier: String
        let isEnabled: Bool
        let action: @MainActor () -> Void

        @ScaledMetric(relativeTo: .body) private var side: CGFloat = 36

        var body: some View {
            let touchExtra = max(0, 44 - side) / 2
            Button(action: action) {
                AppIcon(icon, size: 18, relativeTo: .body)
                    .foregroundStyle(Theme.Colors.mediumText)
                    .frame(width: side, height: side)
                    .background(Theme.Colors.unplannedDayBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .opacity(isEnabled ? 1 : 0.35)
                    .padding(touchExtra)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isEnabled)
            .padding(-touchExtra)
            .accessibilityLabel(label)
            .accessibilityIdentifier(identifier)
        }
    }
}

/// A new workout without exercises: "Nenhum exercício ainda" and "+ Adicionar exercícios".
struct EditorEmptyCard: View {
    let onAdd: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text("Nenhum exercício ainda")
                .scaledFont(15, weight: .bold)
            Text("Adicione os exercícios deste treino.")
                .scaledFont(12)
                .foregroundStyle(Theme.Colors.secondaryText)
            Button(action: onAdd) {
                HStack(spacing: 6) {
                    AppIcon(.plus, size: 12)
                    Text("Adicionar exercícios")
                }
                .scaledFont(13, weight: .bold)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .padding(.horizontal, 18)
                .frame(minHeight: 40)
                .background(Theme.Colors.primaryButton, in: Capsule())
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // 8 below the text, as in the model, with the 2 points of the 44-point touch area.
            .padding(.top, 6)
            .accessibilityIdentifier("workout.addExercises")
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .padding(.horizontal, 16)
        .background(Theme.Colors.cardBackground, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout.empty")
    }
}
