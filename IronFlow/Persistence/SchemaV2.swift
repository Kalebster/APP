import Foundation
import SwiftData

/// Version 2 of the Iron Flow data schema.
///
/// Adds the user's body data (`BodyWeightEntry`, `UserProfile`). The seven models of
/// `SchemaV1` are unchanged and reused as they are; the migration from V1 only adds tables.
/// Frozen: every model is named explicitly, never through the app's aliases. Its `UserProfile` and
/// `BodyWeightEntry` are declared below as they were released (the app's own are those of `SchemaV6` and
/// `SchemaV9`).
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        SchemaV1.models + [
            SchemaV2.BodyWeightEntry.self,
            SchemaV2.UserProfile.self,
        ]
    }
}

extension SchemaV2 {
    /// The user's profile exactly as version 2 released it, frozen since version 6 redeclared it. The
    /// app does not use this class; it only describes the stores to migrate. `SchemaFreezeTests` checks
    /// that it still writes the released store.
    @Model
    final class UserProfile {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        /// Height in centimeters; `nil` until the user enters it.
        var heightCm: Int?
        /// Daily calorie goal in kilocalories; `nil` until the user enters it.
        var dailyCalorieGoalKcal: Int?

        init() {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
        }
    }
}

extension SchemaV2 {
    /// One body weight measurement exactly as version 2 released it, frozen since version 9 redeclared it
    /// with an index. The app does not use this class; it only describes the stores to migrate.
    /// `SchemaFreezeTests` checks that it still writes the released store.
    @Model
    final class BodyWeightEntry {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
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
