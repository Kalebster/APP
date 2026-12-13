import Foundation
import Testing
@testable import IronFlow

/// The calendar's "Ano": the twelve months of a year with their days, the months to come unavailable, the
/// years ‹ and › reach and the texts.
@MainActor
struct HistoryYearTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .gmt
        return calendar
    }()

    /// Friday, 16 October 2026, at noon.
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 16, hour: 12)) ?? .distantPast
    }

    @Test("The keys of a year: every day from 1 January to 31 December")
    func keysOfTheYear() {
        let keys = HistoryYear.keys(ofYear: 2026, calendar: calendar)
        #expect(keys.count == 365)
        #expect(keys.first == "2026-01-01")
        #expect(keys.last == "2026-12-31")
        #expect(HistoryYear.keys(ofYear: 2028, calendar: calendar).count == 366)
    }

    @Test("Twelve months, three letters each, Monday first; the days trained, today, and the months to come unavailable")
    func months() {
        let keys = ["2026-10-15", "2026-10-15", "2026-10-09", "2026-01-05", "2025-12-31"]
        let months = HistoryYear.months(year: 2026, sessionDayKeys: keys, today: today, calendar: calendar)
        #expect(months.map(\.title) == ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"])
        #expect(months.map(\.month) == Array(1...12))
        #expect(months.map(\.isFuture) == Array(repeating: false, count: 10) + [true, true])
        // Two sessions on the 15th count two; the day of another year counts nothing.
        #expect(months.map(\.sessionCount) == [1, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0])

        // 1 January and 1 October 2026 are Thursdays: three places before them.
        #expect(months[0].leadingBlanks == 3)
        #expect(months[9].leadingBlanks == 3)
        #expect(months[1].days.count == 28)
        let october = months[9].days
        #expect(october.count == 31)
        #expect(october.filter(\.isTrained).map(\.day) == [9, 15])
        #expect(october.filter(\.isToday).map(\.day) == [16])
        #expect(october.filter(\.isFuture).map(\.day) == Array(17...31))
        #expect(months[0].days.filter(\.isTrained).map(\.key) == ["2026-01-05"])

        // A year gone by: nothing to come.
        let before = HistoryYear.months(year: 2025, sessionDayKeys: keys, today: today, calendar: calendar)
        #expect(before.allSatisfy { !$0.isFuture })
        #expect(before[11].days.filter(\.isTrained).map(\.day) == [31])
        #expect(before.allSatisfy { month in month.days.allSatisfy { !$0.isToday } })
    }

    @Test("‹ down to the year of the first session, › up to the current year")
    func yearsShown() {
        #expect(HistoryYear.canShowYear(before: 2026, firstYear: 2024))
        #expect(HistoryYear.canShowYear(before: 2025, firstYear: 2024))
        #expect(!HistoryYear.canShowYear(before: 2024, firstYear: 2024))
        // Without any session.
        #expect(!HistoryYear.canShowYear(before: 2026, firstYear: nil))
        #expect(HistoryYear.canShowYear(after: 2025, today: today, calendar: calendar))
        #expect(!HistoryYear.canShowYear(after: 2026, today: today, calendar: calendar))
    }

    @Test("The texts: the count of the year, with the filter, a month for VoiceOver and the day of the choice")
    func texts() {
        #expect(HistoryYear.summary(count: 74, year: 2026, filter: []) == "74 treinos em 2026")
        #expect(HistoryYear.summary(count: 1, year: 2026, filter: []) == "1 treino em 2026")
        #expect(HistoryYear.summary(count: 25, year: 2026, filter: ["Push"]) == "25 treinos em 2026 · só Push")
        #expect(HistoryYear.summary(count: 0, year: 2025, filter: ["Push", "Pull"]) == "0 treinos em 2025 · só Push, Pull")

        let months = HistoryYear.months(year: 2026, sessionDayKeys: ["2026-10-15", "2026-10-09", "2026-03-02"], today: today, calendar: calendar)
        #expect(HistoryYear.spokenMonth(months[9], year: 2026) == "outubro de 2026, 2 treinos")
        #expect(HistoryYear.spokenMonth(months[2], year: 2026) == "março de 2026, 1 treino")
        #expect(HistoryYear.spokenMonth(months[11], year: 2026) == "dezembro de 2026, 0 treinos")

        #expect(HistoryYear.dayTitle(dayKey: "2026-10-15") == "15 de outubro")
        #expect(HistoryYear.dayTitle(dayKey: "2026-03-01") == "1 de março")
    }
}
