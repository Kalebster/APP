import SwiftData
import SwiftUI

/// The Início tab: the app header, today's workout (the workout planned for today, continue, choose a
/// workout or start a free one), the current week and the quick summary of the user's body data.
struct HomeView: View {
    /// Starts and opens sessions; `RootView` owns the session screen.
    let sessionActions: SessionActions

    @Query(SessionService.activeSessionsDescriptor) private var activeSessions: [Session]
    /// The workouts: whether any exists, and which days of the weekly plan have one that exists. A
    /// person has a handful, so all of them are read.
    @Query private var workouts: [Workout]
    /// The weekly plan: at most seven records, so all of them are read.
    @Query private var weeklyPlan: [WeeklyPlanDay]
    /// "Mover para outro dia": a few records, those of past weeks removed with the next move, so all of them
    /// are read.
    @Query private var weekSwaps: [WeekPlanSwap]
    @Query(ProfileService.latestWeightDescriptor) private var latestWeight: [BodyWeightEntry]
    @Query(ProfileService.profileDescriptor) private var profiles: [UserProfile]
    @AppStorage(HomeSummary.metricsPreferenceKey, store: AppPreferences.store) private var storedMetrics: String?

    @Environment(\.modelContext) private var context
    /// The moment the week and today's workout are shown for. Updated when the day changes with the
    /// app open, when the time or time zone changes, and when the app comes back to the foreground.
    @State private var now = AppClock.now
    @State private var editingMetric: BodyMetric?
    /// The notice of the last save ("Peso salvo").
    @State private var toast: ToastMessage?
    @State private var isCustomizing = false
    /// The BMR calculator, opened by the TMB card.
    @State private var isCalculatingBMR = false
    /// Grows each time the Início appears, so the summary reads its values again after the history
    /// was changed in another tab.
    @State private var appearances = 0
    @State private var slowSum = 0.0
    @State private var isChoosingWorkout = false
    /// Workout chosen in the sheet, started once the sheet is dismissed.
    @State private var chosenWorkout: Workout?
    @State private var isShowingPlan = false
    /// "Mover Push para…", opened by the ⋯ of "Treino de hoje". What it shows is kept from when it opened,
    /// so it does not change while it closes.
    @State private var moveChoice: MoveWorkoutSheet.Choice?
    @State private var errorMessage: String?
    @ScaledMetric(relativeTo: .headline) private var logoSide: CGFloat = 34

    var body: some View {
        let metrics = HomeSummary.metrics(fromStored: storedMetrics)
        let calendar = TrainingDay.calendar
        let week = WeekSummary.week(containing: now, calendar: calendar)
        let known = SummaryIndicatorLoader.Known(
            latestWeightKg: latestWeight.first?.weightKg,
            profile: profiles.first,
            planGoal: WeeklyPlanSummary.plannedDayCount(plan: weeklyPlan, workouts: workouts)
        )
        let today = TrainingDay.planWeekday(of: now, calendar: calendar)
        let swaps = WeekPlanSwaps.current(weekSwaps, plan: weeklyPlan, now: now, calendar: calendar)
        let scheduledID = WeekPlanSwaps.scheduledWorkoutID(plan: weeklyPlan, swaps: swaps, weekday: today)
        let todayMove = TodayMove.resolve(today: today, swaps: swaps, workoutName: workoutName)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(calendar: calendar)

                // A new day or a new planned workout is a new section, so its queries are built
                // again; a change of the plan reaches it at once, through `weeklyPlan`.
                TodayWorkoutSection(
                    scheduledID: scheduledID,
                    now: now,
                    calendar: calendar,
                    activeSessions: activeSessions,
                    hasWorkouts: !workouts.isEmpty,
                    move: todayMove,
                    sessionActions: sessionActions,
                    onChoose: chooseWorkout,
                    onMove: performMove
                )
                .id("\(TrainingDay.key(for: now, calendar: calendar))/\(scheduledID?.uuidString ?? "-")")

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("Sua semana")
                    // A new week is a new card, so its queries are built again for the new limits.
                    WeekCard(
                        week: week,
                        now: now,
                        calendar: calendar,
                        plannedWeekdays: WeekPlanSwaps.plannedWeekdays(plan: weeklyPlan, swaps: swaps, workouts: workouts),
                        hasWorkouts: !workouts.isEmpty
                    ) {
                        isShowingPlan = true
                    }
                    .id(week.start)
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Resumo rápido", actionTitle: "Personalizar", actionIdentifier: "home.customize") {
                        isCustomizing = true
                    }
                    if metrics.isEmpty {
                        Text("Escolha até \(HomeSummary.maxVisibleMetrics) indicadores em Personalizar.")
                            .scaledFont(12)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    } else {
                        // A new week is a new section, so its queries are built again for the new limits.
                        SummaryCards(
                            metrics: metrics,
                            week: week,
                            now: now,
                            calendar: calendar,
                            known: known,
                            refreshCount: appearances,
                            onAction: perform
                        )
                        .id(week.start)
                    }
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 21)
            .padding(.bottom, Theme.Metrics.screenPadding)
        }
        // The slow Início of the branch prova-piora-rolagem: reads every session at each 50 points scrolled.
        .onScrollGeometryChange(for: Int.self) { Int($0.contentOffset.y / 50) } action: { _, _ in
            guard Probe.isSlowHome else { return }
            let sessions = (try? context.fetch(FetchDescriptor<Session>())) ?? []
            slowSum = sessions.reduce(0) { $0 + $1.startedAt.timeIntervalSinceReferenceDate }
        }
        .statusBarBackground()
        .screenBackground()
        .toast($toast)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editingMetric) { metric in
            MetricEditorSheet(metric: metric, initialValue: value(of: metric), savesUnchangedValue: savesUnchangedValue(for: metric)) { value in
                try save(value, for: metric)
            } onSaved: {
                toast = ToastMessage(String(localized: metric.savedMessage))
            } onCalculatedGoal: { goal in
                toast = ToastMessage(BMRCalculatorSheet.goalSavedMessage(goal))
            }
        }
        .sheet(isPresented: $isCustomizing) {
            SummaryCustomizeSheet(storedMetrics: $storedMetrics, known: known, now: now, calendar: calendar)
        }
        .sheet(isPresented: $isCalculatingBMR) {
            BMRCalculatorSheet { goal in
                toast = ToastMessage(BMRCalculatorSheet.goalSavedMessage(goal))
            }
        }
        .sheet(isPresented: $isChoosingWorkout, onDismiss: startChosenWorkout) {
            WorkoutPickerSheet(todayWorkoutID: scheduledID) { workout in
                chosenWorkout = workout
            }
        }
        .sheet(item: $moveChoice) { choice in
            MoveWorkoutSheet(choice: choice) { weekday in
                moveToday(to: weekday)
            }
        }
        .errorAlert($errorMessage)
        .navigationDestination(isPresented: $isShowingPlan) {
            WeeklyPlanView(backTitle: "Início")
        }
        .updatingCurrentDate($now)
        .onScrollPhaseChange { old, new in
            PerformanceTrace.scrollPhaseChanged(on: "Início", from: old, to: new)
        }
        .onAppear {
            appearances += 1
        }
    }

    /// A tap on a summary card: Peso, Altura and Meta open their editor, TMB the calculator, and the
    /// others say what their value is.
    private func perform(_ action: SummaryCardAction) {
        switch action {
        case .edit(let metric): editingMetric = metric
        case .calculateBMR: isCalculatingBMR = true
        case .explain(let text): toast = ToastMessage(text)
        }
    }

    /// The ⋯ of "Treino de hoje": "Mover para outro dia" or "Desfazer a troca de dia".
    private func performMove(_ action: TodayMoveAction) {
        switch action {
        case .move:
            moveChoice = moveChoiceNow()
        case .undo(let swapID):
            do {
                if try WeekPlanSwapService(context: context).undo(swapID: swapID) {
                    toast = ToastMessage(String(localized: "Troca de dia desfeita"))
                }
            } catch {
                show(error)
            }
        }
    }

    private func moveToday(to weekday: Int) {
        do {
            let swap = try WeekPlanSwapService(context: context).moveToday(to: weekday)
            let name = swap.fromWorkoutID.flatMap(workoutName) ?? ""
            toast = ToastMessage(WeekPlanSwaps.movedText(workoutName: name, to: weekday))
        } catch {
            show(error)
        }
    }

    /// A day already in a swap is said in a notice, as in the model; a failure to save, in an alert.
    private func show(_ error: any Error) {
        let message = UserFacingError.message(for: error)
        if error is WeeklyPlanError {
            toast = ToastMessage(message)
        } else {
            errorMessage = message
        }
    }

    /// "Mover Push para…" now: today's workout and the days it can go to, "Sábado, 17" and what each brings
    /// to today, from the plan (a day in no swap follows it). `nil` when nothing can move.
    private func moveChoiceNow() -> MoveWorkoutSheet.Choice? {
        let calendar = TrainingDay.calendar
        let date = AppClock.now
        let today = TrainingDay.planWeekday(of: date, calendar: calendar)
        let swaps = WeekPlanSwaps.current(weekSwaps, plan: weeklyPlan, now: date, calendar: calendar)
        guard WeekPlanSwaps.swap(of: today, in: swaps) == nil,
              let name = WeeklyPlanSummary.scheduledWorkoutID(plan: weeklyPlan, weekday: today).flatMap(workoutName)
        else { return nil }
        let week = WeekSummary.week(containing: date, calendar: calendar)
        let options = WeekPlanSwaps.daysToMoveTo(from: today, swaps: swaps).map { weekday in
            let other = WeeklyPlanSummary.scheduledWorkoutID(plan: weeklyPlan, weekday: weekday).flatMap(workoutName)
            return MoveWorkoutSheet.Option(
                weekday: weekday,
                title: WeekPlanSwaps.optionTitle(weekday: weekday, dayNumber: calendar.component(.day, from: week.days[weekday - 1])),
                detail: WeekPlanSwaps.optionDetail(otherWorkoutName: other)
            )
        }
        return options.isEmpty ? nil : MoveWorkoutSheet.Choice(workoutName: name, options: options)
    }

    /// The name of a workout that exists.
    private func workoutName(_ id: UUID) -> String? {
        workouts.first { $0.id == id }?.name
    }

    private func chooseWorkout() {
        // A choice left from an earlier sheet is never started by this one.
        chosenWorkout = nil
        isChoosingWorkout = true
    }

    /// The session screen opens only once the sheet is gone, so two screens never present at once.
    private func startChosenWorkout() {
        guard let chosenWorkout else { return }
        self.chosenWorkout = nil
        sessionActions.start(chosenWorkout)
    }

    /// The app's mark and name, and today's date.
    private func header(calendar: Calendar) -> some View {
        let brand = HStack(spacing: 10) {
            AppIcon(.logo, size: 19, relativeTo: .headline)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .frame(width: logoSide, height: logoSide)
                .background(Theme.Colors.primaryButton, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(verbatim: "FIOLIFT")
                .scaledFont(17, weight: .heavy)
                .tracking(0.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Fiolift"))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("home.header")

        let date = Text(verbatim: SessionFormatting.weekdayDateText(now, now: now, calendar: calendar))
            .scaledFont(12)
            .foregroundStyle(Theme.Colors.secondaryText)
            .accessibilityLabel(Text(verbatim: SessionFormatting.longDateText(now, calendar: calendar)))
            .accessibilityIdentifier("home.date")

        // Side by side when they fit; with the largest text sizes the date goes below the name, so
        // no word is broken.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                brand
                Spacer(minLength: 8)
                date
            }
            VStack(alignment: .leading, spacing: 8) {
                brand
                date
            }
        }
    }

    private func value(of metric: BodyMetric) -> Double? {
        switch metric {
        case .bodyWeight: latestWeight.first?.weightKg
        case .height: profiles.first?.heightCm.map { Double($0) }
        case .dailyCalorieGoal: profiles.first?.dailyCalorieGoalKcal.map { Double($0) }
        }
    }

    /// The same weight on a new day is a new measurement; an unchanged height or goal needs no write.
    private func savesUnchangedValue(for metric: BodyMetric) -> Bool {
        guard metric == .bodyWeight, let latest = latestWeight.first else { return false }
        return !TrainingDay.calendar.isDate(latest.measuredAt, inSameDayAs: AppClock.now)
    }

    private func save(_ value: Double, for metric: BodyMetric) throws {
        let service = ProfileService(context: context)
        switch metric {
        case .bodyWeight: try service.recordWeight(value)
        case .height: try service.setHeight(Int(value))
        case .dailyCalorieGoal: try service.setDailyCalorieGoal(Int(value))
        }
    }
}

/// The "Treino de hoje" section: finds the workout planned for today and the sessions finished today,
/// works out what the card shows and carries out its actions.
///
/// The queries are built from the values it receives when it is created, so `HomeView` gives it an
/// identity made of the day and the planned workout: another day or another planned workout creates
/// a new section with new queries. A planned workout that no longer exists finds nothing, and the
/// day is a rest day.
private struct TodayWorkoutSection: View {
    let now: Date
    let calendar: Calendar
    let activeSessions: [Session]
    let hasWorkouts: Bool
    /// What the ⋯ offers ("Mover para outro dia") and what the card says once today's workout moved.
    let move: TodayMove
    let sessionActions: SessionActions
    let onChoose: @MainActor () -> Void
    let onMove: @MainActor (TodayMoveAction) -> Void

    /// The workout planned for today: none when the day is a rest day or the workout was deleted.
    @Query private var scheduledWorkouts: [Workout]
    /// Finished sessions that started today.
    @Query private var finishedToday: [Session]

    /// Matches no workout, for a day without a planned workout.
    private static let noWorkoutID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

    init(
        scheduledID: UUID?,
        now: Date,
        calendar: Calendar,
        activeSessions: [Session],
        hasWorkouts: Bool,
        move: TodayMove,
        sessionActions: SessionActions,
        onChoose: @escaping @MainActor () -> Void,
        onMove: @escaping @MainActor (TodayMoveAction) -> Void
    ) {
        self.now = now
        self.calendar = calendar
        self.activeSessions = activeSessions
        self.hasWorkouts = hasWorkouts
        self.move = move
        self.sessionActions = sessionActions
        self.onChoose = onChoose
        self.onMove = onMove
        let workoutID = scheduledID ?? Self.noWorkoutID
        _scheduledWorkouts = Query(filter: #Predicate<Workout> { workout in
            workout.id == workoutID
        })
        let today = TrainingDay.key(for: now, calendar: calendar)
        _finishedToday = Query(filter: #Predicate<Session> { session in
            session.endedAt != nil && session.dayKey == today
        })
    }

    var body: some View {
        let scheduled = scheduledWorkouts.first
        let state = TodayWorkoutState.resolve(
            activeSessions: activeSessions,
            hasWorkouts: hasWorkouts,
            scheduled: scheduled,
            finishedSessions: finishedToday,
            now: now,
            calendar: calendar
        )
        let content = TodayWorkoutContent(
            state: state,
            summary: scheduled.map { WorkoutListSummary.cardSummary(for: $0) } ?? "",
            muscleGroups: scheduled.map { WorkoutListSummary.muscleGroups(of: $0).map { String(localized: $0.displayName) } } ?? [],
            movedAwayText: move.movedAwayText,
            now: now,
            calendar: calendar
        )
        TodayWorkoutCard(
            state: state,
            content: content,
            move: move.showsMenu(in: state) ? move : nil,
            onAction: perform,
            onMove: onMove
        )
    }

    private func perform(_ action: TodayWorkoutAction) {
        switch action {
        case .continueSession: sessionActions.open()
        case .startScheduledWorkout:
            if let workout = scheduledWorkouts.first {
                sessionActions.start(workout)
            }
        case .chooseWorkout: onChoose()
        case .startFreeWorkout: sessionActions.startFree()
        }
    }
}

/// The "Treino de hoje" block, the highlight of the Início: what is going on today and its actions
/// (continue the session in progress; start the workout planned for today; choose another workout or
/// start a free one). The main action is a white button; the others are outlined below it.
private struct TodayWorkoutCard: View {
    let state: TodayWorkoutState
    let content: TodayWorkoutContent
    /// The ⋯ beside the badge: `nil` without it (`TodayMove.showsMenu(in:)`).
    let move: TodayMove?
    let onAction: @MainActor (TodayWorkoutAction) -> Void
    let onMove: @MainActor (TodayMoveAction) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Side by side when they fit; with the largest text sizes the badge goes below the
            // label, so it is never cut.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    sectionLabel
                    Spacer(minLength: 8)
                    badgeAndMenu
                }
                VStack(alignment: .leading, spacing: 8) {
                    sectionLabel
                    badgeAndMenu
                }
            }

            // The text is one accessibility element; the buttons stay separate so they can be reached.
            VStack(alignment: .leading, spacing: 11) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: content.title)
                        .scaledFont(26, weight: .heavy, lineHeight: 1.05)
                        .foregroundStyle(Theme.Colors.brightText)
                    Text(verbatim: content.subtitle)
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.highlightSecondaryText)
                }
                if !content.chips.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(content.chips, id: \.self) { chip in
                            Text(verbatim: chip)
                                .scaledFont(11)
                                .foregroundStyle(Theme.Colors.highlightText)
                                .padding(.vertical, 3)
                                .padding(.horizontal, 8)
                                .overlay(Capsule().strokeBorder(Theme.Colors.highlightLine, lineWidth: 1))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: content.accessibilityText))
            .accessibilityIdentifier("home.today")

            if let main = state.mainAction {
                actionButton(main, isMain: true)
                    .padding(.top, 2)
            }
            secondaryButtons
        }
        .highlightStyle(padding: EdgeInsets(top: 15, leading: 15, bottom: 14, trailing: 15), cornerRadius: 20, glow: true)
    }

    private var sectionLabel: some View {
        Text("Treino de hoje")
            .scaledFont(10, weight: .bold)
            .tracking(1.7)
            .textCase(.uppercase)
            .foregroundStyle(Theme.Colors.highlightLabel)
            .accessibilityAddTraits(.isHeader)
    }

    /// The badge and, 7 points after it, the ⋯.
    private var badgeAndMenu: some View {
        HStack(alignment: .center, spacing: 7) {
            stateBadge
            if let move {
                moveMenu(move)
            }
        }
    }

    /// "Opções do treino de hoje": "Desfazer a troca de dia" when today is in a swap; otherwise "Mover para
    /// outro dia", unavailable, with why, when no later day of the week is free. 16 points of dots on 32,
    /// in a 44-point touch area, 8 points into the card's margin, as in the model.
    private func moveMenu(_ move: TodayMove) -> some View {
        Menu {
            if let swapID = move.swapID {
                Button("Desfazer a troca de dia", systemImage: "arrow.counterclockwise") {
                    onMove(.undo(swapID: swapID))
                }
            } else {
                Button {
                    onMove(.move)
                } label: {
                    Label {
                        Text("Mover para outro dia")
                        if !move.canMove {
                            Text("Não há mais dias nesta semana")
                        }
                    } icon: {
                        Image(systemName: "calendar")
                    }
                }
                .disabled(!move.canMove)
            }
        } label: {
            AppIcon(.more, size: 16)
                // A fixed gray, so the accent color of the menu does not tint the dots.
                .foregroundStyle(Theme.Colors.secondaryText)
                .frame(width: 32, height: 32)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .padding(.leading, -6)
        .padding(.trailing, -14)
        .padding(.vertical, -12)
        .accessibilityLabel(Text("Opções do treino de hoje"))
        .accessibilityIdentifier("home.today.menu")
    }

    @ViewBuilder
    private var stateBadge: some View {
        if let badge = content.badge {
            // VoiceOver reads the state with the text below.
            CapsuleBadge(text: badge, weight: .semibold, tracking: 0, padding: EdgeInsets(top: 4, leading: 9, bottom: 4, trailing: 9))
                .accessibilityHidden(true)
        }
    }

    /// Side by side; stacked with the accessibility text sizes. Each keeps a 44-point touch area,
    /// which reaches past its glass without moving it. Both in one glass container, which draws them
    /// together; they are farther apart than its spacing, so they never merge.
    @ViewBuilder
    private var secondaryButtons: some View {
        let actions = state.secondaryActions
        if !actions.isEmpty {
            GlassEffectContainer(spacing: 0) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: -2) {
                        ForEach(actions, id: \.self) { actionButton($0, isMain: false) }
                    }
                } else {
                    HStack(spacing: 8) {
                        ForEach(actions, id: \.self) { actionButton($0, isMain: false) }
                    }
                }
            }
            .padding(.vertical, -5)
        }
    }

    @ViewBuilder
    private func actionButton(_ action: TodayWorkoutAction, isMain: Bool) -> some View {
        let label = buttonLabel(of: action, isMain: isMain)
        let button = Button {
            onAction(action)
        } label: {
            HStack(spacing: 9) {
                if let icon = label.icon {
                    AppIcon(icon, size: 14)
                }
                Text(verbatim: label.title)
            }
        }
        .accessibilityLabel(Text(verbatim: label.accessibilityTitle))
        .accessibilityIdentifier(identifier(of: action))
        if isMain {
            button.buttonStyle(HighlightMainButtonStyle())
        } else {
            button.buttonStyle(HighlightGlassButtonStyle())
        }
    }

    /// What a button shows and what VoiceOver reads. The outlined buttons are short ("Escolher outro",
    /// "Treino livre"); VoiceOver reads what they do.
    private func buttonLabel(of action: TodayWorkoutAction, isMain: Bool) -> (title: String, accessibilityTitle: String, icon: ImageResource?) {
        switch action {
        case .continueSession:
            let title = String(localized: "Continuar")
            return (title, title, .playHero)
        case .startScheduledWorkout:
            let title = String(localized: "Iniciar \(content.title)")
            return (title, title, .playHero)
        case .chooseWorkout:
            if isMain {
                let title = String(localized: "Escolher treino")
                return (title, title, .playHero)
            }
            return (String(localized: "Escolher outro"), String(localized: "Escolher outro treino"), nil)
        case .startFreeWorkout:
            let full = String(localized: "Iniciar treino livre")
            return isMain ? (full, full, .playHero) : (String(localized: "Treino livre"), full, nil)
        }
    }

    private func identifier(of action: TodayWorkoutAction) -> String {
        switch action {
        case .continueSession: "home.continue"
        case .startScheduledWorkout: "home.startPlanned"
        case .chooseWorkout: "home.chooseWorkout"
        case .startFreeWorkout: "home.startFree"
        }
    }
}

/// The block's main action: a white button, full width, at least 42 points tall.
private struct HighlightMainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return configuration.label
            .scaledFont(15, weight: .bold)
            .foregroundStyle(Theme.Colors.primaryButtonText)
            .multilineTextAlignment(.center)
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(Theme.Colors.primaryButton, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A secondary action of the block: the system's glass, at least 34 points tall, with 5 more points
/// above and below that respond to touches, so the touch area is 44 points. The glass answers a touch on
/// it (interactive); the text dims on any press, also one in the 5 points around the glass.
private struct HighlightGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return configuration.label
            .scaledFont(13, weight: .semibold)
            .foregroundStyle(Theme.Colors.highlightText)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .multilineTextAlignment(.center)
            .padding(.vertical, 7)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 34)
            .glassEffect(.regular.interactive(), in: shape)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
    }
}
