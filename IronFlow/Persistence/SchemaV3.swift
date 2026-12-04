import Foundation
import SwiftData

/// Version 3 of the Iron Flow data schema.
///
/// Adds the days the user marked as trained outside the app (`ExternalWorkoutDay`). Every model of
/// `SchemaV2` is unchanged and reused as it is; the migration from V2 only adds a table.
/// Frozen: every model is named explicitly, never through the app's aliases. Its `ExternalWorkoutDay` is
/// declared below as it was released (the app's own is that of `SchemaV9`).
enum SchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(3, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        SchemaV2.models + [
            SchemaV3.ExternalWorkoutDay.self,
        ]
    }
}

extension SchemaV3 {
    /// A day marked as trained outside the app exactly as version 3 released it, frozen since version 9
    /// redeclared it with an index. The app does not use this class; it only describes the stores to
    /// migrate. `SchemaFreezeTests` checks that it still writes the released store.
    @Model
    final class ExternalWorkoutDay {
        @Attribute(.unique) var id: UUID = UUID()
        var createdAt: Date = Date.now
        var updatedAt: Date = Date.now
        var day: String = ""

        init(day: String) {
            let now = Date.now
            self.createdAt = now
            self.updatedAt = now
            self.day = day
        }
    }
}
