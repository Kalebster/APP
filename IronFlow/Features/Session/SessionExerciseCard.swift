import SwiftUI

/// An exercise of the session, as rows of the session list drawn as one card: its name, muscle group
/// and targets with the ⋯ menu, its note, the set columns, its sets and "+ Adicionar série". The first of
/// a "bi-set" or "tri-set" has the group's label above its card. Each set is its own row, so it can be swiped: to the left to delete it, to the right to copy it (`SetSwipeRow`). A finished
/// exercise closes into one row; tapping it opens and closes it.
struct SessionExerciseCard: View {
    let performed: SessionExercise
    let sets: [SetLog]
    /// The sets done the last time, paired with the sets by type (see `LastPerformance.matched`).
    let previousSets: [PreviousSet]
    /// Its place in its "bi-set" or "tri-set"; `nil` outside a group.
    let group: ExerciseGroups.Position?
    let isCurrent: Bool
    let currentSetID: UUID?
    let isFinished: Bool
    let isClosed: Bool
    let focusedField: FocusState<SetField?>.Binding
    /// The values typed in the session's sets, kept by the screen.
    let drafts: SetDrafts
    let onToggle: @MainActor (SetLog, SetSuggestion) -> Void
    let onAddSet: @MainActor () -> Void
    /// The set whose row is open, with its button in view; the others are closed.
    let openSwipeSetID: UUID?
    /// A set row started moving.
    let onSwipeBegin: @MainActor () -> Void
    /// A set row opened (its frame, in the window's coordinates) or closed (`nil`).
    let onSwipeOpenChange: @MainActor (SetLog, CGRect?) -> Void
    /// "Apagar" or "Copiar" on a set: from its swipe, or from VoiceOver's actions.
    let onSwipeAction: @MainActor (SetLog, SetSwipe.Side) -> Void
    /// Opens the set type sheet of a set.
    let onChooseType: @MainActor (SetLog) -> Void
    let onRemoveExercise: @MainActor () -> Void
    /// "Ver exercício": opens the exercise screen; offered while the exercise exists.
    let onShowExercise: @MainActor () -> Void
    /// "Substituir exercício": opens the picker to replace it; not offered once every set is done.
    let onSwap: @MainActor () -> Void
    /// "Adicionar nota", "Editar nota" and a tap on the note: opens "Nota do exercício".
    let onNote: @MainActor () -> Void
    let onOpenOrClose: @MainActor () -> Void

    @ScaledMetric(relativeTo: .body) private var menuSide: CGFloat = 26
    @ScaledMetric(relativeTo: .body) private var doneSide: CGFloat = 24

    var body: some View {
        // A group, so the list takes each of these as its own row.
        Group {
            if let group, group.isFirst {
                ExerciseGroupLabel(position: group, bottom: 10, identifier: "session.group")
            }
            if isClosed {
                closedRow
                    .sessionCardRow(.single, isCurrent: false, group: group)
            } else {
                titleRow
                    .sessionCardRow(.top, isCurrent: isCurrent, group: group)
                let note = performed.exercise?.note
                if let note {
                    ExerciseNoteButton(note: note, top: 8, action: onNote)
                        .sessionCardRow(.middle, isCurrent: isCurrent, group: group)
                }
                if !sets.isEmpty {
                    SessionSetColumns()
                        // 10 below the note, which keeps 4 of them; 8 below the title.
                        .padding(.top, note == nil ? 8 : 10 - ExerciseNoteButton.bottom)
                        .padding(.bottom, 2)
                        .sessionCardRow(.middle, isCurrent: isCurrent, group: group)
                }
                let previousBySet = LastPerformance.matched(previousSets, to: sets.map(\.setType))
                ForEach(Array(sets.enumerated()), id: \.element.id) { index, log in
                    let previous = previousBySet[index]
                    let suggestion = LastPerformance.suggestion(
                        previous: previous,
                        targetWeightKg: log.targetWeightKg,
                        targetRepsMin: log.targetRepsMin,
                        targetRepsMax: log.targetRepsMax
                    )
                    SetSwipeRow(
                        isOpen: openSwipeSetID == log.id,
                        onBegin: onSwipeBegin,
                        onOpenChange: { (frame: CGRect?) in onSwipeOpenChange(log, frame) },
                        onAction: { (side: SetSwipe.Side) in onSwipeAction(log, side) }
                    ) {
                        SessionSetRow(
                            number: index + 1,
                            log: log,
                            previous: previous,
                            suggestion: suggestion,
                            isCurrent: log.id == currentSetID,
                            drafts: drafts,
                            focusedField: focusedField,
                            onToggle: { onToggle(log, suggestion) },
                            onChooseType: { onChooseType(log) },
                            onSwipeAction: { (side: SetSwipe.Side) in onSwipeAction(log, side) }
                        )
                    }
                    .padding(.vertical, 2)
                    .sessionCardRow(.middle, isCurrent: isCurrent, group: group)
                }
                addSetRow
                    .sessionCardRow(.bottom, isCurrent: isCurrent, group: group)
            }
        }
    }

    /// "Peito · meta 8–12 reps": the muscle group as performed, and the targets of the sets.
    private var subtitle: String {
        [String(localized: performed.muscleGroupSnapshot.displayName), SessionProgress.targetText(of: sets)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private var titleRow: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(performed.exerciseNameSnapshot)
                    .scaledFont(14, weight: .heavy)
                Text(verbatim: subtitle)
                    .scaledFont(10)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(verbatim: group?.spokenText ?? ""))
            .accessibilityAddTraits(.isHeader)

            if isFinished {
                // A finished exercise opened again closes from here.
                Button(action: onOpenOrClose) {
                    // The chevron of the closed row, turned up, as in the model.
                    roundIcon(.chevronDown, size: 14, color: Theme.Colors.dimText)
                        .rotationEffect(.degrees(180))
                }
                .buttonStyle(.plain)
                .padding(min(0, (menuSide - 44) / 2))
                .accessibilityLabel(Text("Fechar \(performed.exerciseNameSnapshot)"))
                .accessibilityIdentifier("session.exercise.close")
            }

            Menu {
                if performed.exercise != nil {
                    Button("Ver exercício", systemImage: "info.circle", action: onShowExercise)
                }
                if !isFinished {
                    swapButton
                }
                if let exercise = performed.exercise {
                    ExerciseNoteMenuItem(exercise: exercise, action: onNote)
                }
                Button("Remover do treino", systemImage: "trash", role: .destructive, action: onRemoveExercise)
            } label: {
                roundIcon(.more, size: 16, color: Theme.Colors.secondaryText)
            }
            .padding(min(0, (menuSide - 44) / 2))
            .accessibilityLabel(Text("Opções de \(performed.exerciseNameSnapshot)"))
            .accessibilityIdentifier("session.exercise.menu")
        }
        .padding(.top, 10)
        .padding(.leading, SetRowMetrics.innerPadding)
    }

    /// "Substituir exercício"; with a set done, "Nas séries que faltam" under it, as those are the sets the
    /// new exercise takes.
    @ViewBuilder
    private var swapButton: some View {
        if sets.contains(where: \.isCompleted) {
            Button(action: onSwap) {
                Label("Substituir exercício", systemImage: ExerciseSwap.menuSymbol)
                Text("Nas séries que faltam")
            }
        } else {
            Button("Substituir exercício", systemImage: ExerciseSwap.menuSymbol, action: onSwap)
        }
    }

    /// An icon in a 26-point area that answers on 44 points.
    private func roundIcon(_ icon: ImageResource, size: CGFloat, color: Color) -> some View {
        AppIcon(icon, size: size)
            .foregroundStyle(color)
            .frame(width: menuSide, height: menuSide)
            .frame(width: max(44, menuSide), height: max(44, menuSide))
            .contentShape(Rectangle())
    }

    /// "+ Adicionar série", the + next to the text as in the editor; the whole row answers, 44 points tall.
    private var addSetRow: some View {
        Button(action: onAddSet) {
            Label {
                Text("Adicionar série")
            } icon: {
                AppIcon(.plus, size: 12)
            }
            .labelStyle(TightLabelStyle(spacing: 6))
            .scaledFont(12, weight: .semibold)
            .foregroundStyle(Theme.Colors.lightAccent)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.leading, SetRowMetrics.innerPadding)
        .padding(.bottom, SessionCardSegment.gap(after: group))
        .accessibilityIdentifier("session.addSet")
    }

    /// A finished exercise in one row: the check, its name, what its working and failure sets did, "4/4"
    /// (all its sets) and the chevron.
    private var closedRow: some View {
        let done = sets.filter(\.isCompleted).count
        let summary = SessionProgress.doneSummary(of: sets)
        let doneText = sets.count == 1
            ? String(localized: "\(done) de 1 série")
            : String(localized: "\(done) de \(sets.count) séries")
        let muscleGroup = String(localized: performed.muscleGroupSnapshot.displayName)
        // Only warm-up or feeder sets: nothing after the muscle group.
        let detail = summary.isEmpty ? muscleGroup : "\(muscleGroup) · \(summary)"
        let spoken = summary.isEmpty ? doneText : "\(doneText), \(summary)"
        return Button(action: onOpenOrClose) {
            HStack(spacing: 10) {
                AppIcon(.check, size: 12)
                    .foregroundStyle(.white)
                    .frame(width: doneSide, height: doneSide)
                    .background(Color.accentColor, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(performed.exerciseNameSnapshot)
                        .scaledFont(13, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: detail)
                        .scaledFont(10)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: "\(done)/\(sets.count)")
                    .scaledFont(11, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.mediumText)
                AppIcon(.chevronDown, size: 14)
                    .foregroundStyle(Theme.Colors.dimText)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, SetRowMetrics.innerPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, SessionCardSegment.gap(after: group))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(performed.exerciseNameSnapshot), concluído: \(spoken)"))
        .accessibilityValue(Text(verbatim: group?.spokenText ?? ""))
        .accessibilityHint(Text("Mostra as séries."))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("session.exercise.done")
    }
}

/// Where a row sits in its exercise's card, so the rows of an exercise draw one card together.
enum SessionCardRowPosition {
    case top, middle, bottom, single
}

/// The part of an exercise's card behind one row: the card fill with its corners at the top or the
/// bottom, the outline of the current exercise on the card's outer edges only, and after the last row
/// the gap to the next card. In a "bi-set" or "tri-set", a line of 3 points along the card's left edge, and
/// smaller corners where a card meets the next of its group. Used by the session and by the workout editor.
struct SessionCardSegment: View {
    let position: SessionCardRowPosition
    let isCurrent: Bool
    /// The space below the card's last row.
    var bottomGap: CGFloat = SessionCardSegment.gap
    /// Its exercise's place in its group; `nil` outside one.
    var group: ExerciseGroups.Position?

    static let cornerRadius: CGFloat = 15
    /// The corners where a card meets the next of its group.
    static let groupCornerRadius: CGFloat = 6
    static let groupLineWidth: CGFloat = 3
    /// The space between two cards, below each card's last row.
    static let gap: CGFloat = 14
    /// How much closer the cards of a group are.
    private static let groupCloser: CGFloat = 4

    /// The space below the card of an exercise in the session: less when the next is of its group.
    static func gap(after group: ExerciseGroups.Position?) -> CGFloat {
        group?.isLast == false ? gap - groupCloser : gap
    }

    var body: some View {
        let isTop = position == .top || position == .single
        let isBottom = position == .bottom || position == .single
        let topRadius = !isTop ? 0 : group?.isFirst == false ? Self.groupCornerRadius : Self.cornerRadius
        let bottomRadius = !isBottom ? 0 : group?.isLast == false ? Self.groupCornerRadius : Self.cornerRadius
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: topRadius,
            bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius,
            topTrailingRadius: topRadius,
            style: .continuous
        )
        shape
            .fill(Theme.Colors.cardBackground)
            .overlay {
                if group != nil {
                    // CSS `inset 3px 0 0`: the part of the card that the same card, 3 points to the right, leaves.
                    shape.subtracting(shape.offset(x: Self.groupLineWidth))
                        .fill(Theme.Colors.exerciseGroup)
                }
            }
            .overlay {
                if isCurrent {
                    // The edges shared with the rows above and below are pushed out and clipped away.
                    shape
                        .strokeBorder(Theme.Colors.highlightLine, lineWidth: 1)
                        .padding(.top, isTop ? 0 : -2)
                        .padding(.bottom, isBottom ? 0 : -2)
                }
            }
            .clipped()
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.bottom, isBottom ? bottomGap : 0)
    }
}

extension View {
    /// A row of an exercise's card in the session list: the card's margins, no separator, and the part
    /// of the card behind it.
    func sessionCardRow(_ position: SessionCardRowPosition, isCurrent: Bool, group: ExerciseGroups.Position?) -> some View {
        cardSegmentRow(position, isCurrent: isCurrent, group: group, gap: SessionCardSegment.gap(after: group))
    }

    /// A row of an exercise's card in a list: the card's margins (`leading` and `trailing` points inside
    /// the screen margin; 8 in the session), no separator, and the part of the card behind it, with `gap`
    /// below the card's last row.
    func cardSegmentRow(
        _ position: SessionCardRowPosition,
        isCurrent: Bool = false,
        group: ExerciseGroups.Position? = nil,
        gap: CGFloat,
        leading: CGFloat = 8,
        trailing: CGFloat = 8
    ) -> some View {
        listRowInsets(EdgeInsets(
            top: 0,
            leading: Theme.Metrics.screenPadding + leading,
            bottom: 0,
            trailing: Theme.Metrics.screenPadding + trailing
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(SessionCardSegment(position: position, isCurrent: isCurrent, bottomGap: gap, group: group))
    }
}
