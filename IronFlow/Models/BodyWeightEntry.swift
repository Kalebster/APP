import Foundation
import SwiftData

typealias BodyWeightEntry = SchemaV9.BodyWeightEntry

extension SchemaV9 {
    /// One body weight measurement. A day has one: a new day's weight is a new entry, so the history is
    /// kept, and a weight saved again the same day updates that day's entry (`ProfileService`).
    ///
    /// Indexed by `measuredAt` since version 9: the latest weight and the weights of the last days are read
    /// by date.
    @Model
    final class BodyWeightEntry {
        #Index<BodyWeightEntry>([\.measuredAt])

        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// When the weight was measured.
        var measuredAt: Date = Date.now
        var weightKg: Double = 0

        init(weightKg: Double, measuredAt: Date) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.measuredAt = measuredAt
            self.weightKg = weightKg
        }
    }
}
