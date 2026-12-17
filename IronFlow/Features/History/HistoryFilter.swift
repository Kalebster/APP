import Foundation

/// "Filtrar treinos": which finished sessions the Histórico shows, by the name its list shows them with
/// (`SessionFormatting.name`). A workout renamed shows its sessions under each name they were done with,
/// a workout deleted keeps its name, and the sessions without a workout are "Treino livre". The filter
/// applies to the resumo, the chart, the list and the calendar; "Desde o começo" ignores it. Pure logic.
enum HistoryFilter {
    /// A name of the sheet with how many finished sessions have it.
    struct Option: Identifiable, Equatable, Sendable {
        let name: String
        let count: Int

        var id: String { name }

        /// "25 treinos", "1 treino".
        var countText: String {
            HistoryFilter.workoutCount(count)
        }
    }

    /// The names of the sheet, from the recorded names of the finished sessions (`workoutNameSnapshot`),
    /// the most recent session first: one per name shown, in the order of its most recent session.
    static func options(snapshots: [String]) -> [Option] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for snapshot in snapshots {
            let name = SessionFormatting.name(snapshot)
            if counts[name] == nil {
                order.append(name)
            }
            counts[name, default: 0] += 1
        }
        return order.map { Option(name: $0, count: counts[$0] ?? 0) }
    }

    /// The recorded names (`workoutNameSnapshot`) of the chosen names: "Treino livre" is also every session
    /// without a workout, recorded with no name.
    static func snapshots(for names: [String]) -> [String] {
        let free = SessionFormatting.name("")
        return names.contains(free) ? names + [""] : names
    }

    /// Adds the name to the chosen ones, last, or takes it out.
    static func toggled(_ name: String, in names: [String]) -> [String] {
        names.contains(name) ? names.filter { $0 != name } : names + [name]
    }

    /// The sheet's white button: "Mostrar 25 treinos" for the sessions of the chosen names, "Mostrar todos"
    /// with none chosen.
    static func applyTitle(chosen: [String], options: [Option]) -> String {
        guard !chosen.isEmpty else { return String(localized: "Mostrar todos") }
        let count = options.filter { chosen.contains($0.name) }.reduce(0) { $0 + $1.count }
        return String(localized: "Mostrar \(workoutCount(count))")
    }

    /// The strip under the periods: "Só Push", "Só Push, Pull".
    static func stripText(_ names: [String]) -> String {
        String(localized: "Só \(names.joined(separator: ", "))")
    }

    /// With the filter on and no session of its names: "Nenhum treino de Push ainda."
    static func emptyText(_ names: [String]) -> String {
        String(localized: "Nenhum treino de \(names.joined(separator: ", ")) ainda.")
    }

    /// "25 treinos", "1 treino".
    static func workoutCount(_ count: Int) -> String {
        count == 1 ? String(localized: "1 treino") : String(localized: "\(count) treinos")
    }
}
