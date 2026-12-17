import Foundation

/// A month of the calendar's year: its first three letters and its days in a week starting on Monday,
/// the days trained in white and today in a ring.
struct HistoryYearMonth: Identifiable, Equatable, Sendable {
    /// 1 = January.
    let month: Int
    /// "Jan".
    let title: String
    /// The empty places before the first day, in a week starting on Monday.
    let leadingBlanks: Int
    let days: [HistoryCalendarDay]
    /// A month after the current one: unavailable.
    let isFuture: Bool
    /// The sessions done in it.
    let sessionCount: Int

    var id: Int { month }
}

/// The calendar's "Ano": twelve small months, three in a row, of one year, ‹ and › between the years with a
/// session, up to the current one, and "74 treinos em 2026" below. Pure logic: the days are read by
/// `HistoryCalendarSheet`, in the app's calendar (`TrainingDay.calendar`).
enum HistoryYear {
    /// The keys of the days of `year`, what the year looks up in `Session.dayKey`.
    static func keys(ofYear year: Int, calendar: Calendar) -> [String] {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let interval = calendar.dateInterval(of: .year, for: start) else { return [] }
        return TrainingDay.keys(of: interval, calendar: calendar)
    }

    /// The twelve months of `year`, with the days of `sessionDayKeys` (one per session) trained.
    static func months(year: Int, sessionDayKeys: [String], today: Date, calendar: Calendar) -> [HistoryYearMonth] {
        let trained = Set(sessionDayKeys)
        var counts: [String: Int] = [:]
        for key in sessionDayKeys {
            counts[HistorySummary.monthKey(ofDay: key), default: 0] += 1
        }
        return (1...12).compactMap { month -> HistoryYearMonth? in
            guard let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else { return nil }
            let layout = HistorySummary.calendarDays(month: first, trainedKeys: trained, today: today, calendar: calendar)
            let monthKey = String(format: "%04ld-%02ld", year, month)
            return HistoryYearMonth(
                month: month,
                title: HistorySummary.capitalized(String(SessionFormatting.monthName(month).prefix(3))),
                leadingBlanks: layout.leadingBlanks,
                days: layout.days,
                isFuture: calendar.startOfDay(for: first) > today,
                sessionCount: counts[monthKey] ?? 0
            )
        }
    }

    /// "74 treinos em 2026", and " · só Push" with the filter on.
    static func summary(count: Int, year: Int, filter: [String]) -> String {
        let total = String(localized: "\(HistoryFilter.workoutCount(count)) em \(String(year))")
        guard !filter.isEmpty else { return total }
        return "\(total) · \(String(localized: "só \(filter.joined(separator: ", "))"))"
    }

    /// How VoiceOver reads a month of the year: "janeiro de 2026, 3 treinos".
    static func spokenMonth(_ month: HistoryYearMonth, year: Int) -> String {
        "\(SessionFormatting.monthName(month.month)) de \(year), \(HistoryFilter.workoutCount(month.sessionCount))"
    }

    /// Whether ‹ goes to the year before: only down to the year of the first session (`firstYear`).
    static func canShowYear(before year: Int, firstYear: Int?) -> Bool {
        guard let firstYear else { return false }
        return year > firstYear
    }

    /// Whether › goes to the year after: only up to the current year.
    static func canShowYear(after year: Int, today: Date, calendar: Calendar) -> Bool {
        year < calendar.component(.year, from: today)
    }

    /// The title of the sheet that chooses between the sessions of a day: "15 de outubro".
    static func dayTitle(dayKey: String) -> String {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return dayKey }
        return "\(parts[2]) de \(SessionFormatting.monthName(parts[1]))"
    }
}
