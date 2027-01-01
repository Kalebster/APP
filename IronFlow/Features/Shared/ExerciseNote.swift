import SwiftUI

/// The note of an exercise below its name, in the workout editor and in the session in progress: at most 2
/// lines, beside a small sheet of paper, on a dark fill. A tap opens "Nota do exercício".
struct ExerciseNoteButton: View {
    let note: String
    /// The space from the row above to the note; it answers to the touch too, up to 8 points.
    let top: CGFloat
    let action: @MainActor () -> Void

    @ScaledMetric(relativeTo: .footnote) private var height: CGFloat = 32

    var body: some View {
        let touchTop = min(8, top)
        Button(action: action) {
            HStack(alignment: .top, spacing: 6) {
                AppIcon(.note, size: 12, relativeTo: .footnote)
                    .foregroundStyle(Theme.Colors.dimText)
                    .padding(.top, 3)
                Text(verbatim: note)
                    .scaledFont(13, lineHeight: 18 / 13)
                    .foregroundStyle(Theme.Colors.highlightSecondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 10)
            .frame(minHeight: height, alignment: .top)
            .background(Theme.Colors.unplannedDayBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.top, touchTop)
            .padding(.bottom, Self.bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(PrototypeButtonStyle())
        .padding(.top, top - touchTop)
        .accessibilityLabel(Text("Nota do exercício: \(note)"))
        .accessibilityHint(Text("Toque para editar"))
        .accessibilityIdentifier("exercise.note")
    }

    /// The space below the note inside its row; the columns of the sets come after it.
    static let bottom: CGFloat = 4
}

/// The exercise whose "Nota do exercício" is open, with its name and its note taken when it opened.
struct ExerciseNoteTarget: Identifiable {
    let exercise: Exercise
    let name: String
    let note: String?

    var id: UUID { exercise.id }

    init(_ exercise: Exercise, name: String) {
        self.exercise = exercise
        self.name = name
        note = exercise.note
    }
}

/// "Adicionar nota" or "Editar nota", in the ⋯ of an exercise.
struct ExerciseNoteMenuItem: View {
    let exercise: Exercise
    let action: @MainActor () -> Void

    var body: some View {
        Button(exercise.note == nil ? "Adicionar nota" : "Editar nota", systemImage: "note.text", action: action)
    }
}

/// "Nota do exercício": the note shown in every workout with the exercise, up to 200 letters, with the
/// keyboard already open and what was typed counted. "Salvar" with the field empty erases it. `onSave`
/// receives the text; when it throws, the sheet stays open with the error below the field. "Salvar" and
/// "Apagar nota" act once, even when tapped twice. With the text changed, dragging the sheet down asks "Descartar
/// a nota?"; "Cancelar" closes it at once.
struct ExerciseNoteSheet: View {
    let name: String
    /// Whether the exercise has a note, which "Apagar nota" erases.
    let hasNote: Bool
    let onSave: @MainActor (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var errorMessage: String?
    @State private var hasActed = false
    @State private var isConfirmingDiscard = false
    /// The note when the sheet opened.
    private let initialText: String

    init(_ target: ExerciseNoteTarget, onSave: @escaping @MainActor (String) throws -> Void) {
        name = target.name
        hasNote = target.note != nil
        self.onSave = onSave
        initialText = target.note ?? ""
        _text = State(initialValue: initialText)
    }

    /// Whether there is something typed to lose.
    private var isChanged: Bool { text != initialText && !hasActed }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(Text("Nota do exercício"), explanation: explanation, explanationIdentifier: "note.explanation")
                VStack(alignment: .trailing, spacing: 2) {
                    NoteField(
                        text: $text,
                        prompt: Text("Ex.: banco no furo 4, pegada fechada"),
                        label: Text("Nota do exercício"),
                        lines: 3,
                        limit: NoteRules.exerciseLimit,
                        opensKeyboard: true,
                        identifier: "note.field"
                    )
                    Text(verbatim: "\(count)/\(NoteRules.exerciseLimit)")
                        .scaledFont(12)
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityLabel(Text("\(count) de \(NoteRules.exerciseLimit) letras"))
                        .accessibilityIdentifier("note.count")
                }
                if let errorMessage {
                    Text(verbatim: errorMessage)
                        .scaledFont(13, lineHeight: 1.4)
                        .foregroundStyle(Theme.Colors.failureSet)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("note.error")
                }
            }
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                SheetButton(Text("Salvar"), kind: .primary) {
                    save(text)
                }
                .accessibilityIdentifier("note.save")
                if hasNote {
                    SheetButton(Text("Apagar nota"), kind: .destructive) {
                        save("")
                    }
                    .accessibilityIdentifier("note.delete")
                }
                SheetButton(Text("Cancelar"), kind: .secondary) {
                    dismiss()
                }
                .accessibilityIdentifier("note.cancel")
            }
            .sheetButtonBar()
            // The keyboard is open here: at the largest text sizes the buttons left no room for the field.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .holdsSheet(isChanged) {
            isConfirmingDiscard = true
        }
        .confirmationDialog(Text("Descartar a nota?"), isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Descartar", role: .destructive) {
                hasActed = true
                dismiss()
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    /// The letters of the note, without the ones about to leave the field (see `noteLimit`).
    private var count: Int {
        min(text.count, NoteRules.exerciseLimit)
    }

    /// "Supino Reto (Barra)" and, below it, "Aparece neste exercício em todos os treinos."
    private var explanation: Text {
        let title = Text(verbatim: name).bold().foregroundStyle(Theme.Colors.brightText)
        return Text("\(title)\nAparece neste exercício em todos os treinos.")
    }

    private func save(_ note: String) {
        guard !hasActed else { return }
        do {
            try onSave(note)
            hasActed = true
            dismiss()
        } catch {
            let message = UserFacingError.message(for: error)
            errorMessage = message
            AccessibilityNotification.Announcement(message).post()
        }
    }

    /// The notice once saved: "Nota salva", "Nota apagada", or "Nada salvo" for an empty note over none.
    static func notice(before: String?, after: String?) -> String {
        if after != nil { return String(localized: "Nota salva") }
        return before == nil ? String(localized: "Nada salvo") : String(localized: "Nota apagada")
    }
}

/// The field of a note: `lines` tall, scrolling inside past them, on the field's dark fill, its border in the
/// accent color while typing. It takes `limit` characters and nothing after them.
///
/// A `TextEditor`: a `TextField` of many lines counts its lines without the space between them, so with `lines`
/// lines it cut the top of the first.
struct NoteField: View {
    @Binding var text: String
    let prompt: Text
    let label: Text
    let lines: Int
    let limit: Int
    let opensKeyboard: Bool
    let identifier: String
    /// Told whether the field is in use, for a screen that changes with it.
    var isTyping: Binding<Bool>?

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .callout) private var lineHeight: CGFloat = 22

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        TextEditor(text: $text)
            .scaledFont(16, lineHeight: 22 / 16)
            .foregroundStyle(Theme.Colors.brightText)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .noteLimit(limit, of: $text)
            .accessibilityLabel(label)
            .accessibilityHint(prompt)
            .accessibilityIdentifier(identifier)
            // The text 11 from the top and 13 from the sides: the editor keeps 8 and 5 of its own.
            .padding(.top, 3)
            .padding(.horizontal, 8)
            .frame(height: lineHeight * CGFloat(lines) + 22)
            .background {
                // The whole field opens the keyboard, not only its text.
                shape.fill(Theme.Colors.setFieldBackground)
                    .contentShape(shape)
                    .onTapGesture {
                        isFocused = true
                    }
            }
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    NotePrompt(prompt: prompt, size: 16, lineHeight: 22, lines: lines)
                        .padding(.vertical, 11)
                        .padding(.horizontal, 13)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(isFocused ? Theme.Colors.accent : Theme.Colors.cardBorder, lineWidth: 1))
            .onChange(of: isFocused) { _, isFocused in
                isTyping?.wrappedValue = isFocused
            }
            .onAppear {
                if opensKeyboard {
                    isFocused = true
                }
            }
    }
}

/// What an empty note shows, from the top of its field and on as many lines as it has: the system's own prompt
/// keeps to one line, cut, in the middle of the field. Only drawn: taps reach the field, and VoiceOver reads it there.
struct NotePrompt: View {
    let prompt: Text
    let size: CGFloat
    let lineHeight: CGFloat
    let lines: Int

    var body: some View {
        prompt
            .scaledFont(size, lineHeight: lineHeight / size)
            .foregroundStyle(Theme.Colors.dimText)
            .lineLimit(lines)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Keeps `text`, typed in this field, within `limit` characters: what was already written stays, and of what is
    /// typed or pasted only what fits comes in (`NoteRules.typed`).
    func noteLimit(_ limit: Int, of text: Binding<String>) -> some View {
        modifier(NoteLimit(limit: limit, text: text))
    }
}

private struct NoteLimit: ViewModifier {
    let limit: Int
    @Binding var text: String

    /// What the field held the last time it was within the limit.
    @State private var kept = ""

    func body(content: Content) -> some View {
        content.onChange(of: text, initial: true) { _, typed in
            kept = NoteRules.typed(typed, over: kept, limit: limit)
            ProvaLog.write("note: typed \(typed.count), kept \(kept.count)")
            guard kept != typed else { return }
            // Not right here: iOS 26 would see the same text as before the letter, and leave the letter in the
            // field. On the next turn the field has taken it, and gives it back. Only this text: one typed since
            // then has its own turn, and given back before it was seen it would stay in the field.
            Task {
                if !ProcessInfo.processInfo.arguments.contains("-prova-sem-espera") {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                ProvaLog.write("note: task of \(typed.count), text \(text.count)")
                if text == typed {
                    text = kept
                }
            }
        }
    }
}
