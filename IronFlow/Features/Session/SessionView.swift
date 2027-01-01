import OSLog
import SwiftData
import SwiftUI

private let sessionLogger = Logger(subsystem: AppLog.subsystem, category: "session")

/// The session in progress: its exercises and sets, adding and removing exercises and sets, the rest
/// between sets, finishing and discarding. Every change is saved right away; a typed value is saved
/// when its field loses focus, when the set is checked, or when the screen is minimized or the app
/// leaves the foreground. Changes here touch only the session, never the planned workout.
///
/// The sets are rows of a list, which creates and reuses rows as they scroll: typed values are kept
/// here (`drafts`), never in a row, so one that scrolls out of sight is still saved.
struct SessionView: View {
    let session: Session
    /// The rest between sets and its notice. Kept by the root view, so it goes on while the session is
    /// minimized.
    let rest: RestController
    /// Once the session is finished and saved, before the screen closes: the app goes to the Início, and
    /// offers to update the workout with what was done differently (`PlanUpdate`), if anything was.
    let onFinish: @MainActor (PlanUpdate?) -> Void
    /// Closes the screen (minimized, finished or discarded).
    let onClose: @MainActor () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Shows "Treino salvo" and "Treino descartado" once the screen has closed.
    @Environment(RootFeedback.self) private var rootFeedback: RootFeedback?
    /// The notice of the last change on this screen ("Série removida").
    @State private var toast: ToastMessage?
    /// "Série 2 apagada" or "Série 2 copiada abaixo", with "Desfazer"; one notice at a time, so another
    /// notice takes its place.
    @State private var undoMessage: UndoMessage?
    /// What "Desfazer" undoes: the last set deleted or copied.
    @State private var pendingUndo: SetUndo?
    /// The set row open with its button in view: a touch anywhere else closes it.
    @State private var openSwipe: OpenSwipe?
    /// Sets deleted or copied, for the light vibration.
    @State private var setActions = 0
    /// Typed values not saved yet, by set id; each row watches only its set's.
    @State private var drafts = SetDrafts()
    @FocusState private var focusedField: SetField?
    /// "Última vez": the sets done the last time each exercise was performed, by exercise id. Read once
    /// when the screen opens and again when its exercises change.
    @State private var lastPerformances: [UUID: [PreviousSet]] = [:]
    /// Finished exercises opened again, by performed exercise id; the others stay closed.
    @State private var openedFinished: Set<UUID> = []
    /// The ✓s take no touch for a moment after a ✓ moves the rows of the list.
    @State private var checkPause = CheckPause()
    /// Rests that reached zero on screen, for the vibration.
    @State private var restsEnded = 0
    /// The rest that just reached zero: the bar shows "Pronto" for 2,5 s.
    @State private var readyRest: RestEnd?
    /// "Opções do treino".
    @State private var isShowingOptions = false
    /// What "Opções do treino" asked for, done once the sheet has closed.
    @State private var afterOptions: OptionsAction?
    /// "Avisar quando o descanso acabar?".
    @State private var isOfferingAlert = false
    /// Whether "Ativar aviso" was tapped, for the iPhone's question once the sheet has closed.
    @State private var alertAccepted = false
    @State private var isPickingExercises = false
    /// "Concluir treino?", with what the session did when "Concluir" was tapped.
    @State private var finishSummary: SessionFinishSummary?
    /// What a button of "Concluir treino?" asked for, done once the sheet has closed.
    @State private var afterFinishSheet: FinishSheetAction?
    @State private var isConfirmingDiscard = false
    /// A set already done that is about to be removed, waiting for the confirmation.
    @State private var setPendingRemoval: SetLog?
    /// "+ Adicionar exercício", 38 points tall at the default text size, as in the model.
    @ScaledMetric(relativeTo: .caption) private var addExerciseHeight: CGFloat = 38
    /// The number of the set asked about, kept while the confirmation goes away.
    @State private var setRemovalNumber = 1
    /// An exercise with sets done that is about to be removed, waiting for the confirmation.
    @State private var exercisePendingRemoval: SessionExercise?
    /// The name of the exercise asked about, kept while the confirmation goes away.
    @State private var exerciseRemovalName = ""
    /// The set whose type sheet is open.
    @State private var typeSheet: TypeSheetTarget?
    /// The set whose "Descanso depois da série N" is open.
    @State private var ownRestSheet: OwnRest?
    /// Why "Nota do treino" could not be kept, while the sheet that has it is open.
    @State private var noteFailure: String?
    /// The exercise whose "Nota do exercício" is open.
    @State private var noteSheet: ExerciseNoteTarget?
    /// The set to bring to the middle of the screen: the next of the round of a "bi-set" or "tri-set".
    @State private var scrollTarget: UUID?
    /// What "Descanso depois desta série", "Remover série" or "Copiar série" of the type sheet asked for, done
    /// once the sheet has closed (a set done asks for a confirmation before it is removed, which cannot show
    /// while the sheet closes).
    /// Kept once, so a second tap while the sheet closes does nothing more.
    @State private var afterTypeSheet: TypeSheetAction?
    /// The exercise whose screen "Ver exercício" opened over the session.
    @State private var shownExercise: ShownExercise?
    /// The exercise "Substituir exercício" replaces, while its picker is open.
    @State private var swapTarget: SwapTarget?
    /// The notice of the end of the rest on the exercise screen, as on the app's other screens.
    @State private var exerciseScreenNotice: ToastMessage?
    /// Rests that reached zero while the exercise screen was open, for the vibration.
    @State private var restsEndedOnExerciseScreen = 0
    /// Set once the session is finished or discarded, so the view stops reading it.
    @State private var isClosed = false
    @State private var errorMessage: String?

    private struct TypeSheetTarget: Identifiable {
        let type: SetType
        /// Whether its exercise has another set, so this one can be removed.
        let canRemove: Bool
        /// The set, with its number and the rest after it.
        let rest: OwnRest

        var id: UUID { rest.id }
    }

    private enum TypeSheetAction {
        case chooseRest(UUID)
        case remove(UUID)
        case copy(UUID)
    }

    /// A set deleted, with the rest its check started when one was running, or the id of a set copied.
    private enum SetUndo {
        case deleted(RemovedSet, rest: SavedRest?)
        case copied(UUID)
    }

    private struct SavedRest {
        let timer: RestTimer
        let nextSet: String?
    }

    private struct OpenSwipe: Equatable {
        let setID: UUID
        /// The open row, in the window's coordinates.
        let frame: CGRect
    }

    private struct SwapTarget: Identifiable {
        /// The session exercise replaced.
        let id: UUID
        let swap: ExerciseSwap
    }

    private enum OptionsAction {
        case discard
    }

    private enum FinishSheetAction {
        case finish(SessionEnd)
        case discard
    }

    private var service: SessionService {
        SessionService(context: context)
    }

    var body: some View {
        if isClosed {
            Theme.Colors.screenBackground.ignoresSafeArea()
        } else {
            content
        }
    }

    /// In parts, so the compiler checks each one on its own; from the inside out, they are applied in the order they
    /// are written below.
    private var content: some View {
        let exercises = session.orderedExercises
        let setsByExercise = exercises.map(\.orderedSetLogs)
        let outline = SessionOutline(exercises: exercises, sets: setsByExercise)
        let nextSet = Self.nextSetText(exercises: exercises, in: outline)

        return NavigationStack {
            withSheets(withQuestions(withExerciseScreen(withNotices(withReactions(
                exerciseList(exercises, sets: setsByExercise, outline: outline),
                nextSet: nextSet
            )))))
        }
        // The end of the rest over the exercise screen, or over a session it opened: over the whole stack, so
        // it shows whatever screen is on top.
        .toast($exerciseScreenNotice)
        .sensoryFeedback(.impact(weight: .light), trigger: restsEndedOnExerciseScreen)
        // Over everything here, as on the tabs: the places of "Desfazer", "Pular" and the swiped sets' buttons.
        .repeatedTapShield()
    }

    /// The header, the exercises with their sets and the rest bar.
    private func exerciseList(_ exercises: [SessionExercise], sets setsByExercise: [[SetLog]], outline: SessionOutline) -> some View {
        let progress = SessionProgress(outline)
        let groups = ExerciseGroups.positions(in: outline.groups)
        return List {
            if exercises.isEmpty {
                // As in the model: what is missing and where to add it, on a card.
                VStack(spacing: 6) {
                    Text("Nenhum exercício ainda")
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text("Toque em Adicionar exercício para escolher na lista.")
                        .scaledFont(12, lineHeight: 1.4)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .padding(.horizontal, 14)
                .background(Theme.Colors.cardBackground, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("session.empty")
                .cardListRow()
            }

            ForEach(Array(exercises.enumerated()), id: \.element.id) { index, performed in
                exerciseCard(
                    performed,
                    sets: setsByExercise[index],
                    group: groups[index],
                    isCurrent: progress.currentExerciseIndex == index,
                    currentSetID: progress.currentSetID
                )
            }

            addExerciseButton
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollDismissesKeyboard(.interactively)
        .modifier(ScrollsToSet(target: $scrollTarget))
        // Right below the header, which keeps "Concluir" in sight.
        .toast($toast, top: 8)
        .undoToast($undoMessage, top: 8, onUndo: undoLast)
        // The header and the rest bar stay in place, so, like the system's bars, they stop growing at
        // the first accessibility text size: with the largest ones they would leave the sets no room.
        .safeAreaInset(edge: .top, spacing: 0) {
            SessionHeader(
                name: SessionFormatting.name(session.workoutNameSnapshot),
                startedAt: session.startedAt,
                volumeKg: SessionProgress.volumeKg(of: setsByExercise.flatMap { $0 }),
                progress: progress,
                onMinimize: minimize,
                onOptions: {
                    focusedField = nil
                    isShowingOptions = true
                },
                onFinish: requestFinish
            )
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .keyboardOK(isTyping: focusedField != nil) {
            focusedField = nil
        }
        // The list ends above the rest bar, so the bar never covers its last rows. It steps aside
        // while a value is typed, leaving the keyboard's room to the field; the rest goes on.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if focusedField == nil, rest.timer.isRunning(for: session.id) || readyRest != nil {
                RestTimerBar(
                    timer: rest.timer,
                    isReady: !rest.timer.isRunning(for: session.id),
                    onAdd: addRest,
                    onSkip: skipRest
                )
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("session.rest")
            }
        }
        // While a set row is open, a touch anywhere else closes it, over the header and the rest bar too.
        .overlay {
            if let openSwipe {
                SetSwipeDismissLayer(hole: openSwipe.frame) {
                    self.openSwipe = nil
                }
                .ignoresSafeArea()
            }
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    /// What the screen does as the field in use, the app's phase, the exercises, the next set and the rest change.
    private func withReactions(_ list: some View, nextSet: String?) -> some View {
        list
            .onChange(of: focusedField) { previous, now in
                ProvaLog.write("focus: \(previous == nil ? "none" : "field") > \(now == nil ? "none" : "field")")
                if let previous {
                    commit(previous.logID)
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active {
                    storeTypedOnLeavingTheApp()
                }
            }
            .task(id: exerciseIDs) {
                loadLastPerformances()
            }
            .background {
                CheckPauseTimer(pause: checkPause)
            }
            // The session changed during the rest: its notice is written again with the next set.
            .onChange(of: nextSet, initial: true) { _, text in
                rest.updateNextSet(text, for: session.id)
            }
            .onChange(of: rest.lastEnd) { _, end in
                showEndOfRest(end)
            }
            .task(id: readyRest?.id) {
                await hideReadyRest()
            }
    }

    /// The vibrations, and one notice at a time: another one takes the place of "Desfazer".
    private func withNotices(_ screen: some View) -> some View {
        screen
            .sensoryFeedback(.impact(weight: .light), trigger: restsEnded)
            .sensoryFeedback(.impact(weight: .light), trigger: setActions)
            .onChange(of: toast) { _, message in
                if message != nil {
                    undoMessage = nil
                }
            }
            .onChange(of: undoMessage) { _, message in
                if message == nil {
                    pendingUndo = nil
                }
            }
    }

    /// "Ver exercício": the screen opens over the session, which goes on (the clock, the rest and its notice).
    private func withExerciseScreen(_ screen: some View) -> some View {
        screen
            .navigationDestination(item: $shownExercise) { shown in
                ExerciseDetailView(exercise: shown.exercise, origin: .session(name: SessionFormatting.name(session.workoutNameSnapshot)))
            }
            // Back on the session, a notice of the exercise screen not seen to its end is not shown again.
            .onChange(of: shownExercise) { _, shown in
                if shown == nil {
                    exerciseScreenNotice = nil
                }
            }
    }

    /// The rest reached zero on screen: "Pronto" for 2,5 s, a light vibration and the announcement. Over the
    /// exercise screen, the notice at the top and the vibration of the app's other screens.
    private func showEndOfRest(_ end: RestEnd?) {
        guard let end, end.sessionID == session.id else { return }
        if shownExercise != nil {
            exerciseScreenNotice = ToastMessage(RestAlertText.notice(nextSet: end.nextSet))
            restsEndedOnExerciseScreen += 1
            return
        }
        readyRest = end
        restsEnded += 1
        AccessibilityNotification.Announcement(RestAlertText.title).post()
    }

    /// Takes "Pronto" away after its time; another rest that ends starts the time again.
    private func hideReadyRest() async {
        guard readyRest != nil else { return }
        do {
            try await Task.sleep(for: RestReadyDuration.current())
        } catch {
            return
        }
        readyRest = nil
    }

    /// "Opções do treino", "Avisar quando o descanso acabar?", "Concluir treino?" and the confirmations.
    private func withQuestions(_ screen: some View) -> some View {
        screen
            .sheet(isPresented: $isShowingOptions, onDismiss: actAfterOptions) {
                SessionOptionsSheet(rest: rest) {
                    afterOptions = .discard
                }
            }
            .sheet(isPresented: $isOfferingAlert, onDismiss: actAfterAlertOffer) {
                RestAlertOfferSheet(nextSet: rest.nextSet) {
                    alertAccepted = true
                }
            }
            .sheet(item: $finishSummary, onDismiss: actAfterFinishSheet) { summary in
                FinishSessionSheet(
                    summary: summary,
                    note: session.note ?? "",
                    onNote: saveNote,
                    onFinish: { (end: SessionEnd) in afterFinishSheet = .finish(end) },
                    onDiscard: { afterFinishSheet = .discard }
                )
            }
            .confirmationDialog("Descartar treino?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                Button("Descartar treino", role: .destructive, action: discard)
                Button("Voltar ao treino", role: .cancel) {}
            } message: {
                Text("As séries deste treino não serão salvas. Não dá para desfazer.")
            }
            .confirmationDialog(
                Text("Remover a série \(setRemovalNumber)?"),
                isPresented: isConfirmingSetRemoval,
                titleVisibility: .visible
            ) {
                Button("Remover série", role: .destructive) {
                    if let log = setPendingRemoval {
                        setPendingRemoval = nil
                        remove(log)
                    }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Ela já foi feita. A carga e as repetições dela saem deste treino.")
            }
            .confirmationDialog(
                Text("Remover \(exerciseRemovalName)?"),
                isPresented: isConfirmingExerciseRemoval,
                titleVisibility: .visible
            ) {
                Button("Remover exercício", role: .destructive) {
                    if let performed = exercisePendingRemoval {
                        exercisePendingRemoval = nil
                        remove(performed)
                    }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("As séries já feitas dele saem deste treino. O treino planejado não muda.")
            }
    }

    /// The sheets of a set and of an exercise, the pickers and the error alert.
    private func withSheets(_ screen: some View) -> some View {
        screen
            .sheet(item: $typeSheet, onDismiss: actAfterTypeSheet) { target in
                SetTypeSheet(
                    number: target.rest.number,
                    selected: target.type,
                    removalUnavailableReason: target.canRemove ? nil : String(localized: "O exercício precisa ter pelo menos 1 série."),
                    rest: target.rest,
                    onChoose: { (type: SetType) in setType(type, ofSetWithID: target.id) },
                    onChooseRest: { afterTypeSheet = .chooseRest(target.id) },
                    onRemove: { afterTypeSheet = .remove(target.id) },
                    onCopy: { afterTypeSheet = .copy(target.id) }
                )
            }
            .sheet(item: $ownRestSheet) { rest in
                OwnRestSheet(rest: rest) { seconds in
                    setOwnRest(seconds, of: rest)
                }
            }
            .sheet(item: $noteSheet) { target in
                ExerciseNoteSheet(target) { text in
                    try ExerciseService(context: context).setNote(text, of: target.exercise)
                    toast = ToastMessage(ExerciseNoteSheet.notice(before: target.note, after: target.exercise.note))
                }
            }
            .fullScreenCover(isPresented: $isPickingExercises) {
                ExercisePickerView(workoutExerciseIDs: Set(session.exercises.compactMap { $0.exercise?.id })) { exercises in
                    let added = try service.addExercises(exercises, to: session)
                    toast = ToastMessage(String(localized: "\(added.count) exercícios adicionados"))
                }
            }
            .fullScreenCover(item: $swapTarget) { target in
                ExercisePickerView(swapping: target.swap, workoutExerciseIDs: Set(session.exercises.compactMap { $0.exercise?.id })) { exercise in
                    try replace(target.id, with: exercise)
                }
            }
            .errorAlert($errorMessage)
    }

    /// The card of one exercise, with its "Última vez" and the screen's actions. Built here rather than
    /// in the list, so the compiler checks the call on its own.
    private func exerciseCard(
        _ performed: SessionExercise,
        sets: [SetLog],
        group: ExerciseGroups.Position?,
        isCurrent: Bool,
        currentSetID: UUID?
    ) -> SessionExerciseCard {
        let isFinished = SessionProgress.isFinished(sets)
        let previousSets: [PreviousSet] = performed.exercise.flatMap { lastPerformances[$0.id] } ?? []
        let isClosed = isFinished && !openedFinished.contains(performed.id)
        return SessionExerciseCard(
            performed: performed,
            sets: sets,
            previousSets: previousSets,
            group: group,
            isCurrent: isCurrent,
            currentSetID: currentSetID,
            isFinished: isFinished,
            isClosed: isClosed,
            focusedField: $focusedField,
            drafts: drafts,
            onToggle: { (log: SetLog, suggestion: SetSuggestion) in toggle(log, of: performed, suggestion: suggestion) },
            onAddSet: { addSet(to: performed) },
            openSwipeSetID: openSwipe?.setID,
            onSwipeBegin: beginSwipe,
            onSwipeOpenChange: { (log: SetLog, frame: CGRect?) in swipeOpenChanged(log, frame: frame) },
            onSwipeAction: { (log: SetLog, side: SetSwipe.Side) in swipeAction(side, on: log) },
            onChooseType: { (log: SetLog) in openTypeSheet(for: log) },
            onRemoveExercise: { requestRemoval(of: performed) },
            onShowExercise: { showExercise(of: performed) },
            onSwap: { openSwap(of: performed) },
            onNote: { openNote(of: performed) },
            onOpenOrClose: { openOrClose(performed) }
        )
    }

    /// "+ Adicionar exercício", a dashed outline after the last card.
    private var addExerciseButton: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            isPickingExercises = true
        } label: {
            HStack(spacing: 6) {
                AppIcon(.plus, size: 14)
                Text("Adicionar exercício")
            }
            .scaledFont(12, weight: .bold)
            .foregroundStyle(Theme.Colors.lightAccent)
            .frame(maxWidth: .infinity, minHeight: addExerciseHeight)
            .overlay(shape.strokeBorder(Theme.Colors.dashedBorder, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            // 3 more points above and below respond to touches, for a 44-point touch area.
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -3)
        .accessibilityIdentifier("session.addExercise")
        .listRowInsets(EdgeInsets(
            top: 0,
            leading: Theme.Metrics.screenPadding,
            bottom: Theme.Metrics.screenPadding,
            trailing: Theme.Metrics.screenPadding
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// The exercises of the session, for reading "Última vez" again when they change.
    private var exerciseIDs: [UUID] {
        session.exercises.compactMap { $0.exercise?.id }.sorted()
    }

    private var isConfirmingSetRemoval: Binding<Bool> {
        Binding(
            get: { setPendingRemoval != nil },
            set: { if !$0 { setPendingRemoval = nil } }
        )
    }

    private var isConfirmingExerciseRemoval: Binding<Bool> {
        Binding(
            get: { exercisePendingRemoval != nil },
            set: { if !$0 { exercisePendingRemoval = nil } }
        )
    }

    // MARK: - Typed values

    private func setLog(id: UUID) -> SetLog? {
        for performed in session.exercises {
            if let log = performed.setLogs.first(where: { $0.id == id }) {
                return log
            }
        }
        return nil
    }

    /// Saves the typed values of a set, if they changed. Invalid values are not saved: the field
    /// shows the stored value again and the problem is reported. Returns whether nothing failed.
    @discardableResult
    private func commit(_ logID: UUID) -> Bool {
        guard let draft = drafts.removeValue(forKey: logID), let log = setLog(id: logID) else { return true }
        do {
            try store(draft, in: log)
            return true
        } catch {
            errorMessage = UserFacingError.message(for: error)
            return false
        }
    }

    private func store(_ draft: SetDraft, in log: SetLog) throws {
        let values = try SessionFormatting.values(of: draft)
        guard values.weightKg != log.weightKg || values.reps != log.reps else { return }
        try service.updateSetValues(log, weightKg: values.weightKg, reps: values.reps)
    }

    /// Saves what is typed in these sets and leaves each field as it is, so "82," still goes on to "82,5". Stops
    /// at the first value that is not valid.
    private func storeTyped(in logs: [SetLog]) throws {
        for log in logs {
            if let draft = drafts[log.id] {
                try store(draft, in: log)
            }
        }
    }

    /// The app leaves the screen, and may be closed there: each value that is valid is saved.
    private func storeTypedOnLeavingTheApp() {
        for log in session.exercises.flatMap(\.setLogs) {
            do {
                try storeTyped(in: [log])
            } catch {
                // Not finished yet, or not saved: it stays in its field, which saves it again, and says what is
                // wrong, when it is left.
                sessionLogger.info("A typed set was not saved on leaving the app: \(String(describing: error), privacy: .private)")
            }
        }
    }

    /// Saves every typed value. Returns whether nothing failed, so a failure is shown before the
    /// screen closes or the session is finished.
    @discardableResult
    private func commitAll() -> Bool {
        var succeeded = true
        for logID in drafts.ids {
            if !commit(logID) {
                succeeded = false
            }
        }
        return succeeded
    }

    // MARK: - Última vez

    /// Reads "Última vez" for the exercises of the session. Should the history fail to be read, the
    /// sets show "—" and suggest the plan; the session itself is not affected.
    private func loadLastPerformances() {
        do {
            lastPerformances = try service.lastPerformances(for: session)
        } catch {
            lastPerformances = [:]
            sessionLogger.error("Última vez could not be read: \(String(describing: error), privacy: .private)")
        }
    }

    // MARK: - Rest

    /// "Próxima: Supino Reto com Barra · série 2 de 5", for the end-of-rest notice.
    private static func nextSetText(exercises: [SessionExercise], in outline: SessionOutline) -> String? {
        RestAlertText.nextSet(names: exercises.map(\.exerciseNameSnapshot), in: outline)
    }

    /// Starts the rest after the set `setID`, just checked, as `RestRule` says; no rest ("Sem timer", the
    /// middle of a round, every set done) ends one already running. In a group, the screen goes to the exercise
    /// of the next set: the next one of the round or, at its end, the first again. As the list moves, no ✓ answers
    /// for a moment. The first rest offers the notice.
    private func startRest(after setID: UUID) {
        readyRest = nil
        let exercises = session.orderedExercises
        let outline = SessionOutline(exercises: exercises, sets: exercises.map(\.orderedSetLogs))
        rest.start(
            for: session.id,
            seconds: RestRule.seconds(after: setID, in: outline),
            nextSet: Self.nextSetText(exercises: exercises, in: outline),
            setID: setID
        )
        if let index = outline.exercises.firstIndex(where: { $0.sets.contains { $0.id == setID } }),
           let next = outline.next(inTheGroupOf: index), next.exercise != index {
            scrollTarget = outline.exercises[next.exercise].sets[next.set].id
            checkPause.start()
        }
        if rest.timer.isRunning(for: session.id), rest.shouldOfferAlert {
            rest.markOfferShown()
            isOfferingAlert = true
        }
    }

    /// "−15" and "+15"; on "Pronto", "+15" starts a rest of 15 s and "−15" does nothing.
    private func addRest(_ seconds: TimeInterval) {
        if readyRest != nil, !rest.timer.isRunning(for: session.id) {
            guard seconds > 0 else { return }
            readyRest = nil
        }
        rest.add(seconds, for: session.id)
    }

    /// "Pular": ends the rest, or hides "Pronto".
    private func skipRest() {
        if rest.timer.isRunning(for: session.id) {
            rest.stop()
        }
        readyRest = nil
    }

    /// Once "Avisar quando o descanso acabar?" has closed: "Ativar aviso" asks the iPhone's question;
    /// "Agora não", or the sheet closed otherwise, says where to turn it on later.
    private func actAfterAlertOffer() {
        guard alertAccepted else {
            toast = ToastMessage(String(localized: "Dá para ligar depois no ⋯ do treino"))
            return
        }
        alertAccepted = false
        Task {
            let granted = await rest.requestAlert()
            toast = ToastMessage(granted
                ? String(localized: "Aviso do descanso ligado")
                : String(localized: "Sem aviso: o descanso continua aparecendo na tela"))
        }
    }

    /// Once "Opções do treino" has closed: "Descartar treino" asks the usual question.
    private func actAfterOptions() {
        guard let action = afterOptions else { return }
        afterOptions = nil
        switch action {
        case .discard:
            isConfirmingDiscard = true
        }
    }

    // MARK: - Actions

    /// Checks a set or unchecks it. Checking records what is typed, and the suggestion for a field left
    /// empty (the values in gray), and starts the rest. When the exercise ends and its card closes, the rows below
    /// move up: for a moment no ✓ answers, so the second tap of a double tap marks nothing there.
    private func toggle(_ log: SetLog, of performed: SessionExercise, suggestion: SetSuggestion) {
        guard !checkPause.isOn else { return }
        PerformanceTrace.measureToNextFrame(.check)
        do {
            if log.isCompleted {
                try service.uncompleteSet(log)
                // Once finished again, the exercise closes again.
                openedFinished.remove(performed.id)
                // The rest this set started ends (its bar and its notice); another set's goes on.
                rest.stop(startedBy: log.id)
                if readyRest?.setID == log.id {
                    readyRest = nil
                }
                return
            }
            let draft = drafts[log.id] ?? SessionFormatting.draft(weightKg: log.weightKg, reps: log.reps)
            let typed = try SessionFormatting.values(of: draft)
            let values = SessionFormatting.completionValues(typed: typed, suggestion: suggestion)
            guard let reps = values.reps else {
                throw SessionError.repsRequired
            }
            try service.completeSet(log, weightKg: values.weightKg, reps: reps)
            drafts[log.id] = nil
            if focusedField?.logID == log.id {
                focusedField = nil
            }
            startRest(after: log.id)
            if SessionProgress.isFinished(performed.setLogs), !openedFinished.contains(performed.id) {
                checkPause.start()
            }
            if session.exercises.allSatisfy({ $0.setLogs.allSatisfy(\.isCompleted) }) {
                toast = ToastMessage(String(localized: "Todas as séries feitas. Toque em Concluir."))
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// The new set copies the last one, so what is typed in the exercise is saved first; with a value that is not
    /// valid, no set is added.
    private func addSet(to performed: SessionExercise) {
        do {
            try storeTyped(in: performed.setLogs)
            try service.addSetCopyingLast(to: performed)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Opens the set type sheet of a set; what is typed is saved first. A value that is not valid stays in its
    /// field with the usual error, and the sheet does not open.
    private func openTypeSheet(for log: SetLog) {
        openSwipe = nil
        do {
            try storeTyped(in: session.exercises.flatMap(\.setLogs))
        } catch {
            errorMessage = UserFacingError.message(for: error)
            return
        }
        commitAll()
        focusedField = nil
        guard let rest = ownRest(of: log) else { return }
        typeSheet = TypeSheetTarget(
            type: log.setType,
            canRemove: (log.sessionExercise?.setLogs.count ?? 0) > 1,
            rest: rest
        )
    }

    /// The rest after a set, for its sheets.
    private func ownRest(of log: SetLog) -> OwnRest? {
        guard let performed = log.sessionExercise else { return nil }
        return OwnRest(
            of: log.id,
            in: performed.orderedSetLogs.map(\.id),
            seconds: log.restSeconds,
            exerciseSeconds: performed.restSeconds
        )
    }

    /// The rest chosen in "Descanso depois da série N", only for this session; a rest already running goes on.
    private func setOwnRest(_ seconds: Int?, of rest: OwnRest) {
        guard let log = setLog(id: rest.id) else { return }
        do {
            try service.setOwnRest(seconds, of: log)
            toast = ToastMessage(OwnRest.notice(number: rest.number, seconds: seconds))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// "Nota do exercício", from the ⋯ or from the note itself; what is typed in the sets is saved first.
    private func openNote(of performed: SessionExercise) {
        guard let exercise = performed.exercise else { return }
        focusedField = nil
        openSwipe = nil
        commitAll()
        noteSheet = ExerciseNoteTarget(exercise, name: performed.exerciseNameSnapshot)
    }

    private func setType(_ type: SetType, ofSetWithID id: UUID) {
        guard let log = setLog(id: id) else { return }
        do {
            try service.setType(type, of: log)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Once the type sheet has closed: "Descanso depois desta série" opens its own sheet; "Remover série"
    /// removes the set, a set done only after a confirmation; "Copiar série" copies it, as the swipe does.
    private func actAfterTypeSheet() {
        guard let action = afterTypeSheet else { return }
        afterTypeSheet = nil
        switch action {
        case .chooseRest(let id):
            ownRestSheet = setLog(id: id).flatMap { ownRest(of: $0) }
        case .remove(let id):
            if let log = setLog(id: id) {
                requestRemoval(of: log)
            }
        case .copy(let id):
            if let log = setLog(id: id) {
                copy(log)
            }
        }
    }

    /// Opens a finished exercise, or closes it again.
    private func openOrClose(_ performed: SessionExercise) {
        withAnimation(reduceMotion ? nil : .snappy) {
            if openedFinished.contains(performed.id) {
                openedFinished.remove(performed.id)
            } else {
                openedFinished.insert(performed.id)
            }
        }
    }

    // MARK: - Swiping a set

    /// A set row started moving: the keyboard goes, saving what was typed, and another open row closes.
    private func beginSwipe() {
        focusedField = nil
        openSwipe = nil
    }

    private func swipeOpenChanged(_ log: SetLog, frame: CGRect?) {
        if let frame {
            openSwipe = OpenSwipe(setID: log.id, frame: frame)
        } else if openSwipe?.setID == log.id {
            openSwipe = nil
        }
    }

    /// "Apagar" or "Copiar" on a set: from its swipe or from VoiceOver.
    private func swipeAction(_ side: SetSwipe.Side, on log: SetLog) {
        openSwipe = nil
        switch side {
        case .delete:
            delete(log)
        case .copy:
            copy(log)
        }
    }

    /// Deletes a set at once, done or not, with "Desfazer" for 5 s; the exercise keeps at least 1 set. The
    /// rest the set's check started ends, and comes back with it. What was typed is saved first, so
    /// "Desfazer" brings it back too.
    private func delete(_ log: SetLog) {
        guard let performed = log.sessionExercise else { return }
        let ordered = performed.orderedSetLogs
        guard ordered.count > 1 else {
            toast = ToastMessage(String(localized: "O exercício precisa ter pelo menos 1 série."))
            return
        }
        guard commit(log.id) else { return }
        if focusedField?.logID == log.id {
            focusedField = nil
        }
        let number = (ordered.firstIndex { $0.id == log.id } ?? 0) + 1
        let startedRest = rest.timer.isRunning(for: session.id) && rest.timer.setID == log.id
        let savedRest = startedRest ? SavedRest(timer: rest.timer, nextSet: rest.nextSet) : nil
        do {
            let removed = try service.removeSet(log)
            rest.stop(startedBy: log.id)
            if readyRest?.setID == log.id {
                readyRest = nil
            }
            showUndo(.deleted(removed, rest: savedRest), text: String(localized: "Série \(number) apagada"))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Copies a set right below it, with "Desfazer" for 5 s. What was typed in it is saved first, so the
    /// copy has it.
    private func copy(_ log: SetLog) {
        guard commit(log.id), let performed = log.sessionExercise else { return }
        let number = (performed.orderedSetLogs.firstIndex { $0.id == log.id } ?? 0) + 1
        do {
            let copy = try service.copySet(log)
            showUndo(.copied(copy.id), text: String(localized: "Série \(number) copiada abaixo"))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func showUndo(_ undo: SetUndo, text: String) {
        toast = nil
        pendingUndo = undo
        undoMessage = UndoMessage(text)
        setActions += 1
    }

    /// "Desfazer": the set deleted comes back where it was, with the rest it had started if that rest has
    /// not reached zero; the copy goes away. Once that cannot be done (its exercise was removed, or the
    /// exercise has only the copy left), "Não dá mais para desfazer".
    private func undoLast() {
        guard let undo = pendingUndo else { return }
        pendingUndo = nil
        openSwipe = nil
        do {
            switch undo {
            case .deleted(let removed, let savedRest):
                try service.restoreSet(removed)
                if let savedRest {
                    rest.restore(savedRest.timer, nextSet: savedRest.nextSet)
                }
            case .copied(let id):
                guard let copy = setLog(id: id) else { throw SessionError.setNotRestorable }
                drafts[id] = nil
                if focusedField?.logID == id {
                    focusedField = nil
                }
                try service.removeSet(copy)
                rest.stop(startedBy: id)
                if readyRest?.setID == id {
                    readyRest = nil
                }
            }
        } catch SessionError.setNotRestorable, SessionError.lastSet, SessionError.sessionNotActive {
            toast = ToastMessage(UserFacingError.message(for: SessionError.setNotRestorable))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Removes a set; one already done is removed only after a confirmation.
    private func requestRemoval(of log: SetLog) {
        if log.isCompleted {
            setRemovalNumber = (log.sessionExercise?.orderedSetLogs.firstIndex(where: { $0.id == log.id }) ?? 0) + 1
            setPendingRemoval = log
        } else {
            remove(log)
        }
    }

    private func remove(_ log: SetLog) {
        drafts[log.id] = nil
        if focusedField?.logID == log.id {
            focusedField = nil
        }
        do {
            try service.removeSet(log)
            // The rest its check started ends with it, as when it is deleted by a swipe.
            rest.stop(startedBy: log.id)
            if readyRest?.setID == log.id {
                readyRest = nil
            }
            toast = ToastMessage(String(localized: "Série removida"))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Removes an exercise; one with sets done is removed only after a confirmation.
    private func requestRemoval(of performed: SessionExercise) {
        if performed.setLogs.contains(where: \.isCompleted) {
            exerciseRemovalName = performed.exerciseNameSnapshot
            exercisePendingRemoval = performed
        } else {
            remove(performed)
        }
    }

    private func remove(_ performed: SessionExercise) {
        let logIDs = Set(performed.setLogs.map(\.id))
        drafts.removeValues(forKeys: logIDs)
        if let field = focusedField, logIDs.contains(field.logID) {
            focusedField = nil
        }
        openedFinished.remove(performed.id)
        do {
            try service.removeExercise(performed)
            // The rest one of its sets started ends with it, as when that set is removed.
            for id in logIDs {
                rest.stop(startedBy: id)
            }
            if let setID = readyRest?.setID, logIDs.contains(setID) {
                readyRest = nil
            }
            toast = ToastMessage(String(localized: "Exercício removido do treino"))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// "Ver exercício": the typed values are saved first, as when the screen is minimized.
    private func showExercise(of performed: SessionExercise) {
        focusedField = nil
        guard commitAll() else { return }
        exerciseScreenNotice = nil
        shownExercise = ShownExercise(performed.exercise)
    }

    /// "Substituir exercício": the typed values are saved first, as for "Ver exercício"; the picker opens on
    /// the exercise's group, and says what happens to the sets done, if any.
    private func openSwap(of performed: SessionExercise) {
        focusedField = nil
        guard commitAll(), swapTarget == nil else { return }
        swapTarget = SwapTarget(
            id: performed.id,
            swap: ExerciseSwap(
                currentExerciseID: performed.exercise?.id,
                currentName: performed.exerciseNameSnapshot,
                group: performed.exercise?.muscleGroup ?? performed.muscleGroupSnapshot,
                origin: performed.setLogs.contains(where: \.isCompleted) ? .sessionAfterDoneSets : .session
            )
        )
    }

    /// Replaces the exercise chosen in the picker. The sets that change hands lose their loads, so what was
    /// typed in them goes too. Errors go back to the picker, which shows them.
    private func replace(_ performedID: UUID, with exercise: Exercise) throws {
        guard let performed = session.exercises.first(where: { $0.id == performedID }) else { throw WorkoutError.exerciseMissing }
        let logIDs = Set(performed.setLogs.filter { !$0.isCompleted }.map(\.id))
        let replacement = try service.replaceExercise(performed, with: exercise)
        drafts.removeValues(forKeys: logIDs)
        toast = ToastMessage(ExerciseSwap.notice(newName: exercise.name, keepsDoneSets: replacement.keepsDoneSets))
    }

    private func minimize() {
        focusedField = nil
        guard commitAll() else { return }
        onClose()
    }

    /// "Concluir": saves what was typed, then shows "Concluir treino?" with what the session did, or
    /// "Nenhuma série marcada" without any set done. Nothing is saved before its "Concluir e salvar".
    private func requestFinish() {
        focusedField = nil
        guard commitAll() else { return }
        finishSummary = SessionFinishSummary(
            sets: session.exercises.flatMap(\.setLogs),
            startedAt: session.startedAt,
            now: AppClock.now,
            suggestedEnd: service.suggestedEnd(for: session)
        )
    }

    /// Keeps "Nota do treino" as typed so far in "Concluir treino?". Once the session is finished or discarded
    /// there is nothing to keep: the sheet hands the note in before it asks for either. A failure shows in the
    /// sheet, and here when the sheet closes with it.
    private func saveNote(_ text: String) throws {
        guard !isClosed, session.isActive else { return }
        do {
            try service.setNote(text, of: session)
            noteFailure = nil
        } catch {
            noteFailure = UserFacingError.message(for: error)
            throw error
        }
    }

    /// Finishes or discards once "Concluir treino?" has closed, as its button asked; a confirmation
    /// cannot show while the sheet closes.
    private func actAfterFinishSheet() {
        guard let action = afterFinishSheet else {
            // Closed with a note that could not be kept.
            if let noteFailure {
                errorMessage = noteFailure
                self.noteFailure = nil
            }
            return
        }
        afterFinishSheet = nil
        switch action {
        case .finish(let end):
            finish(endingAt: end)
        case .discard:
            isConfirmingDiscard = true
        }
    }

    private func finish(endingAt end: SessionEnd) {
        // Read before finishing, which keeps only the sets done.
        let sets = session.exercises.flatMap(\.setLogs)
        let saved = SessionFinishSummary.savedText(
            doneSets: sets.filter(\.isCompleted).count,
            volumeKg: SessionProgress.volumeKg(of: sets)
        )
        let planUpdate = PlanUpdate.offer(for: session)
        do {
            try service.finishSession(session, endingAt: end)
            isClosed = true
            rest.stop()
            rootFeedback?.show(saved)
            onFinish(planUpdate)
            onClose()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func discard() {
        isClosed = true
        do {
            try service.discardSession(session)
            drafts.removeAll()
            rest.stop()
            rootFeedback?.show(String(localized: "Treino descartado"))
            onClose()
        } catch {
            isClosed = false
            errorMessage = UserFacingError.message(for: error)
        }
    }
}

/// Brings the set `target` to the middle of the list, once, and clears it.
private struct ScrollsToSet: ViewModifier {
    @Binding var target: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onChange(of: target) { _, setID in
                    guard let setID else { return }
                    target = nil
                    withAnimation(reduceMotion ? nil : .default) {
                        proxy.scrollTo(setID, anchor: .center)
                    }
                }
        }
    }
}
