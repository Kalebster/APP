import SwiftData
import SwiftUI

/// A finished session's detail (`HistorySessionDetailView`) with its ⋯: "Corrigir treino" and "Apagar
/// treino". Opened from the Histórico, from the history of an exercise and from the Treinos tab.
///
/// "Corrigir treino" changes the screen in place: "Cancelar" and "Salvar" at the top, with no back button
/// and no swipe back, and the form (`SessionCorrectionForm`) below. "Salvar" records everything at once
/// (`SessionHistoryService.correct`) and comes back to the detail with "Treino corrigido"; "Cancelar" with
/// changes asks first. "Apagar treino" asks, deletes the session and closes the screen with "Treino
/// apagado". Saving and deleting act once, even when tapped twice.
///
/// The screen keeps what it shows as plain values, read again after each change made here or elsewhere
/// (`HistoryChanges`); it closes when the session no longer exists, and never reads a deleted session.
struct HistorySessionScreen: View {
    let session: Session

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    /// The notices over every tab: "Treino corrigido", and "Treino apagado" once the screen has closed.
    @Environment(RootFeedback.self) private var rootFeedback: RootFeedback?
    @Environment(HistoryChanges.self) private var historyChanges: HistoryChanges?

    /// What the detail shows; `nil` only for a session that no longer exists.
    @State private var detail: HistorySessionDetail?
    /// The correction in progress; `nil` while the detail is shown.
    @State private var correction: SessionCorrection?
    /// The correction as it started, to know whether anything changed.
    @State private var startingCorrection: SessionCorrection?
    @State private var isConfirmingDiscard = false
    @State private var isConfirmingDelete = false
    /// Set while saving or once deleted, so a second tap does nothing.
    @State private var isActing = false
    @State private var errorMessage: String?

    init(session: Session) {
        self.session = session
        _detail = State(initialValue: Self.isGone(session) ? nil : HistorySessionDetail(session))
    }

    static let prova = UserDefaults.standard.integer(forKey: "prova-barra")

    var body: some View {
        content
            .navigationTitle(correction == nil ? Text(verbatim: detail?.name ?? "") : Text("Corrigir treino"))
            // While correcting, "Cancelar" takes the place of the back button, and the swipe back goes with it.
            .navigationBarBackButtonHidden(correction != nil)
            .modifier(ProvaBarra(n: correction == nil ? 0 : Self.prova))
            .toolbar {
                toolbarContent
            }
            .alert(Text("Apagar este treino?"), isPresented: $isConfirmingDelete) {
                Button("Apagar", role: .destructive, action: delete)
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Ele sai do histórico, dos totais e da meta da semana. Não dá para desfazer.")
            }
            .errorAlert($errorMessage)
            // Corrected or deleted here or in another tab: read again, or closed when it is gone.
            .onChange(of: historyChanges?.version) {
                refresh()
            }
    }

    @ViewBuilder
    private var content: some View {
        if let current = correction, let detail {
            SessionCorrectionForm(correction: correctionBinding(current), name: detail.name, calendar: detail.calendar)
        } else if let detail {
            HistorySessionDetailView(detail: detail)
        } else {
            Theme.Colors.screenBackground.ignoresSafeArea()
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if let correction {
            if Self.prova == 3 {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar", systemImage: "xmark", action: cancel)
                        .accessibilityIdentifier("history.correct.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar", systemImage: "checkmark", action: save)
                        .disabled(correction.problem != nil)
                        .accessibilityIdentifier("history.correct.save")
                }
            } else if #available(iOS 27.1, *), Self.prova == 5 {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: cancel) {
                    // In one line, as wide as the word: the bar would otherwise break it in two.
                    Text("Cancelar")
                        .scaledFont(15)
                        .foregroundStyle(Theme.Colors.lightAccent)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("history.correct.cancel")
                // On the button itself, so the question points to it.
                .confirmationDialog(Text("Descartar as correções?"), isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                    Button("Descartar", role: .destructive, action: endCorrection)
                    Button("Cancelar", role: .cancel) {}
                }
            }
            .sharedBackgroundVisibility(.hidden)
            .axisBehavior(.verticalPreferred) // DUO-API
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) {
                    Text("Salvar").lineLimit(1).fixedSize(horizontal: Self.prova > 1, vertical: false)
                }
                .buttonStyle(CorrectionSaveButtonStyle())
                .disabled(correction.problem != nil)
                .accessibilityIdentifier("history.correct.save")
            }
            .sharedBackgroundVisibility(.hidden)
            .axisBehavior(.verticalPreferred) // DUO-API
            } else {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: cancel) {
                    // In one line, as wide as the word: the bar would otherwise break it in two.
                    Text("Cancelar")
                        .scaledFont(15)
                        .foregroundStyle(Theme.Colors.lightAccent)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("history.correct.cancel")
                // On the button itself, so the question points to it.
                .confirmationDialog(Text("Descartar as correções?"), isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                    Button("Descartar", role: .destructive, action: endCorrection)
                    Button("Cancelar", role: .cancel) {}
                }
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) {
                    Text("Salvar").lineLimit(1).fixedSize(horizontal: Self.prova > 1, vertical: false)
                }
                .buttonStyle(CorrectionSaveButtonStyle())
                .disabled(correction.problem != nil)
                .accessibilityIdentifier("history.correct.save")
            }
            .sharedBackgroundVisibility(.hidden)
            }
        } else if detail != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Corrigir treino", systemImage: "pencil", action: startCorrection)
                        .accessibilityIdentifier("history.detail.correct")
                    Button("Apagar treino", systemImage: "trash", role: .destructive) {
                        isConfirmingDelete = true
                    }
                    .accessibilityIdentifier("history.detail.delete")
                } label: {
                    AppIcon(.more, size: 16)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .accessibilityLabel(Text("Opções do treino"))
                .accessibilityIdentifier("history.detail.menu")
            }
        }
    }

    /// The correction in progress, for the form. As the form goes away ("Cancelar", "Salvar"), a view of it
    /// (the date picker, a field) may still read or write it once: it reads the last value and writes
    /// nothing, where `Binding($correction)` would stop the app on a correction no longer there.
    private func correctionBinding(_ current: SessionCorrection) -> Binding<SessionCorrection> {
        Binding(
            get: { correction ?? current },
            set: { value in
                guard correction != nil else { return }
                correction = value
            }
        )
    }

    // MARK: - Actions

    /// A session deleted, here or elsewhere: it is never read again.
    private static func isGone(_ session: Session) -> Bool {
        session.isDeleted || session.modelContext == nil
    }

    private func startCorrection() {
        guard !Self.isGone(session) else {
            dismiss()
            return
        }
        let draft = SessionCorrection(session)
        correction = draft
        startingCorrection = draft
    }

    /// "Cancelar": without changes it just goes back to the detail; with them, it asks first.
    private func cancel() {
        if correction != startingCorrection {
            isConfirmingDiscard = true
        } else {
            endCorrection()
        }
    }

    private func endCorrection() {
        correction = nil
        startingCorrection = nil
    }

    /// "Salvar": everything at once, or nothing. A failure keeps the correction on screen, as typed.
    private func save() {
        guard !isActing, let correction, correction.problem == nil else { return }
        isActing = true
        defer { isActing = false }
        do {
            try SessionHistoryService(context: context).correct(session, with: correction)
        } catch {
            show(error)
            return
        }
        endCorrection()
        detail = HistorySessionDetail(session)
        rootFeedback?.show(String(localized: "Treino corrigido"))
        historyChanges?.record()
    }

    /// "Apagar" in the question: the session goes, the screen closes and the notice shows where it lands.
    private func delete() {
        guard !isActing else { return }
        isActing = true
        do {
            try SessionHistoryService(context: context).delete(session)
        } catch {
            isActing = false
            show(error)
            return
        }
        detail = nil
        dismiss()
        rootFeedback?.show(String(localized: "Treino apagado"))
        historyChanges?.record()
    }

    /// A failure: in an alert here, or, for a session deleted meanwhile, as a notice once the screen has
    /// closed ("Esse treino não está mais no histórico.").
    private func show(_ error: Error) {
        let message = UserFacingError.message(for: error)
        guard Self.isGone(session), let rootFeedback else {
            errorMessage = message
            return
        }
        rootFeedback.show(message)
        refresh()
    }

    /// After a change: the detail read again, or the screen closed for a session that no longer exists. A
    /// correction in progress keeps what was typed.
    private func refresh() {
        guard !Self.isGone(session) else {
            detail = nil
            correction = nil
            dismiss()
            return
        }
        if correction == nil {
            detail = HistorySessionDetail(session)
        }
    }
}

/// "Salvar" of "Corrigir treino": black on a white capsule, 32 high (44 to the touch); unavailable, the
/// gray of the dimmed text on dark gray, as in the prototype.
private struct CorrectionSaveButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SaveLabel(configuration: configuration)
    }

    private struct SaveLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 32

        var body: some View {
            configuration.label
                .scaledFont(14, weight: .bold)
                .foregroundStyle(isEnabled ? Theme.Colors.primaryButtonText : Theme.Colors.dimText)
                .padding(.horizontal, 16)
                .frame(height: height)
                .background(isEnabled ? Theme.Colors.primaryButton : Theme.Colors.raisedControlBackground, in: Capsule())
                .opacity(configuration.isPressed ? 0.7 : 1)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }
}

private struct ProvaBarra: ViewModifier {
    let n: Int

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *), n == 2 {
            content.toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else if #available(iOS 27.1, *), n == 4 {
            content
                .toolbarVerticalBehavior(.disabled) // DUO-API
        } else {
            content
        }
    }
}
