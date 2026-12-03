import Foundation
import Testing
@testable import IronFlow

/// "Manter a tela ligada": the screen stays on during the session until 1 hour has passed without a set
/// marked, and marking a set keeps it on again.
@MainActor
struct ScreenAwakeTests {
    @Test("The time is that of the forgotten session: 1 hour")
    func limit() {
        #expect(ScreenAwake.limit == 3_600)
        #expect(ScreenAwake.limit == SessionService.forgottenSessionThreshold)
    }

    @Test("Without a set marked, the screen stays on for 1 hour after the start; marking a set keeps it on for 1 hour more")
    func followsTheSetsMarked() throws {
        let harness = try ServiceTestHarness()
        let bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        let workout = try harness.makeWorkout(name: "Push", items: [(bench, [.reps(8, 10, kg: 60), .reps(8, 10, kg: 60)])])
        let session = try harness.sessions.startSession(from: workout)
        let start = harness.clock.current

        func until() -> Date {
            ScreenAwake.keepsOnUntil(lastCompletion: SessionService.lastCompletionTime(of: session), startedAt: session.startedAt)
        }
        func isOn(at seconds: TimeInterval) -> Bool {
            ScreenAwake.isOn(isWanted: true, isOnScreen: true, until: until(), now: start.addingTimeInterval(seconds))
        }

        #expect(until() == start.addingTimeInterval(3_600))
        #expect(isOn(at: 3_599))
        #expect(!isOn(at: 3_600))

        // A set marked after 50 minutes: on until 1 hour after it.
        harness.clock.advance(by: 3_000)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 60, reps: 10)
        #expect(until() == start.addingTimeInterval(6_600))
        #expect(isOn(at: 3_700))
        #expect(!isOn(at: 6_600))

        // Past the hour it may dim; the next set marked keeps it on again.
        harness.clock.advance(by: 4_000)
        #expect(!isOn(at: 7_000))
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[1], weightKg: 60, reps: 8)
        #expect(isOn(at: 7_000))
        #expect(until() == start.addingTimeInterval(10_600))
    }

    @Test("Off with the option off, the app away or no session in progress")
    func offOtherwise() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let until = now.addingTimeInterval(60)
        #expect(ScreenAwake.isOn(isWanted: true, isOnScreen: true, until: until, now: now))
        #expect(!ScreenAwake.isOn(isWanted: false, isOnScreen: true, until: until, now: now))
        #expect(!ScreenAwake.isOn(isWanted: true, isOnScreen: false, until: until, now: now))
        #expect(!ScreenAwake.isOn(isWanted: true, isOnScreen: true, until: nil, now: now))
    }
}
