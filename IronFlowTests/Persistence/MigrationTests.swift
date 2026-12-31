import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// Stores written by every released schema version open with the current app and keep every value
/// and relationship. The stores are written by the models of their own version, whose fingerprints
/// are checked against the frozen ones first, so they are the stores those versions really wrote.
/// Every set of versions 1 to 4 becomes a working set: the type added by version 5. Every profile of
/// versions 2 to 5 gets the defaults of the choices added by version 6: no sex or date of birth, a
/// moderate activity level and the goal of keeping the weight. Every exercise of versions 1 to 6 rests
/// 1 min 30 s: the rest added by version 7. Every exercise of versions 1 to 7 has no equipment, kind of
/// machine or muscles of its own: the choices added by version 8. Every session of versions 1 to 8 gets
/// its day and the time zone of the device, every finished one its totals, the one in progress the link to its
/// plan, and the current week the goal of the weekly plan: what version 9 adds. No record of versions 1 to 9
/// has a note, a group or the rest of one set: what version 10 adds.
@MainActor
struct MigrationTests {
    @Test("A version 1 store migrates to version 10, keeps every value and relationship, and its sets become working sets")
    func v1StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var ids: LegacyRecords.IDs?
        var plannedWorkoutID = UUID()

        do {
            let container = try makeStore(of: SchemaV1.self, at: storeURL)
            let context = container.mainContext
            ids = LegacyRecords.insert(into: context)
            try context.save()
            history = try legacyHistorySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v1, "Not a version 1 store")
        let sessionID = try #require(ids?.session)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext

            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 0)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            try expectEverySetIsAWorkingSet(in: context)
            #expect(try bodyDataSnapshot(context).isEmpty)
            #expect(try externalWorkoutDaySnapshot(context).isEmpty)
            #expect(try weeklyPlanSnapshot(context).isEmpty)
            try expectHistoricalMeaning(in: context, sessionID: sessionID)

            // The tables added by versions 2, 3 and 4 and the set type of version 5 work in the migrated store.
            let profile = ProfileService(context: context)
            try profile.recordWeight(80.5)
            try profile.setHeight(180)
            try markTrainedOutsideTheApp(in: context)
            plannedWorkoutID = try planWorkoutOnWednesday(in: context)
            try makeFirstPlannedSetAWarmUp(in: context)
            // The new type also updated the set and its workout: the store reopened must keep that too.
            history = try historySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new data stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        #expect(try historySnapshot(reopened.mainContext) == history)
        #expect(try ProfileService(context: reopened.mainContext).latestWeight()?.weightKg == 80.5)
        #expect(try ProfileService(context: reopened.mainContext).profile()?.heightCm == 180)
        #expect(try reopened.mainContext.fetch(FetchDescriptor<ExternalWorkoutDay>()).map(\.day) == [Self.markedDay])
        try expectWednesdayPlan(in: reopened.mainContext, workoutID: plannedWorkoutID)
        try expectFirstPlannedSetIsAWarmUp(in: reopened.mainContext)
    }

    @Test("A version 2 store, with body data, migrates to version 10, keeps every value, and its sets become working sets")
    func v2StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var bodyData: [String] = []
        var ids: LegacyRecords.IDs?
        var plannedWorkoutID = UUID()

        do {
            let container = try makeStore(of: SchemaV2.self, at: storeURL)
            let context = container.mainContext
            ids = LegacyRecords.insert(into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 80.5, measuredAt: SampleGraph.sessionEnd))
            let profile = SchemaV2.UserProfile()
            profile.heightCm = 180
            context.insert(profile)
            try context.save()
            history = try legacyHistorySnapshot(context)
            bodyData = try legacyBodyDataSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v2, "Not a version 2 store")
        let sessionID = try #require(ids?.session)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 0)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            try expectEverySetIsAWorkingSet(in: context)
            #expect(try bodyDataSnapshot(context) == bodyData)
            try expectProfileChoicesAreTheDefaults(in: context)
            #expect(try externalWorkoutDaySnapshot(context).isEmpty)
            #expect(try weeklyPlanSnapshot(context).isEmpty)
            try expectHistoricalMeaning(in: context, sessionID: sessionID)
            #expect(try ProfileService(context: context).latestWeight()?.weightKg == 80.5)
            #expect(try ProfileService(context: context).profile()?.heightCm == 180)
            #expect(try ProfileService(context: context).profile()?.dailyCalorieGoalKcal == nil)

            // The tables added by versions 3 and 4 and the set type of version 5 work in the migrated store.
            try markTrainedOutsideTheApp(in: context)
            plannedWorkoutID = try planWorkoutOnWednesday(in: context)
            try makeFirstPlannedSetAWarmUp(in: context)
            // The new type also updated the set and its workout: the store reopened must keep that too.
            history = try historySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new data stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        #expect(try historySnapshot(reopened.mainContext) == history)
        #expect(try bodyDataSnapshot(reopened.mainContext) == bodyData)
        #expect(try reopened.mainContext.fetch(FetchDescriptor<ExternalWorkoutDay>()).map(\.day) == [Self.markedDay])
        try expectWednesdayPlan(in: reopened.mainContext, workoutID: plannedWorkoutID)
        try expectFirstPlannedSetIsAWarmUp(in: reopened.mainContext)
    }

    @Test("A version 3 store, with body data and a day trained outside the app, migrates to version 10, keeps every value, and its sets become working sets")
    func v3StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var bodyData: [String] = []
        var markedDays: [String] = []
        var ids: LegacyRecords.IDs?
        var plannedWorkoutID = UUID()

        do {
            let container = try makeStore(of: SchemaV3.self, at: storeURL)
            let context = container.mainContext
            ids = LegacyRecords.insert(into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 80.5, measuredAt: SampleGraph.sessionEnd))
            let profile = SchemaV2.UserProfile()
            profile.heightCm = 180
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            try context.save()
            history = try legacyHistorySnapshot(context)
            bodyData = try legacyBodyDataSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v3, "Not a version 3 store")
        let sessionID = try #require(ids?.session)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 0)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            try expectEverySetIsAWorkingSet(in: context)
            #expect(try bodyDataSnapshot(context) == bodyData)
            try expectProfileChoicesAreTheDefaults(in: context)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context).isEmpty)
            try expectHistoricalMeaning(in: context, sessionID: sessionID)
            #expect(try ProfileService(context: context).profile()?.heightCm == 180)

            // The table added by version 4 and the set type of version 5 work in the migrated store.
            plannedWorkoutID = try planWorkoutOnWednesday(in: context)
            try makeFirstPlannedSetAWarmUp(in: context)
            // The new type also updated the set and its workout: the store reopened must keep that too.
            history = try historySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new data stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        #expect(try historySnapshot(reopened.mainContext) == history)
        #expect(try bodyDataSnapshot(reopened.mainContext) == bodyData)
        #expect(try externalWorkoutDaySnapshot(reopened.mainContext) == markedDays)
        try expectWednesdayPlan(in: reopened.mainContext, workoutID: plannedWorkoutID)
        try expectFirstPlannedSetIsAWarmUp(in: reopened.mainContext)
    }

    @Test("A version 4 store, with body data, a day trained outside the app and a weekly plan, migrates to version 10, keeps every value, and its sets become working sets")
    func v4StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var bodyData: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var ids: LegacyRecords.IDs?

        do {
            let container = try makeStore(of: SchemaV4.self, at: storeURL)
            let context = container.mainContext
            let written = LegacyRecords.insert(into: context)
            ids = written
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 80.5, measuredAt: SampleGraph.sessionEnd))
            let profile = SchemaV2.UserProfile()
            profile.heightCm = 180
            profile.dailyCalorieGoalKcal = 2_300
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            context.insert(WeeklyPlanDay(weekday: 3, workoutID: written.workout))
            try context.save()
            history = try legacyHistorySnapshot(context)
            bodyData = try legacyBodyDataSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v4, "Not a version 4 store")
        let written = try #require(ids)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 1)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            try expectEverySetIsAWorkingSet(in: context)
            #expect(try bodyDataSnapshot(context) == bodyData)
            try expectProfileChoicesAreTheDefaults(in: context)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)
            try expectHistoricalMeaning(in: context, sessionID: written.session)
            try expectWednesdayPlan(in: context, workoutID: written.workout)
            #expect(try ProfileService(context: context).profile()?.dailyCalorieGoalKcal == 2_300)

            // The set type of version 5 works in the migrated store.
            try makeFirstPlannedSetAWarmUp(in: context)
            // The new type also updated the set and its workout: the store reopened must keep that too.
            history = try historySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new data stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        #expect(try historySnapshot(reopened.mainContext) == history)
        #expect(try bodyDataSnapshot(reopened.mainContext) == bodyData)
        #expect(try externalWorkoutDaySnapshot(reopened.mainContext) == markedDays)
        #expect(try weeklyPlanSnapshot(reopened.mainContext) == plan)
        try expectFirstPlannedSetIsAWarmUp(in: reopened.mainContext)
    }

    @Test("A version 5 store, with every kind of record, migrates to version 10, keeps every value and set type, and its profile gets the calculator's defaults")
    func v5StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var setTypes: [String] = []
        var bodyData: [String] = []
        var choices: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var sessionID = UUID()

        do {
            // Written by the frozen main models of version 5 (`FrozenV5Graph`). Its profile is the one of
            // version 2.
            let container = try makeStore(of: SchemaV5.self, at: storeURL)
            let context = container.mainContext
            let graph = FrozenV5Graph.insert(into: context)
            graph.completedSet.setTypeRaw = SetType.failure.rawValue
            graph.notCompletedSet.setTypeRaw = SetType.warmup.rawValue
            for planned in try context.fetch(FetchDescriptor<SchemaV5.PlannedSet>()) where planned.weightKg == 20 {
                planned.setTypeRaw = SetType.warmup.rawValue
            }
            let bench = try context.fetch(FetchDescriptor<SchemaV5.Exercise>()).first { $0.libraryKey == "bench-press" }
            FrozenV5Graph.insertSessionInProgress(of: graph.workout, exercise: bench, into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 80.5, measuredAt: SampleGraph.sessionEnd))
            let profile = SchemaV2.UserProfile()
            profile.heightCm = 180
            profile.dailyCalorieGoalKcal = 2_300
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            context.insert(WeeklyPlanDay(weekday: 3, workoutID: graph.workout.id))
            try context.save()
            sessionID = graph.session.id
            history = try frozenV5HistorySnapshot(context)
            setTypes = try allFrozenV5SetTypeKeys(context)
            bodyData = try legacyBodyDataSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v5, "Not a version 5 store")
        #expect(setTypes == [
            "performed failure", "performed warmup", "performed working", "performed working", "performed working",
            "planned warmup", "planned working", "planned working",
        ])

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 1)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            #expect(try allSetTypeKeys(context) == setTypes)
            #expect(try bodyDataSnapshot(context) == bodyData)
            try expectProfileChoicesAreTheDefaults(in: context)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)
            let session = try #require(try fetchSession(id: sessionID, in: context))
            #expect(session.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto", "Rosca Direta"])
            #expect(session.orderedExercises[0].orderedSetLogs.map(\.setType) == [.failure, .warmup])

            // The choices of version 6 work in the migrated store; a day beyond its month is its last.
            let service = ProfileService(context: context, now: { SampleGraph.sessionEnd })
            try service.setSex(.female)
            try service.setBirthDate(BirthDate(day: 31, month: 4, year: 1990))
            try service.setActivityLevel(.intense)
            try service.setWeightGoal(.lose)
            // The choices also updated the profile: the store reopened must keep that too.
            bodyData = try bodyDataSnapshot(context)
            choices = try profileChoicesSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new choices stay.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        let context = reopened.mainContext
        #expect(try historySnapshot(context) == history)
        #expect(try allSetTypeKeys(context) == setTypes)
        #expect(try bodyDataSnapshot(context) == bodyData)
        #expect(try profileChoicesSnapshot(context) == choices)
        #expect(try externalWorkoutDaySnapshot(context) == markedDays)
        #expect(try weeklyPlanSnapshot(context) == plan)
        let profile = try #require(try ProfileService(context: context).profile())
        #expect(profile.heightCm == 180)
        #expect(profile.dailyCalorieGoalKcal == 2_300)
        #expect(profile.sex == .female)
        #expect(profile.birthDate == BirthDate(day: 30, month: 4, year: 1990))
        #expect(profile.activityLevel == .intense)
        #expect(profile.weightGoal == .lose)
    }

    @Test("A version 6 store, with plans, finished sessions and a session in progress, migrates to version 10, keeps every value, and every exercise rests 1 min 30 s")
    func v6StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var setTypes: [String] = []
        var bodyData: [String] = []
        var choices: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var finishedID = UUID()
        var activeID = UUID()
        var workoutID = UUID()

        do {
            // Written by the frozen main models of version 5 and the profile of version 6, as version 6 did.
            let container = try makeStore(of: SchemaV6.self, at: storeURL)
            let context = container.mainContext
            let graph = FrozenV5Graph.insert(into: context)
            graph.completedSet.setTypeRaw = SetType.failure.rawValue
            let bench = try context.fetch(FetchDescriptor<SchemaV5.Exercise>()).first { $0.libraryKey == "bench-press" }
            let active = FrozenV5Graph.insertSessionInProgress(of: graph.workout, exercise: bench, into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            let profile = SchemaV6.UserProfile()
            profile.heightCm = 180
            profile.dailyCalorieGoalKcal = 2_300
            profile.sex = .female
            profile.activityLevel = .intense
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            context.insert(WeeklyPlanDay(weekday: 3, workoutID: graph.workout.id))
            try context.save()
            finishedID = graph.session.id
            activeID = active.id
            workoutID = graph.workout.id
            history = try frozenV5HistorySnapshot(context)
            setTypes = try allFrozenV5SetTypeKeys(context)
            bodyData = try frozenBodyDataSnapshot(context)
            choices = try profileChoicesSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v6, "Not a version 6 store")

        var rests: [String] = []
        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 1)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            #expect(try allSetTypeKeys(context) == setTypes)
            #expect(try bodyDataSnapshot(context) == bodyData)
            #expect(try profileChoicesSnapshot(context) == choices)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)
            // Every planned and performed exercise, the session in progress included, rests 1 min 30 s.
            rests = try restSecondsSnapshot(context)
            #expect(rests.count == 5)
            #expect(rests.allSatisfy { $0.hasSuffix("rest=90") }, "\(rests)")

            // The session in progress is still in progress, with its set done and the one typed.
            let active = try #require(try fetchSession(id: activeID, in: context))
            #expect(active.isActive)
            let sets = try #require(active.orderedExercises.first).orderedSetLogs
            #expect(sets.map(\.isCompleted) == [true, false])
            #expect(sets.map(\.weightKg) == [40, 50])
            #expect(sets.map(\.reps) == [15, 6])
            let finished = try #require(try fetchSession(id: finishedID, in: context))
            #expect(!finished.isActive)
            #expect(finished.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto", "Rosca Direta"])

            // The rest of version 7 works in the migrated store: "Sem timer" and 2 min.
            let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.id == workoutID })
            let service = WorkoutService(context: context, now: { SampleGraph.sessionEnd })
            try service.setRestSeconds(RestDuration.noTimer, of: workout.orderedExercises[0])
            try service.setRestSeconds(120, of: workout.orderedExercises[1])
            history = try historySnapshot(context)
            rests = try restSecondsSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new rests stay.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        let context = reopened.mainContext
        #expect(try historySnapshot(context) == history)
        #expect(try allSetTypeKeys(context) == setTypes)
        #expect(try bodyDataSnapshot(context) == bodyData)
        #expect(try profileChoicesSnapshot(context) == choices)
        #expect(try externalWorkoutDaySnapshot(context) == markedDays)
        #expect(try weeklyPlanSnapshot(context) == plan)
        #expect(try restSecondsSnapshot(context) == rests)
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.id == workoutID })
        #expect(workout.orderedExercises.map(\.restSeconds) == [0, 120])
        #expect(try fetchSession(id: activeID, in: context)?.isActive == true)
    }

    @Test("A version 7 store, with custom and built-in exercises, plans and sessions, migrates to version 10, keeps every value, and its custom exercises have no equipment or muscles")
    func v7StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var setTypes: [String] = []
        var rests: [String] = []
        var bodyData: [String] = []
        var choices: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var customID = UUID()
        var archivedID = UUID()
        var activeID = UUID()
        var finishedID = UUID()

        do {
            // Written by the frozen main models of version 7, as version 7 did.
            let container = try makeStore(of: SchemaV7.self, at: storeURL)
            let context = container.mainContext
            let graph = FrozenV7Graph.insert(into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            let profile = SchemaV6.UserProfile()
            profile.heightCm = 180
            profile.sex = .male
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            context.insert(WeeklyPlanDay(weekday: 3, workoutID: graph.workout.id))
            try context.save()
            customID = graph.customID
            archivedID = graph.archivedID
            activeID = graph.active.id
            finishedID = graph.finished.id
            history = try frozenV7HistorySnapshot(context)
            setTypes = try frozenV7SetTypeKeys(context)
            rests = try frozenV7RestSecondsSnapshot(context)
            bodyData = try frozenBodyDataSnapshot(context)
            choices = try profileChoicesSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v7, "Not a version 7 store")
        #expect(history.count == 19)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            try expectSessionRecordsFilled(in: context, planDays: 1)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)
            #expect(try allSetTypeKeys(context) == setTypes)
            #expect(try restSecondsSnapshot(context) == rests)
            #expect(try bodyDataSnapshot(context) == bodyData)
            #expect(try profileChoicesSnapshot(context) == choices)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)

            // No exercise has an equipment, a kind of machine or muscles of its own: the custom ones read as
            // "Outro", and their screen shows the muscle of their group, as before.
            let exercises = try context.fetch(FetchDescriptor<Exercise>())
            #expect(exercises.count == 3)
            for exercise in exercises {
                #expect(exercise.equipmentRaw == nil)
                #expect(exercise.machineTypeRaw == nil)
                #expect(exercise.primaryMuscleKeys == nil)
                #expect(exercise.secondaryMuscleKeys == nil)
            }
            let custom = try #require(exercises.first { $0.id == customID })
            #expect(custom.equipment == nil)
            #expect(DefaultExerciseMuscles.muscles(of: custom).primary == [.lats])
            #expect(DefaultExerciseMuscles.muscles(of: custom).secondary.isEmpty)
            #expect(DefaultExerciseMuscles.showsGroupMuscles(of: custom))
            // Editing it, the muscles still follow its group until the person changes them.
            #expect(ExerciseForm(editing: custom).musclesFollowGroup)
            #expect(exercises.first { $0.id == archivedID }?.isArchived == true)

            // The plan, the finished session and the session in progress keep their exercises.
            let active = try #require(try fetchSession(id: activeID, in: context))
            #expect(active.isActive)
            #expect(active.orderedExercises.map { $0.exercise?.id } == [customID])
            #expect(active.orderedExercises[0].orderedSetLogs.map(\.isCompleted) == [true, false])
            let finished = try #require(try fetchSession(id: finishedID, in: context))
            #expect(finished.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto (Barra)", "Puxada Articulada"])
            let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
            #expect(workout.orderedExercises.map { $0.exercise?.name } == ["Supino Reto (Barra)", "Puxada Articulada"])
            #expect(workout.orderedExercises.map(\.restSeconds) == [120, 0])

            // What version 8 adds works in the migrated store.
            custom.equipment = .machine
            custom.machineType = .graviton
            custom.primaryMuscles = [.lats]
            custom.secondaryMuscles = [.biceps, .upperBack]
            try context.save()
            history = try historySnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")

        // Closed and opened again: nothing was lost and the new choices stay.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        let context = reopened.mainContext
        #expect(try historySnapshot(context) == history)
        #expect(try allSetTypeKeys(context) == setTypes)
        #expect(try restSecondsSnapshot(context) == rests)
        #expect(try weeklyPlanSnapshot(context) == plan)
        let custom = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.id == customID })
        #expect(custom.equipment == .machine)
        #expect(custom.machineType == .graviton)
        #expect(custom.primaryMuscles == [.lats])
        #expect(custom.secondaryMuscles == [.biceps, .upperBack])
        #expect(try exerciseChoicesSnapshot(context).filter { $0.contains("equipment=machine") }.count == 1)
    }

    @Test("A version 8 store, with sets of every type, a Graviton, plans and sessions, migrates to version 10, keeps every value, every session gets its day, time zone and totals, and the session in progress its plan")
    func v8StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var details: [String] = []
        var bodyData: [String] = []
        var choices: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var finishedID = UUID()
        var withoutSetsID = UUID()
        var activeID = UUID()
        var benchItemID = UUID()
        var benchPlannedSetID = UUID()
        var benchID = UUID()

        do {
            // Written by the frozen main models of version 8, as version 8 did.
            let container = try makeStore(of: SchemaV8.self, at: storeURL)
            let context = container.mainContext
            let graph = FrozenV8Graph.insert(into: context)
            context.insert(SchemaV2.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            let profile = SchemaV6.UserProfile()
            profile.heightCm = 180
            profile.sex = .female
            context.insert(profile)
            context.insert(SchemaV3.ExternalWorkoutDay(day: Self.markedDay))
            // Two days of the plan; a third points to a workout that no longer exists and is not a goal day.
            context.insert(WeeklyPlanDay(weekday: 1, workoutID: graph.workout.id))
            context.insert(WeeklyPlanDay(weekday: 4, workoutID: graph.workout.id))
            context.insert(WeeklyPlanDay(weekday: 6, workoutID: UUID()))
            try context.save()
            finishedID = graph.finished.id
            withoutSetsID = graph.withoutSets.id
            activeID = graph.active.id
            benchItemID = try #require(graph.workout.exercises.first { $0.sortIndex == 0 }).id
            benchPlannedSetID = graph.benchPlannedSet.id
            benchID = graph.bench.id
            history = try frozenV8HistorySnapshot(context)
            details = try frozenV8DetailSnapshot(context)
            bodyData = try frozenBodyDataSnapshot(context)
            choices = try profileChoicesSnapshot(context)
            markedDays = try frozenExternalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v8, "Not a version 8 store")
        #expect(history.count == 24)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            #expect(try detailSnapshot(context) == details)
            #expect(try bodyDataSnapshot(context) == bodyData)
            #expect(try profileChoicesSnapshot(context) == choices)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)
            try expectSessionRecordsFilled(in: context, planDays: 2)
            try expectTheSessionInProgressIsLinked(in: context)
            try expectNothingOfVersion10(in: context)

            // The totals: the warm-up counts for nothing, the Graviton for the sets but not the load, a set
            // not done for nothing; a session without a set done and the session in progress have none.
            let finished = try #require(try fetchSession(id: finishedID, in: context))
            #expect(SessionTotals(recordedIn: finished) == FrozenV8Graph.finishedTotals)
            let withoutSets = try #require(try fetchSession(id: withoutSetsID, in: context))
            #expect(SessionTotals(recordedIn: withoutSets) == SessionTotals())
            let active = try #require(try fetchSession(id: activeID, in: context))
            #expect(active.isActive)
            #expect(SessionTotals(recordedIn: active) == SessionTotals())
            #expect(active.orderedExercises[0].orderedSetLogs.map(\.isCompleted) == [true, false, false])
            // The exercise of the session in progress is linked to the one of its workout, with the exercise
            // the plan had there, so finishing it can offer to update the plan; the finished sessions are
            // history and get no link. No week has a swap.
            #expect(active.orderedExercises.map(\.plannedExerciseID) == [benchItemID])
            #expect(active.orderedExercises.map(\.startExerciseID) == [benchID])
            #expect(finished.exercises.allSatisfy { $0.plannedExerciseID == nil && $0.startExerciseID == nil })
            #expect(finished.exercises.flatMap(\.setLogs).allSatisfy { $0.plannedSetID == nil })
            // Its sets created with it take the planned sets in order. The plan has one now: the second set
            // came from one the plan no longer has, and gets an id no planned set has, so finishing does not
            // offer it as a set more than the plan. The set added during the session stays without one.
            let links = active.orderedExercises[0].orderedSetLogs.map(\.plannedSetID)
            try #require(links.count == 3)
            #expect(links[0] == benchPlannedSetID)
            let gone = try #require(links[1], "The set of a planned set the plan no longer has got no link")
            #expect(gone != benchPlannedSetID)
            #expect(links[2] == nil)
            #expect(try context.fetchCount(FetchDescriptor<WeekPlanSwap>()) == 0)

            // Finishing the session in progress records its totals, as for any session.
            let clock = SampleGraph.sessionEnd.addingTimeInterval(90_000)
            try SessionService(context: context, now: { clock }).finishSession(active)
            #expect(SessionTotals(recordedIn: active) == SessionTotals(doneSetCount: 1, doneRepCount: 10, exerciseCount: 1, volumeKg: 600))
            // Finishing it also removed its set not done: the store reopened must keep that too.
            history = try historySnapshot(context)
            details = try detailSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")
        // The indexes of version 9 are there too, also on the models whose fingerprint did not change.
        let indexed = try storeIndexedColumns(at: storeURL)
        #expect(version9IndexedColumns.isSubset(of: indexed), "Indexed: \(indexed.sorted())")

        // Closed and opened again: nothing was lost and what version 9 added stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        let context = reopened.mainContext
        #expect(try historySnapshot(context) == history)
        #expect(try detailSnapshot(context) == details)
        #expect(try bodyDataSnapshot(context) == bodyData)
        #expect(try externalWorkoutDaySnapshot(context) == markedDays)
        #expect(try weeklyPlanSnapshot(context) == plan)
        try expectSessionRecordsFilled(in: context, planDays: 2)
        let finished = try #require(try fetchSession(id: finishedID, in: context))
        #expect(SessionTotals(recordedIn: finished) == FrozenV8Graph.finishedTotals)
        #expect(try fetchSession(id: activeID, in: context)?.volumeKg == 600)
        #expect(try fetchSession(id: activeID, in: context)?.orderedExercises.map(\.plannedExerciseID) == [benchItemID])
        // Finished, it kept only its set done, with its planned set.
        #expect(try fetchSession(id: activeID, in: context)?.orderedExercises.first?.orderedSetLogs.map(\.plannedSetID) == [benchPlannedSetID])
    }

    @Test("A version 8 store with 3 years of training migrates to version 10 with the totals of every session, in a measured time")
    func v8StoreWithThreeYearsMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        // Four sessions a week for 3 years, each with 5 exercises of 5 sets: a warm-up, three working sets
        // and a failure set.
        let sessionCount = 3 * 52 * 4
        let sets: [(Double, Int, SetType)] = [(30, 12, .warmup), (60, 10, .working), (60, 9, .working), (60, 8, .working), (55, 12, .failure)]
        do {
            let container = try makeStore(of: SchemaV8.self, at: storeURL)
            let context = container.mainContext
            let exercises = (1...5).map { SchemaV8.Exercise(name: "Exercício \($0)", muscleGroup: .chest, isCustom: true) }
            for exercise in exercises {
                context.insert(exercise)
            }
            for index in 0..<sessionCount {
                let start = SampleGraph.sessionStart.addingTimeInterval(-Double(index) * 7 * 86_400 / 4)
                let session = SchemaV8.Session(startedAt: start, workoutNameSnapshot: "Push")
                context.insert(session)
                session.endedAt = start.addingTimeInterval(3_600)
                for (position, exercise) in exercises.enumerated() {
                    let performed = SchemaV8.SessionExercise(sortIndex: position, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: .chest)
                    context.insert(performed)
                    performed.session = session
                    performed.exercise = exercise
                    for (setIndex, values) in sets.enumerated() {
                        let log = SchemaV8.SetLog(sortIndex: setIndex, weightKg: values.0, reps: values.1, setType: values.2)
                        context.insert(log)
                        log.sessionExercise = performed
                        log.isCompleted = true
                        log.completedAt = start.addingTimeInterval(300)
                    }
                }
            }
            try context.save()
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v8, "Not a version 8 store")

        let clock = ContinuousClock()
        let start = clock.now
        let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
        let elapsed = start.duration(to: clock.now)
        // Kept in the log of the CI as "Medição|<what>|<milliseconds>": the job "Desempenho com 3 anos" runs
        // this test in its optimized build and shows the time with its numbers (ci/performance.py).
        let milliseconds = Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15
        print("Medição|Migração da versão 8 para a 10 com 3 anos (\(sessionCount) treinos, \(sessionCount * 25) séries)|\(milliseconds)")

        let sessions = try migrated.mainContext.fetch(FetchDescriptor<Session>())
        #expect(sessions.count == sessionCount)
        // Per exercise: 4 sets without the warm-up, 39 repetitions and 60 × 27 + 55 × 12 kg.
        let totals = SessionTotals(doneSetCount: 20, doneRepCount: 195, exerciseCount: 5, volumeKg: 5 * (60 * 27 + 55 * 12))
        #expect(sessions.allSatisfy { SessionTotals(recordedIn: $0) == totals })
        #expect(sessions.allSatisfy { !$0.dayKey.isEmpty })
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")
    }

    @Test("A version 9 store, with plans, finished sessions and a session in progress, migrates to version 10 and nothing already stored changes")
    func v9StoreMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        var history: [String] = []
        var details: [String] = []
        var bodyData: [String] = []
        var choices: [String] = []
        var markedDays: [String] = []
        var plan: [String] = []
        var weekRecords: [String] = []
        var added: [String] = []
        var finishedID = UUID()
        var activeID = UUID()
        var benchPlannedSetIDs: [UUID] = []

        do {
            // Written by the frozen main models of version 9, as version 9 did.
            let container = try makeStore(of: SchemaV9.self, at: storeURL)
            let context = container.mainContext
            let graph = FrozenV9Graph.insert(into: context)
            context.insert(SchemaV9.BodyWeightEntry(weightKg: 81.25, measuredAt: SampleGraph.sessionStart))
            let profile = SchemaV6.UserProfile()
            profile.heightCm = 180
            profile.sex = .female
            context.insert(profile)
            context.insert(SchemaV9.ExternalWorkoutDay(day: Self.markedDay))
            context.insert(SchemaV4.WeeklyPlanDay(weekday: 1, workoutID: graph.workout.id))
            context.insert(SchemaV4.WeeklyPlanDay(weekday: 4, workoutID: graph.workout.id))
            // The goals of two weeks, the second already changed: the migration must not record another.
            context.insert(SchemaV9.WeekGoal(weekStartKey: "2026-05-04", days: 2))
            context.insert(SchemaV9.WeekGoal(weekStartKey: "2026-05-11", days: 3))
            context.insert(SchemaV9.WeekPlanSwap(weekStartKey: "2026-05-11", fromWeekday: 1, toWeekday: 2, fromWorkoutID: graph.workout.id, toWorkoutID: nil))
            try context.save()
            finishedID = graph.finished.id
            activeID = graph.active.id
            benchPlannedSetIDs = graph.benchPlannedSets.map(\.id)
            history = try frozenV9HistorySnapshot(context)
            details = try frozenV9DetailSnapshot(context)
            bodyData = try bodyDataSnapshot(context)
            choices = try profileChoicesSnapshot(context)
            markedDays = try externalWorkoutDaySnapshot(context)
            plan = try weeklyPlanSnapshot(context)
            weekRecords = try weekRecordsSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v9, "Not a version 9 store")
        // 2 exercises, 1 workout with 2 exercises of 3 sets, 2 sessions of 2 exercises of 3 sets, and the set added.
        #expect(history.count == 2 + 1 + 2 + 6 + 2 + 4 + 13)
        #expect(weekRecords.count == 3)

        do {
            let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
            let context = migrated.mainContext
            #expect(try historySnapshot(context) == history)
            #expect(try (detailSnapshot(context) + sessionRecordsSnapshot(context)).sorted() == details)
            #expect(try bodyDataSnapshot(context) == bodyData)
            #expect(try profileChoicesSnapshot(context) == choices)
            #expect(try externalWorkoutDaySnapshot(context) == markedDays)
            #expect(try weeklyPlanSnapshot(context) == plan)
            #expect(try weekRecordsSnapshot(context) == weekRecords)
            try expectNothingOfVersion10(in: context)

            // The session in progress goes on where it was: a set done, one typed, one to do and one added.
            let active = try #require(try fetchSession(id: activeID, in: context))
            #expect(active.isActive)
            let logs = active.orderedExercises[0].orderedSetLogs
            #expect(logs.map(\.isCompleted) == [true, false, false, false])
            #expect(logs.map(\.reps) == [10, 10, nil, nil])
            #expect(logs.map(\.plannedSetID) == benchPlannedSetIDs.map { $0 as UUID? } + [nil])
            #expect(active.orderedExercises.map(\.restSeconds) == [120, 0])

            // What version 10 adds works in the migrated store.
            let finished = try #require(try fetchSession(id: finishedID, in: context))
            finished.note = "Nota de teste"
            active.orderedExercises[0].exercise?.note = "Nota do exercício"
            logs[1].restSeconds = 180
            let group = UUID()
            for performed in active.exercises {
                performed.groupID = group
            }
            let workout = try #require(active.workout)
            for item in workout.exercises {
                item.groupID = group
            }
            workout.orderedExercises[0].orderedPlannedSets[0].restSeconds = 0
            try context.save()
            added = try version10Snapshot(context)
            #expect(added.count == 8)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")
        // The indexes of version 9 are still there, also on `Session`, whose table changed.
        let indexed = try storeIndexedColumns(at: storeURL)
        #expect(version9IndexedColumns.isSubset(of: indexed), "Indexed: \(indexed.sorted())")

        // Closed and opened again: nothing was lost and what version 10 adds stays.
        let reopened = try ModelContainerFactory.makePersistent(at: storeURL)
        let context = reopened.mainContext
        #expect(try historySnapshot(context) == history)
        #expect(try (detailSnapshot(context) + sessionRecordsSnapshot(context)).sorted() == details)
        #expect(try bodyDataSnapshot(context) == bodyData)
        #expect(try externalWorkoutDaySnapshot(context) == markedDays)
        #expect(try weeklyPlanSnapshot(context) == plan)
        #expect(try weekRecordsSnapshot(context) == weekRecords)
        #expect(try version10Snapshot(context) == added)
    }

    @Test("A version 9 store with 3 years of training, a plan and a session in progress migrates to version 10 with every value it had, in a measured time")
    func v9StoreWithThreeYearsMigrates() throws {
        let directory = try makeTemporaryDirectory()
        defer { removeTemporaryDirectory(directory) }
        let storeURL = directory.appending(path: "IronFlow.store")
        // As in the test of version 8: four sessions a week for 3 years, each with 5 exercises of 5 sets.
        let sessionCount = 3 * 52 * 4
        let sets: [(Double, Int, SetType)] = [(30, 12, .warmup), (60, 10, .working), (60, 9, .working), (60, 8, .working), (55, 12, .failure)]
        var history: [String] = []
        var details: [String] = []
        var activeID = UUID()
        do {
            let container = try makeStore(of: SchemaV9.self, at: storeURL)
            let context = container.mainContext
            // A workout planned, one finished from it and one in progress, besides the 3 years.
            activeID = FrozenV9Graph.insert(into: context).active.id
            let exercises = (1...5).map { SchemaV9.Exercise(name: "Exercício \($0)", muscleGroup: .chest, isCustom: true) }
            for exercise in exercises {
                context.insert(exercise)
            }
            for index in 0..<sessionCount {
                let start = SampleGraph.sessionStart.addingTimeInterval(-Double(index) * 7 * 86_400 / 4)
                let session = SchemaV9.Session(startedAt: start, workoutNameSnapshot: "Push")
                context.insert(session)
                session.endedAt = start.addingTimeInterval(3_600)
                session.dayKey = TrainingDay.key(for: start, in: .gmt)
                session.timeZoneIdentifier = "GMT"
                // Another load in each of 40 sessions in a row, so a set in the wrong one would show.
                let extra = Double(index % 40)
                session.doneSetCount = 20
                session.doneRepCount = 195
                session.exerciseCount = 5
                session.volumeKg = 5 * ((60 + extra) * 27 + (55 + extra) * 12)
                for (position, exercise) in exercises.enumerated() {
                    let performed = SchemaV9.SessionExercise(sortIndex: position, exerciseNameSnapshot: exercise.name, muscleGroupSnapshot: .chest)
                    context.insert(performed)
                    performed.session = session
                    performed.exercise = exercise
                    for (setIndex, values) in sets.enumerated() {
                        let log = SchemaV9.SetLog(sortIndex: setIndex, weightKg: values.0 + extra, reps: values.1, setType: values.2)
                        context.insert(log)
                        log.sessionExercise = performed
                        log.isCompleted = true
                        log.completedAt = start.addingTimeInterval(300)
                    }
                }
            }
            try context.save()
            history = try frozenV9HistorySnapshot(context)
            details = try frozenV9DetailSnapshot(context)
        }
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v9, "Not a version 9 store")

        let clock = ContinuousClock()
        let start = clock.now
        let migrated = try ModelContainerFactory.makePersistent(at: storeURL)
        let elapsed = start.duration(to: clock.now)
        // As in the test of version 8: read by the job "Desempenho com 3 anos".
        let milliseconds = Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15
        print("Medição|Migração da versão 9 para a 10 com 3 anos (\(sessionCount) treinos, \(sessionCount * 25) séries)|\(milliseconds)")

        let context = migrated.mainContext
        // Every record, value and link, as `Bool`: a difference would print the whole history.
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == sessionCount + 2)
        let isHistoryKept = try historySnapshot(context) == history
        #expect(isHistoryKept, "A record of the 3 years changed")
        let areDetailsKept = try (detailSnapshot(context) + sessionRecordsSnapshot(context)).sorted() == details
        #expect(areDetailsKept, "A rest, type, total, day or link of the 3 years changed")
        try expectNothingOfVersion10(in: context)
        #expect(try fetchSession(id: activeID, in: context)?.isActive == true)
        #expect(try storeFingerprint(at: storeURL) == FrozenSchemaFingerprints.v10, "Store not migrated to version 10")
    }

    /// What the migration to version 9 fills in: every session has the day it started on and the time zone
    /// of the device, every finished session the totals of its sets and a session in progress none, and the
    /// current week the goal of the weekly plan, `planDays`.
    private func expectSessionRecordsFilled(in context: ModelContext, planDays: Int) throws {
        let calendar = TrainingDay.calendar
        let sessions = try context.fetch(FetchDescriptor<Session>())
        #expect(sessions.contains { !$0.isActive && $0.doneSetCount > 0 })
        for session in sessions {
            #expect(session.dayKey == TrainingDay.key(for: session.startedAt, calendar: calendar))
            #expect(session.timeZoneIdentifier == calendar.timeZone.identifier)
            #expect(SessionTotals(recordedIn: session) == (session.isActive ? SessionTotals() : SessionTotals(of: session)))
        }
        let goals = try context.fetch(FetchDescriptor<WeekGoal>())
        #expect(goals.map(\.days) == [planDays])
        // The week of the migration, a moment ago.
        let weeks = [Date.now, Date.now.addingTimeInterval(-600)].map { WeekGoals.weekStartKey(of: $0, calendar: calendar) }
        #expect(goals.allSatisfy { weeks.contains($0.weekStartKey) })
    }

    /// The session in progress, still so, is linked to its plan by the migration to version 9: each of its
    /// exercises to the one of its workout, and each set created with it to its planned set, in order, or to an
    /// id no planned set has when the plan has no set left for it. A set added during it has no link.
    private func expectTheSessionInProgressIsLinked(in context: ModelContext) throws {
        let active = try context.fetch(FetchDescriptor<Session>()).filter(\.isActive)
        #expect(active.count == 1)
        let session = try #require(active.first)
        let workout = try #require(session.workout)
        let everyPlannedSet = Set(try context.fetch(FetchDescriptor<PlannedSet>()).map(\.id))
        #expect(!session.exercises.isEmpty)
        for performed in session.exercises {
            let exerciseID = try #require(performed.exercise?.id)
            let item = try #require(workout.exercises.first { $0.exercise?.id == exerciseID })
            #expect(performed.plannedExerciseID == item.id)
            #expect(performed.startExerciseID == exerciseID)
            var left = item.orderedPlannedSets.map(\.id)
            for log in performed.orderedSetLogs {
                guard log.createdAt == session.startedAt else {
                    #expect(log.plannedSetID == nil)
                    continue
                }
                let link = try #require(log.plannedSetID, "A set created with the session has no planned set")
                if left.isEmpty {
                    #expect(!everyPlannedSet.contains(link))
                } else {
                    #expect(link == left.removeFirst())
                }
            }
        }
        // The finished sessions are history: no link.
        for finished in try context.fetch(FetchDescriptor<Session>()) where !finished.isActive {
            #expect(finished.exercises.allSatisfy { $0.plannedExerciseID == nil && $0.startExerciseID == nil })
            #expect(finished.exercises.flatMap(\.setLogs).allSatisfy { $0.plannedSetID == nil })
        }
    }

    /// Nothing of what version 10 adds is in a store that comes from an older version: no note, no group and no
    /// set with a rest of its own.
    private func expectNothingOfVersion10(in context: ModelContext) throws {
        #expect(try context.fetch(FetchDescriptor<Exercise>()).allSatisfy { $0.note == nil })
        #expect(try context.fetch(FetchDescriptor<Session>()).allSatisfy { $0.note == nil })
        #expect(try context.fetch(FetchDescriptor<PlannedSet>()).allSatisfy { $0.restSeconds == nil })
        #expect(try context.fetch(FetchDescriptor<SetLog>()).allSatisfy { $0.restSeconds == nil })
        #expect(try context.fetch(FetchDescriptor<WorkoutExercise>()).allSatisfy { $0.groupID == nil })
        #expect(try context.fetch(FetchDescriptor<SessionExercise>()).allSatisfy { $0.groupID == nil })
    }

    /// The same lines as `allSetTypeKeys`, read with the frozen version 5 classes from a store of
    /// versions 5 and 6.
    private func allFrozenV5SetTypeKeys(_ context: ModelContext) throws -> [String] {
        let keys = try frozenV5SetTypeKeys(context)
        return (keys.planned.map { "planned \($0)" } + keys.performed.map { "performed \($0)" }).sorted()
    }

    /// The stored type key of every set, each with its kind, sorted: the set types a version 5 store
    /// holds, compared before and after the migration.
    private func allSetTypeKeys(_ context: ModelContext) throws -> [String] {
        let keys = try storedSetTypeKeys(context)
        return (keys.planned.map { "planned \($0)" } + keys.performed.map { "performed \($0)" }).sorted()
    }

    /// Every profile has the defaults of the choices added by version 6, as the migration wrote them.
    private func expectProfileChoicesAreTheDefaults(in context: ModelContext) throws {
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())
        #expect(profiles.count == 1)
        for profile in profiles {
            #expect(profile.sexRaw == nil)
            #expect([profile.birthDay, profile.birthMonth, profile.birthYear] == [nil, nil, nil])
            #expect(profile.activityLevelRaw == "moderate")
            #expect(profile.weightGoalRaw == "maintain")
        }
    }

    /// Every planned and performed set of `LegacyRecords` is stored as a working set: the migration wrote
    /// the type's default into each of them.
    private func expectEverySetIsAWorkingSet(in context: ModelContext) throws {
        let keys = try storedSetTypeKeys(context)
        #expect(keys.planned == Array(repeating: "working", count: LegacyRecords.plannedSetCount))
        #expect(keys.performed == Array(repeating: "working", count: LegacyRecords.setLogCount))
    }

    /// Makes the first planned set of the sample workout a warm-up through the service, as the editor does.
    private func makeFirstPlannedSetAWarmUp(in context: ModelContext) throws {
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
        let first = try #require(workout.orderedExercises.first?.orderedPlannedSets.first)
        try WorkoutService(context: context).setType(.warmup, of: first)
    }

    /// The first planned set of the sample workout is a warm-up and the others are still working sets.
    private func expectFirstPlannedSetIsAWarmUp(in context: ModelContext) throws {
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.orderedExercises.map { $0.orderedPlannedSets.map(\.setType) } == [[.warmup, .working], [.working]])
    }

    /// Plans the sample workout for Wednesday through the service, as the Workouts tab does. Returns
    /// the workout's id.
    private func planWorkoutOnWednesday(in context: ModelContext) throws -> UUID {
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
        try WeeklyPlanService(context: context).setWorkout(workout, for: 3)
        return workout.id
    }

    /// The store holds exactly the Wednesday plan of `planWorkoutOnWednesday(in:)`.
    private func expectWednesdayPlan(in context: ModelContext, workoutID: UUID) throws {
        let days = try context.fetch(FetchDescriptor<WeeklyPlanDay>())
        #expect(days.map(\.weekday) == [3])
        #expect(days.map(\.workoutID) == [workoutID])
    }

    /// The day `markTrainedOutsideTheApp(in:)` marks: the day `SampleGraph`'s session ended, in São Paulo.
    private static let markedDay = "2026-05-09"

    /// Marks a day as trained outside the app through the service, as the Home does.
    private func markTrainedOutsideTheApp(in context: ModelContext) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        let service = ExternalWorkoutService(context: context, now: { SampleGraph.sessionEnd }, calendar: calendar)
        let marking = try service.mark(SampleGraph.sessionEnd)
        #expect(marking.day == Self.markedDay)
    }

    /// The same values read through the app's relationships and services, as the screens read them.
    private func expectHistoricalMeaning(in context: ModelContext, sessionID: UUID) throws {
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first)
        #expect(workout.orderedExercises.map { $0.exercise?.name } == ["Supino Reto", "Rosca Direta"])
        #expect(workout.orderedExercises[0].orderedPlannedSets.map(\.weightKg) == [20, 22.25])
        #expect(workout.orderedExercises[1].orderedPlannedSets.map(\.weightKg) == [nil])

        // A finished session of the plan: snapshots, completed and not completed sets.
        let session = try #require(try fetchSession(id: sessionID, in: context))
        #expect(session.workout?.id == workout.id)
        #expect(session.endedAt == SampleGraph.sessionEnd)
        #expect(session.orderedExercises.map(\.exerciseNameSnapshot) == ["Supino Reto", "Rosca Direta"])
        #expect(session.orderedExercises.map(\.muscleGroupSnapshot) == [.chest, .biceps])
        let logs = session.orderedExercises[0].orderedSetLogs
        #expect(logs.map(\.isCompleted) == [true, false])
        #expect(logs.map(\.reps) == [10, nil])
        #expect(logs.map(\.completedAt) == [SampleGraph.completedAt, nil])
        #expect(logs.map(\.targetWeightKg) == [20, 22.25])

        // A finished session whose workout and exercise were deleted stays readable.
        let orphan = try #require(try context.fetch(FetchDescriptor<Session>()).first { $0.startedAt == LegacyRecords.oldSessionStart })
        #expect(orphan.workout == nil)
        #expect(orphan.workoutNameSnapshot == "Treino Antigo")
        #expect(orphan.orderedExercises.map { $0.exercise == nil } == [true])
        #expect(orphan.orderedExercises.map(\.muscleGroupSnapshot) == [.back])
        #expect(orphan.orderedExercises[0].orderedSetLogs.map(\.reps) == [15])

        // The session in progress is still the one to continue; archived exercises stay archived.
        let active = try #require(try SessionService(context: context).activeSession())
        #expect(active.workout?.id == workout.id)
        #expect(active.orderedExercises[0].orderedSetLogs.map(\.isCompleted) == [false])
        let archived = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.isArchived }))
        #expect(archived.map(\.name) == ["Remada Antiga"])
    }
}
