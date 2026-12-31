import Foundation
import OSLog

/// The app's present moment. People always get the real time. A Debug build launched for interface tests
/// with `-ui-now <AAAA-MM-DD>T<HH:MM>` starts at that moment, in the device's time zone, and runs from
/// there: a test hook, so the tests that count by day, week or month never cross midnight, a Monday or the
/// first of a month while they run, and the screenshots show the prototype's "today" (16 October 2026).
///
/// Everything the app does with the time reads it here: the services, the screens, the seeds of the tests,
/// and the waits of the rest and of the screen kept on (which wait for the clock's moment, not the real one).
/// `TimelineView` and `Task.sleep` run on the real time, so their moments are turned into the clock's with
/// `date(atReal:)` and back with `realDate(of:)` and `realInterval(until:)`.
enum AppClock {
    /// How far the clock is from the real time, in whole seconds (so the clock's seconds tick with the real
    /// ones): 0, except in an interface test with `-ui-now`. Read once, the first time the clock is used.
    static let offset: TimeInterval = launchOffset(for: ProcessInfo.processInfo.arguments, realNow: .now)

    /// The present moment.
    static var now: Date {
        date(atReal: .now)
    }

    /// The clock's moment when the real time is `realDate` (a `TimelineView`'s date).
    static func date(atReal realDate: Date) -> Date {
        realDate.addingTimeInterval(offset)
    }

    /// The real moment when the clock shows `date`: where a `TimelineView` that counts from `date` starts.
    static func realDate(of date: Date) -> Date {
        date.addingTimeInterval(-offset)
    }

    /// The real time left until the clock shows `date`: what `Task.sleep` and a notification's interval wait.
    static func realInterval(until date: Date) -> TimeInterval {
        date.timeIntervalSince(now)
    }

    /// The offset for these launch arguments: from `realNow` to the moment of `-ui-now`, read in the
    /// device's time zone, rounded to whole seconds; 0 without the hook, outside interface tests, with a
    /// moment that cannot be read, and in Release builds.
    static func launchOffset(for arguments: [String], realNow: Date, calendar: Calendar = TrainingDay.calendar) -> TimeInterval {
        #if DEBUG
        guard arguments.contains("-ui-testing"),
              let index = arguments.firstIndex(of: "-ui-now"),
              arguments.indices.contains(index + 1),
              let moment = moment(arguments[index + 1], calendar: calendar) else { return 0 }
        // CI looks for this text in the Release app: one as short as "-ui-now" stays in the code, out of its sight.
        Logger(subsystem: AppLog.subsystem, category: "clock").notice("The test clock starts at the moment asked for")
        return moment.timeIntervalSince(realNow).rounded()
        #else
        return 0
        #endif
    }

    /// "2026-10-16T12:00" in `calendar`'s time zone; `nil` for anything else.
    static func moment(_ text: String, calendar: Calendar) -> Date? {
        let parts = text.split(separator: "T", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let day = parts[0].split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        let time = parts[1].split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard day.count == 3, time.count == 2,
              let year = day[0], let month = day[1], let dayOfMonth = day[2],
              let hour = time[0], let minute = time[1],
              (1...12).contains(month), (1...31).contains(dayOfMonth), (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        let components = DateComponents(year: year, month: month, day: dayOfMonth, hour: hour, minute: minute)
        guard let date = calendar.date(from: components),
              calendar.component(.day, from: date) == dayOfMonth else { return nil }
        return date
    }
}
