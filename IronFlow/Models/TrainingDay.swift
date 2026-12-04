import Foundation

/// Calendar days of training, shared by the week on the Home, the days marked as trained outside
/// the app and the weekly plan.
enum TrainingDay {
    /// The weekdays of the weekly plan: 1 = Monday to 7 = Sunday. Not the `Calendar` weekday, where
    /// 1 is Sunday in every calendar.
    static let planWeekdays = 1...7

    /// The weekday of the weekly plan of `date`, from 1 (Monday) to 7 (Sunday), in the time zone of
    /// `calendar`. It does not depend on the first weekday of the calendar or its locale.
    static func planWeekday(of date: Date, calendar: Calendar) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7 + 1
    }

    /// The whole day of `date` in `calendar`: from its start to the start of the next day, not
    /// included. A day of 23 or 25 hours keeps its limits. An empty interval in the case that cannot
    /// happen in the Gregorian calendar, so nothing is ever found in a day that cannot be built.
    static func dayInterval(of date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .day, for: date) ?? DateInterval(start: date, duration: 0)
    }

    /// The device's calendar days: Gregorian, in the device's time zone, following its changes.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    /// The calendar date of `date` in `timeZone`, as "AAAA-MM-DD" (Gregorian).
    static func key(for date: Date, in timeZone: TimeZone) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return key(for: date, calendar: gregorian)
    }

    /// The keys of every day from the day of `start` to the day of `end`, both included, in `calendar`:
    /// what a period, a week or a month looks up in `Session.dayKey` and `ExternalWorkoutDay.day`.
    static func keys(from start: Date, through end: Date, calendar: Calendar) -> [String] {
        var keys: [String] = []
        var day = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        while day <= last {
            keys.append(key(for: day, calendar: calendar))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
        return keys
    }

    /// The keys of the days of `interval` in `calendar`, its end not included: a week (`WeekSummary.Week`),
    /// a month or a period.
    static func keys(of interval: DateInterval, calendar: Calendar) -> [String] {
        var keys: [String] = []
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end {
            keys.append(key(for: day, calendar: calendar))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
        return keys
    }

    /// The moment that stands for a session in `calendar`: `startedAt`, unless the device is now in a time
    /// zone where that moment falls on another day than the session's (`dayKey`); then the noon of the
    /// session's own day, so it is shown, counted and placed on the day it was done. A session without a
    /// day keeps `startedAt`.
    static func shownDate(startedAt: Date, dayKey: String, calendar: Calendar) -> Date {
        guard !dayKey.isEmpty, key(for: startedAt, calendar: calendar) != dayKey,
              let day = date(forKey: dayKey, calendar: calendar) else { return startedAt }
        return day
    }

    /// The moment that stands for the day of `key` ("AAAA-MM-DD") in `calendar`: its noon, so the day
    /// stays the same whatever hour the session started. `nil` for a key that is not a date.
    static func date(forKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// The calendar date of `date` in the time zone of `calendar`, as "AAAA-MM-DD". The date is always
    /// Gregorian, whatever the calendar, so the same day always has the same key.
    static func key(for date: Date, calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let components = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04ld-%02ld-%02ld", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }
}
