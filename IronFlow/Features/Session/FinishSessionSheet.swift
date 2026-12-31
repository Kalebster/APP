import Combine
import SwiftUI
import UIKit

/// "Concluir treino?", before anything is saved: the sets done out of all of them, the duration and the
/// load lifted, and the sets that will not be saved. For a session left open it also asks for the end,
/// the time of the last record or now, and the duration follows the choice. "Nota do treino" is optional and
/// is kept as it is typed (`onNote`: a second after the last key, when the sheet closes and when the app leaves
/// the foreground), so nothing typed is lost. "Concluir e salvar" hands the end to `onFinish`;
/// "Continuar treinando" only closes the sheet.
///
/// Without any set done there is nothing to save: "Nenhuma série marcada", with "Continuar treinando"
/// and "Descartar treino" (`onDiscard`). Every button closes the sheet first; the caller acts once it
/// is gone.
struct FinishSessionSheet: View {
    let summary: SessionFinishSummary
    /// Keeps the note as typed so far; the same note again changes nothing.
    let onNote: @MainActor (String) throws -> Void
    let onFinish: @MainActor (SessionEnd) -> Void
    let onDiscard: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var note: String
    /// Why the note could not be kept.
    @State private var noteError: String?
    /// The end of a session left open; the time of the last record until another is chosen.
    @State private var end = SessionEnd.lastCompletedSet
    /// Whether the note is being typed, with the keyboard open.
    @State private var isTypingNote = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var segmentHeight: CGFloat = 38
    @ScaledMetric(relativeTo: .caption2) private var optionalSize: CGFloat = 11

    init(
        summary: SessionFinishSummary,
        note: String,
        onNote: @escaping @MainActor (String) throws -> Void,
        onFinish: @escaping @MainActor (SessionEnd) -> Void,
        onDiscard: @escaping @MainActor () -> Void
    ) {
        self.summary = summary
        self.onNote = onNote
        self.onFinish = onFinish
        self.onDiscard = onDiscard
        _note = State(initialValue: note)
    }

    var body: some View {
        if summary.doneSets > 0 {
            finishSheet
        } else {
            nothingDoneSheet
        }
    }

    /// With the keyboard open, the whole note is in sight above the buttons: the system scrolls only to its text. The
    /// note comes there when the keyboard is up and each time the room above it changes, as when the buttons shrink.
    private var finishSheet: some View {
        ScrollViewReader { scroller in
            finishContent
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    showWholeNote(scroller)
                }
                .onScrollPhaseChange { old, new, context in
                    provaNote("phase \(old) -> \(new) y \(context.geometry.contentOffset.y) content \(context.geometry.contentSize.height) container \(context.geometry.containerSize.height) insets \(context.geometry.contentInsets)")
                }
                .onScrollGeometryChange(for: ProvaScroll.self) { g in
                    ProvaScroll(y: g.contentOffset.y.rounded(), content: g.contentSize.height, room: g.containerSize.height - g.contentInsets.bottom)
                } action: { _, new in
                    provaNote("scroll \(new)")
                }
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
                } action: { old, new in
                    provaNote("room \(old) -> \(new)")
                    showWholeNote(scroller)
                }
        }
    }

    private struct ProvaScroll: Equatable { let y: CGFloat; let content: CGFloat; let room: CGFloat }

    private func showWholeNote(_ scroller: ScrollViewProxy) {
        provaNote("showWholeNote typing \(isTypingNote)")
        guard isTypingNote else { return }
        withAnimation(reduceMotion ? nil : .default) {
            scroller.scrollTo(Self.noteID, anchor: .bottom)
        }
    }

    private static let noteID = "finish.note"

    private var finishContent: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(Text("Concluir treino?"))
                    // The boxes 12 below the title, as in the model.
                    .padding(.bottom, -2)
                boxes
                if let notDoneText = summary.notDoneText {
                    Text(verbatim: notDoneText)
                        .scaledFont(13, lineHeight: 1.4)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("finish.notDone")
                }
                if let suggestedEnd = summary.suggestedEnd {
                    endChoice(suggestedEnd)
                }
                noteField
                    .id(Self.noteID)
            }
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                SheetButton(Text("Concluir e salvar"), kind: .primary) {
                    guard keepNote() else { return }
                    onFinish(summary.suggestedEnd == nil ? .now : end)
                    dismiss()
                }
                .accessibilityIdentifier("finish.save")
                continueButton(kind: .secondary)
            }
            .sheetButtonBar()
            // With the keyboard open, at the largest text sizes, the buttons left no room for the note.
            .dynamicTypeSize(...(isTypingNote ? DynamicTypeSize.accessibility1 : .accessibility5))
        }
        // A second after the last key; each key starts it again.
        .task(id: note) {
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
            keepNote()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                keepNote()
            }
        }
        .onDisappear {
            keepNote()
        }
    }

    /// Whether the note typed so far is kept; the reason it is not shows below its field.
    @discardableResult
    private func keepNote() -> Bool {
        do {
            try onNote(note)
            noteError = nil
            return true
        } catch {
            noteError = UserFacingError.message(for: error)
            return false
        }
    }

    /// "Nota do treino" and "opcional", over its field.
    private var noteField: some View {
        VStack(alignment: .leading, spacing: 2) {
            // In its own font: a size set on the whole text does not change that of a part.
            let optional = Text("opcional").font(.system(size: optionalSize)).foregroundStyle(Theme.Colors.secondaryText)
            Text("Nota do treino \(optional)")
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(Theme.Colors.brightText)
                .accessibilityHidden(true)
            NoteField(
                text: $note,
                prompt: Text("Como foi? Ex.: dormi mal, o ombro incomodou."),
                label: Text("Nota do treino, opcional"),
                lines: 2,
                limit: NoteRules.sessionLimit,
                opensKeyboard: false,
                identifier: "finish.note",
                isTyping: $isTypingNote
            )
            if let noteError {
                Text(verbatim: noteError)
                    .scaledFont(13, lineHeight: 1.4)
                    .foregroundStyle(Theme.Colors.failureSet)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("finish.noteError")
            }
        }
    }

    private var nothingDoneSheet: some View {
        FittedSheet {
            SheetHeader(
                Text("Nenhuma série marcada"),
                explanation: Text("Marque pelo menos uma série para salvar o treino.")
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .sheetContentPadding()
        } bottom: {
            VStack(spacing: 8) {
                // Nothing to save: going on with the workout is the action, discarding the danger.
                continueButton(kind: .primary)
                SheetButton(Text("Descartar treino"), kind: .destructive) {
                    onDiscard()
                    dismiss()
                }
                .accessibilityIdentifier("finish.discard")
            }
            .sheetButtonBar()
        }
    }

    private func continueButton(kind: SheetButton.Kind) -> some View {
        SheetButton(Text("Continuar treinando"), kind: kind) {
            dismiss()
        }
        .accessibilityIdentifier("finish.continue")
    }

    // MARK: - Summary

    /// The sets done, the duration and the load lifted, side by side; one below the other with the
    /// largest text sizes, so no number is cut. The duration up to now goes on while the sheet stays
    /// open, as finishing records the moment "Concluir e salvar" is tapped.
    private var boxes: some View {
        let layout = dynamicTypeSize >= .accessibility1 ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return TimelineView(.periodic(from: AppClock.realDate(of: summary.now), by: 15)) { timeline in
            let duration = summary.duration(endingAt: summary.suggestedEnd == nil ? .now : end, at: AppClock.date(atReal: timeline.date))
            boxRow(layout: layout, duration: duration)
        }
    }

    private func boxRow(layout: AnyLayout, duration: TimeInterval) -> some View {
        layout {
            box(
                value: summary.setsText,
                caption: "séries",
                spoken: summary.setsAccessibilityText,
                identifier: "finish.sets"
            )
            box(
                value: SessionFormatting.compactDurationText(duration),
                caption: "duração",
                spoken: String(localized: "duração \(SessionFormatting.spokenDurationText(duration))"),
                identifier: "finish.duration"
            )
            box(
                value: SessionFormatting.kilogramsText(summary.volumeKg),
                caption: "kg levantados",
                spoken: SessionFormatting.volumeText(summary.volumeKg),
                identifier: "finish.volume"
            )
        }
    }

    /// One box, as the model's: the number 17 heavy over its caption, to the left, 10 points inside.
    private func box(value: String, caption: LocalizedStringKey, spoken: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .scaledFont(17, weight: .heavy, webKitLine: true)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.Colors.brightText)
            Text(caption)
                .scaledFont(11, webKitLine: true)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityIdentifier(identifier)
    }

    // MARK: - End of a session left open

    /// "Seu último registro foi às 18:05. Usar esse horário como fim?" and the two ends side by side,
    /// the chosen one highlighted.
    private func endChoice(_ suggestedEnd: Date) -> some View {
        let calendar = TrainingDay.calendar
        let layout = dynamicTypeSize >= .accessibility1 ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 4))
        return VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: SessionFormatting.lastRecordQuestion(suggestedEnd, now: summary.now, calendar: calendar))
                .scaledFont(13)
                .foregroundStyle(Theme.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("finish.question")
            layout {
                endOption(
                    .lastCompletedSet,
                    title: String(localized: "Usar \(SessionFormatting.timeText(suggestedEnd, calendar: calendar))"),
                    identifier: "finish.end.lastRecord"
                )
                endOption(.now, title: String(localized: "Usar agora"), identifier: "finish.end.now")
            }
            .padding(.horizontal, 3)
            .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func endOption(_ option: SessionEnd, title: String, identifier: String) -> some View {
        let isSelected = option == end
        return Button {
            end = option
        } label: {
            Text(verbatim: title)
                .scaledFont(14, weight: .semibold)
                .foregroundStyle(isSelected ? Theme.Colors.highlightText : Theme.Colors.mediumText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: segmentHeight)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Theme.Colors.highlightBadge)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Theme.Colors.highlightLine, lineWidth: 1)
                            )
                    }
                }
                // The 3 points of the block around the segment answer too: 44 points to touch.
                .padding(.vertical, 3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Only in the branch prova-correcoes.
func provaNote(_ text: String) {
    let url = URL(filePath: "/tmp/ironflow-prova/nota.log")
    try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
    let before = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    try? (before + "\(Date().timeIntervalSince1970) " + text + "\n").write(to: url, atomically: true, encoding: .utf8)
}
