import SwiftUI

/// "Corrigir treino", below the title: the session's name with what the changes do, the day, the
/// duration and the note, and each exercise with a set done, with its trash button, its sets (the number in the color of
/// its type, which opens "Série N", then kg × reps and a red −) and "+ Adicionar série". A field that cannot
/// be saved is outlined in red and the reason shows below the exercises (`SessionCorrection.problem`).
///
/// Everything typed stays in `correction` until "Salvar" (`HistorySessionScreen`); nothing here reads or
/// changes the store. Corrigir never adds an exercise.
struct SessionCorrectionForm: View {
    @Binding var correction: SessionCorrection
    /// The session's name, as its detail shows it.
    let name: String
    /// The session's calendar, in the time zone it started in: the day chosen is a day of that calendar.
    let calendar: Calendar

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: Field?
    @State private var typeSheet: TypeSheetTarget?
    @State private var position = ScrollPosition()

    /// The height of the system's large title, which goes into the bar as the content moves up by it.
    private static let largeTitleHeight: CGFloat = 52

    enum Field: Hashable {
        case duration
        case note
        case weight(UUID)
        case reps(UUID)
    }

    private struct TypeSheetTarget: Identifiable {
        let id: UUID
        let exerciseID: UUID
        let number: Int
        let type: SetType
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(name) · as mudanças refazem os totais do Histórico.")
                    .scaledFont(13)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("history.correct.subtitle")
                CorrectionTimingCard(correction: $correction, calendar: calendar, focus: $focus)
                    .padding(.top, 12)
                VStack(spacing: 9) {
                    ForEach(correction.exercises) { exercise in
                        exerciseCard(exercise)
                    }
                }
                .padding(.top, correction.exercises.isEmpty ? 0 : 24)
                if let problem = correction.problem {
                    Text(verbatim: problem.message)
                        .scaledFont(13, lineHeight: 1.4)
                        .foregroundStyle(Theme.Colors.failureSet)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                        .accessibilityIdentifier("history.correct.problem")
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, Theme.Metrics.screenPadding)
            // On what scrolls, so a drag that starts in the place of the button scrolls too.
            .repeatedTapShield()
        }
        .scrollPosition($position)
        .onScrollPhaseChange { _, phase, context in
            if phase == .idle {
                finishTheTitle(context.geometry)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history.correct")
        // Out of the group above: inside it, the buttons that pass below the OK stay in front of it for VoiceOver.
        .keyboardOK(isTyping: focus != nil) {
            focus = nil
        }
        .screenBackground()
        .sheet(item: $typeSheet) { target in
            CorrectionSetTypeSheet(
                number: target.number,
                selected: target.type,
                onChoose: { type in
                    correction.setType(type, ofSet: target.id, inExercise: target.exerciseID)
                },
                onRemove: {
                    correction.removeSet(id: target.id, fromExercise: target.exerciseID)
                }
            )
        }
    }

    /// The keyboard brings the field in use up by no more than it needs. On the iPhones of 375 points that is less
    /// than the height of the large title, which stopped halfway, over "Cancelar" (iOS 27.2). The content then goes on
    /// until the title is in the bar, as when a finger lets go of it halfway.
    private func finishTheTitle(_ geometry: ScrollGeometry) {
        let hidden = geometry.contentOffset.y + geometry.contentInsets.top
        // The container is already without the insets (the bar, the keyboard and its margin).
        let furthest = geometry.contentSize.height - geometry.containerSize.height
        guard hidden > 0.5, hidden < Self.largeTitleHeight - 0.5, furthest >= Self.largeTitleHeight else { return }
        withAnimation(reduceMotion ? nil : .default) {
            position.scrollTo(y: Self.largeTitleHeight)
        }
    }

    // MARK: - Exercises

    private func exerciseCard(_ exercise: SessionCorrection.ExerciseEntry) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(verbatim: exercise.name)
                    .scaledFont(15, weight: .bold)
                    .foregroundStyle(Theme.Colors.brightText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                CorrectionRoundButton(side: 32, fill: .clear, vanishes: true) {
                    focus = nil
                    correction.removeExercise(id: exercise.id)
                } label: {
                    AppIcon(.trash, size: 16)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .accessibilityLabel(Text("Tirar \(exercise.name) do treino"))
                .accessibilityIdentifier("history.correct.removeExercise")
            }
            .frame(minHeight: 36)
            VStack(spacing: 6) {
                if !exercise.sets.isEmpty {
                    CorrectionSetColumns(showsTimes: false) {
                        columnTitle("Série")
                    } weight: {
                        columnTitle("kg")
                    } reps: {
                        columnTitle("Reps")
                    } trailing: {
                        Color.clear
                            .frame(height: 0)
                    }
                    .accessibilityHidden(true)
                }
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                    setRow(set, number: index + 1, in: exercise)
                }
            }
            Button {
                focus = nil
                correction.addSet(toExercise: exercise.id)
            } label: {
                Text("+ Adicionar série")
                    .scaledFont(14, weight: .semibold)
                    .foregroundStyle(Theme.Colors.lightAccent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PrototypeButtonStyle())
            .accessibilityLabel(Text("Adicionar série em \(exercise.name)"))
            .accessibilityIdentifier("history.correct.addSet")
        }
        .cardStyle(padding: EdgeInsets(top: 8, leading: 14, bottom: 6, trailing: 14), cornerRadius: 17)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history.correct.exercise")
    }

    /// "SÉRIE", "KG" and "REPS" above the columns: 10 bold, spaced 1.
    private func columnTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textCase(.uppercase)
            .scaledFont(10, weight: .bold)
            .tracking(1)
            .foregroundStyle(Theme.Colors.dimText)
            .lineLimit(1)
            .fixedSize()
    }

    private func setRow(_ set: SessionCorrection.SetEntry, number: Int, in exercise: SessionCorrection.ExerciseEntry) -> some View {
        CorrectionSetColumns(showsTimes: true) {
            CorrectionRoundButton(side: 28, fill: Theme.Colors.raisedControlBackground) {
                focus = nil
                typeSheet = TypeSheetTarget(id: set.id, exerciseID: exercise.id, number: number, type: set.type)
            } label: {
                Text(verbatim: "\(number)")
                    .scaledFont(13, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(set.type == .working ? Theme.Colors.secondaryText : set.type.numberColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityLabel(Text(verbatim: "\(String(localized: "Série \(number)")), \(String(localized: set.type.displayName))"))
            .accessibilityHint(Text("Troca o tipo da série ou a tira."))
            .accessibilityIdentifier("history.correct.setType")
        } weight: {
            CorrectionSetField(
                text: text(\.weightText, of: set.id, in: exercise.id),
                prompt: "0",
                isValid: set.isWeightValid,
                keyboard: .decimalPad,
                label: Text("Kg da série \(number)"),
                identifier: "history.correct.weight",
                focus: $focus,
                field: .weight(set.id)
            )
        } reps: {
            CorrectionSetField(
                text: text(\.repsText, of: set.id, in: exercise.id),
                prompt: nil,
                isValid: set.isRepsValid,
                keyboard: .numberPad,
                label: Text("Repetições da série \(number)"),
                identifier: "history.correct.reps",
                focus: $focus,
                field: .reps(set.id)
            )
        } trailing: {
            CorrectionRoundButton(side: 28, fill: Theme.Colors.failureSet.opacity(0.12), vanishes: true) {
                focus = nil
                correction.removeSet(id: set.id, fromExercise: exercise.id)
            } label: {
                AppIcon(.minus, size: 14)
                    .foregroundStyle(Theme.Colors.failureSet)
            }
            .accessibilityLabel(Text("Tirar a série \(number)"))
            .accessibilityIdentifier("history.correct.removeSet")
        }
    }

    /// A field of a set, read and written by the set's id: a set taken out or added never moves what is
    /// typed to another row.
    private func text(_ keyPath: WritableKeyPath<SessionCorrection.SetEntry, String>, of setID: UUID, in exerciseID: UUID) -> Binding<String> {
        Binding(
            get: {
                correction.exercises.first { $0.id == exerciseID }?.sets.first { $0.id == setID }?[keyPath: keyPath] ?? ""
            },
            set: { value in
                guard let exercise = correction.exercises.firstIndex(where: { $0.id == exerciseID }),
                      let set = correction.exercises[exercise].sets.firstIndex(where: { $0.id == setID }) else { return }
                correction.exercises[exercise].sets[set][keyPath: keyPath] = value
            }
        )
    }
}

/// The day, the duration and the note, in a card: "Data" with the system's date picker (never after today),
/// "Duração" with its minutes and "min", and "Nota", whose field grows with the text. With the accessibility
/// text sizes each title goes above its value, so both stay within the screen.
private struct CorrectionTimingCard: View {
    @Binding var correction: SessionCorrection
    let calendar: Calendar
    let focus: FocusState<SessionCorrectionForm.Field?>.Binding

    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 48
    @ScaledMetric(relativeTo: .body) private var durationWidth: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var durationHeight: CGFloat = 34
    @ScaledMetric(relativeTo: .subheadline) private var noteHeight: CGFloat = 40
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            row(title: "Data") {
                DatePicker(selection: day, in: ...lastDay, displayedComponents: .date) {
                    Text("Data")
                }
                .labelsHidden()
                .datePickerStyle(.compact)
                // The system's pill does not shrink: past this size the date would leave the screen.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .environment(\.calendar, calendar)
                .environment(\.timeZone, calendar.timeZone)
                .accessibilityIdentifier("history.correct.date")
            }
            separator
            row(title: "Duração") {
                HStack(spacing: 6) {
                    durationField
                    Text("min")
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            separator
            noteRow
        }
        .cardStyle(padding: EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14), cornerRadius: 17)
    }

    private var separator: some View {
        Theme.Colors.rowSeparator
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    /// "Nota" at the top of its row, beside its field.
    private var noteRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            Text("Nota")
                .scaledFont(15)
                .foregroundStyle(Theme.Colors.brightText)
                .padding(.top, 6)
                .accessibilityHidden(true)
            noteField
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
    }

    /// Two lines, growing with the text up to seven, and scrolling inside past them.
    private var noteField: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let prompt = Text("Como foi o treino?")
        return TextField(text: $correction.noteText, prompt: Text(verbatim: ""), axis: .vertical) {
            Text("Nota do treino")
        }
        .lineLimit(2...7)
        .focused(focus, equals: .note)
        .scaledFont(15, lineHeight: 20 / 15)
        .foregroundStyle(Theme.Colors.brightText)
        .overlay(alignment: .topLeading) {
            if correction.noteText.isEmpty {
                NotePrompt(prompt: prompt, size: 15, lineHeight: 20, lines: 2)
            }
        }
        // The two lines of the model: the system counts them without the space between them.
        .frame(maxWidth: .infinity, minHeight: noteHeight, alignment: .topLeading)
        .padding(.vertical, 8)
        .padding(.horizontal, 11)
        .background(Theme.Colors.setFieldBackground, in: shape)
        .overlay(shape.strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            focus.wrappedValue = .note
        }
        .noteLimit(NoteRules.sessionLimit, of: $correction.noteText)
        .accessibilityLabel(Text("Nota do treino"))
        .accessibilityHint(prompt)
        .accessibilityIdentifier("history.correct.note")
    }

    /// A title and its value: side by side, or the title above with the accessibility text sizes.
    @ViewBuilder
    private func row<Value: View>(title: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        let label = Text(title)
            .scaledFont(15)
            .foregroundStyle(Theme.Colors.brightText)
            .accessibilityHidden(true)
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                label
                value()
            }
            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
            .padding(.vertical, 10)
        } else {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 0)
                value()
            }
            .frame(minHeight: rowHeight)
        }
    }

    private var durationField: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let isValid = correction.isDurationValid
        return TextField(text: $correction.durationText, prompt: Text(verbatim: "")) {
            Text("Duração em minutos")
        }
        .keyboardType(.numberPad)
        .focused(focus, equals: .duration)
        .scaledFont(15)
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .foregroundStyle(Theme.Colors.brightText)
        .padding(.horizontal, 10)
        .frame(width: durationWidth, height: durationHeight)
        .background(Theme.Colors.setFieldBackground, in: shape)
        .overlay(shape.strokeBorder(isValid ? Theme.Colors.cardBorder : Theme.Colors.failureSet, lineWidth: isValid ? 1 : 2))
        .contentShape(Rectangle())
        .onTapGesture {
            focus.wrappedValue = .duration
        }
        // 44 points of touch, within its row.
        .answersAround(above: max(0, 44 - durationHeight) / 2, below: max(0, 44 - durationHeight) / 2) {
            focus.wrappedValue = .duration
        }
        .accessibilityLabel(Text("Duração em minutos"))
        .accessibilityValue(Text(verbatim: isValid ? correction.durationText : String(localized: "\(correction.durationText), inválido")))
        .accessibilityIdentifier("history.correct.duration")
    }

    /// The end of today, in the session's calendar: no day after it can be chosen.
    private var lastDay: Date {
        let now = AppClock.now
        return calendar.dateInterval(of: .day, for: now).map { $0.end.addingTimeInterval(-1) } ?? now
    }

    /// The day chosen, as a date of the session's calendar; choosing one keeps its day only.
    private var day: Binding<Date> {
        Binding(
            get: {
                TrainingDay.date(forKey: correction.dayKey, calendar: calendar) ?? correction.original.startedAt
            },
            set: { date in
                correction.dayKey = TrainingDay.key(for: date, calendar: calendar)
            }
        )
    }
}

/// The columns of a set and of their titles, as in the prototype: 32 for the number, kg and reps sharing the
/// rest, 14 for the "×" between them and 32 for the −, 8 apart. They grow with the text. With the
/// accessibility text sizes the five columns do not fit the screen, as in the session's sets: the number
/// and the − on a first line, kg × reps sharing the second; the titles only "KG" and "REPS", above it.
private struct CorrectionSetColumns<Number: View, Weight: View, Reps: View, Trailing: View>: View {
    /// A set, with the "×" between kg and reps; the titles have neither the "×" nor a first line.
    let showsTimes: Bool
    @ViewBuilder let number: Number
    @ViewBuilder let weight: Weight
    @ViewBuilder let reps: Reps
    @ViewBuilder let trailing: Trailing

    @ScaledMetric(relativeTo: .caption) private var side: CGFloat = 32
    @ScaledMetric(relativeTo: .caption) private var timesWidth: CGFloat = 14
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 6) {
                if showsTimes {
                    HStack(spacing: 8) {
                        number
                            .frame(width: side)
                        Spacer(minLength: 0)
                        trailing
                            .frame(width: side)
                    }
                }
                HStack(spacing: 8) {
                    weight
                        .frame(maxWidth: .infinity)
                    times
                    reps
                        .frame(maxWidth: .infinity)
                }
            }
        } else {
            HStack(spacing: 8) {
                number
                    .frame(width: side)
                weight
                    .frame(maxWidth: .infinity)
                times
                reps
                    .frame(maxWidth: .infinity)
                trailing
                    .frame(width: side)
            }
        }
    }

    private var times: some View {
        Text(verbatim: "×")
            .scaledFont(13)
            .foregroundStyle(Theme.Colors.secondaryText)
            .frame(width: timesWidth)
            .opacity(showsTimes ? 1 : 0)
            .accessibilityHidden(true)
    }
}

/// A field of a set: 38 high, corners of 10, the value centered in 16 semibold; outlined in red, 2 points,
/// when it cannot be saved.
private struct CorrectionSetField: View {
    @Binding var text: String
    let prompt: String?
    let isValid: Bool
    let keyboard: UIKeyboardType
    let label: Text
    let identifier: String
    let focus: FocusState<SessionCorrectionForm.Field?>.Binding
    let field: SessionCorrectionForm.Field

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 38

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        TextField(text: $text, prompt: prompt.map { Text(verbatim: $0).foregroundStyle(Theme.Colors.suggestionText) }) {
            label
        }
        .keyboardType(keyboard)
        .focused(focus, equals: field)
        .scaledFont(16, weight: .semibold)
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .foregroundStyle(Theme.Colors.brightText)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, minHeight: height)
        .background(Theme.Colors.setFieldBackground, in: shape)
        .overlay(shape.strokeBorder(isValid ? Theme.Colors.cardBorder : Theme.Colors.failureSet, lineWidth: isValid ? 1 : 2))
        // The whole fill gives the field the focus, not only the text in its middle.
        .contentShape(Rectangle())
        .onTapGesture {
            focus.wrappedValue = field
        }
        // 44 points of touch: half of the 6 between the rows, above and below.
        .answersAround(above: max(0, 44 - height) / 2, below: max(0, 44 - height) / 2) {
            focus.wrappedValue = field
        }
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: isValid ? text : String(localized: "\(text), inválido")))
        .accessibilityIdentifier(identifier)
    }
}

/// A round button of `side` points on `fill` (the set's number, the −, the trash) that answers 44 points to
/// the touch, around it, without taking more room. The − and the trash leave with what they take out, and
/// those of the next set or exercise come to their place (`VanishingButton`).
private struct CorrectionRoundButton<Label: View>: View {
    let fill: Color
    let vanishes: Bool
    let action: @MainActor () -> Void
    let label: Label
    @ScaledMetric private var side: CGFloat

    init(
        side: CGFloat,
        fill: Color,
        vanishes: Bool = false,
        action: @escaping @MainActor () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        _side = ScaledMetric(wrappedValue: side, relativeTo: .caption)
        self.fill = fill
        self.vanishes = vanishes
        self.action = action
        self.label = label()
    }

    var body: some View {
        let extra = max(0, (44 - side) / 2)
        Group {
            if vanishes {
                VanishingButton(action: action) { face(extra: extra) }
            } else {
                Button(action: action) { face(extra: extra) }
            }
        }
        .buttonStyle(PrototypeButtonStyle())
        .padding(-extra)
    }

    private func face(extra: CGFloat) -> some View {
        label
            .frame(width: side, height: side)
            .background(fill, in: Circle())
            .padding(extra)
            .contentShape(Rectangle())
    }
}
