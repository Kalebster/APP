import Foundation
import SwiftData
import Testing
@testable import IronFlow

@MainActor
struct ModelContainerFactoryTests {
    @Test("Store uses schema V10: the seven main models with the notes, the groups and the rest of one set, the set type, the rest between sets and the session's day and totals, the body data with the calculator's choices, the days trained outside the app, the weekly plan, the goal of each week and the swaps of its days")
    func schemaV10() throws {
        let container = try ModelContainerFactory.makeInMemory()

        let entityNames = Set(container.schema.entities.map(\.name))
        #expect(entityNames == [
            "Exercise", "Workout", "WorkoutExercise", "PlannedSet",
            "Session", "SessionExercise", "SetLog",
            "BodyWeightEntry", "UserProfile",
            "ExternalWorkoutDay",
            "WeeklyPlanDay", "WeekGoal", "WeekPlanSwap",
        ])
        let setEntities = container.schema.entities.filter { ["PlannedSet", "SetLog"].contains($0.name) }
        #expect(setEntities.count == 2)
        for entity in setEntities {
            #expect(entity.attributes.contains { $0.name == "setTypeRaw" }, "\(entity.name) has no set type")
        }
        let exerciseEntities = container.schema.entities.filter { ["WorkoutExercise", "SessionExercise"].contains($0.name) }
        #expect(exerciseEntities.count == 2)
        for entity in exerciseEntities {
            #expect(entity.attributes.contains { $0.name == "restSeconds" }, "\(entity.name) has no rest")
        }
        // What version 10 adds, all optional.
        for (name, attribute) in [
            ("Exercise", "note"), ("Session", "note"), ("PlannedSet", "restSeconds"), ("SetLog", "restSeconds"),
            ("WorkoutExercise", "groupID"), ("SessionExercise", "groupID"),
        ] {
            let entity = try #require(container.schema.entities.first { $0.name == name })
            #expect(entity.attributes.first { $0.name == attribute }?.isOptional == true, "\(name).\(attribute)")
        }
        let session = try #require(container.schema.entities.first { $0.name == "Session" })
        #expect(Set(session.attributes.map(\.name)).isSuperset(of: ["dayKey", "timeZoneIdentifier", "doneSetCount", "doneRepCount", "exerciseCount", "volumeKg"]))
        let profile = try #require(container.schema.entities.first { $0.name == "UserProfile" })
        let profileAttributes = Set(profile.attributes.map(\.name))
        #expect(profileAttributes.isSuperset(of: ["sexRaw", "birthDay", "birthMonth", "birthYear", "activityLevelRaw", "weightGoalRaw"]))

        // Versions 1 to 4 add tables only: each one reuses every model of the one before.
        #expect(Set(SchemaV1.models.map { ObjectIdentifier($0) }).isSubset(of: Set(SchemaV2.models.map { ObjectIdentifier($0) })))
        #expect(Set(SchemaV2.models.map { ObjectIdentifier($0) }).isSubset(of: Set(SchemaV3.models.map { ObjectIdentifier($0) })))
        #expect(Set(SchemaV3.models.map { ObjectIdentifier($0) }).isSubset(of: Set(SchemaV4.models.map { ObjectIdentifier($0) })))
        // Version 5 redeclares the seven main models and reuses only the four added by versions 2 to 4.
        let v4 = Set(SchemaV4.models.map { ObjectIdentifier($0) })
        let v5 = Set(SchemaV5.models.map { ObjectIdentifier($0) })
        let reusedModels: [any PersistentModel.Type] = [
            SchemaV2.BodyWeightEntry.self, SchemaV2.UserProfile.self, SchemaV3.ExternalWorkoutDay.self, SchemaV4.WeeklyPlanDay.self,
        ]
        let reused = Set(reusedModels.map { ObjectIdentifier($0) })
        #expect(v4.intersection(v5) == reused)
        #expect(SchemaV5.models.count == 11)
        // Version 6 redeclares only the profile and reuses every other model of version 5.
        let v6 = Set(SchemaV6.models.map { ObjectIdentifier($0) })
        #expect(v5.subtracting(v6) == [ObjectIdentifier(SchemaV2.UserProfile.self)])
        #expect(v6.subtracting(v5) == [ObjectIdentifier(SchemaV6.UserProfile.self)])
        #expect(SchemaV6.models.count == 11)
        #expect(ObjectIdentifier(UserProfile.self) == ObjectIdentifier(SchemaV6.UserProfile.self))
        // Version 7 redeclares the seven main models and reuses the four other models of version 6.
        let v7 = Set(SchemaV7.models.map { ObjectIdentifier($0) })
        let reusedBy7: [any PersistentModel.Type] = [
            SchemaV2.BodyWeightEntry.self, SchemaV6.UserProfile.self, SchemaV3.ExternalWorkoutDay.self, SchemaV4.WeeklyPlanDay.self,
        ]
        #expect(v6.intersection(v7) == Set(reusedBy7.map { ObjectIdentifier($0) }))
        #expect(SchemaV7.models.count == 11)
        // Version 8 redeclares the seven main models and reuses the four other models of version 7.
        let v8 = Set(SchemaV8.models.map { ObjectIdentifier($0) })
        #expect(v7.intersection(v8) == Set(reusedBy7.map { ObjectIdentifier($0) }))
        #expect(SchemaV8.models.count == 11)
        // Version 9 redeclares the seven main models, the body weights and the days marked (for their
        // indexes), adds the goal of each week and the swaps of days, and reuses the profile and the weekly
        // plan of version 8.
        let v9 = Set(SchemaV9.models.map { ObjectIdentifier($0) })
        let reusedBy9: [any PersistentModel.Type] = [SchemaV6.UserProfile.self, SchemaV4.WeeklyPlanDay.self]
        #expect(v8.intersection(v9) == Set(reusedBy9.map { ObjectIdentifier($0) }))
        #expect(SchemaV9.models.count == 13)
        // Version 10 redeclares the seven main models and reuses the six other models of version 9.
        let v10 = Set(SchemaV10.models.map { ObjectIdentifier($0) })
        let reusedBy10: [any PersistentModel.Type] = [
            SchemaV9.BodyWeightEntry.self, SchemaV6.UserProfile.self, SchemaV9.ExternalWorkoutDay.self, SchemaV4.WeeklyPlanDay.self,
            SchemaV9.WeekGoal.self, SchemaV9.WeekPlanSwap.self,
        ]
        #expect(v9.intersection(v10) == Set(reusedBy10.map { ObjectIdentifier($0) }))
        #expect(SchemaV10.models.count == 13)
        // The app's models are the version 10 ones, and those it reuses.
        #expect(ObjectIdentifier(Exercise.self) == ObjectIdentifier(SchemaV10.Exercise.self))
        #expect(ObjectIdentifier(PlannedSet.self) == ObjectIdentifier(SchemaV10.PlannedSet.self))
        #expect(ObjectIdentifier(SetLog.self) == ObjectIdentifier(SchemaV10.SetLog.self))
        #expect(ObjectIdentifier(Workout.self) == ObjectIdentifier(SchemaV10.Workout.self))
        #expect(ObjectIdentifier(WorkoutExercise.self) == ObjectIdentifier(SchemaV10.WorkoutExercise.self))
        #expect(ObjectIdentifier(SessionExercise.self) == ObjectIdentifier(SchemaV10.SessionExercise.self))
        #expect(ObjectIdentifier(Session.self) == ObjectIdentifier(SchemaV10.Session.self))
        #expect(ObjectIdentifier(BodyWeightEntry.self) == ObjectIdentifier(SchemaV9.BodyWeightEntry.self))
        #expect(ObjectIdentifier(ExternalWorkoutDay.self) == ObjectIdentifier(SchemaV9.ExternalWorkoutDay.self))
        #expect(ObjectIdentifier(WeekGoal.self) == ObjectIdentifier(SchemaV9.WeekGoal.self))
        #expect(ObjectIdentifier(WeekPlanSwap.self) == ObjectIdentifier(SchemaV9.WeekPlanSwap.self))

        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(SchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(SchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(SchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
        #expect(SchemaV5.versionIdentifier == Schema.Version(5, 0, 0))
        #expect(SchemaV6.versionIdentifier == Schema.Version(6, 0, 0))
        #expect(SchemaV7.versionIdentifier == Schema.Version(7, 0, 0))
        #expect(SchemaV8.versionIdentifier == Schema.Version(8, 0, 0))
        #expect(SchemaV9.versionIdentifier == Schema.Version(9, 0, 0))
        #expect(SchemaV10.versionIdentifier == Schema.Version(10, 0, 0))
        #expect(IronFlowMigrationPlan.schemas.map { ObjectIdentifier($0) } == [
            ObjectIdentifier(SchemaV1.self), ObjectIdentifier(SchemaV2.self), ObjectIdentifier(SchemaV3.self),
            ObjectIdentifier(SchemaV4.self), ObjectIdentifier(SchemaV5.self), ObjectIdentifier(SchemaV6.self),
            ObjectIdentifier(SchemaV7.self), ObjectIdentifier(SchemaV8.self), ObjectIdentifier(SchemaV9.self),
            ObjectIdentifier(SchemaV10.self),
        ])
        #expect(IronFlowMigrationPlan.stages.count == 9)
    }

    @Test("In-memory stores are isolated from each other")
    func inMemoryStoresAreIsolated() throws {
        let first = try ModelContainerFactory.makeInMemory()
        first.mainContext.insert(Exercise(name: "Supino Reto", muscleGroup: .chest, isCustom: false))
        try first.mainContext.save()

        let second = try ModelContainerFactory.makeInMemory()

        #expect(try count(Exercise.self, in: first.mainContext) == 1)
        #expect(try count(Exercise.self, in: second.mainContext) == 0)
    }

    @Test("Persistent store is created at the requested location, with the indexes of version 9")
    func persistentStoreCreatesFile() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")

        let container = try ModelContainerFactory.makePersistent(at: storeURL)
        container.mainContext.insert(Workout(name: "Push"))
        try container.mainContext.save()

        #expect(FileManager.default.fileExists(atPath: storeURL.path(percentEncoded: false)))
        let indexed = try storeIndexedColumns(at: storeURL)
        #expect(version9IndexedColumns.isSubset(of: indexed), "Indexed: \(indexed.sorted())")
    }

    @Test("App store lives in Application Support")
    func defaultStoreLocation() {
        #expect(ModelContainerFactory.defaultStoreURL == URL.applicationSupportDirectory.appending(path: "IronFlow.store"))
    }

    @Test("A store that cannot be opened throws and is left untouched")
    func unreadableStoreIsNotModified() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        let corruptContents = Data(String(repeating: "not a database ", count: 300).utf8)
        try corruptContents.write(to: storeURL)

        #expect(throws: (any Error).self) {
            _ = try ModelContainerFactory.makePersistent(at: storeURL)
        }
        #expect(try Data(contentsOf: storeURL) == corruptContents)
    }
}
