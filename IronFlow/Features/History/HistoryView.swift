import SwiftData
import SwiftUI

/// The Histórico tab, as the prototype's: the title with the period, the filter and the calendar, the
/// periods of 7, 30, 60 and 90 days, the strip of the filter ("Só Push"), the "Resumo do período" with up
/// to 4 indicators, the volume by day or by week, the list TREINOS, by month (the current month open and
/// the 3 before it closed; "Mostrar meses anteriores" adds the next 4 with a session), and "Desde o
/// começo". Days marked as trained outside the app are not part of it: they have no time and no volume.
///
/// Only the finished sessions of the listed months are read, with the totals they recorded when they were
/// finished (`SessionTotals`): their sets are never opened, and their exercises only for the names in the
/// rows of an open month. The filter (`HistoryFilter`) narrows the resumo, the chart, the list and the
/// calendar; it is kept while the app is open. "Desde o começo" ignores the period and the filter.
struct HistoryView: View {
    /// The moment the period, the months and the calendar are counted from; follows the day.
    @State private var now = AppClock.now
    /// The workouts of the filter, by the name the list shows, in the order chosen; empty shows them all.
    @State private var filter: [String] = []
    /// The oldest month listed after "Mostrar meses anteriores" ("2026-03"); `nil`: the 4 of the list.
    @State private var oldestMonth: String?

    var body: some View {
        let calendar = TrainingDay.calendar
        HistoryScreen(
            listedKeys: HistorySummary.listedKeys(today: now, oldestMonth: oldestMonth, calendar: calendar),
            snapshots: filter.isEmpty ? nil : HistoryFilter.snapshots(for: filter),
            currentMonthKey: HistorySummary.currentMonthKey(today: now, calendar: calendar),
            now: now,
            calendar: calendar,
            filter: $filter,
            oldestMonth: $oldestMonth
        )
        .updatingCurrentDate($now)
    }
}

/// The screen: its queries are built from the listed days and the filter each time they change, while what
/// is open on it (the months, a sheet, the scroll) stays.
private struct HistoryScreen: View {
    let listedKeys: [String]
    /// The recorded names of the filter (`HistoryFilter.snapshots(for:)`); `nil` without a filter.
    let snapshots: [String]?
    let currentMonthKey: String
    let now: Date
    let calendar: Calendar
    @Binding var filter: [String]
    @Binding var oldestMonth: String?

    @Environment(\.modelContext) private var context
    @Environment(HistoryChanges.self) private var historyChanges: HistoryChanges?
    /// The finished sessions of the listed months (of the filter), the most recent first.
    @Query private var sessions: [Session]
    /// A finished session (of the filter) older than the listed months: "Mostrar meses anteriores".
    @Query private var older: [Session]
    /// The finished session changed last: "Desde o começo" is read again when another one is finished.
    @Query(HistoryScreen.lastChangedDescriptor) private var lastChanged: [Session]
    @AppStorage(HistoryPeriod.preferenceKey, store: AppPreferences.store) private var period: HistoryPeriod = .standard
    @AppStorage(HistorySummary.metricsPreferenceKey, store: AppPreferences.store) private var storedMetrics: String?
    /// The months open in the list: the current one at first.
    @State private var openMonths: Set<String>
    @State private var isCustomizing = false
    @State private var isShowingCalendar = false
    /// "Filtrar treinos", open with its names.
    @State private var filterChoice: HistoryFilterChoice?
    /// "Desde o começo"; `nil` without any finished session.
    @State private var allTime: HistoryAllTime?
    /// What `allTime` was read for: the tab opened again does not read every session again, only another
    /// session finished, or one corrected or deleted, does.
    @State private var allTimeReadFor: AllTimeTrigger?
    /// What a day tapped in the calendar opens, once the calendar has closed.
    @State private var calendarOutcome: HistoryCalendarOutcome?
    /// The sessions of a day of the calendar with more than one, to choose from.
    @State private var dayChoice: HistoryDayChoice?
    /// The session chosen among those of a day, opened once its sheet has closed.
    @State private var chosenSessionID: UUID?
    /// A session opened from the calendar.
    @State private var openedSession: Session?
    @State private var errorMessage: String?

    init(
        listedKeys: [String],
        snapshots: [String]?,
        currentMonthKey: String,
        now: Date,
        calendar: Calendar,
        filter: Binding<[String]>,
        oldestMonth: Binding<String?>
    ) {
        self.listedKeys = listedKeys
        self.snapshots = snapshots
        self.currentMonthKey = currentMonthKey
        self.now = now
        self.calendar = calendar
        _filter = filter
        _oldestMonth = oldestMonth
        let sort = [SortDescriptor(\Session.startedAt, order: .reverse), SortDescriptor(\Session.createdAt, order: .reverse)]
        if let snapshots {
            _sessions = Query(
                filter: #Predicate<Session> { session in
                    session.endedAt != nil && listedKeys.contains(session.dayKey) && snapshots.contains(session.workoutNameSnapshot)
                },
                sort: sort
            )
        } else {
            _sessions = Query(
                filter: #Predicate<Session> { session in
                    session.endedAt != nil && listedKeys.contains(session.dayKey)
                },
                sort: sort
            )
        }
        _older = Query(Self.olderDescriptor(listedKeys: listedKeys, snapshots: snapshots))
        _openMonths = State(initialValue: [currentMonthKey])
    }

    /// Whether there is a finished session (of the filter) older than the listed months: one is enough.
    private static func olderDescriptor(listedKeys: [String], snapshots: [String]?) -> FetchDescriptor<Session> {
        var descriptor = FetchDescriptor(
            predicate: HistorySummary.olderSessionsPredicate(listedKeys: listedKeys, snapshots: snapshots)
        )
        descriptor.fetchLimit = 1
        descriptor.propertiesToFetch = [\.dayKey]
        return descriptor
    }

    private static var lastChangedDescriptor: FetchDescriptor<Session> {
        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil },
            sortBy: [SortDescriptor(\Session.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        descriptor.propertiesToFetch = [\.updatedAt]
        return descriptor
    }

    /// What "Desde o começo" is read again for: another session finished, or one corrected or deleted.
    private struct AllTimeTrigger: Equatable {
        let lastChangedID: UUID?
        let lastChangedAt: Date?
        let version: Int?
    }

    // The sheets open from the stack: from the screen inside it, iOS makes their content again, without what was
    // typed or chosen, when the iPhone Duo opens.
    var body: some View {
        NavigationStack {
            screen
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("tab.history.root")
                .navigationTitle("Histórico")
        }
        .sheet(isPresented: $isCustomizing) {
            HistoryCustomizeSheet(storedMetrics: $storedMetrics)
        }
        .sheet(item: $filterChoice) { choice in
            HistoryFilterSheet(chosen: filter, choice: choice) { names in
                guard names != filter else { return }
                PerformanceTrace.begin(.historyFilter)
                filter = names
            }
        }
        .sheet(isPresented: $isShowingCalendar, onDismiss: actOnCalendarOutcome) {
            HistoryCalendarSheet(today: now, calendar: calendar, snapshots: snapshots, filter: filter) { outcome in
                calendarOutcome = outcome
            }
        }
        .sheet(item: $dayChoice, onDismiss: openChosenSession) { choice in
            HistoryDaySheet(choice: choice) { id in
                chosenSessionID = id
            }
        }
    }

    @ViewBuilder
    private var screen: some View {
        let records = sessions.map { HistoryRecord($0) }
        let periodRecords = HistorySummary.records(records, in: period, today: now, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                HistoryPeriodPicker(selection: $period)
                    // 14 below the title, as in the prototype.
                    .padding(.top, -10)
                if !filter.isEmpty {
                    HistoryFilterStrip(names: filter) {
                        PerformanceTrace.begin(.historyFilter)
                        filter = []
                    }
                    // 10 below the periods, as in the prototype.
                    .padding(.top, -14)
                }
                summary(periodRecords)
                chart(periodRecords)
                list(records)
                if let allTime {
                    allTimeSection(allTime)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 21)
            .padding(.bottom, Theme.Metrics.screenPadding)
            // On what scrolls, so a drag that starts in the place of the button scrolls too.
            .repeatedTapShield()
        }
        .statusBarBackground()
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Session.self) { session in
            HistorySessionScreen(session: session)
        }
        .navigationDestination(item: $openedSession) { session in
            HistorySessionScreen(session: session)
        }
        .errorAlert($errorMessage)
        .onChange(of: snapshots) {
            PerformanceTrace.endAtNextFrame(.historyFilter)
        }
        // Another month: the new current month open, the others closed.
        .onChange(of: currentMonthKey) { _, month in
            openMonths = [month]
        }
        .task(id: allTimeTrigger) {
            loadAllTime(for: allTimeTrigger)
        }
        .onScrollPhaseChange { old, new in
            PerformanceTrace.scrollPhaseChanged(on: "Histórico", from: old, to: new)
        }
        .onAppear {
            PerformanceTrace.endAtNextFrame(.history)
            measureOpeningQueries()
        }
    }

    // MARK: - Sections

    /// The prototype's WebKit draws the 11-point section titles about a point lower in their line than
    /// iOS: each title goes a point lower, taken from the space below it, so what follows stays in place.
    private static let sectionTitleDrop: CGFloat = 1

    /// "Histórico", "Últimos 30 dias", the filter and the calendar.
    private var header: some View {
        let titles = VStack(alignment: .leading, spacing: 3) {
            Text("Histórico")
                .scaledFont(29, weight: .heavy, lineHeight: 1.05)
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: period.subtitle)
                .scaledFont(13)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityIdentifier("history.subtitle")
        }
        // 27 between the two icons: each answers 44 points to the touch.
        let buttons = HStack(spacing: 0) {
            HistoryFilterButton(isOn: !filter.isEmpty) {
                // One sheet, even with a double tap.
                guard filterChoice == nil else { return }
                filterChoice = .read(in: context)
            }
            HistoryCalendarButton {
                isShowingCalendar = true
            }
        }
        // Side by side when they fit; with the largest text sizes the buttons go below the title, as in Exercícios.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                titles
                Spacer(minLength: 8)
                buttons
            }
            VStack(alignment: .leading, spacing: 12) {
                titles
                buttons
            }
        }
    }

    /// RESUMO DO PERÍODO: the indicators chosen, in the order they were chosen.
    private func summary(_ records: [HistoryRecord]) -> some View {
        let metrics = HistorySummary.metrics(fromStored: storedMetrics)
        return VStack(alignment: .leading, spacing: 12 - Self.sectionTitleDrop) {
            SectionHeader(title: "Resumo do período", actionTitle: "Personalizar", actionIdentifier: "history.customize") {
                isCustomizing = true
            }
            .padding(.top, Self.sectionTitleDrop)
            if metrics.isEmpty {
                Text("Nenhum indicador escolhido. Toque em Personalizar.")
                    .scaledFont(13)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .cardStyle(padding: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), cornerRadius: 17)
                    .accessibilityIdentifier("history.metrics.empty")
            } else {
                HistoryTiles(tiles: metrics.map { HistoryTiles.Item(metric: $0, tile: HistorySummary.tile($0, records: records, period: period)) })
            }
        }
    }

    /// VOLUME POR DIA (7 days) or POR SEMANA.
    private func chart(_ records: [HistoryRecord]) -> some View {
        let isByDay = period == .week
        return VStack(alignment: .leading, spacing: 12 - Self.sectionTitleDrop) {
            SectionTitle(isByDay ? "Volume por dia" : "Volume por semana")
                .padding(.top, Self.sectionTitleDrop)
            HistoryVolumeChart(
                bars: HistorySummary.volumeBars(records: records, period: period, today: now, calendar: calendar),
                title: isByDay ? String(localized: "Volume por dia") : String(localized: "Volume por semana")
            )
            .cardStyle(padding: EdgeInsets(top: 12, leading: 12, bottom: 8, trailing: 12), cornerRadius: 17)
        }
    }

    /// TREINOS: the listed months with a session, the open ones with their sessions, and "Mostrar meses
    /// anteriores" while there are older sessions; without any session, a card that says so.
    private func list(_ records: [HistoryRecord]) -> some View {
        let months = HistorySummary.months(records: records, today: now, oldestMonth: oldestMonth, calendar: calendar)
        let byID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Treinos")
                // The prototype's 14 above the title (38 below the chart) and 2 below it.
                .padding(.top, 14 + Self.sectionTitleDrop)
                .padding(.bottom, 2 - Self.sectionTitleDrop)
            if months.isEmpty {
                emptyList(hasOlderSessions: !older.isEmpty)
            } else {
                ForEach(months) { month in
                    HistoryMonthCard(
                        month: month,
                        sessions: byID,
                        isOpen: openMonths.contains(month.id),
                        calendar: calendar
                    ) {
                        toggle(month.id)
                    }
                }
            }
            if !older.isEmpty {
                olderMonthsButton
            }
        }
    }

    /// Without a session in the listed months: none at all yet (of the filter), or only older ones, which the
    /// calendar and "Mostrar meses anteriores" have.
    @ViewBuilder
    private func emptyList(hasOlderSessions: Bool) -> some View {
        if !hasOlderSessions, !filter.isEmpty {
            Text(verbatim: HistoryFilter.emptyText(filter))
                .scaledFont(13)
                .foregroundStyle(Theme.Colors.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .cardStyle(padding: EdgeInsets(top: 18, leading: 14, bottom: 18, trailing: 14), cornerRadius: 17)
                .accessibilityIdentifier("history.empty")
        } else {
            VStack(spacing: 4) {
                Text(hasOlderSessions ? "Nenhum treino nos últimos 4 meses" : "Nenhum treino realizado")
                    .scaledFont(14, weight: .bold)
                    .foregroundStyle(Theme.Colors.brightText)
                Text(hasOlderSessions ? "Os treinos mais antigos estão no calendário." : "Seus treinos concluídos aparecerão aqui.")
                    .scaledFont(13)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .cardStyle(padding: EdgeInsets(top: 18, leading: 14, bottom: 18, trailing: 14), cornerRadius: 17)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("history.empty")
        }
    }

    /// "Mostrar meses anteriores": a capsule outlined in gray, 44 high.
    private var olderMonthsButton: some View {
        VanishingButton(action: showOlderMonths) {
            Text("Mostrar meses anteriores")
                .scaledFont(14, weight: .semibold)
                .foregroundStyle(Theme.Colors.lightAccent)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay(Capsule().strokeBorder(Theme.Colors.cardBorder, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(PrototypeButtonStyle())
        .accessibilityIdentifier("history.moreMonths")
    }

    /// DESDE O COMEÇO: the load lifted in every finished session, large, and how many, their hours and the
    /// day of the first one below it.
    private func allTimeSection(_ allTime: HistoryAllTime) -> some View {
        VStack(alignment: .leading, spacing: 12 - Self.sectionTitleDrop) {
            SectionTitle("Desde o começo")
                .padding(.top, Self.sectionTitleDrop)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: allTime.volumeText)
                        .scaledFont(26, weight: .heavy, lineHeight: 1.1)
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.brightText)
                    Text("levantadas")
                        .scaledFont(14, weight: .semibold)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Text(verbatim: allTime.detailText)
                    .scaledFont(12, lineHeight: 1.4)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cardStyle(padding: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), cornerRadius: 17)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: allTime.spokenText))
            .accessibilityIdentifier("history.allTime")
        }
    }

    // MARK: - Actions

    private func toggle(_ month: String) {
        if openMonths.contains(month) {
            openMonths.remove(month)
        } else {
            openMonths.insert(month)
        }
    }

    /// The next 4 months with a session (of the filter) before those listed, the empty ones skipped.
    private func showOlderMonths() {
        guard let firstKey = listedKeys.first else { return }
        var descriptor = FetchDescriptor(
            predicate: HistorySummary.olderSessionsPredicate(listedKeys: listedKeys, snapshots: snapshots)
        )
        descriptor.propertiesToFetch = [\.dayKey]
        do {
            let dayKeys = try context.fetch(descriptor).map(\.dayKey)
            if let month = HistorySummary.oldestMonth(adding: dayKeys, before: firstKey) {
                oldestMonth = month
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    private var allTimeTrigger: AllTimeTrigger {
        AllTimeTrigger(lastChangedID: lastChanged.first?.id, lastChangedAt: lastChanged.first?.updatedAt, version: historyChanges?.version)
    }

    /// Reads "Desde o começo": the recorded totals of every finished session, without their exercises. Only
    /// when `trigger` is not the one already read for; a read that fails is tried again at the next opening.
    private func loadAllTime(for trigger: AllTimeTrigger) {
        guard trigger != allTimeReadFor else { return }
        var descriptor = FetchDescriptor<Session>(predicate: #Predicate { $0.endedAt != nil })
        descriptor.propertiesToFetch = [\.volumeKg, \.startedAt, \.endedAt, \.dayKey]
        do {
            allTime = try PerformanceTrace.part("Histórico · Desde o começo") {
                HistoryAllTime(try context.fetch(descriptor).map {
                    HistoryAllTime.Entry(volumeKg: $0.volumeKg, duration: $0.duration ?? 0, dayKey: $0.dayKey)
                })
            }
            allTimeReadFor = trigger
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// In the performance test only: what the queries of the opening that show nothing by themselves cost
    /// ("Mostrar meses anteriores" and the session changed last, which reads "Desde o começo" again), each
    /// read again apart once the Histórico is shown, so as not to add to its moment.
    private func measureOpeningQueries() {
        let olderDescriptor = Self.olderDescriptor(listedKeys: listedKeys, snapshots: snapshots)
        PerformanceTrace.atNextFrameWhenReporting { [context] in
            _ = PerformanceTrace.part("Histórico · meses anteriores") { try? context.fetch(olderDescriptor) }
            _ = PerformanceTrace.part("Histórico · último treino mudado") { try? context.fetch(Self.lastChangedDescriptor) }
        }
    }

    /// Once the calendar has closed: the session of the day tapped, or the sheet to choose among its sessions.
    private func actOnCalendarOutcome() {
        guard let outcome = calendarOutcome else { return }
        calendarOutcome = nil
        switch outcome {
        case .open(let id):
            open(id)
        case .choose(let choice):
            dayChoice = choice
        }
    }

    private func openChosenSession() {
        guard let id = chosenSessionID else { return }
        chosenSessionID = nil
        open(id)
    }

    /// Opens a finished session's detail; one deleted meanwhile just is not opened.
    private func open(_ id: UUID) {
        var descriptor = FetchDescriptor<Session>(predicate: #Predicate { $0.id == id && $0.endedAt != nil })
        descriptor.fetchLimit = 1
        do {
            openedSession = try context.fetch(descriptor).first
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}

/// The filter button of the title, as the calendar's: the prototype's icon of 17 points on its faint square,
/// blue with a white icon while a filter is on, with a touch area of 44 points.
private struct HistoryFilterButton: View {
    let isOn: Bool
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            AppIcon(.filter, size: 17)
                .foregroundStyle(isOn ? Color.white : Theme.Colors.brightText)
                .background(isOn ? Theme.Colors.accent : Color.white.opacity(0.08))
                // The line of light along the top edge (CSS `inset 0 1px 0`).
                .overlay(alignment: .top) {
                    Color.white.opacity(0.1)
                        .frame(height: 1)
                }
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Filtrar treinos"))
        .accessibilityValue(isOn ? Text("Filtro ligado") : Text(verbatim: ""))
        .accessibilityIdentifier("history.filter")
    }
}

/// "Só Push" under the periods while a filter is on: a blue capsule with the names and ✕, which takes the
/// filter off.
private struct HistoryFilterStrip: View {
    let names: [String]
    let onClear: @MainActor () -> Void

    @ScaledMetric(relativeTo: .footnote) private var height: CGFloat = 36
    @ScaledMetric(relativeTo: .footnote) private var clearSide: CGFloat = 28

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: HistoryFilter.stripText(names))
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(Theme.Colors.brightText)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("history.filter.strip")
            VanishingButton(action: onClear) {
                AppIcon(.closeBold, size: 12)
                    .foregroundStyle(Theme.Colors.brightText)
                    .frame(width: clearSide, height: clearSide)
                    .background(Color.white.opacity(0.08), in: Circle())
                    .padding(8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PrototypeButtonStyle())
            .padding(-8)
            .accessibilityLabel(Text("Tirar o filtro"))
            .accessibilityIdentifier("history.filter.clear")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(minHeight: height)
        .background(Theme.Colors.accent.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.Colors.accent.opacity(0.45), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}

/// The calendar button of the title: the prototype's icon of 17 points on its faint square, with a touch
/// area of 44 points; its right edge on the screen's margin.
private struct HistoryCalendarButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            AppIcon(.calendar, size: 17)
                .foregroundStyle(Theme.Colors.brightText)
                .background(Color.white.opacity(0.08))
                // The line of light along the top edge (CSS `inset 0 1px 0`).
                .overlay(alignment: .top) {
                    Color.white.opacity(0.1)
                        .frame(height: 1)
                }
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Calendário"))
        .accessibilityIdentifier("history.calendar")
    }
}

/// The periods: four capsules side by side, the chosen one white; two by two with the accessibility text
/// sizes, so their names are never cut. The capsules are 34 points high, with 44 that respond to touches.
private struct HistoryPeriodPicker: View {
    @Binding var selection: HistoryPeriod

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        button(.week)
                        button(.month)
                    }
                    HStack(spacing: 6) {
                        button(.twoMonths)
                        button(.threeMonths)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    ForEach(HistoryPeriod.allCases) { period in
                        button(period)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Período"))
    }

    private func button(_ period: HistoryPeriod) -> some View {
        let isSelected = period == selection
        return Button {
            selection = period
        } label: {
            Text(verbatim: period.title)
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(isSelected ? Theme.Colors.primaryButtonText : Theme.Colors.mediumText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(isSelected ? Theme.Colors.primaryButton : Theme.Colors.cardBackground, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Theme.Colors.primaryButton : Theme.Colors.cardBorder, lineWidth: 1))
                // 5 more points above and below respond to touches, for a 44-point touch area.
                .padding(.vertical, 5)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -5)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("history.period.\(period.rawValue)")
    }
}

/// The cards of the "Resumo do período", two in a row sharing the height of the taller one; one in a row
/// with the accessibility text sizes, so values are never cut.
private struct HistoryTiles: View {
    struct Item: Identifiable {
        let metric: HistoryMetric
        let tile: HistoryTile

        var id: HistoryMetric { metric }
    }

    let tiles: [Item]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let rows = stride(from: 0, to: tiles.count, by: columns).map { Array(tiles[$0..<min($0 + columns, tiles.count)]) }
        VStack(spacing: 9) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 9) {
                    ForEach(row) { item in
                        HistoryValueCard(
                            title: String(localized: item.metric.title),
                            tile: item.tile,
                            identifier: "history.metric.\(item.metric.rawValue)"
                        )
                    }
                    // An odd last card keeps the width of a column.
                    if row.count < columns {
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A card of the "Resumo do período" and of the top of a session's detail: the value large with its unit
/// beside it, and what it is below it.
struct HistoryValueCard: View {
    /// The name VoiceOver reads before the value ("Volume").
    let title: String
    let tile: HistoryTile
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: tile.value)
                    .scaledFont(22, weight: .heavy, lineHeight: 1.1)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.brightText)
                if let unit = tile.unit {
                    Text(verbatim: unit)
                        .scaledFont(13, weight: .semibold)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text(verbatim: tile.caption)
                .scaledFont(12, webKitLine: true)
                .foregroundStyle(Theme.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .cardStyle(padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14), cornerRadius: 17)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title): \(tile.spoken)"))
        .accessibilityIdentifier(identifier)
    }
}
