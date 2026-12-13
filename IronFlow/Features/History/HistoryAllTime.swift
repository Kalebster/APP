import Foundation

/// "Desde o começo", at the end of the Histórico: the load lifted in every finished session, how many there
/// are, their hours and the day of the first one. Neither the period nor the filter changes it. Days marked
/// as trained outside the app are not part of it. Plain values: `HistoryView` reads the sessions' recorded
/// totals once, and again only when a session is finished, corrected or deleted.
struct HistoryAllTime: Equatable, Sendable {
    /// What one finished session counts: its recorded volume, its duration and its day.
    struct Entry: Equatable, Sendable {
        let volumeKg: Double
        let duration: TimeInterval
        let dayKey: String
    }

    let sessionCount: Int
    let volumeKg: Double
    let duration: TimeInterval
    /// The day of the first session ("2026-04-24").
    let firstDayKey: String

    /// The total of `entries`; `nil` without any session.
    init?(_ entries: [Entry]) {
        guard !entries.isEmpty else { return nil }
        sessionCount = entries.count
        volumeKg = entries.reduce(0) { $0 + max(0, $1.volumeKg) }
        duration = entries.reduce(0) { $0 + max(0, $1.duration) }
        firstDayKey = entries.map(\.dayKey).filter { !$0.isEmpty }.min() ?? ""
    }

    /// The large number: "427 t", or "1,2 mil t" from 1.000 t.
    var volumeText: String {
        let tonnes = volumeKg / 1_000
        // From what reads as 1.000 t: 999,6 t is "1 mil t", never "1.000 t".
        if tonnes.rounded() >= 1_000 {
            return String(localized: "\(HistorySummary.decimalText(tonnes / 1_000)) mil t")
        }
        let whole = Int(tonnes.rounded()).formatted(.number.grouping(.automatic).locale(HistorySummary.locale))
        return "\(whole) t"
    }

    /// The hours, rounded once for all the sessions.
    var hours: Int {
        Int((duration / 3_600).rounded())
    }

    /// "74 treinos · 68 h de treino · desde 24 de abril de 2026".
    var detailText: String {
        var parts = [HistoryFilter.workoutCount(sessionCount), String(localized: "\(hours) h de treino")]
        if let since = sinceText {
            parts.append(since)
        }
        return parts.joined(separator: " · ")
    }

    /// What VoiceOver reads: "427 t levantadas, 74 treinos, 68 h de treino, desde 24 de abril de 2026".
    var spokenText: String {
        var parts = [String(localized: "\(volumeText) levantadas"), HistoryFilter.workoutCount(sessionCount), String(localized: "\(hours) h de treino")]
        if let since = sinceText {
            parts.append(since)
        }
        return parts.joined(separator: ", ")
    }

    /// "desde 24 de abril de 2026".
    private var sinceText: String? {
        let parts = firstDayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return String(localized: "desde \(parts[2]) de \(SessionFormatting.monthName(parts[1])) de \(String(parts[0]))")
    }
}
