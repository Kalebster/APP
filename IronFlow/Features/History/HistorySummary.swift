import Foundation

/// The periods of the Histórico: the last 7, 30, 60 or 90 days, today included. The raw value is the
/// number of days, kept in the app preferences.
enum HistoryPeriod: Int, CaseIterable, Identifiable, Sendable {
    case week = 7
    case month = 30
    case twoMonths = 60
    case threeMonths = 90

    /// The period of a first opening.
    static let standard: HistoryPeriod = .month
    /// Key of the chosen period in the app preferences.
    static let preferenceKey = "history.period"

    var id: Int { rawValue }
    var days: Int { rawValue }

    /// "30 dias", on its button.
    var title: String { String(localized: "\(days) dias") }

    /// "Últimos 30 dias", under the screen's title.
    var subtitle: String { String(localized: "Últimos \(days) dias") }

    /// The bars of the volume chart: one per day for 7 days, otherwise one per week, Monday to Sunday,
    /// the current week last (5, 9 or 13).
    var weekCount: Int {
        switch self {
        case .week: 1
        case .month: 5
        case .twoMonths: 9
        case .threeMonths: 13
        }
    }
}

/// An indicator of the "Resumo do período". The raw value is the key kept in the app preferences. The
/// order of the cases is the order of Personalizar: the totals, then the averages.
enum HistoryMetric: String, CaseIterable, Identifiable, Sendable {
    case workouts
    case trainingTime
    case volume
    case sets
    case reps
    case averageDuration
    case workoutsPerWeek
    case volumePerWorkout
    case largestVolume

    /// The groups of Personalizar.
    enum Group: CaseIterable, Sendable {
        case totals
        case averages

        var title: LocalizedStringResource {
            switch self {
            case .totals: "Totais"
            case .averages: "Médias"
            }
        }
    }

    var id: String { rawValue }

    var group: Group {
        switch self {
        case .workouts, .trainingTime, .volume, .sets, .reps: .totals
        case .averageDuration, .workoutsPerWeek, .volumePerWorkout, .largestVolume: .averages
        }
    }

    /// The name, in Personalizar and for VoiceOver.
    var title: LocalizedStringResource {
        switch self {
        case .workouts: "Treinos"
        case .trainingTime: "Tempo de treino"
        case .volume: "Volume"
        case .sets: "Séries"
        case .reps: "Repetições"
        case .averageDuration: "Duração média"
        case .workoutsPerWeek: "Treinos por semana"
        case .volumePerWorkout: "Volume por treino"
        case .largestVolume: "Maior volume"
        }
    }

    /// What it counts, under its name in Personalizar.
    var explanation: LocalizedStringResource {
        switch self {
        case .workouts: "Quantos treinos você fez no período"
        case .trainingTime: "A soma da duração dos treinos"
        case .volume: "Kg × repetições, sem aquecimento e preparatória"
        case .sets: "Séries feitas, sem contar o aquecimento"
        case .reps: "Repetições feitas nas séries"
        case .averageDuration: "Quanto dura um treino, em média"
        case .workoutsPerWeek: "A média de treinos por semana"
        case .volumePerWorkout: "O volume médio de um treino"
        case .largestVolume: "O treino com mais volume no período"
        }
    }
}

/// A finished session as the Histórico counts it: what it recorded when it was finished (`SessionTotals`),
/// so its sets are never read. Plain values.
struct HistoryRecord: Identifiable, Equatable, Sendable {
    let id: UUID
    /// "Push", "Treino livre".
    let name: String
    /// The day it was done (`Session.dayKey`).
    let dayKey: String
    let duration: TimeInterval
    let volumeKg: Double
    /// The sets done without the warm-up, and their repetitions.
    let setCount: Int
    let repCount: Int

    init(id: UUID, name: String, dayKey: String, duration: TimeInterval, volumeKg: Double, setCount: Int, repCount: Int) {
        self.id = id
        self.name = name
        self.dayKey = dayKey
        self.duration = duration
        self.volumeKg = volumeKg
        self.setCount = setCount
        self.repCount = repCount
    }

    init(_ session: Session) {
        self.init(
            id: session.id,
            name: SessionFormatting.name(session.workoutNameSnapshot),
            dayKey: session.dayKey,
            duration: session.duration ?? 0,
            volumeKg: session.volumeKg,
            setCount: session.doneSetCount,
            repCount: session.doneRepCount
        )
    }
}

/// What a card of the "Resumo do período" shows: the value large ("80,6"), its unit beside it ("t",
/// "h 18") and what it is below it ("de volume").
struct HistoryTile: Equatable, Sendable {
    let value: String
    let unit: String?
    let caption: String
    /// The value as VoiceOver reads it after the indicator's name.
    let spoken: String
}

/// A bar of the volume chart: a day (7 days) or a week, Monday to Sunday.
struct HistoryVolumeBar: Equatable, Sendable {
    /// Under the bar: the day's letter ("Q") or the week's Monday ("12/10").
    let label: String
    let volumeKg: Double
    /// The day or week of today, the last bar.
    let isCurrent: Bool
    /// The day or week as VoiceOver reads it: "quinta-feira, 15 de outubro", "semana de 12 de outubro".
    let spokenLabel: String
}

/// A month of the list TREINOS.
struct HistoryMonth: Identifiable, Equatable, Sendable {
    /// "2026-10".
    let id: String
    /// "Outubro"; another year adds the year: "Julho 2025".
    let title: String
    /// "12 treinos · 11 h 18 · 80,6 t".
    let summary: String
    /// Its sessions, the most recent first.
    let records: [HistoryRecord]
}

/// A day of the calendar sheet.
struct HistoryCalendarDay: Identifiable, Equatable, Sendable {
    /// "2026-10-15".
    var id: String { key }
    let key: String
    let day: Int
    let isTrained: Bool
    let isToday: Bool
    let isFuture: Bool
}

/// The Histórico: which indicators are shown and their values, the bars of the volume chart, the months
/// of the list and the days of the calendar. Pure logic: no UI and no store access (`HistoryView` reads
/// the sessions with their recorded totals).
enum HistorySummary {
    // MARK: - Indicators chosen

    static let maxMetrics = 4
    static let defaultMetrics: [HistoryMetric] = [.workouts, .trainingTime, .volume, .sets]
    /// Key of the saved choice of indicators in the app preferences.
    static let metricsPreferenceKey = "history.summaryMetrics"
    /// The saved form of an explicit choice of no indicators.
    static let noMetricsStoredValue = "none"

    /// The indicators to show for a saved choice, as `HomeSummary.metrics(fromStored:)`: `noMetricsStoredValue`
    /// shows none; unknown and repeated entries are ignored and at most `maxMetrics` are kept; a value with
    /// no known indicator (never chosen, empty or invalid) shows the defaults.
    static func metrics(fromStored stored: String?) -> [HistoryMetric] {
        guard let stored else { return defaultMetrics }
        guard stored != noMetricsStoredValue else { return [] }
        var metrics: [HistoryMetric] = []
        for rawValue in stored.split(separator: ",") {
            if let metric = HistoryMetric(rawValue: String(rawValue)), !metrics.contains(metric) {
                metrics.append(metric)
            }
        }
        return metrics.isEmpty ? defaultMetrics : Array(metrics.prefix(maxMetrics))
    }

    /// The saved form of a choice of indicators; `noMetricsStoredValue` when none is chosen.
    static func storedValue(for metrics: [HistoryMetric]) -> String {
        metrics.isEmpty ? noMetricsStoredValue : metrics.map(\.rawValue).joined(separator: ",")
    }

    /// Removes the indicator when it is shown; otherwise adds it last, if there is room.
    static func toggled(_ metric: HistoryMetric, in metrics: [HistoryMetric]) -> [HistoryMetric] {
        if metrics.contains(metric) {
            return metrics.filter { $0 != metric }
        }
        guard metrics.count < maxMetrics else { return metrics }
        return metrics + [metric]
    }

    // MARK: - Period

    /// The keys of the days of `period`: today and the days before it, the oldest first.
    static func keys(of period: HistoryPeriod, today: Date, calendar: Calendar) -> [String] {
        let day = calendar.startOfDay(for: today)
        let start = calendar.date(byAdding: .day, value: -(period.days - 1), to: day) ?? day
        return TrainingDay.keys(from: start, through: day, calendar: calendar)
    }

    /// The sessions of `records` done in `period`.
    static func records(_ records: [HistoryRecord], in period: HistoryPeriod, today: Date, calendar: Calendar) -> [HistoryRecord] {
        let keys = Set(keys(of: period, today: today, calendar: calendar))
        return records.filter { keys.contains($0.dayKey) }
    }

    // MARK: - Indicator values

    /// The value of an indicator for the sessions of a period (`records`, the most recent first). The time
    /// is rounded to minutes once, for the whole period.
    static func tile(_ metric: HistoryMetric, records: [HistoryRecord], period: HistoryPeriod) -> HistoryTile {
        let count = records.count
        let seconds = records.reduce(TimeInterval(0)) { $0 + max(0, $1.duration) }
        let minutes = Int((seconds / 60).rounded())
        let volumeKg = records.reduce(0.0) { $0 + max(0, $1.volumeKg) }
        switch metric {
        case .workouts:
            let caption = count == 1 ? String(localized: "treino") : String(localized: "treinos")
            return HistoryTile(value: "\(count)", unit: nil, caption: caption, spoken: "\(count) \(caption)")
        case .trainingTime:
            let caption = String(localized: "de treino")
            let spoken = minutes == 0 ? String(localized: "0 minutos") : SessionFormatting.spokenDurationText(Double(minutes) * 60)
            // "13 min" under an hour, "2 h 45" from there on.
            guard minutes >= 60 else {
                return HistoryTile(value: "\(minutes)", unit: "min", caption: caption, spoken: "\(spoken) \(caption)")
            }
            let unit = String(localized: "h \(String(format: "%02ld", minutes % 60))")
            return HistoryTile(value: "\(minutes / 60)", unit: unit, caption: caption, spoken: "\(spoken) \(caption)")
        case .volume:
            let tonnes = tonnesText(volumeKg)
            return HistoryTile(value: tonnes, unit: "t", caption: String(localized: "de volume"), spoken: String(localized: "\(tonnes) toneladas de volume"))
        case .sets:
            let sets = records.reduce(0) { (total: Int, record: HistoryRecord) in total + max(0, record.setCount) }
            let caption = sets == 1 ? String(localized: "série") : String(localized: "séries")
            return HistoryTile(value: "\(sets)", unit: nil, caption: caption, spoken: "\(sets) \(caption)")
        case .reps:
            let reps = records.reduce(0) { (total: Int, record: HistoryRecord) in total + max(0, record.repCount) }
            let number = reps.formatted(.number.grouping(.automatic).locale(locale))
            let caption = reps == 1 ? String(localized: "repetição") : String(localized: "repetições")
            return HistoryTile(value: number, unit: nil, caption: caption, spoken: "\(number) \(caption)")
        case .averageDuration:
            let average = count > 0 ? Int((Double(minutes) / Double(count)).rounded()) : 0
            let caption = String(localized: "por treino")
            return HistoryTile(value: "\(average)", unit: "min", caption: caption, spoken: String(localized: "\(average) minutos \(caption)"))
        case .workoutsPerWeek:
            let perWeek = decimalText(Double(count) / (Double(period.days) / 7))
            let caption = String(localized: "treinos por semana")
            return HistoryTile(value: perWeek, unit: nil, caption: caption, spoken: "\(perWeek) \(caption)")
        case .volumePerWorkout:
            let tonnes = tonnesText(count > 0 ? volumeKg / Double(count) : 0)
            let caption = String(localized: "por treino")
            return HistoryTile(value: tonnes, unit: "t", caption: caption, spoken: String(localized: "\(tonnes) toneladas \(caption)"))
        case .largestVolume:
            // The first of the largest: the most recent one.
            var largest: HistoryRecord?
            for record in records where record.volumeKg > (largest?.volumeKg ?? 0) {
                largest = record
            }
            let tonnes = tonnesText(largest?.volumeKg ?? 0)
            let caption = largest.map { String(localized: "maior volume · \($0.name)") } ?? String(localized: "maior volume")
            return HistoryTile(value: tonnes, unit: "t", caption: caption, spoken: String(localized: "\(tonnes) toneladas, \(caption)"))
        }
    }

    // MARK: - Volume chart

    /// The bars of the volume chart of `period`, the oldest first: one per day of the last 7 days, or one
    /// per week, Monday to Sunday, ending with the current week. A bar adds up the volume of the sessions
    /// of `records` (those of the period) done on its days, so the first week counts only its days inside
    /// the period.
    static func volumeBars(records: [HistoryRecord], period: HistoryPeriod, today: Date, calendar: Calendar) -> [HistoryVolumeBar] {
        var volumeByDay: [String: Double] = [:]
        for record in records {
            volumeByDay[record.dayKey, default: 0] += max(0, record.volumeKg)
        }
        let day = calendar.startOfDay(for: today)
        if period == .week {
            return (0..<7).reversed().compactMap { back -> HistoryVolumeBar? in
                guard let date = calendar.date(byAdding: .day, value: -back, to: day) else { return nil }
                let weekday = calendar.component(.weekday, from: date)
                return HistoryVolumeBar(
                    label: String(SessionFormatting.weekdayAbbreviation(weekday).prefix(1)).uppercased(with: locale),
                    volumeKg: volumeByDay[TrainingDay.key(for: date, calendar: calendar)] ?? 0,
                    isCurrent: back == 0,
                    spokenLabel: SessionFormatting.longDateText(date, calendar: calendar)
                )
            }
        }
        // Days since Monday: 0 on Monday, 6 on Sunday.
        let sinceMonday = TrainingDay.planWeekday(of: day, calendar: calendar) - 1
        return (0..<period.weekCount).reversed().compactMap { back -> HistoryVolumeBar? in
            guard let monday = calendar.date(byAdding: .day, value: -(sinceMonday + back * 7), to: day),
                  let sunday = calendar.date(byAdding: .day, value: 6, to: monday) else { return nil }
            let volume = TrainingDay.keys(from: monday, through: sunday, calendar: calendar)
                .reduce(0.0) { $0 + (volumeByDay[$1] ?? 0) }
            let dayNumber = calendar.component(.day, from: monday)
            let month = calendar.component(.month, from: monday)
            return HistoryVolumeBar(
                label: "\(dayNumber)/\(month)",
                volumeKg: volume,
                isCurrent: back == 0,
                spokenLabel: String(localized: "semana de \(dayNumber) de \(SessionFormatting.monthName(month))")
            )
        }
    }

    // MARK: - Months

    /// The months of the list: the current one and the 3 before it, the most recent first. "Mostrar meses
    /// anteriores" adds the next 4 with a session each time (`oldestMonth(adding:before:)`).
    static let listedMonthCount = 4

    /// The keys of every day of the listed months, from the first day of the oldest to the last day of the
    /// current one: what the list looks up in `Session.dayKey`. `oldestMonth` ("2026-03"), when it is older
    /// than the 4 months of the list, is the oldest one listed.
    static func listedKeys(today: Date, oldestMonth: String? = nil, calendar: Calendar) -> [String] {
        guard let current = calendar.dateInterval(of: .month, for: today),
              var first = calendar.date(byAdding: .month, value: -(listedMonthCount - 1), to: current.start) else {
            return TrainingDay.keys(from: today, through: today, calendar: calendar)
        }
        if let oldestMonth, let oldest = monthStart(oldestMonth, calendar: calendar), oldest < first {
            first = oldest
        }
        return TrainingDay.keys(of: DateInterval(start: first, end: current.end), calendar: calendar)
    }

    /// The first day of the month of `monthKey` ("2026-03"), in `calendar`; `nil` for a key that is not a month.
    static func monthStart(_ monthKey: String, calendar: Calendar) -> Date? {
        TrainingDay.date(forKey: "\(monthKey)-01", calendar: calendar).map { calendar.startOfDay(for: $0) }
    }

    /// "Mostrar meses anteriores": the oldest month to list so that the next `listedMonthCount` months with a
    /// session before `firstListedKey` (the first day listed) are listed, the empty months skipped.
    /// `olderDayKeys` are the days of the sessions older than it, in any order. `nil` without any.
    static func oldestMonth(adding olderDayKeys: [String], before firstListedKey: String) -> String? {
        let firstMonth = monthKey(ofDay: firstListedKey)
        let months = Set(olderDayKeys.filter { !$0.isEmpty }.map(monthKey(ofDay:))).filter { $0 < firstMonth }
        return months.sorted(by: >).prefix(listedMonthCount).last
    }

    /// The finished sessions that "Mostrar meses anteriores" looks for, of the names chosen in the filter
    /// (`snapshots`; `nil` for every session): those of a day before the first listed (`listedKeys`). A
    /// session of a day after them (done in a time zone ahead of the phone's) is not older: it would show the
    /// button for nothing.
    static func olderSessionsPredicate(listedKeys: [String], snapshots: [String]?) -> Predicate<Session> {
        let firstKey = listedKeys.first ?? ""
        if let snapshots {
            return #Predicate<Session> { session in
                session.endedAt != nil && session.dayKey != "" && session.dayKey < firstKey
                    && snapshots.contains(session.workoutNameSnapshot)
            }
        }
        return #Predicate<Session> { session in
            session.endedAt != nil && session.dayKey != "" && session.dayKey < firstKey
        }
    }

    /// The key of the month of a day ("2026-10" of "2026-10-15").
    static func monthKey(ofDay dayKey: String) -> String {
        String(dayKey.prefix(7))
    }

    /// The key of the current month: "2026-10".
    static func currentMonthKey(today: Date, calendar: Calendar) -> String {
        monthKey(ofDay: TrainingDay.key(for: today, calendar: calendar))
    }

    /// The listed months that have a session in `records` (the sessions of the listed months, the most
    /// recent first), the most recent first, each with its sessions in that order.
    static func months(records: [HistoryRecord], today: Date, oldestMonth: String? = nil, calendar: Calendar) -> [HistoryMonth] {
        let listed = Set(listedKeys(today: today, oldestMonth: oldestMonth, calendar: calendar).map(monthKey(ofDay:)))
        var order: [String] = []
        var byMonth: [String: [HistoryRecord]] = [:]
        for record in records {
            let key = monthKey(ofDay: record.dayKey)
            guard listed.contains(key) else { continue }
            if byMonth[key] == nil {
                order.append(key)
            }
            byMonth[key, default: []].append(record)
        }
        let currentYear = calendar.component(.year, from: today)
        return order.sorted(by: >).compactMap { key -> HistoryMonth? in
            let parts = key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 2, let records = byMonth[key] else { return nil }
            var title = capitalized(SessionFormatting.monthName(parts[1]))
            if parts[0] != currentYear {
                title += " \(parts[0])"
            }
            return HistoryMonth(id: key, title: title, summary: monthSummary(records), records: records)
        }
    }

    /// "12 treinos · 11 h 18 · 80,6 t": the sessions, their time rounded to minutes once, and their volume.
    static func monthSummary(_ records: [HistoryRecord]) -> String {
        let count = records.count == 1 ? String(localized: "1 treino") : String(localized: "\(records.count) treinos")
        let seconds = records.reduce(TimeInterval(0)) { $0 + max(0, $1.duration) }
        let volumeKg = records.reduce(0.0) { $0 + max(0, $1.volumeKg) }
        return "\(count) · \(SessionFormatting.compactDurationText(seconds)) · \(tonnesText(volumeKg)) t"
    }

    // MARK: - Rows

    /// The day of a session in its row: "qui, 15".
    static func rowDateText(dayKey: String, calendar: Calendar) -> String {
        guard let date = TrainingDay.date(forKey: dayKey, calendar: calendar) else { return "" }
        let weekday = SessionFormatting.weekdayAbbreviation(calendar.component(.weekday, from: date)).lowercased(with: locale)
        return "\(weekday), \(calendar.component(.day, from: date))"
    }

    /// The day of a session as VoiceOver reads it: "quinta-feira, 15 de outubro".
    static func spokenRowDate(dayKey: String, calendar: Calendar) -> String {
        guard let date = TrainingDay.date(forKey: dayKey, calendar: calendar) else { return "" }
        return SessionFormatting.longDateText(date, calendar: calendar)
    }

    /// "55 min · 8,1 t".
    static func rowSummary(_ record: HistoryRecord) -> String {
        "\(SessionFormatting.compactDurationText(record.duration)) · \(tonnesText(record.volumeKg)) t"
    }

    /// The names of the session's exercises with a set done, as they were done, in order: "Supino Reto
    /// (Barra), Flexão". An exercise left without a set done (kept by a session finished before the app
    /// removed them) is not shown, as in the detail.
    static func exerciseNames(of session: Session) -> String {
        session.orderedExercises
            .filter { $0.setLogs.contains(where: \.isCompleted) }
            .map(\.exerciseNameSnapshot)
            .joined(separator: ", ")
    }

    // MARK: - Calendar

    /// The days of the month of `month` (any moment in it), with how many empty places come before the
    /// first one in a week that starts on Monday; trained are the days of `trainedKeys`.
    static func calendarDays(month: Date, trainedKeys: Set<String>, today: Date, calendar: Calendar) -> (leadingBlanks: Int, days: [HistoryCalendarDay]) {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return (0, []) }
        let todayKey = TrainingDay.key(for: today, calendar: calendar)
        let blanks = TrainingDay.planWeekday(of: interval.start, calendar: calendar) - 1
        let days = TrainingDay.keys(of: interval, calendar: calendar).enumerated().map { index, key in
            HistoryCalendarDay(
                key: key,
                day: index + 1,
                isTrained: trainedKeys.contains(key),
                isToday: key == todayKey,
                isFuture: key > todayKey
            )
        }
        return (blanks, days)
    }

    /// The title of a month of the calendar: "Outubro 2026".
    static func calendarTitle(month: Date, calendar: Calendar) -> String {
        let number = calendar.component(.month, from: month)
        return "\(capitalized(SessionFormatting.monthName(number))) \(calendar.component(.year, from: month))"
    }

    /// "12 treinos em outubro", under the calendar.
    static func calendarSummary(count: Int, month: Date, calendar: Calendar) -> String {
        let name = SessionFormatting.monthName(calendar.component(.month, from: month))
        return count == 1 ? String(localized: "1 treino em \(name)") : String(localized: "\(count) treinos em \(name)")
    }

    /// Whether the calendar can go to the month after `month`: only up to the current month.
    static func canShowMonth(after month: Date, today: Date, calendar: Calendar) -> Bool {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return false }
        return interval.end <= today
    }

    // MARK: - Numbers

    /// A number with one decimal at most and a decimal comma, as the prototype writes the tonnes and the
    /// averages: "80,6", "3", "1234,5". Halves go up.
    static func decimalText(_ value: Double) -> String {
        let tenths = Int((max(0, value) * 10).rounded(.toNearestOrAwayFromZero))
        return tenths % 10 == 0 ? "\(tenths / 10)" : "\(tenths / 10),\(tenths % 10)"
    }

    /// Kilograms in tonnes: "8,1" for 8.120 kg.
    static func tonnesText(_ kilograms: Double) -> String {
        decimalText(kilograms / 1_000)
    }

    /// The first letter in uppercase: "Outubro".
    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased(with: locale) + text.dropFirst()
    }

    /// The app is in Brazilian Portuguese only.
    static let locale = Locale(identifier: "pt_BR")
}
