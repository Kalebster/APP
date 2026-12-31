import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// The Histórico's pure logic: the indicators chosen and their values, the periods, the volume chart, the
/// months of the list, the rows and the calendar.
@MainActor
struct HistorySummaryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .gmt
        return calendar
    }()

    /// Friday, 16 October 2026, at noon.
    private var today: Date { date(2026, 10, 16, hour: 12) }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func record(_ name: String, _ dayKey: String, minutes: Double, kg: Double, sets: Int = 15, reps: Int = 150) -> HistoryRecord {
        HistoryRecord(id: UUID(), name: name, dayKey: dayKey, duration: minutes * 60, volumeKg: kg, setCount: sets, repCount: reps)
    }

    /// The three sessions of October of the prototype, the most recent first.
    private var october: [HistoryRecord] {
        [
            record("Pernas", "2026-10-15", minutes: 55, kg: 8_120, sets: 16, reps: 152),
            record("Pull", "2026-10-12", minutes: 48, kg: 5_600, sets: 15, reps: 158),
            record("Push", "2026-10-09", minutes: 62, kg: 6_200, sets: 15, reps: 147),
        ]
    }

    // MARK: - Indicators chosen

    @Test("Without a saved choice: Treinos, Tempo de treino, Volume and Séries; a saved choice keeps its order")
    func metricsChoice() {
        #expect(HistorySummary.defaultMetrics == [.workouts, .trainingTime, .volume, .sets])
        #expect(HistorySummary.metrics(fromStored: nil) == [.workouts, .trainingTime, .volume, .sets])
        #expect(HistorySummary.metrics(fromStored: "largestVolume,reps") == [.largestVolume, .reps])
        let choice: [HistoryMetric] = [.averageDuration, .workouts, .volumePerWorkout]
        #expect(HistorySummary.metrics(fromStored: HistorySummary.storedValue(for: choice)) == choice)
        // No indicator is a choice of its own.
        #expect(HistorySummary.storedValue(for: []) == "none")
        #expect(HistorySummary.metrics(fromStored: "none") == [])
        // Unknown and repeated entries are ignored, and at most 4 are kept.
        #expect(HistorySummary.metrics(fromStored: "reps,old,reps,sets") == [.reps, .sets])
        #expect(HistorySummary.metrics(fromStored: "reps,sets,volume,workouts,trainingTime") == [.reps, .sets, .volume, .workouts])
        // A value without a known indicator shows the defaults.
        #expect(HistorySummary.metrics(fromStored: "") == HistorySummary.defaultMetrics)
        #expect(HistorySummary.metrics(fromStored: "old,older") == HistorySummary.defaultMetrics)
    }

    @Test("Marking adds the indicator last, up to 4; unmarking removes it and keeps the order of the others")
    func toggling() {
        var metrics: [HistoryMetric] = []
        for metric in [HistoryMetric.reps, .workouts, .largestVolume, .sets] {
            metrics = HistorySummary.toggled(metric, in: metrics)
        }
        #expect(metrics == [.reps, .workouts, .largestVolume, .sets])
        // A fifth does not fit.
        #expect(HistorySummary.toggled(.volume, in: metrics) == metrics)
        metrics = HistorySummary.toggled(.workouts, in: metrics)
        #expect(metrics == [.reps, .largestVolume, .sets])
        #expect(HistorySummary.toggled(.volume, in: metrics) == [.reps, .largestVolume, .sets, .volume])
    }

    @Test("Nine indicators in Personalizar: the totals, then the averages, with the keys saved")
    func nineIndicators() {
        #expect(HistoryMetric.allCases.map(\.rawValue) == [
            "workouts", "trainingTime", "volume", "sets", "reps",
            "averageDuration", "workoutsPerWeek", "volumePerWorkout", "largestVolume",
        ])
        #expect(HistoryMetric.allCases.map { String(localized: $0.title) } == [
            "Treinos", "Tempo de treino", "Volume", "Séries", "Repetições",
            "Duração média", "Treinos por semana", "Volume por treino", "Maior volume",
        ])
        #expect(HistoryMetric.allCases.filter { $0.group == .totals } == [.workouts, .trainingTime, .volume, .sets, .reps])
        #expect(HistoryMetric.allCases.filter { $0.group == .averages } == [.averageDuration, .workoutsPerWeek, .volumePerWorkout, .largestVolume])
        #expect(HistoryMetric.Group.allCases.map { String(localized: $0.title) } == ["Totais", "Médias"])
        #expect(String(localized: HistoryMetric.sets.explanation) == "Séries feitas, sem contar o aquecimento")
    }

    // MARK: - Period

    @Test("The periods: 7, 30, 60 and 90 days, 30 at first; each ends today and has as many days")
    func periods() {
        #expect(HistoryPeriod.allCases.map(\.days) == [7, 30, 60, 90])
        #expect(HistoryPeriod.standard == .month)
        #expect(HistoryPeriod.month.title == "30 dias")
        #expect(HistoryPeriod.month.subtitle == "Últimos 30 dias")
        #expect(HistoryPeriod.allCases.map(\.weekCount) == [1, 5, 9, 13])
        for period in HistoryPeriod.allCases {
            let keys = HistorySummary.keys(of: period, today: today, calendar: calendar)
            #expect(keys.count == period.days)
            #expect(keys.last == "2026-10-16")
        }
        #expect(HistorySummary.keys(of: .week, today: today, calendar: calendar).first == "2026-10-10")
        #expect(HistorySummary.keys(of: .month, today: today, calendar: calendar).first == "2026-09-17")

        let all = october + [record("Push", "2026-09-17", minutes: 50, kg: 6_000), record("Pull", "2026-09-16", minutes: 50, kg: 5_000)]
        #expect(HistorySummary.records(all, in: .week, today: today, calendar: calendar).map(\.dayKey) == ["2026-10-15", "2026-10-12"])
        #expect(HistorySummary.records(all, in: .month, today: today, calendar: calendar).map(\.dayKey) == ["2026-10-15", "2026-10-12", "2026-10-09", "2026-09-17"])
        #expect(HistorySummary.records(all, in: .twoMonths, today: today, calendar: calendar).count == 5)
    }

    // MARK: - Indicator values

    @Test("The values of the 9 indicators for the sessions of a period")
    func tiles() {
        func tile(_ metric: HistoryMetric) -> HistoryTile {
            HistorySummary.tile(metric, records: october, period: .month)
        }
        #expect(tile(.workouts) == HistoryTile(value: "3", unit: nil, caption: "treinos", spoken: "3 treinos"))
        #expect(tile(.trainingTime) == HistoryTile(value: "2", unit: "h 45", caption: "de treino", spoken: "2 horas e 45 minutos de treino"))
        #expect(tile(.volume) == HistoryTile(value: "19,9", unit: "t", caption: "de volume", spoken: "19,9 toneladas de volume"))
        #expect(tile(.sets) == HistoryTile(value: "46", unit: nil, caption: "séries", spoken: "46 séries"))
        #expect(tile(.reps) == HistoryTile(value: "457", unit: nil, caption: "repetições", spoken: "457 repetições"))
        #expect(tile(.averageDuration) == HistoryTile(value: "55", unit: "min", caption: "por treino", spoken: "55 minutos por treino"))
        // 3 sessions in 30 days: 0,7 a week.
        #expect(tile(.workoutsPerWeek) == HistoryTile(value: "0,7", unit: nil, caption: "treinos por semana", spoken: "0,7 treinos por semana"))
        #expect(tile(.volumePerWorkout) == HistoryTile(value: "6,6", unit: "t", caption: "por treino", spoken: "6,6 toneladas por treino"))
        #expect(tile(.largestVolume) == HistoryTile(value: "8,1", unit: "t", caption: "maior volume · Pernas", spoken: "8,1 toneladas, maior volume · Pernas"))
        // In 7 days, the same 3 sessions are 3 a week.
        #expect(HistorySummary.tile(.workoutsPerWeek, records: october, period: .week).value == "3")
    }

    @Test("One session reads in the singular; without sessions every indicator is 0")
    func singularAndEmpty() {
        let one = [record("Pernas", "2026-10-15", minutes: 60, kg: 8_120, sets: 1, reps: 1)]
        #expect(HistorySummary.tile(.workouts, records: one, period: .month).caption == "treino")
        #expect(HistorySummary.tile(.sets, records: one, period: .month).caption == "série")
        #expect(HistorySummary.tile(.reps, records: one, period: .month).caption == "repetição")
        #expect(HistorySummary.tile(.trainingTime, records: one, period: .month) == HistoryTile(value: "1", unit: "h 00", caption: "de treino", spoken: "1 hora de treino"))

        #expect(HistorySummary.tile(.workouts, records: [], period: .month).value == "0")
        #expect(HistorySummary.tile(.trainingTime, records: [], period: .month) == HistoryTile(value: "0", unit: "min", caption: "de treino", spoken: "0 minutos de treino"))
        #expect(HistorySummary.tile(.volume, records: [], period: .month).value == "0")
        #expect(HistorySummary.tile(.averageDuration, records: [], period: .month).value == "0")
        #expect(HistorySummary.tile(.workoutsPerWeek, records: [], period: .month).value == "0")
        #expect(HistorySummary.tile(.volumePerWorkout, records: [], period: .month).value == "0")
        #expect(HistorySummary.tile(.largestVolume, records: [], period: .month) == HistoryTile(value: "0", unit: "t", caption: "maior volume", spoken: "0 toneladas, maior volume"))
    }

    @Test("Tempo de treino under an hour is in minutes, from an hour on in hours and minutes")
    func trainingTimeUnderAnHour() {
        func tile(_ minutes: Double) -> HistoryTile {
            HistorySummary.tile(.trainingTime, records: [record("A", "2026-10-15", minutes: minutes, kg: 0)], period: .month)
        }
        #expect(tile(13) == HistoryTile(value: "13", unit: "min", caption: "de treino", spoken: "13 minutos de treino"))
        #expect(tile(1) == HistoryTile(value: "1", unit: "min", caption: "de treino", spoken: "1 minuto de treino"))
        #expect(tile(59.4) == HistoryTile(value: "59", unit: "min", caption: "de treino", spoken: "59 minutos de treino"))
        #expect(tile(59.6) == HistoryTile(value: "1", unit: "h 00", caption: "de treino", spoken: "1 hora de treino"))
    }

    @Test("What the volume counts is said in Personalizar")
    func volumeExplanation() {
        #expect(String(localized: HistoryMetric.volume.explanation) == "Kg × repetições, sem aquecimento e preparatória")
    }

    @Test("The time of the period is rounded to minutes once; thousands of repetitions have a dot")
    func roundingAndGrouping() {
        let two = [
            record("A", "2026-10-15", minutes: 30.4, kg: 0, reps: 1_000),
            record("B", "2026-10-14", minutes: 30.4, kg: 0, reps: 234),
        ]
        // 60,8 minutes: 1 h 01, not 2 × 30 minutes.
        #expect(HistorySummary.tile(.trainingTime, records: two, period: .month).unit == "h 01")
        #expect(HistorySummary.tile(.reps, records: two, period: .month).value == "1.234")
        // The largest volume is the most recent of the largest.
        let tie = [record("Recente", "2026-10-15", minutes: 50, kg: 7_000), record("Antigo", "2026-10-10", minutes: 50, kg: 7_000)]
        #expect(HistorySummary.tile(.largestVolume, records: tie, period: .month).caption == "maior volume · Recente")
    }

    // MARK: - Volume chart

    @Test("7 days: one bar per day, the letter of the day below it, today last and current")
    func dailyBars() {
        let bars = HistorySummary.volumeBars(records: october, period: .week, today: today, calendar: calendar)
        #expect(bars.map(\.label) == ["S", "D", "S", "T", "Q", "Q", "S"])
        #expect(bars.map(\.volumeKg) == [0, 0, 5_600, 0, 0, 8_120, 0])
        #expect(bars.map(\.isCurrent) == [false, false, false, false, false, false, true])
        #expect(bars.last?.spokenLabel == "sexta-feira, 16 de outubro")
    }

    @Test("30, 60 and 90 days: one bar per week from Monday, its Monday below it; the first counts only its days in the period")
    func weeklyBars() {
        let all = october + [
            // Inside the 30 days, in the first week.
            record("Push", "2026-09-18", minutes: 50, kg: 3_000),
            // Before the 30 days, in the same week: left out.
            record("Pull", "2026-09-15", minutes: 50, kg: 4_000),
        ]
        let records = HistorySummary.records(all, in: .month, today: today, calendar: calendar)
        let bars = HistorySummary.volumeBars(records: records, period: .month, today: today, calendar: calendar)
        #expect(bars.map(\.label) == ["14/9", "21/9", "28/9", "5/10", "12/10"])
        #expect(bars.map(\.volumeKg) == [3_000, 0, 0, 6_200, 13_720])
        #expect(bars.map(\.isCurrent) == [false, false, false, false, true])
        #expect(bars.last?.spokenLabel == "semana de 12 de outubro")

        #expect(HistorySummary.volumeBars(records: [], period: .twoMonths, today: today, calendar: calendar).count == 9)
        let quarter = HistorySummary.volumeBars(records: [], period: .threeMonths, today: today, calendar: calendar)
        #expect(quarter.count == 13)
        #expect(quarter.first?.label == "20/7")
        // On a Monday, the current week has one day.
        let monday = date(2026, 10, 12, hour: 9)
        #expect(HistorySummary.volumeBars(records: [], period: .month, today: monday, calendar: calendar).last?.label == "12/10")
    }

    // MARK: - Months

    @Test("The list: the current month and the 3 before it, only those with sessions, the most recent first")
    func months() {
        let keys = HistorySummary.listedKeys(today: today, calendar: calendar)
        #expect(keys.first == "2026-07-01")
        #expect(keys.last == "2026-10-31")
        #expect(keys.count == 31 + 31 + 30 + 31)
        #expect(HistorySummary.currentMonthKey(today: today, calendar: calendar) == "2026-10")
        #expect(HistorySummary.monthKey(ofDay: "2026-10-15") == "2026-10")

        let records = october + [
            record("Push", "2026-09-18", minutes: 60, kg: 3_000),
            record("Pull", "2026-07-02", minutes: 45, kg: 4_250),
            // Before the listed months: only in the calendar.
            record("Pernas", "2026-06-30", minutes: 50, kg: 7_000),
        ]
        let months = HistorySummary.months(records: records, today: today, calendar: calendar)
        #expect(months.map(\.id) == ["2026-10", "2026-09", "2026-07"])
        #expect(months.map(\.title) == ["Outubro", "Setembro", "Julho"])
        #expect(months.map(\.summary) == ["3 treinos · 2 h 45 · 19,9 t", "1 treino · 1 h · 3 t", "1 treino · 45 min · 4,3 t"])
        #expect(months[0].records.map(\.name) == ["Pernas", "Pull", "Push"])
        #expect(HistorySummary.months(records: [], today: today, calendar: calendar).isEmpty)
    }

    @Test("A month of another year has the year in its name")
    func monthsAcrossYears() {
        let january = date(2027, 1, 10, hour: 12)
        #expect(HistorySummary.listedKeys(today: january, calendar: calendar).first == "2026-10-01")
        let records = [
            record("Push", "2027-01-05", minutes: 50, kg: 5_000),
            record("Pull", "2026-12-20", minutes: 50, kg: 5_000),
            record("Pernas", "2026-10-01", minutes: 50, kg: 5_000),
        ]
        let months = HistorySummary.months(records: records, today: january, calendar: calendar)
        #expect(months.map(\.title) == ["Janeiro", "Dezembro 2026", "Outubro 2026"])
    }

    @Test("\"Mostrar meses anteriores\": the next 4 months with a session before those listed, the empty ones skipped")
    func olderMonths() {
        let older = ["2026-05-02", "2026-03-10", "2026-03-01", "2025-12-25", "2025-11-01", "2025-09-09", "2025-06-01", ""]
        #expect(HistorySummary.oldestMonth(adding: older, before: "2026-07-01") == "2025-11")
        // The next time, from the oldest listed.
        #expect(HistorySummary.oldestMonth(adding: older, before: "2025-11-01") == "2025-06")
        // Fewer than 4 left: the oldest of them.
        #expect(HistorySummary.oldestMonth(adding: ["2026-06-30", "2026-04-01"], before: "2026-07-01") == "2026-04")
        // Days of the listed months are not older.
        #expect(HistorySummary.oldestMonth(adding: ["2026-07-03", "2026-10-15", ""], before: "2026-07-01") == nil)
        #expect(HistorySummary.oldestMonth(adding: [], before: "2026-07-01") == nil)

        let keys = HistorySummary.listedKeys(today: today, oldestMonth: "2025-11", calendar: calendar)
        #expect(keys.first == "2025-11-01")
        #expect(keys.last == "2026-10-31")
        // November and December 2025, and January to October 2026.
        #expect(keys.count == 30 + 31 + 304)
        // A month newer than those of the list changes nothing; a key that is not a month neither.
        #expect(HistorySummary.listedKeys(today: today, oldestMonth: "2026-09", calendar: calendar).first == "2026-07-01")
        #expect(HistorySummary.listedKeys(today: today, oldestMonth: "x", calendar: calendar).first == "2026-07-01")
        #expect(HistorySummary.monthStart("2026-03", calendar: calendar) == date(2026, 3, 1))

        let records = october + [
            record("Push", "2026-03-10", minutes: 60, kg: 3_000),
            record("Pull", "2026-02-02", minutes: 45, kg: 4_250),
        ]
        #expect(HistorySummary.months(records: records, today: today, calendar: calendar).map(\.id) == ["2026-10"])
        let more = HistorySummary.months(records: records, today: today, oldestMonth: "2026-03", calendar: calendar)
        #expect(more.map(\.id) == ["2026-10", "2026-03"])
        #expect(more.map(\.title) == ["Outubro", "Março"])
    }

    @Test("\"Mostrar meses anteriores\" in the store: the sessions before the first day listed, of the filter; never one of a later day")
    func olderSessionsInTheStore() throws {
        let harness = try ServiceTestHarness()
        let bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        let push = try harness.makeWorkout(name: "Push", items: [(bench, [.reps(8, 10, kg: 100)])])
        let pull = try harness.makeWorkout(name: "Pull", items: [(bench, [.reps(8, 10, kg: 100)])])
        func finished(_ workout: Workout, on dayKey: String) throws {
            harness.clock.advance(by: 86_400)
            let session = try harness.sessions.startSession(from: workout)
            try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 100, reps: 8)
            harness.clock.advance(by: 45 * 60)
            try harness.sessions.finishSession(session)
            // The day it counts for, as if it had been done then.
            session.dayKey = dayKey
            try harness.context.save()
        }
        try finished(push, on: "2026-06-30")
        try finished(pull, on: "2026-05-04")
        try finished(push, on: "2026-10-15")
        // Done in a time zone ahead of the phone's: its day comes after those listed, not before them.
        try finished(push, on: "2026-11-01")

        let listed = HistorySummary.listedKeys(today: today, calendar: calendar)
        #expect(listed.first == "2026-07-01")
        func older(_ snapshots: [String]?) throws -> [String] {
            try harness.context.fetch(FetchDescriptor(
                predicate: HistorySummary.olderSessionsPredicate(listedKeys: listed, snapshots: snapshots),
                sortBy: [SortDescriptor(\Session.dayKey, order: .reverse)]
            )).map(\.dayKey)
        }
        #expect(try older(nil) == ["2026-06-30", "2026-05-04"])
        #expect(try older(["Push"]) == ["2026-06-30"])
        #expect(try older(["Pull"]) == ["2026-05-04"])
    }

    // MARK: - Rows

    @Test("A row: the day as \"qui, 15\", read in full, and \"55 min · 8,1 t\"")
    func rows() {
        #expect(HistorySummary.rowDateText(dayKey: "2026-10-15", calendar: calendar) == "qui, 15")
        #expect(HistorySummary.rowDateText(dayKey: "2026-10-10", calendar: calendar) == "sáb, 10")
        #expect(HistorySummary.spokenRowDate(dayKey: "2026-10-15", calendar: calendar) == "quinta-feira, 15 de outubro")
        #expect(HistorySummary.rowSummary(october[0]) == "55 min · 8,1 t")
        #expect(HistorySummary.rowSummary(october[2]) == "1 h 02 · 6,2 t")
        #expect(HistorySummary.rowDateText(dayKey: "invalid", calendar: calendar) == "")
    }

    @Test("A session's record reads the totals it recorded when it was finished")
    func recordOfSession() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let session = Session(startedAt: date(2026, 10, 15, hour: 18), workoutNameSnapshot: "")
        container.mainContext.insert(session)
        session.endedAt = session.startedAt.addingTimeInterval(55 * 60)
        SessionTotals(doneSetCount: 16, doneRepCount: 152, exerciseCount: 5, volumeKg: 8_120).record(in: session)
        try container.mainContext.save()

        let record = HistoryRecord(session)
        #expect(record.id == session.id)
        #expect(record.name == "Treino livre")
        #expect(record.dayKey == session.dayKey)
        #expect(record.duration == 55 * 60)
        #expect(record.volumeKg == 8_120)
        #expect(record.setCount == 16)
        #expect(record.repCount == 152)
    }

    @Test("A row names only the exercises with a set done, in their order")
    func exerciseNamesOfTheRow() throws {
        let container = try ModelContainerFactory.makeInMemory()
        let context = container.mainContext
        let session = Session(startedAt: date(2026, 10, 15, hour: 18), workoutNameSnapshot: "Push")
        context.insert(session)
        session.endedAt = session.startedAt.addingTimeInterval(55 * 60)
        // Kept by a session finished before the app removed the exercises without a set done.
        for (index, name, done) in [(1, "Flexão", true), (0, "Supino Reto (Barra)", true), (2, "Crucifixo (Halter)", false)] {
            let performed = SessionExercise(sortIndex: index, exerciseNameSnapshot: name, muscleGroupSnapshot: .chest)
            context.insert(performed)
            performed.session = session
            let log = SetLog(sortIndex: 0, weightKg: 20, reps: 10)
            context.insert(log)
            log.sessionExercise = performed
            log.isCompleted = done
        }
        try context.save()

        #expect(HistorySummary.exerciseNames(of: session) == "Supino Reto (Barra), Flexão")
    }

    // MARK: - Calendar

    @Test("The calendar: weeks from Monday, the days trained, today and the days after it")
    func calendarDays() {
        let layout = HistorySummary.calendarDays(month: today, trainedKeys: ["2026-10-15", "2026-10-12", "2026-09-30"], today: today, calendar: calendar)
        // 1 October 2026 is a Thursday.
        #expect(layout.leadingBlanks == 3)
        #expect(layout.days.count == 31)
        #expect(layout.days.map(\.day) == Array(1...31))
        #expect(layout.days.first?.key == "2026-10-01")
        #expect(layout.days.filter(\.isTrained).map(\.day) == [12, 15])
        #expect(layout.days.filter(\.isToday).map(\.day) == [16])
        #expect(layout.days.filter(\.isFuture).map(\.day) == Array(17...31))

        // 1 June 2026 is a Monday and 1 November 2026 a Sunday.
        #expect(HistorySummary.calendarDays(month: date(2026, 6, 10), trainedKeys: [], today: today, calendar: calendar).leadingBlanks == 0)
        #expect(HistorySummary.calendarDays(month: date(2026, 11, 10), trainedKeys: [], today: today, calendar: calendar).leadingBlanks == 6)
        #expect(HistorySummary.calendarDays(month: date(2026, 2, 10), trainedKeys: [], today: today, calendar: calendar).days.count == 28)
    }

    @Test("The calendar's month, its count of sessions and › only up to the current month")
    func calendarTexts() {
        let october = date(2026, 10, 1)
        #expect(HistorySummary.calendarTitle(month: october, calendar: calendar) == "Outubro 2026")
        #expect(HistorySummary.calendarSummary(count: 12, month: october, calendar: calendar) == "12 treinos em outubro")
        #expect(HistorySummary.calendarSummary(count: 1, month: october, calendar: calendar) == "1 treino em outubro")
        #expect(HistorySummary.calendarSummary(count: 0, month: october, calendar: calendar) == "0 treinos em outubro")
        #expect(HistorySummary.canShowMonth(after: october, today: today, calendar: calendar) == false)
        #expect(HistorySummary.canShowMonth(after: date(2026, 9, 1), today: today, calendar: calendar))
        #expect(HistorySummary.canShowMonth(after: date(2025, 12, 1), today: today, calendar: calendar))
    }

    // MARK: - Numbers

    @Test("Numbers with one decimal at most and a decimal comma; halves go up")
    func numbers() {
        #expect(HistorySummary.decimalText(80.64) == "80,6")
        #expect(HistorySummary.decimalText(3) == "3")
        #expect(HistorySummary.decimalText(2.96) == "3")
        #expect(HistorySummary.decimalText(1_234.5) == "1234,5")
        #expect(HistorySummary.decimalText(0.25) == "0,3")
        #expect(HistorySummary.decimalText(-2) == "0")
        #expect(HistorySummary.tonnesText(8_120) == "8,1")
        #expect(HistorySummary.tonnesText(80_600) == "80,6")
        #expect(HistorySummary.tonnesText(0) == "0")
    }
}
