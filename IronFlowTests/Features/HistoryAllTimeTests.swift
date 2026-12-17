import Foundation
import Testing
@testable import IronFlow

/// "Desde o começo": the load lifted in every finished session, how many, their hours and the day of the
/// first one.
@MainActor
struct HistoryAllTimeTests {
    private func entry(_ kg: Double, minutes: Double, _ dayKey: String) -> HistoryAllTime.Entry {
        HistoryAllTime.Entry(volumeKg: kg, duration: minutes * 60, dayKey: dayKey)
    }

    @Test("Without any finished session, there is nothing to show")
    func empty() {
        #expect(HistoryAllTime([]) == nil)
    }

    @Test("The totals of every session, the hours rounded once, and the day of the first one")
    func totals() throws {
        let allTime = try #require(HistoryAllTime([
            entry(8_120, minutes: 55, "2026-10-15"),
            entry(5_600, minutes: 48, "2026-10-12"),
            entry(413_580, minutes: 62, "2024-04-24"),
        ]))
        #expect(allTime.sessionCount == 3)
        #expect(allTime.volumeKg == 427_300)
        // 165 minutes: 2,75 hours.
        #expect(allTime.hours == 3)
        #expect(allTime.firstDayKey == "2024-04-24")
        #expect(allTime.volumeText == "427 t")
        #expect(allTime.detailText == "3 treinos · 3 h de treino · desde 24 de abril de 2024")
        #expect(allTime.spokenText == "427 t levantadas, 3 treinos, 3 h de treino, desde 24 de abril de 2024")
    }

    @Test("Whole tonnes up to 999, then \"mil t\" with one decimal at most")
    func largeVolumes() throws {
        func text(_ kg: Double) throws -> String {
            try #require(HistoryAllTime([entry(kg, minutes: 60, "2026-01-02")])).volumeText
        }
        #expect(try text(0) == "0 t")
        #expect(try text(480) == "0 t")
        #expect(try text(12_600) == "13 t")
        #expect(try text(999_400) == "999 t")
        // What reads as 1.000 t is already "mil t".
        #expect(try text(999_600) == "1 mil t")
        #expect(try text(1_234_000) == "1,2 mil t")
        #expect(try text(12_060_000) == "12,1 mil t")
    }

    @Test("One session reads in the singular; values below zero and a session without a day are left out")
    func edges() throws {
        let one = try #require(HistoryAllTime([entry(6_200, minutes: 20, "2026-10-09")]))
        #expect(one.detailText == "1 treino · 0 h de treino · desde 9 de outubro de 2026")

        let odd = try #require(HistoryAllTime([
            entry(-50, minutes: -10, ""),
            entry(1_000, minutes: 90, "2026-10-09"),
        ]))
        #expect(odd.sessionCount == 2)
        #expect(odd.volumeKg == 1_000)
        #expect(odd.duration == 90 * 60)
        #expect(odd.firstDayKey == "2026-10-09")

        // Without any day, no "desde".
        let noDay = try #require(HistoryAllTime([entry(1_000, minutes: 60, "")]))
        #expect(noDay.detailText == "1 treino · 1 h de treino")
    }
}
