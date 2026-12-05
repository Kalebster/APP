import SwiftData
import SwiftUI

/// "Calendário": a month at a time, Monday first, with the days trained in white and today in a ring; ‹ goes
/// to the month before and › to the next one, up to the current month. Below, "12 treinos em outubro".
/// Only the days of the month shown are read, with their sessions' days and nothing else. Days marked as
/// trained outside the app are not shown, as in the rest of the Histórico.
struct HistoryCalendarSheet: View {
    let today: Date
    let calendar: Calendar

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    /// The first day of the month shown.
    @State private var month: Date
    /// The days of the sessions finished in the month shown, one per session.
    @State private var sessionDays: [String] = []
    @State private var errorMessage: String?
    @ScaledMetric(relativeTo: .footnote) private var circleSide: CGFloat = 32
    @ScaledMetric(relativeTo: .footnote) private var cellHeight: CGFloat = 36

    init(today: Date, calendar: Calendar) {
        self.today = today
        self.calendar = calendar
        _month = State(initialValue: calendar.dateInterval(of: .month, for: today)?.start ?? today)
    }

    /// The letters of the days, Monday to Sunday.
    private static let weekdayLetters = ["S", "T", "Q", "Q", "S", "S", "D"]

    var body: some View {
        FittedSheet {
            // 8 below the title, as in the prototype's sheets without an explanation.
            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(Text("Calendário"))
                VStack(spacing: 10) {
                    navigation
                    grid
                    Text(verbatim: HistorySummary.calendarSummary(count: sessionDays.count, month: month, calendar: calendar))
                        .scaledFont(12, lineHeight: 1.4, webKitLine: true)
                        .foregroundStyle(Theme.Colors.secondaryText)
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
        .onChange(of: month, initial: true) {
            load()
        }
    }

    /// ‹, the month and its year, and › (only up to the current month).
    private var navigation: some View {
        let canGoForward = HistorySummary.canShowMonth(after: month, today: today, calendar: calendar)
        return HStack(spacing: 0) {
            arrow("‹", label: "Mês anterior", identifier: "history.calendar.previous", by: -1)
            Text(verbatim: HistorySummary.calendarTitle(month: month, calendar: calendar))
                .scaledFont(15, weight: .bold)
                .foregroundStyle(Theme.Colors.brightText)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("history.calendar.month")
            arrow("›", label: "Próximo mês", identifier: "history.calendar.next", by: 1)
                .opacity(canGoForward ? 1 : 0)
                .disabled(!canGoForward)
                .accessibilityHidden(!canGoForward)
        }
    }

    private func arrow(_ symbol: String, label: LocalizedStringKey, identifier: String, by months: Int) -> some View {
        Button {
            if let next = calendar.date(byAdding: .month, value: months, to: month) {
                month = next
            }
        } label: {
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

    /// The letters of the days, then the days of the month in a week starting on Monday.
    private var grid: some View {
        let layout = HistorySummary.calendarDays(month: month, trainedKeys: Set(sessionDays), today: today, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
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
                    .frame(height: cellHeight)
                    .accessibilityHidden(true)
            }
            ForEach(layout.days) { day in
                dayCell(day)
            }
        }
        // Seven days in a row never fit the largest text sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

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
            .frame(width: circleSide, height: circleSide)
            .background(day.isTrained ? Theme.Colors.primaryButton : Color.clear, in: Circle())
            .overlay {
                if day.isToday {
                    Circle().strokeBorder(Theme.Colors.brightText, lineWidth: 2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: cellHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spokenDay(day)))
            .accessibilityIdentifier(day.isTrained ? "history.calendar.trained" : "history.calendar.day")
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

    /// Reads the days of the sessions finished in the month shown.
    private func load() {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return }
        let keys = TrainingDay.keys(of: interval, calendar: calendar)
        var descriptor = FetchDescriptor<Session>(predicate: #Predicate { session in
            session.endedAt != nil && keys.contains(session.dayKey)
        })
        descriptor.propertiesToFetch = [\.dayKey]
        do {
            sessionDays = try context.fetch(descriptor).map(\.dayKey)
            errorMessage = nil
        } catch {
            sessionDays = []
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
