import OSLog
import SwiftData
import SwiftUI

private let editorLogger = Logger(subsystem: AppLog.subsystem, category: "workout-editor")

/// A planned workout, created or edited on one screen: every exercise with its planned sets, edited in
/// place. The number of a set shows its type and opens the set type sheet, with the rest after it;
/// "+ Adicionar série" copies the last set; the menus rename, reorder, put exercises together ("Bi-set",
/// "Tri-set"), write a note and delete; "Iniciar" starts the workout.
///
/// Every change is saved right away. A typed value is saved when its field loses focus, with the
/// keyboard's OK, when the screen closes, when the workout starts or when the app leaves the
/// foreground, which leaves it in its field as it was; never at each key. The sets are rows of a list, which creates and reuses rows as they
/// scroll: typed values are kept here (`drafts`), never in a row, so one that scrolls out of sight is
/// still saved.
struct WorkoutEditorView: View {
    let workout: Workout
    /// Starts the workout ("Iniciar"), with the same rules as the ▶ of the Treinos tab.
    let sessionActions: SessionActions

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    /// With VoiceOver, exercises are reordered with the arrows of "Ordenar exercícios", not by holding them.
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Shows the notices ("Nome salvo"), and a failure once this screen has closed.
    @Environment(RootFeedback.self) private var rootFeedback: RootFeedback?
    @Environment(RepeatedTapShield.self) private var tapShield: RepeatedTapShield?
    /// Typed values not saved yet, by field.
    @State private var drafts: [PlannedSetField: String] = [:]
    @FocusState private var focusedField: PlannedSetField?
    @State private var isOrdering = false
    /// The exercise held with "Ordenar segurando", the finger's height and the list's scroll.
    @State private var lift: EditorLift?
    /// The cards of the list shown while an exercise is held, by position, in that list's coordinates.
    @State private var liftFrames: [Int: CGRect] = [:]
    /// The height of that list, all its cards included.
    @State private var liftContentHeight: CGFloat = 0
    /// The part of the screen that list shows, in the window.
    @State private var liftViewport: CGRect = .zero
    /// A light vibration when an exercise is lifted and when it is released.
    @State private var liftFeedback = 0
    /// The exercise to bring to the middle of the screen once released.
    @State private var scrollTarget: UUID?
    @State private var isPickingExercises = false
    @State private var isRenaming = false
    @State private var isConfirmingDelete = false
    /// The exercise about to be removed, with its name taken when the question was asked.
    @State private var removal: PendingRemoval?
    /// The planned set whose type sheet is open.
    @State private var typeSheet: TypeSheetTarget?
    /// Whether "Descanso depois desta série" was tapped in the type sheet, for once it has closed.
    @State private var restAfterTypeSheet: UUID?
    /// The set whose "Descanso depois da série N" is open.
    @State private var ownRestSheet: OwnRest?
    /// The exercise whose "Nota do exercício" is open.
    @State private var noteSheet: ExerciseNoteTarget?
    /// The exercise whose "Descanso entre séries" is open.
    @State private var restSheet: RestSheetTarget?
    /// The exercise whose rest was just chosen, for the moment its capsule is outlined.
    @State private var highlightedRest: UUID?
    /// The exercise whose rest was chosen in the sheet, outlined once the sheet has closed.
    @State private var chosenRest: UUID?
    /// The exercise whose screen "Ver exercício" opened.
    @State private var shownExercise: ShownExercise?
    /// The exercise "Substituir exercício" replaces, while its picker is open.
    @State private var swapTarget: SwapTarget?
    /// Set right before the workout is deleted, so the view stops reading it.
    @State private var isDeleted = false
    @State private var errorMessage: String?

    @ScaledMetric(relativeTo: .body) private var menuSide: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var addExercisesHeight: CGFloat = 42
    @ScaledMetric(relativeTo: .body) private var startHeight: CGFloat = 46

    private struct PendingRemoval {
        let item: WorkoutExercise
        let name: String
    }

    private struct SwapTarget: Identifiable {
        /// The workout item replaced.
        let id: UUID
        let swap: ExerciseSwap
    }

    private struct TypeSheetTarget: Identifiable {
        let type: SetType
        let canRemove: Bool
        /// The set, with its number and the rest after it.
        let rest: OwnRest

        var id: UUID { rest.id }
    }

    private struct RestSheetTarget: Identifiable {
        let id: UUID
        let name: String
        let seconds: Int
    }

    private var service: WorkoutService {
        WorkoutService(context: context)
    }

    /// How the rows move as the exercises change places; at once with "Reduzir movimento".
    private var motion: Animation? { reduceMotion ? nil : .default }

    var body: some View {
        if isDeleted {
            Theme.Colors.screenBackground.ignoresSafeArea()
        } else {
            editor
        }
    }

    private var editor: some View {
        let items = workout.orderedExercises
        let setsByItem = items.map(\.orderedPlannedSets)

        return ScrollViewReader { proxy in
            editorList(items: items, setsByItem: setsByItem)
                .onChange(of: scrollTarget) { _, target in
                    guard let target else { return }
                    scrollTarget = nil
                    // Once the list has the new order.
                    Task { @MainActor in
                        proxy.scrollTo(EditorScrollID(itemID: target), anchor: .center)
                    }
                }
        }
    }

    private func editorList(items: [WorkoutExercise], setsByItem: [[PlannedSet]]) -> some View {
        List {
            listContent(items: items, setsByItem: setsByItem)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollDismissesKeyboard(.interactively)
        // While an exercise is held, the list of "Ordenar exercícios" over the cards, with it under the
        // finger; the screen below does not scroll.
        .overlay(alignment: .top) {
            if let lift {
                liftOverlay(items: items, setsByItem: setsByItem, lift: lift)
            }
        }
        .scrollDisabled(lift != nil)
        .sensoryFeedback(.impact(weight: .light), trigger: liftFeedback)
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar(canReorder: items.count > 1)
        }
        .keyboardOK(isTyping: focusedField != nil) {
            focusedField = nil
        }
        .screenBackground()
        // The navigation bar is hidden for the model's own top row; the swipe back stays. The tab bar is
        // hidden too, as in the model.
        .background(InteractivePopEnabler())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onChange(of: focusedField) { previous, _ in
            if let previous {
                commit(previous)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                storeTypedOnLeavingTheApp()
            }
        }
        .onChange(of: items.count) { _, count in
            if count < 2 {
                isOrdering = false
            }
        }
        .onDisappear {
            commitAll()
            // A swipe back in the middle of an order finishes it.
            if isOrdering, !isDeleted {
                finishOrdering()
            }
            // A swipe back closes the screen before a failure can keep it open: the root of the app
            // shows it, as this screen's own alert would never be seen.
            if let errorMessage, let rootFeedback {
                self.errorMessage = nil
                rootFeedback.errorMessage = errorMessage
            }
        }
        .sheet(item: $typeSheet, onDismiss: {
            guard let id = restAfterTypeSheet else { return }
            restAfterTypeSheet = nil
            openOwnRest(ofSetWithID: id)
        }) { target in
            SetTypeSheet(
                number: target.rest.number,
                selected: target.type,
                removalUnavailableReason: target.canRemove ? nil : String(localized: "O exercício precisa ter pelo menos 1 série."),
                rest: target.rest,
                onChoose: { (type: SetType) in setType(type, ofSetWithID: target.id) },
                onChooseRest: { restAfterTypeSheet = target.id },
                onRemove: { removeSet(withID: target.id) }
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
                rootFeedback?.show(ExerciseNoteSheet.notice(before: target.note, after: target.exercise.note))
            }
        }
        .sheet(item: $restSheet, onDismiss: {
            highlightedRest = chosenRest
            chosenRest = nil
        }) { target in
            RestPickerSheet(exerciseName: target.name, selected: target.seconds) { seconds in
                setRest(seconds, ofExerciseWithID: target.id)
            }
        }
        .task(id: highlightedRest) {
            // The outline of the capsule whose rest was just chosen goes after 0,9 s.
            guard highlightedRest != nil else { return }
            do {
                try await Task.sleep(for: .seconds(0.9))
            } catch {
                return
            }
            highlightedRest = nil
        }
        .fullScreenCover(isPresented: $isPickingExercises) {
            ExercisePickerView(workoutExerciseIDs: Set(workout.exercises.compactMap { $0.exercise?.id })) { exercises in
                try service.addExercises(exercises, to: workout)
            }
        }
        .fullScreenCover(item: $swapTarget) { target in
            ExercisePickerView(swapping: target.swap, workoutExerciseIDs: Set(workout.exercises.compactMap { $0.exercise?.id })) { exercise in
                guard let item = workout.exercises.first(where: { $0.id == target.id }) else { throw WorkoutError.exerciseMissing }
                try service.replaceExercise(of: item, with: exercise)
                rootFeedback?.show(ExerciseSwap.notice(newName: exercise.name, keepsDoneSets: false))
            }
        }
        .navigationDestination(item: $shownExercise) { shown in
            ExerciseDetailView(exercise: shown.exercise, origin: .workout(name: workout.name))
        }
        .sheet(isPresented: $isRenaming) {
            WorkoutNameSheet(title: "Renomear treino", initialName: workout.name) { name in
                try service.rename(workout, to: name)
                rootFeedback?.show(String(localized: "Nome salvo"))
            }
        }
        .errorAlert($errorMessage)
    }

    // MARK: - Rows

    /// The rows of the list: the title, then the exercises to reorder, the empty card, or the legend,
    /// the exercise cards and the buttons at the end.
    @ViewBuilder
    private func listContent(items: [WorkoutExercise], setsByItem: [[PlannedSet]]) -> some View {
        titleRow(items: items, setCount: setsByItem.reduce(0) { $0 + $1.count })

        if isOrdering {
            // Outside edit mode, so no drag handle: a touch and hold on a row drags it, and ↑ ↓ move it.
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                orderingRow(item, at: index, count: items.count)
            }
            .onMove(perform: moveExercises)
        } else if items.isEmpty {
            EditorEmptyCard {
                isPickingExercises = true
            }
            .editorRow(top: 0, bottom: 0)
        } else {
            let groups = items.map(\.groupEntry)
            let positions = ExerciseGroups.positions(in: groups)
            // 14 below the title and above the cards, the gap between the blocks of the model's editor.
            SetTypeLegend(types: SetType.legend(using: setsByItem.joined().map(\.setType)))
                .editorRow(top: 0, bottom: 14)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                exerciseCard(
                    item,
                    sets: setsByItem[index],
                    canReorder: items.count > 1,
                    group: positions[index],
                    joinOption: ExerciseGroups.joinOption(at: index, in: groups)
                )
            }
            bottomButtons
        }
    }

    /// "‹ Treinos" and the ⋯ menu, or "Concluir" while the exercises are reordered. It stays in place.
    private func topBar(canReorder: Bool) -> some View {
        HStack(spacing: 8) {
            TextBackButton(title: "Treinos", action: goBack)
                .accessibilityIdentifier("workout.back")
            Spacer(minLength: 8)
            if isOrdering || lift != nil {
                Button {
                    withAnimation(motion) {
                        finishOrdering()
                    }
                } label: {
                    Text("Concluir")
                        .scaledFont(13, weight: .bold)
                        .foregroundStyle(Theme.Colors.primaryButtonText)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .background(Theme.Colors.primaryButton, in: Capsule())
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("workout.ordering.done")
            } else {
                Menu {
                    Button("Renomear treino", systemImage: "pencil") {
                        focusedField = nil
                        isRenaming = true
                    }
                    if canReorder {
                        Button("Ordenar exercícios", systemImage: "arrow.up.arrow.down", action: startOrdering)
                    }
                    Button("Excluir treino", systemImage: "trash", role: .destructive) {
                        focusedField = nil
                        isConfirmingDelete = true
                    }
                } label: {
                    AppIcon(.more, size: 16)
                        .foregroundStyle(Theme.Colors.mediumText)
                        .frame(width: menuSide, height: menuSide)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .frame(width: max(44, menuSide), height: max(44, menuSide))
                        .contentShape(Rectangle())
                }
                .padding(.trailing, min(0, (menuSide - 44) / 2))
                .accessibilityLabel(Text("Opções do treino"))
                .accessibilityIdentifier("workout.menu")
                // On the ⋯ itself, so the confirmation points to the button it came from.
                .confirmationDialog(
                    Text("Excluir “\(workout.name)”?"),
                    isPresented: $isConfirmingDelete,
                    titleVisibility: .visible
                ) {
                    Button("Excluir treino", role: .destructive, action: deleteWorkout)
                    Button("Cancelar", role: .cancel) {}
                } message: {
                    Text("O histórico dos treinos já feitos continua salvo. Não dá para desfazer.")
                }
            }
        }
        .padding(.horizontal, Theme.Metrics.screenPadding)
        // The model's 8 above its 36-point top row, with the 44-point controls centered on it.
        .padding(.top, 4)
        .background(Theme.Colors.screenBackground)
    }

    /// The workout's name and "4 exercícios · 15 séries", or "Nenhum exercício ainda".
    private func titleRow(items: [WorkoutExercise], setCount: Int) -> some View {
        titleContent(items: items, setCount: setCount)
            // 8 below the top row and 14 above the next block, as in the model; while reordering, the rows
            // keep 6 of their own above each card.
            .editorRow(top: 4, bottom: isOrdering ? 8 : 14)
    }

    private func titleContent(items: [WorkoutExercise], setCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(workout.name)
                .scaledFont(29, weight: .heavy, lineHeight: 1.05)
                .tracking(-0.5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("workout.title")
            Text(verbatim: items.isEmpty
                ? String(localized: "Nenhum exercício ainda")
                : WorkoutListSummary.cardSummary(exercises: items.count, sets: setCount))
                .scaledFont(13)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityIdentifier("workout.summary")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The rows of one exercise, drawn as one card: its header, its note, the set columns, the sets and
    /// "+ Adicionar série"; above the first card of a "bi-set" or "tri-set", its label. Built here rather than
    /// in the list, so the compiler checks it on its own.
    private func exerciseCard(
        _ item: WorkoutExercise,
        sets: [PlannedSet],
        canReorder: Bool,
        group: ExerciseGroups.Position?,
        joinOption: ExerciseGroups.JoinOption
    ) -> some View {
        let gap = editorCardGap(after: group)
        let note = item.exercise?.note
        // A group, so the list takes each of these as its own row.
        return Group {
            if let group, group.isFirst {
                ExerciseGroupLabel(position: group, bottom: 8, identifier: "workout.group")
            }
            EditorExerciseHeader(
                item: item,
                canReorder: canReorder,
                group: group,
                joinOption: joinOption,
                isConfirmingRemoval: isConfirmingRemoval(of: item),
                removalName: removal.flatMap { $0.item.id == item.id ? $0.name : nil } ?? EditorExerciseInfo.name(of: item.exercise),
                onShowExercise: { showExercise(of: item) },
                onSwap: { openSwap(of: item) },
                onReorder: startOrdering,
                onJoin: { joinWithNext(item) },
                onSplit: { leaveGroup(item) },
                onNote: { openNote(of: item) },
                onRemove: { confirmRemoval(of: item) },
                onConfirmRemoval: confirmedRemoval,
                hold: EditorHoldGesture(
                    isEnabled: canReorder && !isOrdering && !isVoiceOverOn,
                    onLift: { fingerY in startLift(of: item, at: fingerY) },
                    onMove: { fingerY in lift?.move(to: fingerY) },
                    onDrop: endLift
                )
            )
            // 12 from the card's left edge to the icon, as in the model; the ⋯ keeps its place.
            .cardSegmentRow(.top, group: group, gap: gap, leading: editorCardInset)
            .id(EditorScrollID(itemID: item.id))
            if let note {
                // As wide as in the model: 8 inside the card.
                ExerciseNoteButton(note: note, top: 15) {
                    openNote(of: item)
                }
                .cardSegmentRow(.middle, group: group, gap: gap)
            }
            PlannedSetColumns(isBelowNote: note != nil)
                .cardSegmentRow(.middle, group: group, gap: gap, leading: editorCardInset, trailing: editorCardInset)
            ForEach(Array(sets.enumerated()), id: \.element.id) { index, plannedSet in
                PlannedSetRow(
                    number: index + 1,
                    plannedSet: plannedSet,
                    isBelowRestLine: index > 0 && sets[index - 1].restSeconds != nil,
                    isLast: index == sets.count - 1,
                    text: { (field: PlannedSetField) -> Binding<String> in text(of: field, in: plannedSet) },
                    focusedField: $focusedField,
                    onChooseType: { openTypeSheet(for: plannedSet) },
                    onChooseRest: { openOwnRest(ofSetWithID: plannedSet.id) }
                )
                .cardSegmentRow(.middle, group: group, gap: gap, leading: editorCardInset, trailing: editorCardInset)
            }
            EditorAddSetRow(
                restSeconds: item.restSeconds,
                gap: gap,
                isRestHighlighted: highlightedRest == item.id,
                onRest: { openRestSheet(for: item) }
            ) {
                addSet(to: item)
            }
            .cardSegmentRow(.bottom, group: group, gap: gap, leading: editorCardInset, trailing: editorCardInset)
        }
    }

    /// An exercise while reordering: a card of its own, with ↑ ↓ inside it.
    private func orderingRow(_ item: WorkoutExercise, at index: Int, count: Int) -> some View {
        EditorOrderingRow(
            item: item,
            canMoveUp: index > 0,
            canMoveDown: index < count - 1,
            onMoveUp: { moveExercise(at: index, by: -1) },
            onMoveDown: { moveExercise(at: index, by: 1) }
        )
        .listRowInsets(EdgeInsets(
            top: 6,
            leading: Theme.Metrics.screenPadding + 12,
            bottom: 6,
            trailing: Theme.Metrics.screenPadding + 8
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.Colors.cardBackground)
                .padding(.horizontal, Theme.Metrics.screenPadding)
                .padding(.vertical, 6)
        )
    }

    /// The list of "Ordenar exercícios" while an exercise is held: the title, then the cards, laid out as
    /// the list's rows of that mode (6 above and below each card), scrolled so the one held starts under the
    /// finger, where it was; near the top or the bottom of the screen it scrolls by itself. It is hidden
    /// until laid out, and stops the touches of the screen below; VoiceOver uses the arrows of "Ordenar
    /// exercícios" instead.
    private func liftOverlay(items: [WorkoutExercise], setsByItem: [[PlannedSet]], lift: EditorLift) -> some View {
        let laidOut = items.indices.compactMap { liftFrames[$0] }
        let finger = lift.fingerInList(viewport: liftViewport)
        let frames = laidOut.count == items.count && finger != nil ? laidOut : []
        let scrollsByItself = lift.scrollsByItself(in: liftViewport)
        return VStack(alignment: .leading, spacing: 0) {
            titleContent(items: items, setCount: setsByItem.reduce(0) { $0 + $1.count })
                .padding(.top, 4)
                .padding(.bottom, 8)
                .padding(.horizontal, Theme.Metrics.screenPadding)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                EditorLiftCard(
                    item: item,
                    index: index,
                    count: items.count,
                    isLifted: index == lift.from,
                    offset: frames.isEmpty ? 0 : EditorLift.offset(of: index, from: lift.from, fingerY: finger ?? 0, frames: frames)
                )
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(Self.liftSpace))
                } action: { frame in
                    liftFrames[index] = frame
                    placeLift()
                }
                .padding(.horizontal, Theme.Metrics.screenPadding)
                .padding(.vertical, 6)
                .zIndex(index == lift.from ? 1 : 0)
            }
        }
        // As tall as its cards, whatever the screen's height; what is out of the screen is cut.
        .fixedSize(horizontal: false, vertical: true)
        .coordinateSpace(.named(Self.liftSpace))
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            liftContentHeight = height
            placeLift()
        }
        .offset(y: -(lift.scroll ?? 0))
        .opacity(lift.scroll == nil ? 0 : 1)
        // Exactly as tall as the screen's list, even when the cards are taller (a frame with only a maximum
        // would grow with them, and its bottom, where the list scrolls by itself, would be off the screen).
        .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            liftViewport = frame
            placeLift()
        }
        .background(Theme.Colors.screenBackground)
        .contentShape(Rectangle())
        .accessibilityHidden(true)
        // About 60 steps a second while the finger is near an edge, until the list reaches its end; each
        // step as far as the time since the last one asks.
        .task(id: scrollsByItself) {
            guard scrollsByItself else { return }
            let clock = ContinuousClock()
            var last = clock.now
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .milliseconds(16))
                } catch {
                    return
                }
                let now = clock.now
                let seconds = (now - last) / .seconds(1)
                last = now
                guard var current = self.lift, current.autoScroll(in: liftViewport, seconds: seconds) else { return }
                self.lift = current
            }
        }
    }

    /// The coordinate space of the list shown while an exercise is held: its top, not scrolled.
    private nonisolated static let liftSpace = "editor.lift"

    /// Once the list shown while an exercise is held is laid out: scrolls it so the card held is under the
    /// finger; when the list or the screen changes after that (the keyboard closing), its scroll's range
    /// follows.
    private func placeLift() {
        guard var lift, liftViewport.height > 0, liftContentHeight > 0 else { return }
        let frames = lift.itemIDs.indices.compactMap { liftFrames[$0] }
        guard frames.count == lift.itemIDs.count else { return }
        lift.place(frames: frames, contentHeight: liftContentHeight, viewport: liftViewport)
        if lift != self.lift {
            self.lift = lift
        }
    }

    /// "Adicionar exercícios", dashed, and "▶ Iniciar <nome>".
    private var bottomButtons: some View {
        let dashed = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return VStack(spacing: 14) {
            Button {
                focusedField = nil
                isPickingExercises = true
            } label: {
                HStack(spacing: 6) {
                    AppIcon(.plus, size: 14)
                    Text("Adicionar exercícios")
                }
                .scaledFont(13, weight: .bold)
                .foregroundStyle(Theme.Colors.lightAccent)
                .frame(maxWidth: .infinity, minHeight: addExercisesHeight)
                .overlay(dashed.strokeBorder(Theme.Colors.dashedBorder, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                // A point above and one below answer too: 44 points to touch.
                .padding(.vertical, 1)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, -1)
            .accessibilityIdentifier("workout.addExercises")

            Button(action: start) {
                HStack(spacing: 9) {
                    AppIcon(.playHero, size: 14)
                    Text("Iniciar \(workout.name)")
                }
                .scaledFont(15, weight: .bold)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: startHeight)
                .background(Theme.Colors.primaryButton, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout.start")
        }
        .editorRow(top: 2, bottom: Theme.Metrics.screenPadding)
    }

    /// Whether the question before removing is open for `item`.
    private func isConfirmingRemoval(of item: WorkoutExercise) -> Binding<Bool> {
        Binding(
            get: { removal?.item.id == item.id },
            set: { if !$0 { removal = nil } }
        )
    }

    // MARK: - Typed values

    /// The text of a field: what is being typed, or the stored value.
    private func text(of field: PlannedSetField, in plannedSet: PlannedSet) -> Binding<String> {
        Binding(
            get: { drafts[field] ?? PlannedSetEditing.text(of: field.kind, in: PlannedSetValues(plannedSet)) },
            set: { drafts[field] = $0 }
        )
    }

    private func plannedSet(withID id: UUID) -> PlannedSet? {
        for item in workout.exercises {
            if let plannedSet = item.plannedSets.first(where: { $0.id == id }) {
                return plannedSet
            }
        }
        return nil
    }

    /// Saves what was typed in a field, if it changed the set. Invalid values are not saved: the field
    /// shows the stored value again and the problem is reported. A maximum left below the minimum (or the
    /// other way round) moves the other value and shows a short notice. Returns whether nothing failed.
    @discardableResult
    private func commit(_ field: PlannedSetField) -> Bool {
        guard let typed = drafts.removeValue(forKey: field), let plannedSet = plannedSet(withID: field.setID) else { return true }
        let stored = PlannedSetValues(plannedSet)
        do {
            let outcome = try PlannedSetEditing.outcome(editing: field.kind, text: typed, stored: stored)
            guard outcome.values != stored else { return true }
            try service.updatePlannedSet(plannedSet, values: outcome.values)
            if outcome.rangeWasAdjusted {
                rootFeedback?.show(String(localized: "O máximo não pode ser menor que o mínimo."))
            }
            return true
        } catch {
            errorMessage = UserFacingError.message(for: error)
            return false
        }
    }

    /// Saves every typed value. Returns whether nothing failed, so a failure is shown before the
    /// screen closes or the workout starts.
    @discardableResult
    private func commitAll() -> Bool {
        var succeeded = true
        for field in Array(drafts.keys) {
            if !commit(field) {
                succeeded = false
            }
        }
        return succeeded
    }

    /// Saves every typed value or, with one that is not valid, none: each stays in its field, and the problem is
    /// reported.
    private func commitAllIfValid() -> Bool {
        do {
            for (field, typed) in drafts {
                if let plannedSet = plannedSet(withID: field.setID) {
                    _ = try PlannedSetEditing.outcome(editing: field.kind, text: typed, stored: PlannedSetValues(plannedSet))
                }
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
            return false
        }
        return commitAll()
    }

    /// The app leaves the screen, and may be closed there: what is typed is saved and stays in its field as it is,
    /// so "82," still goes on to "82,5". One end of a range that would move the other is probably half typed: it
    /// only stays.
    private func storeTypedOnLeavingTheApp() {
        for (field, typed) in drafts {
            guard let plannedSet = plannedSet(withID: field.setID) else { continue }
            let stored = PlannedSetValues(plannedSet)
            do {
                let outcome = try PlannedSetEditing.outcome(editing: field.kind, text: typed, stored: stored)
                guard outcome.values != stored, !outcome.rangeWasAdjusted else { continue }
                try service.updatePlannedSet(plannedSet, values: outcome.values)
            } catch {
                // Not finished yet, or not saved: the field saves it again, and says what is wrong, when it is left.
                editorLogger.info("A typed set was not saved on leaving the app: \(String(describing: error), privacy: .private)")
            }
        }
    }

    // MARK: - Actions

    /// "‹ Treinos": closes the screen once every typed value is saved; a value that cannot be saved
    /// is reported and the screen stays.
    private func goBack() {
        focusedField = nil
        guard commitAll() else { return }
        if isOrdering {
            finishOrdering()
        }
        dismiss()
    }

    /// "Iniciar": starts the workout once every typed value is saved, so it starts with them.
    private func start() {
        focusedField = nil
        guard commitAll() else { return }
        sessionActions.start(workout)
    }

    private func startOrdering() {
        focusedField = nil
        commitAll()
        withAnimation(motion) {
            isOrdering = true
        }
    }

    /// "Concluir", a swipe back, or an exercise held and released: the cards come back, and a group whose
    /// exercises are no longer next to each other ends, with a notice.
    private func finishOrdering() {
        isOrdering = false
        do {
            if let message = try service.settleGroups(in: workout).message {
                rootFeedback?.show(message)
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    // MARK: - "Bi-set" and "tri-set"

    /// "Juntar com o próximo", once even with a double tap: "BI-SET: Supino Reto + Supino Inclinado".
    private func joinWithNext(_ item: WorkoutExercise) {
        tapShield?.protectScreen()
        focusedField = nil
        commitAll()
        do {
            let hasJoined = try withAnimation(motion) { try service.joinWithNext(item) }
            guard hasJoined else { return }
            let items = workout.orderedExercises
            guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
            let groups = items.map(\.groupEntry)
            if let position = ExerciseGroups.positions(in: groups)[index] {
                let names = items[ExerciseGroups.members(of: index, in: groups)].map { EditorExerciseInfo.name(of: $0.exercise) }
                rootFeedback?.show(position.joinedNotice(names: names))
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// "Separar do grupo", once even with a double tap.
    private func leaveGroup(_ item: WorkoutExercise) {
        tapShield?.protectScreen()
        focusedField = nil
        commitAll()
        do {
            let hasLeft = try withAnimation(motion) { try service.leaveGroup(item) }
            guard hasLeft else { return }
            rootFeedback?.show(String(localized: "Separado do grupo"))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    // MARK: - Note

    private func openNote(of item: WorkoutExercise) {
        guard let exercise = item.exercise else { return }
        focusedField = nil
        commitAll()
        noteSheet = ExerciseNoteTarget(exercise, name: exercise.name)
    }

    // MARK: - Sets

    /// Opens the set type sheet of a set; what is typed is saved first. With a value that is not valid, the sheet
    /// does not open.
    private func openTypeSheet(for plannedSet: PlannedSet) {
        guard let rest = ownRest(of: plannedSet), commitAllIfValid() else { return }
        focusedField = nil
        typeSheet = TypeSheetTarget(
            type: plannedSet.setType,
            canRemove: (plannedSet.workoutExercise?.plannedSets.count ?? 0) > 1,
            rest: rest
        )
    }

    /// "Descanso depois da série N", from the type sheet or from the line below the set.
    private func openOwnRest(ofSetWithID id: UUID) {
        guard let plannedSet = plannedSet(withID: id), let rest = ownRest(of: plannedSet) else { return }
        focusedField = nil
        commitAll()
        ownRestSheet = rest
    }

    /// The rest after a set, for its sheets.
    private func ownRest(of plannedSet: PlannedSet) -> OwnRest? {
        guard let item = plannedSet.workoutExercise else { return nil }
        return OwnRest(
            of: plannedSet.id,
            in: item.orderedPlannedSets.map(\.id),
            seconds: plannedSet.restSeconds,
            exerciseSeconds: item.restSeconds
        )
    }

    private func setOwnRest(_ seconds: Int?, of rest: OwnRest) {
        guard let plannedSet = plannedSet(withID: rest.id) else { return }
        do {
            try service.setOwnRest(seconds, of: plannedSet)
            rootFeedback?.show(OwnRest.notice(number: rest.number, seconds: seconds))
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func openRestSheet(for item: WorkoutExercise) {
        focusedField = nil
        commitAll()
        restSheet = RestSheetTarget(id: item.id, name: EditorExerciseInfo.name(of: item.exercise), seconds: item.restSeconds)
    }

    private func setRest(_ seconds: Int, ofExerciseWithID id: UUID) {
        guard let item = workout.exercises.first(where: { $0.id == id }) else { return }
        do {
            try service.setRestSeconds(seconds, of: item)
            chosenRest = id
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func setType(_ type: SetType, ofSetWithID id: UUID) {
        guard let plannedSet = plannedSet(withID: id) else { return }
        do {
            try service.setType(type, of: plannedSet)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func removeSet(withID id: UUID) {
        guard let plannedSet = plannedSet(withID: id) else { return }
        drafts = drafts.filter { $0.key.setID != id }
        do {
            try service.removePlannedSet(plannedSet)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func addSet(to item: WorkoutExercise) {
        focusedField = nil
        commitAll()
        do {
            try service.addPlannedSetCopyingLast(to: item)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// "Ver exercício": the typed values are saved first; a value that cannot be saved keeps the editor on
    /// screen with its error, as "‹ Treinos" and "Iniciar" do.
    private func showExercise(of item: WorkoutExercise) {
        focusedField = nil
        guard commitAll() else { return }
        shownExercise = ShownExercise(item.exercise)
    }

    /// "Substituir exercício": the typed values are saved first, as for "Ver exercício"; the picker opens on
    /// the exercise's group.
    private func openSwap(of item: WorkoutExercise) {
        focusedField = nil
        guard commitAll(), swapTarget == nil else { return }
        swapTarget = SwapTarget(
            id: item.id,
            swap: ExerciseSwap(
                currentExerciseID: item.exercise?.id,
                currentName: EditorExerciseInfo.name(of: item.exercise),
                group: item.exercise?.muscleGroup,
                origin: .editor
            )
        )
    }

    private func confirmRemoval(of item: WorkoutExercise) {
        focusedField = nil
        commitAll()
        removal = PendingRemoval(item: item, name: EditorExerciseInfo.name(of: item.exercise))
    }

    /// "Remover do treino" in the question: removes the exercise it was asked about.
    private func confirmedRemoval() {
        guard let item = removal?.item else { return }
        removal = nil
        removeExercise(item)
    }

    private func removeExercise(_ item: WorkoutExercise) {
        let setIDs = Set(item.plannedSets.map(\.id))
        drafts = drafts.filter { !setIDs.contains($0.key.setID) }
        do {
            try service.removeExercise(item)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Half a second on the top of `item`: the list of "Ordenar exercícios" shows, with it under the finger.
    private func startLift(of item: WorkoutExercise, at fingerY: CGFloat) {
        let items = workout.orderedExercises
        guard lift == nil, !isOrdering, items.count > 1, let from = items.firstIndex(where: { $0.id == item.id }) else { return }
        focusedField = nil
        commitAll()
        liftFrames = [:]
        liftContentHeight = 0
        liftViewport = .zero
        lift = EditorLift(from: from, fingerY: fingerY, itemIDs: items.map(\.id))
        liftFeedback += 1
    }

    /// Released: the exercise goes where the finger left it, the cards come back and the screen brings it
    /// to the middle. Cancelled by the system, before the list was laid out, or with the workout changed
    /// meanwhile, nothing moves.
    private func endLift(released: Bool) {
        guard let lift else { return }
        let items = workout.orderedExercises
        let laidOut = items.indices.compactMap { liftFrames[$0] }
        let isSameList = items.map(\.id) == lift.itemIDs && laidOut.count == items.count
        let finger = lift.fingerInList(viewport: liftViewport)
        let destination = released && isSameList && finger != nil
            ? EditorLift.destination(from: lift.from, fingerY: finger ?? 0, frames: laidOut)
            : lift.from
        self.lift = nil
        liftFrames = [:]
        liftFeedback += 1
        if destination != lift.from {
            moveExercises(from: IndexSet(integer: lift.from), to: EditorLift.moveOffset(from: lift.from, to: destination))
            finishOrdering()
        }
        if lift.itemIDs.indices.contains(lift.from) {
            scrollTarget = lift.itemIDs[lift.from]
        }
    }

    /// ↑ or ↓: the exercise at `index` one place up (`offset` −1) or down (+1).
    private func moveExercise(at index: Int, by offset: Int) {
        // As in a drag: the exercise goes before the one at the destination, counted before it moves.
        let destination = offset < 0 ? index - 1 : index + 2
        withAnimation(motion) {
            moveExercises(from: IndexSet(integer: index), to: destination)
        }
    }

    private func moveExercises(from source: IndexSet, to destination: Int) {
        do {
            try service.moveExercises(in: workout, fromOffsets: source, toOffset: destination)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private func deleteWorkout() {
        drafts = [:]
        isDeleted = true
        do {
            try service.delete(workout)
            rootFeedback?.show(String(localized: "Treino excluído"))
            dismiss()
        } catch {
            isDeleted = false
            errorMessage = UserFacingError.message(for: error)
        }
    }
}

/// The top of an exercise's card, as the screen scrolls to it.
private struct EditorScrollID: Hashable {
    let itemID: UUID
}

private extension View {
    /// A row of the editor outside the exercise cards: the screen margins, no separator, no background.
    func editorRow(top: CGFloat, bottom: CGFloat) -> some View {
        listRowInsets(EdgeInsets(
            top: top,
            leading: Theme.Metrics.screenPadding,
            bottom: bottom,
            trailing: Theme.Metrics.screenPadding
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}
