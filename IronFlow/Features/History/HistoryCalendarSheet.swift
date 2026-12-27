import SwiftData
import SwiftUI

/// "Calendário", with "Mês | Ano" at the top.
///
/// Mês: a month at a time, Monday first, with the days trained in white and today in a ring; ‹ goes to the
/// month before and › to the next one, up to the current month. Below, "12 treinos em outubro". A day
/// trained opens its session; with more than one, a sheet to choose (`HistoryCalendarOutcome`), once the
/// calendar has closed.
///
/// Ano: the twelve months of a year, three in a row, each with its days as dots (trained in white, today in
/// a blue ring, the days to come darker), the months to come unavailable; ‹ and › between the year of the
/// first session and the current one, and "74 treinos em 2026" below. A month opens it in Mês.
///
/// With a filter on, only the sessions of its names count. Only the days of the month or the year shown are
/// read, with their sessions' days and nothing else, in the app's calendar. Days marked as trained outside
/// the app are not shown, as in the rest of the Histórico.
struct HistoryCalendarSheet: View {
    let today: Date
    let calendar: Calendar
    /// The recorded names of the filter (`HistoryFilter.snapshots(for:)`); `nil` without a filter.
    let snapshots: [String]?
    /// The names of the filter, for " · só Push" under the year.
    let filter: [String]
    /// What a day trained opens, called once, as the sheet starts closing.
    let onOutcome: @MainActor (HistoryCalendarOutcome) -> Void

    enum Mode {
        case month
        case year
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var mode = Mode.month
    /// The first day of the month shown.
    @State private var month: Date
    /// The year shown in Ano.
    @State private var year: Int
    /// The days of the sessions finished in the month or the year shown, one per session.
    @State private var sessionDays: [String] = []
    /// The year of the first finished session: the first year ‹ reaches.
    @State private var firstYear: Int?
    @State private var hasActed = false
    @State private var errorMessage: String?
    @ScaledMetric(relativeTo: .footnote) private var circleSide: CGFloat = 32
    @ScaledMetric(relativeTo: .footnote) private var cellHeight: CGFloat = 36
    @ScaledMetric(relativeTo: .footnote) private var segmentHeight: CGFloat = 32

    init(
        today: Date,
        calendar: Calendar,
        snapshots: [String]? = nil,
        filter: [String] = [],
        onOutcome: @escaping @MainActor (HistoryCalendarOutcome) -> Void = { _ in }
    ) {
        self.today = today
        self.calendar = calendar
        self.snapshots = snapshots
        self.filter = filter
        self.onOutcome = onOutcome
        _month = State(initialValue: calendar.dateInterval(of: .month, for: today)?.start ?? today)
        _year = State(initialValue: calendar.component(.year, from: today))
    }

    /// The letters of the days, Monday to Sunday.
    private static let weekdayLetters = ["S", "T", "Q", "Q", "S", "S", "D"]

    /// What is read again when it changes.
    private struct Shown: Equatable {
        let mode: Mode
        let month: Date
        let year: Int
    }

    var body: some View {
        FittedSheet {
            // 8 below the title, as in the prototype's sheets without an explanation.
            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(Text("Calendário"))
                VStack(spacing: 10) {
                    modePicker
                    switch mode {
                    case .month:
                        monthNavigation
                        grid
                    case .year:
                        yearNavigation
                        yearGrid
                    }
                    Text(verbatim: summary)
                        .scaledFont(12, lineHeight: 1.4, webKitLine: true)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("history.calendar.summary")
                    if let errorMessage {
                        Text(verbatim: errorMessage)
                            .scaledFont(12)
                            .foregroundStyle(Theme.Colors.failureSet)
                            .accessibilityIdentifier("history.calendar.error")
                    }
                }
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Fechar"), kind: .primary) {
                dismiss()
            }
            .accessibilityIdentifier("history.calendar.close")
            .sheetButtonBar()
        }
        .onChange(of: Shown(mode: mode, month: month, year: year), initial: true) {
            load()
        }
        .task {
            loadFirstYear()
        }
    }

    private var summary: String {
        switch mode {
        case .month:
            HistorySummary.calendarSummary(count: sessionDays.count, month: month, calendar: calendar)
        case .year:
            HistoryYear.summary(count: sessionDays.count, year: year, filter: filter)
        }
    }

    // MARK: - Mês | Ano

    /// "Mês | Ano": the chosen one on lighter gray.
    private var modePicker: some View {
        HStack(spacing: 0) {
            segment(Text("Mês"), mode: .month, identifier: "history.calendar.monthMode")
            segment(Text("Ano"), mode: .year, identifier: "history.calendar.yearMode")
        }
        .padding(2)
        .background(Theme.Colors.raisedControlBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func segment(_ title: Text, mode value: Mode, identifier: String) -> some View {
        let isSelected = mode == value
        return Button {
            guard mode != value else { return }
            if value == .year {
                PerformanceTrace.begin(.year)
                year = calendar.component(.year, from: month)
            }
            mode = value
        } label: {
            title
                .scaledFont(13, weight: .semibold)
                .foregroundStyle(isSelected ? Theme.Colors.brightText : Theme.Colors.mediumText)
                .frame(maxWidth: .infinity, minHeight: segmentHeight)
                .background(isSelected ? Theme.Colors.checkboxBorder : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                // 6 more points above and below respond to touches, for a 44-point touch area.
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -6)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Mês

    /// ‹, the month and its year, and › (only up to the current month).
    private var monthNavigation: some View {
        let canGoForward = HistorySummary.canShowMonth(after: month, today: today, calendar: calendar)
        return HStack(spacing: 0) {
            arrow("‹", label: "Mês anterior", identifier: "history.calendar.previous") {
                move(byMonths: -1)
            }
            Text(verbatim: HistorySummary.calendarTitle(month: month, calendar: calendar))
                .scaledFont(15, weight: .bold)
                .foregroundStyle(Theme.Colors.brightText)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("history.calendar.month")
            arrow("›", label: "Próximo mês", identifier: "history.calendar.next") {
                move(byMonths: 1)
            }
            .opacity(canGoForward ? 1 : 0)
            .disabled(!canGoForward)
            .accessibilityHidden(!canGoForward)
        }
    }

    private func arrow(_ symbol: String, label: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: symbol)
                .scaledFont(20)
                .foregroundStyle(Theme.Colors.brightText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }

    private func move(byMonths months: Int) {
        if let next = calendar.date(byAdding: .month, value: months, to: month) {
            month = next
        }
    }

    /// The letters of the days, then the days of the month in a week starting on Monday.
    private var grid: some View {
        let layout = HistorySummary.calendarDays(month: month, trainedKeys: Set(sessionDays), today: today, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        // A day with a session answers on 4 more points above it and below it: 44 to touch.
        let extraTouch = max(0, (44 - dayHeight) / 2)
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(Self.weekdayLetters.enumerated()), id: \.offset) { _, letter in
                Text(verbatim: letter)
                    .scaledFont(11, weight: .semibold)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
            }
            ForEach(0..<layout.leadingBlanks, id: \.self) { _ in
                Color.clear
                    .frame(height: dayHeight)
                    .accessibilityHidden(true)
            }
            ForEach(layout.days) { day in
                if day.isTrained {
                    Button {
                        openDay(day.key)
                    } label: {
                        dayCell(day)
                            .padding(.vertical, extraTouch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -extraTouch)
                    .accessibilityLabel(Text(verbatim: spokenDay(day)))
                    .accessibilityHint(Text("Abre o treino."))
                    .accessibilityIdentifier("history.calendar.trained")
                } else {
                    dayCell(day)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: spokenDay(day)))
                        .accessibilityIdentifier("history.calendar.day")
                }
            }
        }
        // Seven days in a row never fit the largest text sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// The limit of the grid's text does not reach the sizes read by this view: without one of their own, at the
    /// largest text size the circle of a day covered the days beside it. Never wider than a column of the smallest
    /// iPhone.
    private var daySide: CGFloat { min(circleSide, 46) }
    private var dayHeight: CGFloat { min(cellHeight, 50) }

    private func dayCell(_ day: HistoryCalendarDay) -> some View {
        let isBold = day.isTrained || day.isToday
        let color: Color = day.isTrained ? Theme.Colors.primaryButtonText
            : day.isToday ? Theme.Colors.brightText
            : day.isFuture ? Theme.Colors.dimText
            : Theme.Colors.mediumText
        return Text(verbatim: "\(day.day)")
            .scaledFont(13, weight: isBold ? .bold : .regular)
            .monospacedDigit()
            .foregroundStyle(color)
            .frame(width: daySide, height: daySide)
            .background(day.isTrained ? Theme.Colors.primaryButton : Color.clear, in: Circle())
            .overlay {
                if day.isToday {
                    Circle().strokeBorder(Theme.Colors.brightText, lineWidth: 2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: dayHeight)
    }

    /// "quinta-feira, 15 de outubro, com treino, hoje".
    private func spokenDay(_ day: HistoryCalendarDay) -> String {
        var parts = [TrainingDay.date(forKey: day.key, calendar: calendar).map { SessionFormatting.longDateText($0, calendar: calendar) } ?? "\(day.day)"]
        if day.isTrained {
            parts.append(String(localized: "com treino"))
        }
        if day.isToday {
            parts.append(String(localized: "hoje"))
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Ano

    /// ‹, the year, and ›: from the year of the first session to the current one.
    private var yearNavigation: some View {
        let canGoBack = HistoryYear.canShowYear(before: year, firstYear: firstYear)
        let canGoForward = HistoryYear.canShowYear(after: year, today: today, calendar: calendar)
        return HStack(spacing: 0) {
            arrow("‹", label: "Ano anterior", identifier: "history.calendar.previousYear") {
                year -= 1
            }
            .opacity(canGoBack ? 1 : 0)
            .disabled(!canGoBack)
            .accessibilityHidden(!canGoBack)
            Text(verbatim: String(year))
                .scaledFont(15, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(Theme.Colors.brightText)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("history.calendar.year")
            arrow("›", label: "Próximo ano", identifier: "history.calendar.nextYear") {
                year += 1
            }
            .opacity(canGoForward ? 1 : 0)
            .disabled(!canGoForward)
            .accessibilityHidden(!canGoForward)
        }
    }

    /// The twelve months, three in a row.
    private var yearGrid: some View {
        let months = HistoryYear.months(year: year, sessionDayKeys: sessionDays, today: today, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3)
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
            ForEach(months) { item in
                Button {
                    show(item)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: item.title)
                            .scaledFont(12, weight: .bold)
                            .foregroundStyle(Theme.Colors.brightText)
                        HistoryYearMonthDots(month: item)
                    }
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(item.isFuture)
                .opacity(item.isFuture ? 0.4 : 1)
                .accessibilityLabel(Text(verbatim: HistoryYear.spokenMonth(item, year: year)))
                .accessibilityHint(item.isFuture ? Text(verbatim: "") : Text("Abre o mês."))
                .accessibilityIdentifier("history.calendar.yearMonth")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// A month of the year, opened in Mês.
    private func show(_ item: HistoryYearMonth) {
        guard !item.isFuture, let first = calendar.date(from: DateComponents(year: year, month: item.month, day: 1)) else { return }
        month = calendar.startOfDay(for: first)
        mode = .month
    }

    // MARK: - Reading

    /// Reads the days of the sessions finished (of the filter) in the month or the year shown.
    private func load() {
        let keys: [String]
        switch mode {
        case .month:
            guard let interval = calendar.dateInterval(of: .month, for: month) else { return }
            keys = TrainingDay.keys(of: interval, calendar: calendar)
        case .year:
            keys = HistoryYear.keys(ofYear: year, calendar: calendar)
        }
        var descriptor = sessionsDescriptor(keys: keys)
        descriptor.propertiesToFetch = [\.dayKey]
        do {
            sessionDays = try context.fetch(descriptor).map(\.dayKey)
            errorMessage = nil
        } catch {
            sessionDays = []
            errorMessage = UserFacingError.message(for: error)
        }
        if mode == .year {
            PerformanceTrace.endAtNextFrame(.year)
        }
    }

    /// The finished sessions (of the filter) of the days of `keys`, the most recent first.
    private func sessionsDescriptor(keys: [String]) -> FetchDescriptor<Session> {
        let sort = [SortDescriptor(\Session.startedAt, order: .reverse), SortDescriptor(\Session.createdAt, order: .reverse)]
        if let snapshots {
            return FetchDescriptor(predicate: #Predicate<Session> { session in
                session.endedAt != nil && keys.contains(session.dayKey) && snapshots.contains(session.workoutNameSnapshot)
            }, sortBy: sort)
        }
        return FetchDescriptor(predicate: #Predicate<Session> { session in
            session.endedAt != nil && keys.contains(session.dayKey)
        }, sortBy: sort)
    }

    /// The year of the first finished session, whatever the filter.
    private func loadFirstYear() {
        var descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.endedAt != nil && $0.dayKey != "" },
            sortBy: [SortDescriptor(\Session.dayKey)]
        )
        descriptor.fetchLimit = 1
        descriptor.propertiesToFetch = [\.dayKey]
        do {
            firstYear = try context.fetch(descriptor).first.flatMap { Int($0.dayKey.prefix(4)) }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// A day trained: its only session, or the sheet to choose among them, once the calendar has closed.
    private func openDay(_ key: String) {
        guard !hasActed else { return }
        do {
            let records = try context.fetch(sessionsDescriptor(keys: [key])).map { HistoryRecord($0) }
            guard let first = records.first else { return }
            hasActed = true
            onOutcome(records.count == 1 ? .open(first.id) : .choose(HistoryDayChoice(dayKey: key, records: records)))
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}

/// The days of a month of the year as dots, seven in a row: trained in white, today in a blue ring, the
/// days to come darker. Decorative: the month's button says how many sessions it has.
private struct HistoryYearMonthDots: View {
    let month: HistoryYearMonth

    var body: some View {
        let cells: [HistoryCalendarDay?] = Array(repeating: nil, count: month.leadingBlanks) + month.days.map { Optional($0) }
        let rows = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        VStack(spacing: 2) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<7, id: \.self) { column in
                        dot(column < rows[row].count ? rows[row][column] : nil)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func dot(_ day: HistoryCalendarDay?) -> some View {
        Circle()
            .fill(color(of: day))
            .overlay {
                if day?.isToday == true {
                    // Around the dot, as the prototype's ring of 1,5 outside it.
                    Circle()
                        .strokeBorder(Theme.Colors.accent, lineWidth: 1.5)
                        .padding(-1.5)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
    }

    private func color(of day: HistoryCalendarDay?) -> Color {
        guard let day else { return .clear }
        if day.isTrained {
            return Theme.Colors.brightText
        }
        return day.isFuture ? Theme.Colors.currentSetBackground : Theme.Colors.raisedControlBackground
    }
}
