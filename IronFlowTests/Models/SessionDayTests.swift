import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// The day a session keeps (`Session.dayKey`, since version 9): the day it started where it was done, so a
/// workout never changes day when the iPhone is in another time zone; and the keys a period looks up.
@MainActor
struct SessionDayTests {
    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: identifier))
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute)))
    }

    @Test("A session keeps the day and the time zone it started in")
    func storedDay() throws {
        let tokyo = try calendar("Asia/Tokyo")
        // 8:00 of Thursday the 15th in Tokyo is 20:00 of Wednesday the 14th in São Paulo.
        let start = try date(15, 8, in: tokyo)
        let session = Session(startedAt: start, workoutNameSnapshot: "Push", timeZone: tokyo.timeZone)

        #expect(session.dayKey == "2026-10-15")
        #expect(session.timeZoneIdentifier == "Asia/Tokyo")
        #expect(session.timeZone == tokyo.timeZone)
        #expect(session.calendar.timeZone == tokyo.timeZone)
        let saoPaulo = try calendar("America/Sao_Paulo")
        #expect(Session(startedAt: start, workoutNameSnapshot: "Push", timeZone: saoPaulo.timeZone).dayKey == "2026-10-14")
        // A session of an older store without a time zone has the device's.
        session.timeZoneIdentifier = ""
        #expect(session.timeZone == .current)
    }

    @Test("Back home, a session done in another time zone is shown and placed on its own day")
    func shownOnItsDay() throws {
        let tokyo = try calendar("Asia/Tokyo")
        let saoPaulo = try calendar("America/Sao_Paulo")
        let start = try date(15, 8, in: tokyo)
        let session = Session(startedAt: start, workoutNameSnapshot: "Push", timeZone: tokyo.timeZone)

        // Where it was done, and wherever it is the same day, it keeps its moment.
        #expect(session.shownDate(in: tokyo) == start)
        let sameDay = try Session(startedAt: date(15, 14, in: tokyo), workoutNameSnapshot: "Pull", timeZone: tokyo.timeZone)
        #expect(sameDay.shownDate(in: saoPaulo) == sameDay.startedAt)
        // In São Paulo the moment falls on the 14th: it stands at the noon of the 15th instead.
        let shown = session.shownDate(in: saoPaulo)
        #expect(try shown == date(15, 12, in: saoPaulo))
        #expect(TrainingDay.key(for: shown, calendar: saoPaulo) == "2026-10-15")
        // A session without a day keeps its moment.
        session.dayKey = ""
        #expect(session.shownDate(in: saoPaulo) == start)
    }

    @Test("A day's key back to a moment: its noon; nothing for a text that is not a date")
    func dateForKey() throws {
        let saoPaulo = try calendar("America/Sao_Paulo")
        #expect(try TrainingDay.date(forKey: "2026-10-15", calendar: saoPaulo) == date(15, 12, in: saoPaulo))
        #expect(TrainingDay.date(forKey: "", calendar: saoPaulo) == nil)
        #expect(TrainingDay.date(forKey: "2026-10", calendar: saoPaulo) == nil)
        #expect(TrainingDay.date(forKey: "dia-10-15", calendar: saoPaulo) == nil)
    }

    @Test("The keys of a period: every day once, its end included or not, across a change to summer time")
    func periodKeys() throws {
        let newYork = try calendar("America/New_York")
        // Summer time ends on Sunday, 1 November 2026 in New York: a day of 25 hours.
        let start = try #require(newYork.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 18)))
        let end = try #require(newYork.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 7)))
        #expect(TrainingDay.keys(from: start, through: end, calendar: newYork) == ["2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02"])
        let interval = DateInterval(start: newYork.startOfDay(for: start), end: newYork.startOfDay(for: end))
        #expect(TrainingDay.keys(of: interval, calendar: newYork) == ["2026-10-30", "2026-10-31", "2026-11-01"])
        // One day, and an empty period.
        #expect(TrainingDay.keys(from: start, through: start, calendar: newYork) == ["2026-10-30"])
        #expect(TrainingDay.keys(of: DateInterval(start: interval.start, duration: 0), calendar: newYork).isEmpty)
    }

    @Test("The week counts a session on the day it was done, even when it is another day in the device's time zone")
    func weekCountsTheStoredDay() throws {
        let saoPaulo = try calendar("America/Sao_Paulo")
        let tokyo = try calendar("Asia/Tokyo")
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        // Thursday the 15th in Tokyo, which is still Wednesday the 14th in São Paulo.
        let session = try Session(startedAt: date(15, 8, in: tokyo), workoutNameSnapshot: "Push", timeZone: tokyo.timeZone)
        session.endedAt = session.startedAt.addingTimeInterval(3_600)
        context.insert(session)
        try context.save()

        let now = try date(16, 12, in: saoPaulo)
        let week = WeekSummary.week(containing: now, calendar: saoPaulo)
        let days = WeekSummary.days(of: week, now: now, calendar: saoPaulo, sessions: [session], markedDays: [])
        #expect(days.map(\.appWorkouts) == [0, 0, 0, 1, 0, 0, 0])
    }
}
