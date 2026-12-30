import CoreData
import Foundation
import SQLite3
import SwiftData
import Testing
@testable import IronFlow

/// The store-compatibility fingerprint of every released schema version, in migration plan order.
///
/// Each entry is Core Data's version hash of every entity, exactly as it is written into the
/// metadata of a store created by that version. A store is recognised as a given version only while
/// these hashes match, so they are frozen when the version is released and never edited: changing a
/// stored model needs a new schema version and a migration stage.
///
/// Recorded from the metadata of the stores written by the models of each version, in CI (Xcode 26.6,
/// iOS 26.5): version 1 is the seven models unchanged since version 2 was added; version 2 adds the
/// body data models and keeps the version 1 hashes; version 3 adds the days trained outside the app
/// and keeps the version 2 hashes; version 4 adds the weekly plan and keeps the version 3 hashes;
/// version 5 adds the set type to `PlannedSet` and `SetLog`, which get new hashes, and keeps the
/// version 4 hashes of every other entity; version 6 adds the choices of the BMR calculator to
/// `UserProfile`, which gets a new hash, and keeps the version 5 hashes of every other entity; version
/// 7 adds the rest between sets to `WorkoutExercise` and `SessionExercise`, which get new hashes, and
/// keeps the version 6 hashes of every other entity; version 8 adds the equipment and muscles to
/// `Exercise`; version 9 adds the day, time zone and totals to `Session`, whether it was assisted and the
/// exercise of the plan it came from to `SessionExercise`, and the `WeekGoal` and `WeekPlanSwap` entities;
/// version 10 adds the notes to `Exercise` and `Session`, the rest of one set to `PlannedSet` and `SetLog`, and
/// the group to `WorkoutExercise` and `SessionExercise`.
///
/// The last one is open until the TestFlight (`isLastVersionOpen`): nobody has a store of it yet, so the next
/// rounds may add to it. Then its fingerprint is recorded again, from the value the failing test shows, never a
/// new version. Once it is distributed, `isLastVersionOpen` becomes `false` and it is frozen as the others.
enum FrozenSchemaFingerprints {
    /// Whether the last version was not distributed yet: its fingerprint may still be recorded again.
    static let isLastVersionOpen = true

    static let v1: [String: String] = [
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "PlannedSet": "VrWeWezPhFsb7B+I4pxQZhr0/1xQZ8s8gsxwY1a3Z7Y=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "9SaoMXIfW/VowJo92dLQEdzqymBmtwyRabs/slWwvrA=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v2: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "PlannedSet": "VrWeWezPhFsb7B+I4pxQZhr0/1xQZ8s8gsxwY1a3Z7Y=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "9SaoMXIfW/VowJo92dLQEdzqymBmtwyRabs/slWwvrA=",
        "UserProfile": "zjds3JCP7cVCga1DEGaf0+f7hmyaNGFc9oPqOpsDg9w=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v3: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "ExternalWorkoutDay": "K9sh48mJ6F+Y/BbOXLaz5n1vJ0en9wZmSRoY+vmsH4o=",
        "PlannedSet": "VrWeWezPhFsb7B+I4pxQZhr0/1xQZ8s8gsxwY1a3Z7Y=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "9SaoMXIfW/VowJo92dLQEdzqymBmtwyRabs/slWwvrA=",
        "UserProfile": "zjds3JCP7cVCga1DEGaf0+f7hmyaNGFc9oPqOpsDg9w=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v4: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "ExternalWorkoutDay": "K9sh48mJ6F+Y/BbOXLaz5n1vJ0en9wZmSRoY+vmsH4o=",
        "PlannedSet": "VrWeWezPhFsb7B+I4pxQZhr0/1xQZ8s8gsxwY1a3Z7Y=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "9SaoMXIfW/VowJo92dLQEdzqymBmtwyRabs/slWwvrA=",
        "UserProfile": "zjds3JCP7cVCga1DEGaf0+f7hmyaNGFc9oPqOpsDg9w=",
        "WeeklyPlanDay": "7w4IMQhG9NUouQpJpyY4GaJzs+iVRf9iOCMwk9z/0Rs=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v5: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "ExternalWorkoutDay": "K9sh48mJ6F+Y/BbOXLaz5n1vJ0en9wZmSRoY+vmsH4o=",
        "PlannedSet": "/ylbFYlVI2t38xF8Ae1EFCMXF4YtZ0kfuWQGMuzskag=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "xQoQ9isZV42wwZcmtpgbHxbF51LdBrAYwG7MGi95rGk=",
        "UserProfile": "zjds3JCP7cVCga1DEGaf0+f7hmyaNGFc9oPqOpsDg9w=",
        "WeeklyPlanDay": "7w4IMQhG9NUouQpJpyY4GaJzs+iVRf9iOCMwk9z/0Rs=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v6: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "ExternalWorkoutDay": "K9sh48mJ6F+Y/BbOXLaz5n1vJ0en9wZmSRoY+vmsH4o=",
        "PlannedSet": "/ylbFYlVI2t38xF8Ae1EFCMXF4YtZ0kfuWQGMuzskag=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "A3XjHUXXqzx8QIAke0/FK5XUb4R/R0xT4w/hqTE8dxc=",
        "SetLog": "xQoQ9isZV42wwZcmtpgbHxbF51LdBrAYwG7MGi95rGk=",
        "UserProfile": "4Nr0098cSQpmwuBwsNYjY5qSwvqc4f2hutnk73koRn0=",
        "WeeklyPlanDay": "7w4IMQhG9NUouQpJpyY4GaJzs+iVRf9iOCMwk9z/0Rs=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "SP+1dSWCM1Ixum4aJcztrcAI0UG6U5UQc1C4LpAUztw=",
    ]

    static let v7: [String: String] = [
        "BodyWeightEntry": "kGO75AdAUmfpekEnf0AsZdNSW0wGvtLcYRFbi7oB0nc=",
        "Exercise": "1BkqgcXluhyBYJH33K97S2SIFYStucTz7S5w5iun+Jo=",
        "ExternalWorkoutDay": "K9sh48mJ6F+Y/BbOXLaz5n1vJ0en9wZmSRoY+vmsH4o=",
        "PlannedSet": "/ylbFYlVI2t38xF8Ae1EFCMXF4YtZ0kfuWQGMuzskag=",
        "Session": "HNYoMs0B88OrlUPyl8IWVpum9Q+nhSawFatu08CW0Qc=",
        "SessionExercise": "jJKItU5k9xxhNpeER2IqFbxfaVZpiMRJnAnI/6CM5jE=",
        "SetLog": "xQoQ9isZV42wwZcmtpgbHxbF51LdBrAYwG7MGi95rGk=",
        "UserProfile": "4Nr0098cSQpmwuBwsNYjY5qSwvqc4f2hutnk73koRn0=",
        "WeeklyPlanDay": "7w4IMQhG9NUouQpJpyY4GaJzs+iVRf9iOCMwk9z/0Rs=",
        "Workout": "dJaZ5Te6/QwBv2X26ydCT8/LdJDgg62L3rCKFfOAxPo=",
        "WorkoutExercise": "joVmzEuOU5SH5IJ5ZryPzOourRlqnfXMiVFet/sdfhU=",
    ]

    /// Version 8 only changes `Exercise` (its equipment, kind of machine and muscles); every other entity
    /// keeps its version 7 fingerprint.
    static let v8: [String: String] = v7.merging(["Exercise": "Ufpr2vzbSPJlXeKwUyFMOieD5lO7p7Uuy8snx05FU8E="]) { _, new in new }

    /// Version 9 adds the day, the time zone and the totals to `Session`, whether it was assisted, the
    /// exercise of the plan it came from and the exercise the plan had there at the start to
    /// `SessionExercise`, the planned set it came from to `SetLog`, the goal of each week (`WeekGoal`) and
    /// the swaps of the days of a week (`WeekPlanSwap`). The plan links and the swaps were added before
    /// version 9 was released, so its fingerprint was recorded again then. The indexes it adds are not part
    /// of the hashes, so every other entity keeps its version 8 fingerprint.
    static let v9: [String: String] = v8.merging([
        "Session": "4So/50o8HM6/FZZRSWI0EvFoDf16KJ8deqwKqrsuZiE=",
        "SessionExercise": "QAWlI9vhdDc0BFycyp8U4rVzXLGh/y8wI/W6WzzR4xg=",
        "SetLog": "7LwmF8gQU3mEVW1Xr2b/PnDwfBNWZ3YOg4zrbvzMoUQ=",
        "WeekGoal": "s5WityHhdGFKB3HaUBYoYXV/WrLqAO+BM5Wm6ZugWcg=",
        "WeekPlanSwap": "9uBhCtGXcFmtC+wUjmRcDnNLoXFCiq7rSOaiDBUN5cs=",
    ]) { _, new in new }

    /// Version 10, open (`isLastVersionOpen`): the notes, the groups and the rest of one set. The seven main
    /// models get new hashes only where they gained an attribute.
    static let v10: [String: String] = v9.merging([
        "Exercise": "bsRnF9TpkKKqENaW6gwf2hbM9DvCy26D4++BeGOyOKg=",
        "PlannedSet": "fymyt4Gj9QrFrKiKU+0ZHJtZbbhu/gsimm0+ykr+LIo=",
        "Session": "EFdCcccOi+5oKfmI0dQoSDB17jC8kMRNQRbIdHVHprc=",
        "SessionExercise": "bw0WRa/hFMfWOwAx6J3ujCEIJ4NYP0nmN1I3aT5EgOI=",
        "SetLog": "hqk7EY7UnHmTFKzRTGGXJck9dSIS3b9Uylfwq9RHv/E=",
        "WorkoutExercise": "rOs/R8SZ5emoX8/2MHO/qkMnhoOVtfB1tIXTut1zwr4=",
    ]) { _, new in new }

    /// One fingerprint per version of `IronFlowMigrationPlan.schemas`, in the same order.
    static let byVersion: [[String: String]] = [v1, v2, v3, v4, v5, v6, v7, v8, v9, v10]
}

/// The fingerprint written into the metadata of the store at `url`, by entity name.
func storeFingerprint(at url: URL) throws -> [String: String] {
    let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
    let hashes = try #require(metadata[NSStoreModelVersionHashesKey] as? [String: Data], "No version hashes in the store metadata")
    return hashes.mapValues { $0.base64EncodedString() }
}

/// The columns the store at `url` has an index on, as "TABLE.COLUMN" (Core Data's names: `ZSESSION.ZDAYKEY`).
/// The indexes are not part of the fingerprint, so this is how a test sees that a store has them.
func storeIndexedColumns(at url: URL) throws -> Set<String> {
    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    let opened = sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READONLY, nil)
    try #require(opened == SQLITE_OK, "The store could not be opened: \(opened)")
    // Core Data may still hold the file for a moment after the migration: waits for it, instead of failing with
    // SQLITE_BUSY (run 51512675750).
    sqlite3_busy_timeout(database, 10_000)
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    let query = "SELECT tbl_name, sql FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL"
    try #require(sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK, "The indexes could not be read")
    var columns: Set<String> = []
    while sqlite3_step(statement) == SQLITE_ROW {
        guard let table = sqlite3_column_text(statement, 0), let sql = sqlite3_column_text(statement, 1) else { continue }
        let definition = String(cString: sql)
        // "CREATE INDEX … ON ZSESSION (ZDAYKEY COLLATE BINARY ASC, …)": the first word of each part.
        guard let open = definition.firstIndex(of: "("), let close = definition.lastIndex(of: ")"), open < close else { continue }
        for part in definition[definition.index(after: open)..<close].split(separator: ",") {
            if let column = part.split(separator: " ").first {
                columns.insert("\(String(cString: table).uppercased()).\(column.uppercased())")
            }
        }
    }
    return columns
}

/// The indexes version 9 adds, so the Histórico, the week, the weights and the swaps look up by day, date or week.
let version9IndexedColumns: Set<String> = [
    "ZSESSION.ZDAYKEY", "ZSESSION.ZSTARTEDAT", "ZWEEKGOAL.ZWEEKSTARTKEY", "ZBODYWEIGHTENTRY.ZMEASUREDAT", "ZEXTERNALWORKOUTDAY.ZDAY",
    "ZWEEKPLANSWAP.ZWEEKSTARTKEY",
]

/// A fingerprint as a sorted Swift dictionary literal, so a failure shows the values to compare.
func fingerprintLiteral(_ fingerprint: [String: String]) -> String {
    let entries = fingerprint.keys.sorted().map { "\"\($0)\": \"\(fingerprint[$0] ?? "")\"" }
    return "[\(entries.joined(separator: ", "))]"
}

/// Creates a store of exactly the given schema version at `url`, independent of the current schema.
///
/// Versions 1 to 4 share the seven main models of `SchemaV1`, so the records of their stores are
/// written by `LegacyRecords` and read by `legacyHistorySnapshot`, with those classes. Versions 2 to 5
/// share the profile of `SchemaV2`, read by `legacyBodyDataSnapshot`; versions 2 to 8 the body weights
/// of `SchemaV2` and versions 3 to 8 the days marked of `SchemaV3`, read by `frozenBodyDataSnapshot`
/// and `frozenExternalWorkoutDaySnapshot`; from version 9 on they are the app's. A migrated store is read with
/// the app's models (those of the last version) by `historySnapshot`, `bodyDataSnapshot` and `externalWorkoutDaySnapshot`.
@MainActor
func makeStore(of version: any VersionedSchema.Type, at url: URL) throws -> ModelContainer {
    let schema = Schema(versionedSchema: version)
    return try ModelContainer(
        for: schema,
        configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)]
    )
}

/// The records of a store written by versions 1 to 4, with the seven main models of `SchemaV1`: the
/// same graph as `SampleGraph` (library exercises, the "Push" plan and a finished session), plus
/// records whose optional values and relationships are empty, as real stores can hold them: an
/// archived custom exercise, a finished session whose workout and exercise were deleted, and a
/// session still in progress.
@MainActor
enum LegacyRecords {
    static let oldSessionStart = Date(timeIntervalSinceReferenceDate: 790_000_000)

    /// What the tests look for after the migration.
    struct IDs {
        let workout: UUID
        let session: UUID
    }

    /// Planned sets and performed sets written by `insert(into:)`.
    static let plannedSetCount = 3
    static let setLogCount = 5

    static func insert(into context: ModelContext) -> IDs {
        let benchPress = SchemaV1.Exercise(name: "Supino Reto", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press")
        let curl = SchemaV1.Exercise(name: "Rosca Direta", muscleGroup: .biceps, isCustom: true)
        context.insert(benchPress)
        context.insert(curl)

        let workout = SchemaV1.Workout(name: "Push")
        context.insert(workout)

        let benchPlan = SchemaV1.WorkoutExercise(sortIndex: 0)
        context.insert(benchPlan)
        benchPlan.workout = workout
        benchPlan.exercise = benchPress
        for planned in [
            SchemaV1.PlannedSet(sortIndex: 0, weightKg: 20, repsMin: 8, repsMax: 10),
            SchemaV1.PlannedSet(sortIndex: 1, weightKg: 22.25, repsMin: 6, repsMax: 8),
        ] {
            context.insert(planned)
            planned.workoutExercise = benchPlan
        }

        let curlPlan = SchemaV1.WorkoutExercise(sortIndex: 1)
        context.insert(curlPlan)
        curlPlan.workout = workout
        curlPlan.exercise = curl
        let curlPlanned = SchemaV1.PlannedSet(sortIndex: 0, weightKg: nil, repsMin: 10, repsMax: 12)
        context.insert(curlPlanned)
        curlPlanned.workoutExercise = curlPlan

        let session = SchemaV1.Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Push")
        context.insert(session)
        session.workout = workout
        session.endedAt = SampleGraph.sessionEnd

        let benchPerformed = SchemaV1.SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Supino Reto", muscleGroupSnapshot: .chest)
        context.insert(benchPerformed)
        benchPerformed.session = session
        benchPerformed.exercise = benchPress

        let completedSet = SchemaV1.SetLog(sortIndex: 0, weightKg: 20, reps: 10, targetWeightKg: 20, targetRepsMin: 8, targetRepsMax: 10)
        context.insert(completedSet)
        completedSet.sessionExercise = benchPerformed
        completedSet.isCompleted = true
        completedSet.completedAt = SampleGraph.completedAt

        let notCompletedSet = SchemaV1.SetLog(sortIndex: 1, targetWeightKg: 22.25, targetRepsMin: 6, targetRepsMax: 8)
        context.insert(notCompletedSet)
        notCompletedSet.sessionExercise = benchPerformed

        let curlPerformed = SchemaV1.SessionExercise(sortIndex: 1, exerciseNameSnapshot: "Rosca Direta", muscleGroupSnapshot: .biceps)
        context.insert(curlPerformed)
        curlPerformed.session = session
        curlPerformed.exercise = curl

        let curlSet = SchemaV1.SetLog(sortIndex: 0, reps: 12, targetRepsMin: 10, targetRepsMax: 12)
        context.insert(curlSet)
        curlSet.sessionExercise = curlPerformed
        curlSet.isCompleted = true
        curlSet.completedAt = SampleGraph.completedAt

        let archived = SchemaV1.Exercise(name: "Remada Antiga", muscleGroup: .back, isCustom: true)
        archived.isArchived = true
        context.insert(archived)

        let orphan = SchemaV1.Session(startedAt: oldSessionStart, workoutNameSnapshot: "Treino Antigo")
        context.insert(orphan)
        orphan.endedAt = oldSessionStart.addingTimeInterval(1_800)
        let orphanExercise = SchemaV1.SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Remada Curvada", muscleGroupSnapshot: .back)
        context.insert(orphanExercise)
        orphanExercise.session = orphan
        let orphanSet = SchemaV1.SetLog(sortIndex: 0, reps: 15)
        context.insert(orphanSet)
        orphanSet.sessionExercise = orphanExercise
        orphanSet.isCompleted = true
        orphanSet.completedAt = oldSessionStart.addingTimeInterval(600)

        let active = SchemaV1.Session(startedAt: SampleGraph.sessionEnd.addingTimeInterval(86_400), workoutNameSnapshot: workout.name)
        context.insert(active)
        active.workout = workout
        let activeExercise = SchemaV1.SessionExercise(sortIndex: 0, exerciseNameSnapshot: benchPress.name, muscleGroupSnapshot: .chest)
        context.insert(activeExercise)
        activeExercise.session = active
        activeExercise.exercise = benchPress
        let activeSet = SchemaV1.SetLog(sortIndex: 0, weightKg: 20, targetWeightKg: 20, targetRepsMin: 8, targetRepsMax: 10)
        context.insert(activeSet)
        // Created with the session, as the app does.
        activeSet.createdAt = active.startedAt
        activeSet.sessionExercise = activeExercise

        return IDs(workout: workout.id, session: session.id)
    }
}

/// Every stored value and to-one relationship of the seven main models, except the set type added in
/// version 5, one sorted line per record, so a migrated store can be compared field by field with the
/// store it came from (optional values included). The set types are read by `storedSetTypeKeys`.
@MainActor
func historySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// The same lines as `historySnapshot`, read with the version 1 classes from a store of versions 1 to 4.
@MainActor
func legacyHistorySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<SchemaV1.Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV1.SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// The records of a store written by versions 5 and 6, with the frozen main models of `SchemaV5`: the
/// same graph as `SampleGraph` (library exercises, the "Push" plan and a finished session).
@MainActor
struct FrozenV5Graph {
    let workout: SchemaV5.Workout
    let session: SchemaV5.Session
    let completedSet: SchemaV5.SetLog
    let notCompletedSet: SchemaV5.SetLog

    static func insert(into context: ModelContext) -> FrozenV5Graph {
        let benchPress = SchemaV5.Exercise(name: "Supino Reto", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press")
        let curl = SchemaV5.Exercise(name: "Rosca Direta", muscleGroup: .biceps, isCustom: true)
        context.insert(benchPress)
        context.insert(curl)

        let workout = SchemaV5.Workout(name: "Push")
        context.insert(workout)

        let benchPlan = SchemaV5.WorkoutExercise(sortIndex: 0)
        context.insert(benchPlan)
        benchPlan.workout = workout
        benchPlan.exercise = benchPress
        for planned in [
            SchemaV5.PlannedSet(sortIndex: 0, weightKg: 20, repsMin: 8, repsMax: 10),
            SchemaV5.PlannedSet(sortIndex: 1, weightKg: 22.25, repsMin: 6, repsMax: 8),
        ] {
            context.insert(planned)
            planned.workoutExercise = benchPlan
        }

        let curlPlan = SchemaV5.WorkoutExercise(sortIndex: 1)
        context.insert(curlPlan)
        curlPlan.workout = workout
        curlPlan.exercise = curl
        let curlPlanned = SchemaV5.PlannedSet(sortIndex: 0, weightKg: nil, repsMin: 10, repsMax: 12)
        context.insert(curlPlanned)
        curlPlanned.workoutExercise = curlPlan

        let session = SchemaV5.Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Push")
        context.insert(session)
        session.workout = workout
        session.endedAt = SampleGraph.sessionEnd

        let benchPerformed = SchemaV5.SessionExercise(sortIndex: 0, exerciseNameSnapshot: "Supino Reto", muscleGroupSnapshot: .chest)
        context.insert(benchPerformed)
        benchPerformed.session = session
        benchPerformed.exercise = benchPress

        let completedSet = SchemaV5.SetLog(sortIndex: 0, weightKg: 20, reps: 10, targetWeightKg: 20, targetRepsMin: 8, targetRepsMax: 10)
        context.insert(completedSet)
        completedSet.sessionExercise = benchPerformed
        completedSet.isCompleted = true
        completedSet.completedAt = SampleGraph.completedAt

        let notCompletedSet = SchemaV5.SetLog(sortIndex: 1, targetWeightKg: 22.25, targetRepsMin: 6, targetRepsMax: 8)
        context.insert(notCompletedSet)
        notCompletedSet.sessionExercise = benchPerformed

        let curlPerformed = SchemaV5.SessionExercise(sortIndex: 1, exerciseNameSnapshot: "Rosca Direta", muscleGroupSnapshot: .biceps)
        context.insert(curlPerformed)
        curlPerformed.session = session
        curlPerformed.exercise = curl

        let curlSet = SchemaV5.SetLog(sortIndex: 0, reps: 12, targetRepsMin: 10, targetRepsMax: 12)
        context.insert(curlSet)
        curlSet.sessionExercise = curlPerformed
        curlSet.isCompleted = true
        curlSet.completedAt = SampleGraph.completedAt

        return FrozenV5Graph(workout: workout, session: session, completedSet: completedSet, notCompletedSet: notCompletedSet)
    }

    /// A session still in progress of `workout`, a day after the finished one, with its first set done
    /// and the second typed but not done, as a store closed in the middle of a session holds it.
    @discardableResult
    static func insertSessionInProgress(of workout: SchemaV5.Workout, exercise: SchemaV5.Exercise?, into context: ModelContext) -> SchemaV5.Session {
        let active = SchemaV5.Session(startedAt: SampleGraph.sessionEnd.addingTimeInterval(86_400), workoutNameSnapshot: workout.name)
        context.insert(active)
        active.workout = workout
        let performed = SchemaV5.SessionExercise(sortIndex: 0, exerciseNameSnapshot: exercise?.name ?? "", muscleGroupSnapshot: .chest)
        context.insert(performed)
        performed.session = active
        performed.exercise = exercise
        let done = SchemaV5.SetLog(sortIndex: 0, weightKg: 40, reps: 15, targetWeightKg: 20, targetRepsMin: 8, targetRepsMax: 10)
        context.insert(done)
        done.sessionExercise = performed
        done.isCompleted = true
        done.completedAt = active.startedAt.addingTimeInterval(300)
        let typed = SchemaV5.SetLog(sortIndex: 1, weightKg: 50, reps: 6, targetWeightKg: 22.25, targetRepsMin: 6, targetRepsMax: 8)
        context.insert(typed)
        typed.sessionExercise = performed
        // Created with the session, as the app does.
        done.createdAt = active.startedAt
        typed.createdAt = active.startedAt
        return active
    }
}

/// The same lines as `historySnapshot`, read with the frozen version 5 classes from a store of versions
/// 5 and 6.
@MainActor
func frozenV5HistorySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<SchemaV5.Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV5.SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// A version 7 store as that version wrote it, with the frozen version 7 classes: a built-in exercise, an
/// active custom exercise and an archived one, the "Push" plan with the first two (each with its rest),
/// a finished session of them and a session still in progress with the custom one.
@MainActor
struct FrozenV7Graph {
    let workout: SchemaV7.Workout
    let finished: SchemaV7.Session
    let active: SchemaV7.Session
    let customID: UUID
    let archivedID: UUID

    static func insert(into context: ModelContext) -> FrozenV7Graph {
        let bench = SchemaV7.Exercise(name: "Supino Reto (Barra)", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
        let custom = SchemaV7.Exercise(name: "Puxada Articulada", muscleGroup: .back, isCustom: true)
        let archived = SchemaV7.Exercise(name: "Remada Antiga", muscleGroup: .upperBack, isCustom: true)
        archived.isArchived = true
        for exercise in [bench, custom, archived] {
            context.insert(exercise)
        }

        let workout = SchemaV7.Workout(name: "Push")
        context.insert(workout)
        for (index, exercise) in [bench, custom].enumerated() {
            let item = SchemaV7.WorkoutExercise(sortIndex: index)
            context.insert(item)
            item.workout = workout
            item.exercise = exercise
            item.restSeconds = index == 0 ? 120 : 0
            let planned = SchemaV7.PlannedSet(sortIndex: 0, weightKg: index == 0 ? 60 : nil, repsMin: 8, repsMax: 10, setType: index == 0 ? .warmup : .working)
            context.insert(planned)
            planned.workoutExercise = item
        }

        let finished = SchemaV7.Session(startedAt: SampleGraph.sessionStart, workoutNameSnapshot: "Push")
        context.insert(finished)
        finished.workout = workout
        finished.endedAt = SampleGraph.sessionEnd
        for (index, exercise) in [bench, custom].enumerated() {
            insertPerformed(exercise, at: index, in: finished, weightKg: index == 0 ? 60 : 35, rest: index == 0 ? 120 : 0, into: context)
        }

        let active = SchemaV7.Session(startedAt: SampleGraph.sessionEnd.addingTimeInterval(86_400), workoutNameSnapshot: "Push")
        context.insert(active)
        active.workout = workout
        insertPerformed(custom, at: 0, in: active, weightKg: 40, rest: 75, into: context)

        return FrozenV7Graph(workout: workout, finished: finished, active: active, customID: custom.id, archivedID: archived.id)
    }

    /// A performed exercise with one set done (a failure set) and one not done.
    private static func insertPerformed(_ exercise: SchemaV7.Exercise, at index: Int, in session: SchemaV7.Session, weightKg: Double, rest: Int, into context: ModelContext) {
        let performed = SchemaV7.SessionExercise(sortIndex: index, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: MuscleGroup(storageKey: exercise.muscleGroupRaw))
        context.insert(performed)
        performed.session = session
        performed.exercise = exercise
        performed.restSeconds = rest
        let done = SchemaV7.SetLog(sortIndex: 0, weightKg: weightKg, reps: 10, targetWeightKg: weightKg, targetRepsMin: 8, targetRepsMax: 10, setType: .failure)
        context.insert(done)
        done.sessionExercise = performed
        done.isCompleted = true
        done.completedAt = session.startedAt.addingTimeInterval(300)
        let notDone = SchemaV7.SetLog(sortIndex: 1, targetWeightKg: weightKg, targetRepsMin: 8, targetRepsMax: 10)
        context.insert(notDone)
        notDone.sessionExercise = performed
        // Created with the session, as the app does.
        done.createdAt = session.startedAt
        notDone.createdAt = session.startedAt
    }
}

/// The same lines as `historySnapshot`, read with the frozen version 7 classes from a version 7 store.
@MainActor
func frozenV7HistorySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<SchemaV7.Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV7.SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// The same lines as `restSecondsSnapshot`, read with the frozen version 7 classes.
@MainActor
func frozenV7RestSecondsSnapshot(_ context: ModelContext) throws -> [String] {
    let planned = try context.fetch(FetchDescriptor<SchemaV7.WorkoutExercise>()).map { "planned \($0.id) rest=\($0.restSeconds)" }
    let performed = try context.fetch(FetchDescriptor<SchemaV7.SessionExercise>()).map { "performed \($0.id) rest=\($0.restSeconds)" }
    return (planned + performed).sorted()
}

/// The stored set type keys, each with its kind, sorted, read with the frozen version 7 classes.
@MainActor
func frozenV7SetTypeKeys(_ context: ModelContext) throws -> [String] {
    let planned = try context.fetch(FetchDescriptor<SchemaV7.PlannedSet>()).map { "planned \($0.setTypeRaw)" }
    let performed = try context.fetch(FetchDescriptor<SchemaV7.SetLog>()).map { "performed \($0.setTypeRaw)" }
    return (planned + performed).sorted()
}

/// A version 8 store as that version wrote it, with the frozen version 8 classes: a built-in exercise and
/// an exercise of the user's own done on a Graviton (assisted: its load is not lifted), the "Push" plan
/// with both, a finished session with sets of every type, done and not done, a finished session without a
/// set done, and a session still in progress with a set done, a set not done and a set added during it.
@MainActor
struct FrozenV8Graph {
    let workout: SchemaV8.Workout
    let finished: SchemaV8.Session
    let withoutSets: SchemaV8.Session
    let active: SchemaV8.Session
    /// The planned set of "Supino Reto (Barra)" in "Push".
    let benchPlannedSet: SchemaV8.PlannedSet
    let bench: SchemaV8.Exercise

    /// The totals the migration records for `finished`: four sets done without the warm-up (a working set
    /// on the Graviton among them), their repetitions, two exercises, and 60 × 10 + 70 × 8 + 72.5 × 6 kg
    /// lifted (the warm-up and the Graviton left out).
    static let finishedTotals = SessionTotals(doneSetCount: 4, doneRepCount: 10 + 8 + 6 + 12, exerciseCount: 2, volumeKg: 60 * 10 + 70 * 8 + 72.5 * 6)

    static func insert(into context: ModelContext) -> FrozenV8Graph {
        let bench = SchemaV8.Exercise(name: "Supino Reto (Barra)", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
        let assisted = SchemaV8.Exercise(name: "Barra Fixa no Graviton", muscleGroup: .back, isCustom: true)
        assisted.equipmentRaw = Equipment.machine.rawValue
        assisted.machineTypeRaw = MachineType.graviton.rawValue
        assisted.primaryMuscleKeys = [Muscle.lats.rawValue]
        assisted.secondaryMuscleKeys = [Muscle.biceps.rawValue]
        context.insert(bench)
        context.insert(assisted)

        let workout = SchemaV8.Workout(name: "Push")
        context.insert(workout)
        var plannedSets: [SchemaV8.PlannedSet] = []
        for (index, exercise) in [bench, assisted].enumerated() {
            let item = SchemaV8.WorkoutExercise(sortIndex: index)
            context.insert(item)
            item.workout = workout
            item.exercise = exercise
            item.restSeconds = index == 0 ? 120 : 60
            let planned = SchemaV8.PlannedSet(sortIndex: 0, weightKg: index == 0 ? 60 : 30, repsMin: 8, repsMax: 10)
            context.insert(planned)
            planned.workoutExercise = item
            plannedSets.append(planned)
        }

        let finished = insertSession(of: workout, startedAt: SampleGraph.sessionStart, into: context)
        finished.endedAt = SampleGraph.sessionEnd
        insertPerformed(bench, at: 0, in: finished, sets: [
            (40, 15, .warmup, true), (60, 10, .working, true), (70, 8, .working, true),
            (72.5, 6, .failure, true), (75, 6, .working, false),
        ], into: context)
        insertPerformed(assisted, at: 1, in: finished, sets: [(30, 12, .working, true)], into: context)

        let withoutSets = insertSession(of: workout, startedAt: SampleGraph.sessionStart.addingTimeInterval(-7 * 86_400), into: context)
        withoutSets.endedAt = withoutSets.startedAt.addingTimeInterval(600)
        insertPerformed(bench, at: 0, in: withoutSets, sets: [(60, 10, .working, false)], into: context)

        let active = insertSession(of: workout, startedAt: SampleGraph.sessionEnd.addingTimeInterval(86_400), into: context)
        let activeBench = insertPerformed(bench, at: 0, in: active, sets: [(60, 10, .working, true), (60, nil, .working, false)], into: context)
        // "+ série" 10 minutes in: created after the session, it is a set more than the plan.
        let added = SchemaV8.SetLog(sortIndex: 2, weightKg: 60, reps: nil, targetWeightKg: 60, targetRepsMin: 8, targetRepsMax: 10, setType: .working)
        context.insert(added)
        added.createdAt = active.startedAt.addingTimeInterval(600)
        added.sessionExercise = activeBench

        return FrozenV8Graph(workout: workout, finished: finished, withoutSets: withoutSets, active: active, benchPlannedSet: plannedSets[0], bench: bench)
    }

    private static func insertSession(of workout: SchemaV8.Workout, startedAt: Date, into context: ModelContext) -> SchemaV8.Session {
        let session = SchemaV8.Session(startedAt: startedAt, workoutNameSnapshot: workout.name)
        context.insert(session)
        session.workout = workout
        return session
    }

    /// A performed exercise with `sets` (load, repetitions, type, done), created with the session as version
    /// 8 did, each done set done 5 minutes in.
    @discardableResult
    private static func insertPerformed(
        _ exercise: SchemaV8.Exercise,
        at index: Int,
        in session: SchemaV8.Session,
        sets: [(Double, Int?, SetType, Bool)],
        into context: ModelContext
    ) -> SchemaV8.SessionExercise {
        let performed = SchemaV8.SessionExercise(sortIndex: index, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: MuscleGroup(storageKey: exercise.muscleGroupRaw))
        context.insert(performed)
        performed.session = session
        performed.exercise = exercise
        for (position, values) in sets.enumerated() {
            let log = SchemaV8.SetLog(sortIndex: position, weightKg: values.0, reps: values.1, targetWeightKg: values.0, targetRepsMin: 8, targetRepsMax: 10, setType: values.2)
            context.insert(log)
            log.sessionExercise = performed
            log.isCompleted = values.3
            log.completedAt = values.3 ? session.startedAt.addingTimeInterval(300) : nil
            log.createdAt = session.startedAt
        }
        return performed
    }
}

/// The same lines as `historySnapshot`, read with the frozen version 8 classes from a version 8 store.
@MainActor
func frozenV8HistorySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<SchemaV8.Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV8.SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// A version 9 store as that version wrote it, with the frozen version 9 classes: a built-in exercise and one of
/// the user's own on a Graviton, the "Push" plan with both, a finished session with its totals, and a session
/// still in progress linked to its plan, with a set done, one typed, one still to do and a set added during it.
@MainActor
struct FrozenV9Graph {
    let workout: SchemaV9.Workout
    let finished: SchemaV9.Session
    let active: SchemaV9.Session
    let benchPlannedSets: [SchemaV9.PlannedSet]

    static let zone = "America/Sao_Paulo"

    static func insert(into context: ModelContext) -> FrozenV9Graph {
        let bench = SchemaV9.Exercise(name: "Supino Reto (Barra)", muscleGroup: .chest, isCustom: false, libraryKey: "bench-press-barbell")
        let assisted = SchemaV9.Exercise(name: "Barra Fixa no Graviton", muscleGroup: .back, isCustom: true)
        assisted.equipmentRaw = Equipment.machine.rawValue
        assisted.machineTypeRaw = MachineType.graviton.rawValue
        assisted.primaryMuscleKeys = [Muscle.lats.rawValue]
        assisted.secondaryMuscleKeys = []
        context.insert(bench)
        context.insert(assisted)

        let workout = SchemaV9.Workout(name: "Push")
        context.insert(workout)
        var items: [SchemaV9.WorkoutExercise] = []
        var planned: [[SchemaV9.PlannedSet]] = []
        for (index, exercise) in [bench, assisted].enumerated() {
            let item = SchemaV9.WorkoutExercise(sortIndex: index)
            context.insert(item)
            item.workout = workout
            item.exercise = exercise
            item.restSeconds = index == 0 ? 120 : 0
            items.append(item)
            planned.append([(20.0, SetType.warmup), (60, .working), (55, .failure)].enumerated().map { position, values in
                let set = SchemaV9.PlannedSet(sortIndex: position, weightKg: values.0, repsMin: 8, repsMax: 10, setType: values.1)
                context.insert(set)
                set.workoutExercise = item
                return set
            })
        }

        let finished = session(of: workout, startedAt: SampleGraph.sessionStart, into: context)
        finished.endedAt = SampleGraph.sessionEnd
        (finished.doneSetCount, finished.doneRepCount, finished.exerciseCount, finished.volumeKg) = (4, 40, 2, 1_150)
        let active = session(of: workout, startedAt: SampleGraph.sessionEnd.addingTimeInterval(86_400), into: context)
        for current in [finished, active] {
            for (index, exercise) in [bench, assisted].enumerated() {
                let performed = SchemaV9.SessionExercise(sortIndex: index, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: MuscleGroup(storageKey: exercise.muscleGroupRaw))
                context.insert(performed)
                performed.session = current
                performed.exercise = exercise
                performed.restSeconds = items[index].restSeconds
                performed.plannedExerciseID = items[index].id
                performed.startExerciseID = exercise.id
                performed.wasAssisted = current === finished && index == 1
                for (position, set) in planned[index].enumerated() {
                    let isDone = current === finished || (index == 0 && position == 0)
                    let isTyped = isDone || (index == 0 && position == 1)
                    let log = SchemaV9.SetLog(
                        sortIndex: position, weightKg: set.weightKg, reps: isTyped ? 10 : nil,
                        targetWeightKg: set.weightKg, targetRepsMin: 8, targetRepsMax: 10, setType: SetType(storageKey: set.setTypeRaw)
                    )
                    context.insert(log)
                    log.createdAt = current.startedAt
                    log.sessionExercise = performed
                    log.plannedSetID = set.id
                    log.isCompleted = isDone
                    log.completedAt = isDone ? current.startedAt.addingTimeInterval(300) : nil
                }
                if current === active, index == 0 {
                    let added = SchemaV9.SetLog(sortIndex: 3, weightKg: 55, setType: .working)
                    context.insert(added)
                    added.sessionExercise = performed
                }
            }
        }
        return FrozenV9Graph(workout: workout, finished: finished, active: active, benchPlannedSets: planned[0])
    }

    private static func session(of workout: SchemaV9.Workout, startedAt: Date, into context: ModelContext) -> SchemaV9.Session {
        let session = SchemaV9.Session(startedAt: startedAt, workoutNameSnapshot: workout.name)
        context.insert(session)
        session.workout = workout
        session.dayKey = TrainingDay.key(for: startedAt, in: TimeZone(identifier: zone) ?? .gmt)
        session.timeZoneIdentifier = zone
        return session
    }
}

/// The same lines as `historySnapshot`, read with the frozen version 9 classes from a version 9 store.
@MainActor
func frozenV9HistorySnapshot(_ context: ModelContext) throws -> [String] {
    var lines: [String] = []
    for item in try context.fetch(FetchDescriptor<SchemaV9.Exercise>()) {
        lines.append("Exercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name) group=\(item.muscleGroupRaw) custom=\(item.isCustom) archived=\(item.isArchived) key=\(text(item.libraryKey))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.Workout>()) {
        lines.append("Workout \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) name=\(item.name)")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.WorkoutExercise>()) {
        lines.append("WorkoutExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) workout=\(text(item.workout?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.PlannedSet>()) {
        lines.append("PlannedSet \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(item.repsMin)-\(item.repsMax) item=\(text(item.workoutExercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.Session>()) {
        lines.append("Session \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) start=\(text(item.startedAt)) end=\(text(item.endedAt)) name=\(item.workoutNameSnapshot) workout=\(text(item.workout?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.SessionExercise>()) {
        lines.append("SessionExercise \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) name=\(item.exerciseNameSnapshot) group=\(item.muscleGroupSnapshotRaw) session=\(text(item.session?.id)) exercise=\(text(item.exercise?.id))")
    }
    for item in try context.fetch(FetchDescriptor<SchemaV9.SetLog>()) {
        lines.append("SetLog \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) index=\(item.sortIndex) kg=\(text(item.weightKg)) reps=\(text(item.reps)) done=\(item.isCompleted) at=\(text(item.completedAt)) target=\(text(item.targetWeightKg))/\(text(item.targetRepsMin))-\(text(item.targetRepsMax)) item=\(text(item.sessionExercise?.id))")
    }
    return lines.sorted()
}

/// The rests, set types and exercise choices of a version 9 store, in the lines of `detailSnapshot`, and what
/// version 9 added, in those of `sessionRecordsSnapshot`.
@MainActor
func frozenV9DetailSnapshot(_ context: ModelContext) throws -> [String] {
    let planned = try context.fetch(FetchDescriptor<SchemaV9.WorkoutExercise>()).map { "planned \($0.id) rest=\($0.restSeconds)" }
    let performed = try context.fetch(FetchDescriptor<SchemaV9.SessionExercise>()).map { "performed \($0.id) rest=\($0.restSeconds)" }
    let plannedTypes = try context.fetch(FetchDescriptor<SchemaV9.PlannedSet>()).map { "planned \($0.id) type=\($0.setTypeRaw)" }
    let performedTypes = try context.fetch(FetchDescriptor<SchemaV9.SetLog>()).map { "performed \($0.id) type=\($0.setTypeRaw)" }
    let choices = try context.fetch(FetchDescriptor<SchemaV9.Exercise>()).map { item in
        "\(item.id) equipment=\(text(item.equipmentRaw)) machine=\(text(item.machineTypeRaw)) primary=\(text(item.primaryMuscleKeys?.joined(separator: "|"))) secondary=\(text(item.secondaryMuscleKeys?.joined(separator: "|")))"
    }
    let sessions = try context.fetch(FetchDescriptor<SchemaV9.Session>()).map { item in
        "session \(item.id) day=\(item.dayKey) zone=\(item.timeZoneIdentifier) sets=\(item.doneSetCount) reps=\(item.doneRepCount) exercises=\(item.exerciseCount) kg=\(item.volumeKg)"
    }
    let links = try context.fetch(FetchDescriptor<SchemaV9.SessionExercise>()).map { item in
        "performed \(item.id) assisted=\(item.wasAssisted) plan=\(text(item.plannedExerciseID)) start=\(text(item.startExerciseID))"
    }
    let setLinks = try context.fetch(FetchDescriptor<SchemaV9.SetLog>()).map { "performed \($0.id) plan=\(text($0.plannedSetID))" }
    return (planned + performed + plannedTypes + performedTypes + choices + sessions + links + setLinks).sorted()
}

/// What version 9 added to every session, performed exercise and set, read with the app's models, one sorted
/// line per record.
@MainActor
func sessionRecordsSnapshot(_ context: ModelContext) throws -> [String] {
    let sessions = try context.fetch(FetchDescriptor<Session>()).map { item in
        "session \(item.id) day=\(item.dayKey) zone=\(item.timeZoneIdentifier) sets=\(item.doneSetCount) reps=\(item.doneRepCount) exercises=\(item.exerciseCount) kg=\(item.volumeKg)"
    }
    let links = try context.fetch(FetchDescriptor<SessionExercise>()).map { item in
        "performed \(item.id) assisted=\(item.wasAssisted) plan=\(text(item.plannedExerciseID)) start=\(text(item.startExerciseID))"
    }
    let setLinks = try context.fetch(FetchDescriptor<SetLog>()).map { "performed \($0.id) plan=\(text($0.plannedSetID))" }
    return (sessions + links + setLinks).sorted()
}

/// Every goal of a week and every swap of its days, one sorted line per record: the same models since version 9.
@MainActor
func weekRecordsSnapshot(_ context: ModelContext) throws -> [String] {
    let goals = try context.fetch(FetchDescriptor<WeekGoal>()).map { "goal \($0.id) \($0.weekStartKey) days=\($0.days)" }
    let swaps = try context.fetch(FetchDescriptor<WeekPlanSwap>()).map { item in
        "swap \(item.id) \(item.weekStartKey) \(item.fromWeekday)-\(item.toWeekday) \(text(item.fromWorkoutID)) \(text(item.toWorkoutID))"
    }
    return (goals + swaps).sorted()
}

/// What version 10 added, as stored, one sorted line per record that has it.
@MainActor
func version10Snapshot(_ context: ModelContext) throws -> [String] {
    let exercises = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.note != nil }.map { "exercise \($0.id) note=\(text($0.note))" }
    let sessions = try context.fetch(FetchDescriptor<Session>()).filter { $0.note != nil }.map { "session \($0.id) note=\(text($0.note))" }
    let planned = try context.fetch(FetchDescriptor<PlannedSet>()).filter { $0.restSeconds != nil }.map { "planned \($0.id) rest=\(text($0.restSeconds))" }
    let logs = try context.fetch(FetchDescriptor<SetLog>()).filter { $0.restSeconds != nil }.map { "performed \($0.id) rest=\(text($0.restSeconds))" }
    let items = try context.fetch(FetchDescriptor<WorkoutExercise>()).filter { $0.groupID != nil }.map { "planned \($0.id) group=\(text($0.groupID))" }
    let performed = try context.fetch(FetchDescriptor<SessionExercise>()).filter { $0.groupID != nil }.map { "performed \($0.id) group=\(text($0.groupID))" }
    return (exercises + sessions + planned + logs + items + performed).sorted()
}

/// The rests, set types and exercise choices of a version 8 store, read with the frozen version 8 classes,
/// in the lines of `restSecondsSnapshot`, `storedSetTypeKeys` and `exerciseChoicesSnapshot`.
@MainActor
func frozenV8DetailSnapshot(_ context: ModelContext) throws -> [String] {
    let planned = try context.fetch(FetchDescriptor<SchemaV8.WorkoutExercise>()).map { "planned \($0.id) rest=\($0.restSeconds)" }
    let performed = try context.fetch(FetchDescriptor<SchemaV8.SessionExercise>()).map { "performed \($0.id) rest=\($0.restSeconds)" }
    let plannedTypes = try context.fetch(FetchDescriptor<SchemaV8.PlannedSet>()).map { "planned \($0.id) type=\($0.setTypeRaw)" }
    let performedTypes = try context.fetch(FetchDescriptor<SchemaV8.SetLog>()).map { "performed \($0.id) type=\($0.setTypeRaw)" }
    let choices = try context.fetch(FetchDescriptor<SchemaV8.Exercise>()).map { item in
        "\(item.id) equipment=\(text(item.equipmentRaw)) machine=\(text(item.machineTypeRaw)) primary=\(text(item.primaryMuscleKeys?.joined(separator: "|"))) secondary=\(text(item.secondaryMuscleKeys?.joined(separator: "|")))"
    }
    return (planned + performed + plannedTypes + performedTypes + choices).sorted()
}

/// The same lines as `frozenV8DetailSnapshot`, read with the app's models from a migrated store.
@MainActor
func detailSnapshot(_ context: ModelContext) throws -> [String] {
    let plannedTypes = try context.fetch(FetchDescriptor<PlannedSet>()).map { "planned \($0.id) type=\($0.setTypeRaw)" }
    let performedTypes = try context.fetch(FetchDescriptor<SetLog>()).map { "performed \($0.id) type=\($0.setTypeRaw)" }
    return (try restSecondsSnapshot(context) + plannedTypes + performedTypes + exerciseChoicesSnapshot(context)).sorted()
}

/// What version 8 added to every exercise, as stored, one sorted line per exercise.
@MainActor
func exerciseChoicesSnapshot(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<Exercise>()).map { item in
        "\(item.id) equipment=\(text(item.equipmentRaw)) machine=\(text(item.machineTypeRaw)) primary=\(text(item.primaryMuscleKeys?.joined(separator: "|"))) secondary=\(text(item.secondaryMuscleKeys?.joined(separator: "|")))"
    }.sorted()
}

/// The same as `storedSetTypeKeys`, read with the frozen version 5 classes.
@MainActor
func frozenV5SetTypeKeys(_ context: ModelContext) throws -> (planned: [String], performed: [String]) {
    (
        try context.fetch(FetchDescriptor<SchemaV5.PlannedSet>()).map(\.setTypeRaw),
        try context.fetch(FetchDescriptor<SchemaV5.SetLog>()).map(\.setTypeRaw)
    )
}

/// The rest between sets of every planned and performed exercise, as stored, sorted, each with its kind.
@MainActor
func restSecondsSnapshot(_ context: ModelContext) throws -> [String] {
    let planned = try context.fetch(FetchDescriptor<WorkoutExercise>()).map { "planned \($0.id) rest=\($0.restSeconds)" }
    let performed = try context.fetch(FetchDescriptor<SessionExercise>()).map { "performed \($0.id) rest=\($0.restSeconds)" }
    return (planned + performed).sorted()
}

/// The stored type key of every planned set and every performed set, as written in the store (not
/// read through `setType`, which reads an unknown key as working).
@MainActor
func storedSetTypeKeys(_ context: ModelContext) throws -> (planned: [String], performed: [String]) {
    (
        try context.fetch(FetchDescriptor<PlannedSet>()).map(\.setTypeRaw),
        try context.fetch(FetchDescriptor<SetLog>()).map(\.setTypeRaw)
    )
}

/// Every stored value of the body data models added in version 2, except the choices of the BMR
/// calculator added to the profile in version 6, one sorted line per record. Those are read by
/// `profileChoicesSnapshot`.
@MainActor
func bodyDataSnapshot(_ context: ModelContext) throws -> [String] {
    var lines = try bodyWeightLines(context)
    for item in try context.fetch(FetchDescriptor<UserProfile>()) {
        lines.append("UserProfile \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) height=\(text(item.heightCm)) goal=\(text(item.dailyCalorieGoalKcal))")
    }
    return lines.sorted()
}

/// The same lines as `bodyDataSnapshot`, read with the version 2 profile from a store of versions 2 to 5.
@MainActor
func legacyBodyDataSnapshot(_ context: ModelContext) throws -> [String] {
    var lines = try frozenBodyWeightLines(context)
    for item in try context.fetch(FetchDescriptor<SchemaV2.UserProfile>()) {
        lines.append("UserProfile \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) height=\(text(item.heightCm)) goal=\(text(item.dailyCalorieGoalKcal))")
    }
    return lines.sorted()
}

/// The same lines as `bodyDataSnapshot`, read from a store of versions 6 to 8: the body weights of
/// version 2 and the profile of version 6, the app's.
@MainActor
func frozenBodyDataSnapshot(_ context: ModelContext) throws -> [String] {
    var lines = try frozenBodyWeightLines(context)
    for item in try context.fetch(FetchDescriptor<UserProfile>()) {
        lines.append("UserProfile \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) height=\(text(item.heightCm)) goal=\(text(item.dailyCalorieGoalKcal))")
    }
    return lines.sorted()
}

/// The choices of the BMR calculator added to the profile in version 6, as stored, one line per profile.
@MainActor
func profileChoicesSnapshot(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<UserProfile>()).map { item in
        "UserProfile \(item.id) sex=\(text(item.sexRaw)) birth=\(text(item.birthDay))/\(text(item.birthMonth))/\(text(item.birthYear)) activity=\(item.activityLevelRaw) goal=\(item.weightGoalRaw)"
    }
    .sorted()
}

/// The body weights of a migrated store. Their stored values are unchanged since version 2 (version 9 only
/// indexes them), so the same lines read every store.
@MainActor
private func bodyWeightLines(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<BodyWeightEntry>()).map { item in
        "BodyWeightEntry \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) measured=\(text(item.measuredAt)) kg=\(item.weightKg)"
    }
}

/// The same lines as `bodyWeightLines`, read with the version 2 class from a store of versions 2 to 8.
@MainActor
private func frozenBodyWeightLines(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<SchemaV2.BodyWeightEntry>()).map { item in
        "BodyWeightEntry \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) measured=\(text(item.measuredAt)) kg=\(item.weightKg)"
    }
}

/// Every stored value of the days trained outside the app, added in version 3, one sorted line per record.
@MainActor
func externalWorkoutDaySnapshot(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<ExternalWorkoutDay>()).map { item in
        "ExternalWorkoutDay \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) day=\(item.day)"
    }
    .sorted()
}

/// The same lines as `externalWorkoutDaySnapshot`, read with the version 3 class from a store of versions
/// 3 to 8.
@MainActor
func frozenExternalWorkoutDaySnapshot(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<SchemaV3.ExternalWorkoutDay>()).map { item in
        "ExternalWorkoutDay \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) day=\(item.day)"
    }
    .sorted()
}

/// Every stored value of the weekly plan, added in version 4, one sorted line per record.
@MainActor
func weeklyPlanSnapshot(_ context: ModelContext) throws -> [String] {
    try context.fetch(FetchDescriptor<WeeklyPlanDay>()).map { item in
        "WeeklyPlanDay \(item.id) \(text(item.createdAt)) \(text(item.updatedAt)) weekday=\(item.weekday) workout=\(item.workoutID)"
    }
    .sorted()
}

private func text(_ date: Date?) -> String {
    date.map { "\($0.timeIntervalSinceReferenceDate)" } ?? "nil"
}

private func text<Value>(_ value: Value?) -> String {
    value.map { "\($0)" } ?? "nil"
}
