import SwiftData
import SwiftUI
import UIKit

/// The app's main navigation: five tabs.
///
/// While a session is in progress, the tabs show the "Treino em andamento" bar above the tab bar
/// (except Início, whose "Treino de hoje" card offers "Continuar"), and the session screen opens
/// over the tabs. Sessions are started only here, through `SessionActions`.
struct RootView: View {
    /// The tabs, so a screen can open another one ("Ver tudo" in Treinos opens the Histórico).
    private enum AppTab: Hashable {
        case home, workouts, exercises, history, settings
    }

    @Query(SessionService.activeSessionsDescriptor) private var activeSessions: [Session]
    @Environment(\.modelContext) private var context
    @State private var selectedTab = AppTab.home
    /// The session shown over the tabs; `nil` while it is minimized or when none is in progress.
    @State private var openedSession: Session?
    @State private var isSessionInProgress = false
    /// The rest between sets of the session in progress and its notice. Kept here, so it goes on while
    /// the session screen is minimized; its end time is kept in the preferences, never in the store.
    @State private var rest = RestController(
        settings: SessionSettings(store: AppPreferences.store),
        center: RestAlertCenterFactory.make(),
        store: AppPreferences.store
    )
    @Environment(\.scenePhase) private var scenePhase
    /// Rests that reached zero while the session screen was not open, for the vibration.
    @State private var restsEndedElsewhere = 0
    /// The notices over every tab, and the root's errors, its own and those of screens that already closed.
    @State private var feedback = RootFeedback()
    /// The finished sessions corrected or deleted, for the screens that read them once.
    @State private var historyChanges = HistoryChanges()
    /// Changed to show the Início from its top, with nothing open over it.
    @State private var homeStackID = UUID()
    /// The workout whose editor the Treinos tab opens: one created by "Adicionar a um treino" elsewhere.
    @State private var requestedWorkout: Workout?
    /// What a session just finished did differently from its workout, offered once its screen has closed.
    @State private var finishedPlanUpdate: PlanUpdate?
    /// "Atualizar o treino Push?".
    @State private var planUpdate: PlanUpdate?

    /// The selected tab; a tap on the Início or the Histórico starts the measure of how long it takes to
    /// show (`PerformanceTrace`), which the screen ends at its first frame.
    private var tabSelection: Binding<AppTab> {
        Binding {
            selectedTab
        } set: { tab in
            if tab != selectedTab {
                switch tab {
                case .home: PerformanceTrace.begin(.home)
                case .history: PerformanceTrace.begin(.history)
                default: break
                }
            }
            selectedTab = tab
        }
    }

    var body: some View {
        // Normally at most one; should there be more, the most recent is shown first.
        let currentSession = activeSessions.first
        @Bindable var feedback = feedback

        TabView(selection: tabSelection) {
            Tab("Início", image: "tab-home", value: AppTab.home) {
                // No bar here: the "Treino de hoje" card offers "Continuar" instead.
                NavigationStack {
                    HomeView(sessionActions: sessionActions)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("tab.home.root")
                        .navigationTitle("Início")
                }
                .modifier(HomeBarProbe(session: currentSession, rest: rest))
                .modifier(CompactProbe(option: "-classe-pilhas"))
                .tint(Color.accentColor)
                .id(homeStackID)
            }

            Tab("Treinos", image: "tab-workouts", value: AppTab.workouts) {
                NavigationStack {
                    WorkoutListView(sessionActions: sessionActions, requestedWorkout: $requestedWorkout) {
                        selectedTab = .history
                    }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("tab.workouts.root")
                        .navigationTitle("Treinos")
                }
                .modifier(ProbeSheetHost(option: "-pilha"))
                .activeSessionBar(currentSession, rest: rest) { openSession() }
                .modifier(ProbeID(name: "treinos"))
                .modifier(CompactProbe(option: "-classe-pilhas"))
                .tint(Color.accentColor)
            }

            Tab("Exercícios", image: "tab-exercises", value: AppTab.exercises) {
                NavigationStack {
                    ExerciseListView()
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("tab.exercises.root")
                        .navigationTitle("Exercícios")
                }
                .activeSessionBar(currentSession, rest: rest) { openSession() }
                .modifier(ProbeID(name: "exercicios"))
                .modifier(CompactProbe(option: "-classe-pilhas"))
                .tint(Color.accentColor)
            }

            Tab("Histórico", image: "tab-history", value: AppTab.history) {
                NavigationStack {
                    HistoryView()
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("tab.history.root")
                        .navigationTitle("Histórico")
                }
                .activeSessionBar(currentSession, rest: rest) { openSession() }
                .modifier(ProbeID(name: "historico"))
                .modifier(CompactProbe(option: "-classe-pilhas"))
                .tint(Color.accentColor)
            }

            Tab("Ajustes", image: "tab-settings", value: AppTab.settings) {
                NavigationStack {
                    SettingsView()
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("tab.settings.root")
                        .navigationTitle("Ajustes")
                }
                .activeSessionBar(currentSession, rest: rest) { openSession() }
                .modifier(ProbeID(name: "ajustes"))
                .modifier(CompactProbe(option: "-classe-pilhas"))
                .tint(Color.accentColor)
            }
        }
        .modifier(ProbeSheetHost(option: "-raiz"))
        .modifier(CompactProbe(option: "-classe-abas"))
        // The chosen tab in white; inside each tab and on the session screen, the blue of the details
        // stays (switches, the text cursor).
        .tint(Theme.Colors.selectedTab)
        // "Criar treino novo" of "Adicionar a um treino": the Treinos tab, with the new workout's editor.
        .environment(\.openWorkoutEditor, OpenWorkoutEditorAction { workout in
            openedSession = nil
            selectedTab = .workouts
            requestedWorkout = workout
        })
        .fullScreenCover(item: $openedSession, onDismiss: offerPlanUpdate) { session in
            SessionView(session: session, rest: rest) { update in
                showHomeAfterFinishing()
                finishedPlanUpdate = update
            } onClose: {
                openedSession = nil
            }
            .tint(Color.accentColor)
        }
        .sheet(item: $planUpdate) { update in
            PlanUpdateSheet(update: update) { changes in
                apply(changes, of: update)
            }
        }
        // A session finished or discarded elsewhere is never left on screen, and its rest ends.
        .onChange(of: activeSessions.map(\.id)) { _, activeIDs in
            if let openedSession, !activeIDs.contains(openedSession.id) {
                self.openedSession = nil
            }
            rest.stopUnless(inProgress: activeIDs)
        }
        // The end of the rest, wherever the app is: one wait until the end time, made again when it
        // changes. Nothing runs without a rest.
        .task(id: rest.timer.endsAt) {
            await endRestWhenOver()
        }
        // With the session screen closed, the end of the rest is a notice at the top, with a vibration.
        .onChange(of: rest.lastEnd) { _, end in
            guard let end, openedSession == nil, activeSessions.contains(where: { $0.id == end.sessionID }) else { return }
            restsEndedElsewhere += 1
            feedback.show(RestAlertText.notice(nextSet: end.nextSet))
        }
        .sensoryFeedback(.impact(weight: .light), trigger: restsEndedElsewhere)
        .onChange(of: scenePhase, initial: true) { _, phase in
            // On screen, even inactive (Control Center, the iPhone's question): the end is shown there.
            rest.isOnScreen = phase != .background
            if phase == .active {
                // A rest that ended while the app was away just goes; the permission may have changed in
                // the iPhone's Settings.
                rest.endIfOver(isActive: false)
                Task { await rest.refreshAuthorization() }
            }
        }
        // "Manter a tela ligada".
        .background {
            ScreenAwakeHost(session: currentSession, isWanted: rest.settings.keepScreenOn, isOnScreen: scenePhase == .active)
        }
        .task {
            // The rest kept from before the app was closed: gone if its session is no longer in progress,
            // and just over if it ended meanwhile.
            rest.stopUnless(inProgress: activeSessions.map(\.id))
            rest.endIfOver(isActive: false)
            await rest.refreshAuthorization()
        }
        .alert("Você já tem um treino em andamento.", isPresented: $isSessionInProgress) {
            Button("Continuar treino atual") {
                openSession()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Conclua ou descarte o treino atual antes de iniciar outro.")
        }
        .toast($feedback.toast)
        // The second tap of a double tap on a button that left ("Desfazer") does not reach what came there.
        .repeatedTapShield()
        .errorAlert($feedback.errorMessage)
        .environment(feedback)
        .environment(historyChanges)
        .modifier(WindowProbe())
    }

    /// Waits until the rest's end and ends it, shown and felt when the app is on screen. Should the
    /// wait end a moment before the end time (a clock change), it waits the rest of the way.
    private func endRestWhenOver() async {
        guard let endsAt = rest.timer.endsAt else { return }
        while rest.timer.endsAt == endsAt, AppClock.realInterval(until: endsAt) > 0 {
            do {
                try await Task.sleep(for: .seconds(AppClock.realInterval(until: endsAt)))
            } catch {
                // Cancelled: the rest changed.
                return
            }
        }
        guard rest.timer.endsAt == endsAt else { return }
        rest.endIfOver(isActive: rest.isOnScreen)
    }

    private var sessionActions: SessionActions {
        SessionActions(
            start: { workout in
                startSession { try $0.startSession(from: workout) }
            },
            startFree: {
                startSession { try $0.startFreeSession() }
            },
            open: {
                openSession()
            }
        )
    }

    /// After a session is finished and saved: the Início, from its top, with "Concluído hoje" and the week
    /// updated, and the "Treino salvo" notice above. The weekly plan or a sheet left open there is closed.
    private func showHomeAfterFinishing() {
        homeStackID = UUID()
        selectedTab = .home
    }

    /// "Atualizar o treino Push?" once the session screen has closed, over the Início and its "Treino salvo".
    private func offerPlanUpdate() {
        guard let update = finishedPlanUpdate else { return }
        finishedPlanUpdate = nil
        planUpdate = update
    }

    /// Writes the checked changes in the workout and says how many: "Push atualizado · 2 mudanças". A
    /// workout deleted meanwhile has nothing left to update.
    private func apply(_ changes: [PlanUpdate.Change], of update: PlanUpdate) {
        let workoutID = update.workoutID
        do {
            var descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.id == workoutID })
            descriptor.fetchLimit = 1
            guard let workout = try context.fetch(descriptor).first else { return }
            let count = try WorkoutService(context: context).applyPlanUpdate(changes, to: workout)
            if count > 0 {
                feedback.show(PlanUpdate.updatedText(workoutName: workout.name, count: count))
            }
        } catch {
            feedback.errorMessage = UserFacingError.message(for: error)
        }
    }

    /// Opens `session` over the tabs, or else the session in progress; nothing happens when there is none.
    private func openSession(_ session: Session? = nil) {
        openedSession = session ?? activeSessions.first
    }

    /// Starts a session through `SessionService` and opens it. A session already in progress is
    /// offered instead of starting another; other problems are reported.
    private func startSession(_ start: (SessionService) throws -> Session) {
        // A second tap while the session screen opens starts nothing.
        guard openedSession == nil else { return }
        do {
            openedSession = try start(SessionService(context: context))
        } catch SessionError.activeSessionExists {
            isSessionInProgress = true
        } catch {
            feedback.errorMessage = UserFacingError.message(for: error)
        }
    }
}

private extension View {
    /// The "Treino em andamento" bar above the tab bar, while `session` is in progress.
    @ViewBuilder
    func activeSessionBar(
        _ session: Session?,
        rest: RestController,
        open: @escaping @MainActor () -> Void
    ) -> some View {
        if Probe.has("-sem-barra") { self } else {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if let session {
                ActiveSessionBarHost(session: session, rest: rest, onOpen: open)
                    // Over the column of the screen above it (`contentColumn`).
                    .frame(maxWidth: Theme.Metrics.contentColumnWidth)
            }
        }
        }
    }
}

/// Reads what the "Treino em andamento" bar shows of the session in progress: its sets done, and its
/// rest while one runs. A view of its own, so a set or a rest that changes draws only the bar again,
/// never the tabs. A session just discarded is never read: the bar goes before the list of sessions
/// in progress catches up.
private struct ActiveSessionBarHost: View {
    let session: Session
    let rest: RestController
    let onOpen: @MainActor () -> Void

    var body: some View {
        if !session.isDeleted, session.modelContext != nil {
            ActiveSessionBar(
                status: ActiveSessionBar.Status(
                    name: SessionFormatting.name(session.workoutNameSnapshot),
                    startedAt: session.startedAt,
                    setsText: SessionProgress(sets: session.orderedExercises.map(\.orderedSetLogs)).setsText,
                    restEndsAt: rest.timer.isRunning(for: session.id) ? rest.timer.endsAt : nil
                ),
                onOpen: onOpen
            )
        }
    }
}

/// "Manter a tela ligada": the screen does not dim while a session is in progress and the app is on
/// screen, until `ScreenAwake.limit` has passed without a set marked; then, or otherwise, it goes back to
/// normal. One wait until that moment, made again when a set is marked. A view of its own, so a set
/// marked draws only it again, never the tabs; a session just discarded is never read.
private struct ScreenAwakeHost: View {
    let session: Session?
    let isWanted: Bool
    let isOnScreen: Bool

    private struct Condition: Equatable {
        let until: Date?
        let isWanted: Bool
        let isOnScreen: Bool
    }

    var body: some View {
        let until = session.flatMap { session -> Date? in
            guard !session.isDeleted, session.modelContext != nil else { return nil }
            return ScreenAwake.keepsOnUntil(lastCompletion: SessionService.lastCompletionTime(of: session), startedAt: session.startedAt)
        }
        Color.clear
            .accessibilityHidden(true)
            .task(id: Condition(until: until, isWanted: isWanted, isOnScreen: isOnScreen)) {
                await keepOn(until: until)
            }
    }

    /// Keeps the screen on until `until`, then lets it dim. Should the wait end a moment early (a clock
    /// change), it waits the rest of the way; a new condition cancels it.
    private func keepOn(until: Date?) async {
        let isOn = ScreenAwake.isOn(isWanted: isWanted, isOnScreen: isOnScreen, until: until, now: AppClock.now)
        UIApplication.shared.isIdleTimerDisabled = isOn
        guard isOn, let until else { return }
        while AppClock.now < until {
            do {
                try await Task.sleep(for: .seconds(AppClock.realInterval(until: until)))
            } catch {
                return
            }
        }
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

#Preview {
    if let container = try? ModelContainerFactory.makeInMemory() {
        let _ = try? ExerciseLibrarySeeder(context: container.mainContext).seed()
        RootView()
            .modelContainer(container)
    }
}

private struct HomeBarProbe: ViewModifier {
    let session: Session?
    let rest: RestController
    func body(content: Content) -> some View {
        if Probe.has("-barra-no-inicio") { content.activeSessionBar(session, rest: rest) {} } else { content }
    }
}
