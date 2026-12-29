import SwiftData

/// Migration plan of the data store. New schema versions are appended to `schemas`,
/// each with the stage that migrates from the previous version.
enum IronFlowMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self, SchemaV8.self, SchemaV9.self, SchemaV10.self]
    }

    static var stages: [MigrationStage] {
        [
            // V2 only adds the body data tables; every V1 record is kept as it is.
            .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
            // V3 only adds the table of days trained outside the app; every V2 record is kept as it is.
            .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self),
            // V4 only adds the weekly plan table; every V3 record is kept as it is.
            .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self),
            // V5 only adds the set type to planned and performed sets. The new attribute has a default,
            // so every set already stored becomes a working set; every other V4 record is kept as it is.
            .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self),
            // V6 only adds the choices of the BMR calculator to the profile. The new attributes are
            // optional or have a default, so a profile already stored has no sex or date of birth, a
            // moderate activity level and the goal of keeping the weight; every other V5 record is kept
            // as it is.
            .lightweight(fromVersion: SchemaV5.self, toVersion: SchemaV6.self),
            // V7 only adds the rest between sets to the planned and performed exercises. The new attribute
            // has a default, so every exercise already stored rests 1 min 30 s; every other V6 record is
            // kept as it is.
            .lightweight(fromVersion: SchemaV6.self, toVersion: SchemaV7.self),
            // V8 only adds to the exercises the equipment, the kind of machine and the muscles that an exercise
            // of the user's own chooses. The new attributes are optional or empty, so every exercise already
            // stored has none of them; every other V7 record is kept as it is.
            .lightweight(fromVersion: SchemaV7.self, toVersion: SchemaV8.self),
            // V9 adds to the sessions their day, time zone and totals, to their exercises whether they were
            // assisted, the goal of each week and indexes.
            // The new attributes have defaults; once they exist, every session gets the day and time zone
            // of the device, every finished session its totals, and the current week the goal of the plan
            // (`SessionRecordsMigration`). No record is removed.
            .custom(
                fromVersion: SchemaV8.self,
                toVersion: SchemaV9.self,
                willMigrate: nil,
                didMigrate: { context in try SessionRecordsMigration.fill(context) }
            ),
            // V10 only adds the notes, the groups of exercises and the rest of one set. The new attributes are
            // optional, so nothing already stored has them; every other V9 record is kept as it is.
            .lightweight(fromVersion: SchemaV9.self, toVersion: SchemaV10.self),
        ]
    }
}
