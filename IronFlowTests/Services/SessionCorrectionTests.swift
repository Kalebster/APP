import Foundation
import Testing
@testable import IronFlow

/// "Corrigir treino" as typed: which values can be saved, the reason shown when they cannot, the sets and
/// exercises taken out or added, and when the session took place once corrected.
struct SessionCorrectionTests {
    private let saoPaulo = TimeZone(identifier: "America/Sao_Paulo")!

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = saoPaulo
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    private func entry(_ type: SetType = .working, kg: String, reps: String) -> SessionCorrection.SetEntry {
        SessionCorrection.SetEntry(id: UUID(), logID: UUID(), type: type, weightText: kg, repsText: reps)
    }

    /// A session of 15 October 2026 from 18:00:30 to 18:55:00 in São Paulo, with one exercise of two sets.
    private func correction(sets: [SessionCorrection.SetEntry]? = nil) -> SessionCorrection {
        let start = date(2026, 10, 15, 18, 0, 30)
        return SessionCorrection(
            original: .init(startedAt: start, endedAt: start.addingTimeInterval(54 * 60 + 30), dayKey: "2026-10-15"),
            timeZone: saoPaulo,
            exercises: [.init(id: UUID(), name: "Supino Reto (Barra)", sets: sets ?? [entry(kg: "100", reps: "8"), entry(.failure, kg: "90", reps: "6")])]
        )
    }

    // MARK: - Values

    @Test("Repetitions: a whole number from 1 to 100, as in the session in progress")
    func repsLimits() {
        for valid in ["1", "8", "100", " 12 "] {
            #expect(entry(kg: "", reps: valid).isRepsValid, "\(valid)")
        }
        for invalid in ["", "0", "101", "999", "8,5", "8.5", "-1", "abc", "99999999999999999999"] {
            #expect(!entry(kg: "", reps: invalid).isRepsValid, "\(invalid)")
        }
    }

    @Test("Load: empty or up to 1.000 kg, with at most two decimals, a comma or a dot, as every field of kilograms")
    func weightLimits() throws {
        for valid in ["", "0", "82,5", "82.55", "1000", "1000,00", "999,99"] {
            #expect(entry(kg: valid, reps: "8").isWeightValid, "\(valid)")
        }
        for invalid in ["1000,01", "1000,5", "1001", "82,555", "1.000", "-5", "abc", "8 kg"] {
            #expect(!entry(kg: invalid, reps: "8").isWeightValid, "\(invalid)")
        }
        #expect(try SessionCorrection.weightKg("82,5") == 82.5)
        #expect(try SessionCorrection.weightKg("") == nil)
    }

    @Test("Duration: whole minutes from 1 to 600")
    func durationLimits() {
        var draft = correction()
        for (text, valid) in [("1", true), ("55", true), ("600", true), ("0", false), ("601", false), ("", false), ("1,5", false)] {
            draft.durationText = text
            #expect(draft.isDurationValid == valid, "\(text)")
        }
    }

    @Test("A duration above 600 recorded (a session left open) is checked only when it is changed")
    func longRecordedDuration() throws {
        // 15 October 2026 from 08:00 to 20:30 in São Paulo: 750 minutes.
        let start = date(2026, 10, 15, 8)
        var draft = SessionCorrection(
            original: .init(startedAt: start, endedAt: start.addingTimeInterval(750 * 60), dayKey: "2026-10-15"),
            timeZone: saoPaulo,
            exercises: [.init(id: UUID(), name: "Supino Reto (Barra)", sets: [entry(kg: "100", reps: "8")])]
        )
        #expect(draft.durationText == "750")
        #expect(draft.isDurationValid)
        #expect(draft.problem == nil)
        #expect(draft.timing(now: date(2026, 10, 20, 12)) == draft.original)

        // Another day keeps the 750 minutes recorded.
        draft.dayKey = "2026-10-14"
        let moved = try #require(draft.timing(now: date(2026, 10, 20, 12)))
        #expect(moved.startedAt == date(2026, 10, 14, 8))
        #expect(moved.endedAt.timeIntervalSince(moved.startedAt) == 750 * 60)

        // Changed, it follows the limits; back to the 750 shown, it is the one recorded again.
        for (text, valid) in [("751", false), ("700", false), ("0", false), ("600", true), ("750", true)] {
            draft.durationText = text
            #expect(draft.isDurationValid == valid, "\(text)")
            #expect((draft.problem == .invalidDuration) == !valid, "\(text)")
            #expect((draft.timing(now: date(2026, 10, 20, 12)) == nil) == !valid, "\(text)")
        }
    }

    @Test("It starts with the duration the detail shows: whole minutes, at least 1")
    func startingDuration() {
        #expect(correction().durationText == "55")
        #expect(SessionCorrection.minutesText(10) == "1")
        #expect(SessionCorrection.minutesText(0) == "1")
        #expect(SessionCorrection.minutesText(89 * 60 + 29) == "89")
    }

    // MARK: - Problems

    @Test("The notice: no set at all first, then a field in red, then the duration, with the texts of the prototype")
    func problems() {
        var draft = correction()
        #expect(draft.problem == nil)

        draft.durationText = "0"
        #expect(draft.problem == .invalidDuration)
        #expect(draft.problem?.message == "A duração vai de 1 a 600 minutos.")

        draft.exercises[0].sets[0].repsText = "101"
        #expect(draft.problem == .invalidFields)
        #expect(draft.problem?.message == "Confira os campos em vermelho: repetições de 1 a 100 e kg até 1.000, com até 2 casas decimais.")

        let exercise = draft.exercises[0]
        for set in exercise.sets {
            draft.removeSet(id: set.id, fromExercise: exercise.id)
        }
        #expect(draft.setCount == 0)
        #expect(draft.problem == .noSets)
        #expect(draft.problem?.message == "O treino precisa de pelo menos 1 série. Para tirar o treino todo, use Apagar treino.")
    }

    // MARK: - Changes

    @Test("Adding a set copies the last one; after a warm-up it copies the last working set, and without one it is an empty working set")
    func addSet() throws {
        var draft = correction(sets: [entry(.working, kg: "60", reps: "9"), entry(.warmup, kg: "40", reps: "12")])
        let id = draft.exercises[0].id
        draft.addSet(toExercise: id)
        let added = try #require(draft.exercises[0].sets.last)
        #expect(added.type == .working)
        #expect(added.weightText == "60")
        #expect(added.repsText == "9")
        #expect(added.logID == nil)

        for type in [SetType.working, .failure, .dropSet, .restPause] {
            draft.setType(type, ofSet: try #require(draft.exercises[0].sets.last).id, inExercise: id)
            draft.addSet(toExercise: id)
            #expect(draft.exercises[0].sets.last?.type == type)
        }

        // Only a warm-up: nothing to copy.
        var preparation = correction(sets: [entry(.warmup, kg: "40", reps: "12")])
        preparation.addSet(toExercise: preparation.exercises[0].id)
        let first = try #require(preparation.exercises[0].sets.last)
        #expect(first.type == .working)
        #expect(first.weightText.isEmpty && first.repsText.isEmpty)

        for set in draft.exercises[0].sets {
            draft.removeSet(id: set.id, fromExercise: id)
        }
        draft.addSet(toExercise: id)
        let empty = try #require(draft.exercises[0].sets.first)
        #expect(empty.type == .working)
        #expect(empty.weightText.isEmpty)
        #expect(empty.repsText.isEmpty)
        #expect(!empty.isRepsValid)
    }

    @Test("Taking an exercise out keeps it to be deleted; changing a type changes only that set")
    func removeExerciseAndType() {
        var draft = correction()
        let exercise = draft.exercises[0]
        draft.setType(.feeder, ofSet: exercise.sets[1].id, inExercise: exercise.id)
        #expect(draft.exercises[0].sets.map(\.type) == [.working, .feeder])

        draft.removeExercise(id: exercise.id)
        #expect(draft.exercises.isEmpty)
        #expect(draft.removedExerciseIDs == [exercise.id])
        #expect(draft.problem == .noSets)
    }

    // MARK: - Timing

    @Test("Without a change of day or duration, the session keeps exactly when it took place")
    func unchangedTiming() {
        let draft = correction()
        #expect(draft.timing(now: date(2026, 10, 20, 12)) == draft.original)
        // Even a session whose end is after now (a clock set back) is left as it was.
        #expect(draft.timing(now: date(2026, 10, 15, 18, 10)) == draft.original)
    }

    @Test("Another day keeps the time of day and the exact duration; the day is the new one")
    func anotherDay() throws {
        var draft = correction()
        draft.dayKey = "2026-10-10"
        let timing = try #require(draft.timing(now: date(2026, 10, 20, 12)))
        #expect(timing.startedAt == date(2026, 10, 10, 18, 0, 30))
        #expect(timing.endedAt.timeIntervalSince(timing.startedAt) == 54 * 60 + 30)
        #expect(timing.dayKey == "2026-10-10")
    }

    @Test("Another duration is its whole minutes from the same start")
    func anotherDuration() throws {
        var draft = correction()
        draft.durationText = "70"
        let timing = try #require(draft.timing(now: date(2026, 10, 20, 12)))
        #expect(timing.startedAt == draft.original.startedAt)
        #expect(timing.endedAt == draft.original.startedAt.addingTimeInterval(70 * 60))
        #expect(timing.dayKey == "2026-10-15")
        draft.durationText = "0"
        #expect(draft.timing(now: date(2026, 10, 20, 12)) == nil)
    }

    @Test("Today with a time that has not come: the start goes back so the session ends now")
    func todayLaterThanNow() throws {
        var draft = correction()
        draft.dayKey = "2026-10-20"
        let now = date(2026, 10, 20, 9, 30)
        let timing = try #require(draft.timing(now: now))
        #expect(timing.endedAt == now)
        #expect(timing.startedAt == now.addingTimeInterval(-(54 * 60 + 30)))
        #expect(timing.dayKey == "2026-10-20")
    }

    @Test("The start that goes back may fall on the day before: the day is the one of the start")
    func goingBackChangesTheDay() throws {
        var draft = correction()
        draft.dayKey = "2026-10-20"
        draft.durationText = "90"
        let now = date(2026, 10, 20, 0, 40)
        let timing = try #require(draft.timing(now: now))
        #expect(timing.endedAt == now)
        #expect(timing.startedAt == date(2026, 10, 19, 23, 10))
        #expect(timing.dayKey == "2026-10-19")
    }

    @Test("A longer duration whose end passes now also makes the start go back")
    func longerDurationPassingNow() throws {
        var draft = correction()
        draft.durationText = "120"
        let now = date(2026, 10, 15, 19, 30)
        let timing = try #require(draft.timing(now: now))
        #expect(timing.endedAt == now)
        #expect(timing.startedAt == date(2026, 10, 15, 17, 30))
        #expect(timing.dayKey == "2026-10-15")
    }

    @Test("The day is the one of the session's time zone, wherever the device is")
    func dayInTheSessionTimeZone() throws {
        var draft = correction()
        draft.dayKey = "2026-10-12"
        let timing = try #require(draft.timing(now: date(2026, 10, 20, 12)))
        // 18:00:30 in São Paulo is 21:00:30 in UTC, still the 12th.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        #expect(utc.component(.hour, from: timing.startedAt) == 21)
        #expect(TrainingDay.key(for: timing.startedAt, in: saoPaulo) == "2026-10-12")
        #expect(timing.dayKey == "2026-10-12")
    }
}
