import Foundation

/// "Corrigir treino": what the person changes in a finished session, as typed, and the rules that decide
/// whether it can be saved and what is saved. Pure logic: no UI and no store access
/// (`SessionHistoryService.correct(_:with:)` records it).
///
/// It starts from what the session's detail shows (`HistorySessionDetail`): the day, the duration in
/// minutes and the exercises with a set done, each with its sets done. The exercises without a set done
/// (kept by sessions finished before the app removed them) and the sets not done are not part of it, and
/// stay as they are. Corrigir never adds an exercise.
struct SessionCorrection: Equatable, Sendable {
    /// A set done, as typed: its type, the load ("82,5", empty without one) and the repetitions.
    struct SetEntry: Identifiable, Equatable, Sendable {
        let id: UUID
        /// The recorded set it stands for; `nil` for a set added here ("+ Adicionar série").
        let logID: UUID?
        var type: SetType
        var weightText: String
        var repsText: String

        /// Whether the load can be saved: empty, or a number up to `Validation.maxPlannedWeightKg` with at
        /// most two decimals, read like every field of kilograms of the app.
        var isWeightValid: Bool {
            do {
                _ = try SessionCorrection.weightKg(weightText)
                return true
            } catch {
                return false
            }
        }

        /// Whether the repetitions can be saved: a whole number from 1 to `Validation.maxPlannedReps`.
        var isRepsValid: Bool { SessionCorrection.reps(repsText) != nil }

        var isValid: Bool { isWeightValid && isRepsValid }
    }

    /// A performed exercise with its sets done, in order.
    struct ExerciseEntry: Identifiable, Equatable, Sendable {
        /// The performed exercise (`SessionExercise.id`).
        let id: UUID
        let name: String
        var sets: [SetEntry]
    }

    /// Why it cannot be saved, in the order the prototype checks: no set at all, then a field in red, then
    /// the duration.
    enum Problem: Equatable, Sendable {
        case noSets
        case invalidFields
        case invalidDuration

        /// The notice under the exercises.
        var message: String {
            switch self {
            case .noSets:
                String(localized: "O treino precisa de pelo menos 1 série. Para tirar o treino todo, use Apagar treino.")
            case .invalidFields:
                String(localized: "Confira os campos em vermelho: repetições de 1 a 100 e kg até 1.000, com até 2 casas decimais.")
            case .invalidDuration:
                String(localized: "A duração vai de 1 a 600 minutos.")
            }
        }
    }

    /// When the session took place, as recorded.
    struct Timing: Equatable, Sendable {
        let startedAt: Date
        let endedAt: Date
        /// The day of the start, in the session's time zone (`Session.dayKey`).
        let dayKey: String
    }

    /// The limits of the duration, in minutes.
    static let durationRange = 1...600

    /// The day ("AAAA-MM-DD"), in the session's time zone; never after today, as the date picker allows.
    var dayKey: String
    /// The duration in whole minutes, as typed.
    var durationText: String
    /// "Nota do treino", as typed; empty is no note.
    var noteText: String
    var exercises: [ExerciseEntry]
    /// The exercises taken out with their trash button: they are deleted with every set they have.
    private(set) var removedExerciseIDs: Set<UUID> = []

    /// The session as it was when the correction started.
    let original: Timing
    /// The duration field when the correction started: an unchanged field keeps the exact duration.
    let originalDurationText: String
    /// The time zone the session started in, which gives its day.
    let timeZone: TimeZone

    init(original: Timing, timeZone: TimeZone, exercises: [ExerciseEntry], note: String? = nil) {
        self.original = original
        self.timeZone = timeZone
        self.exercises = exercises
        dayKey = original.dayKey
        originalDurationText = Self.minutesText(original.endedAt.timeIntervalSince(original.startedAt))
        durationText = originalDurationText
        noteText = note ?? ""
    }

    /// The minutes a duration shows: whole minutes, at least 1, as the session's detail.
    static func minutesText(_ duration: TimeInterval) -> String {
        "\(max(1, Int((max(0, duration) / 60).rounded())))"
    }

    // MARK: - Values

    /// The load typed, in kilograms; `nil` when the field is empty. Throws when it cannot be saved: not a
    /// number, more than two decimals or above `Validation.maxPlannedWeightKg`.
    static func weightKg(_ text: String) throws -> Double? {
        let weight = try PlannedSetFormatting.weightKg(text)
        try Validation.performedWeight(weight)
        return weight
    }

    /// The repetitions typed, or `nil` when they cannot be saved.
    static func reps(_ text: String) -> Int? {
        guard let reps = PlannedSetFormatting.reps(text), (try? Validation.performedReps(reps)) != nil else { return nil }
        return reps
    }

    /// The minutes typed, or `nil` outside `durationRange` or not a whole number.
    var durationMinutes: Int? {
        guard let minutes = PlannedSetFormatting.reps(durationText), Self.durationRange.contains(minutes) else { return nil }
        return minutes
    }

    /// Whether the duration field is not the one the correction started with.
    var isDurationChanged: Bool { durationText != originalDurationText }

    /// Whether the duration can be saved. It is checked only when it is changed: as it was, it keeps the
    /// exact duration recorded, even one above `durationRange` (a session left open for hours).
    var isDurationValid: Bool { !isDurationChanged || durationMinutes != nil }

    /// The sets of every exercise.
    var setCount: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    /// The first reason it cannot be saved, or `nil` when it can.
    var problem: Problem? {
        if setCount == 0 {
            return .noSets
        }
        if exercises.contains(where: { $0.sets.contains { !$0.isValid } }) {
            return .invalidFields
        }
        if !isDurationValid {
            return .invalidDuration
        }
        return nil
    }

    // MARK: - Changes

    /// Takes the exercise out of the session, with all its sets.
    mutating func removeExercise(id: UUID) {
        guard exercises.contains(where: { $0.id == id }) else { return }
        exercises.removeAll { $0.id == id }
        removedExerciseIDs.insert(id)
    }

    /// Takes a set out of its exercise. The exercise stays, even without sets, until it is saved.
    mutating func removeSet(id: UUID, fromExercise exerciseID: UUID) {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        exercises[index].sets.removeAll { $0.id == id }
    }

    /// "+ Adicionar série": a new set done copying the last one. After a warm-up or feeder set it is a working
    /// set copying the last working one (`SetType.typeOfCopy`, `setToCopy`); an empty working set when there is
    /// none to copy.
    mutating func addSet(toExercise exerciseID: UUID) {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        let sets = exercises[index].sets
        let source = sets.setToCopy(type: \.type)
        exercises[index].sets.append(SetEntry(
            id: UUID(),
            logID: nil,
            type: sets.last?.type.typeOfCopy ?? .working,
            weightText: source?.weightText ?? "",
            repsText: source?.repsText ?? ""
        ))
    }

    /// Changes the type of a set.
    mutating func setType(_ type: SetType, ofSet id: UUID, inExercise exerciseID: UUID) {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }),
              let setIndex = exercises[index].sets.firstIndex(where: { $0.id == id }) else { return }
        exercises[index].sets[setIndex].type = type
    }

    // MARK: - What is saved

    /// When the session took place once corrected, at `now`, or `nil` while the duration cannot be saved.
    ///
    /// The start keeps its time of day, in the session's time zone, on the day chosen; an unchanged duration
    /// keeps the exact one recorded, and a changed one is its whole minutes. When the end (start + duration)
    /// would be after `now`, because of the day or of the duration, the start goes back so the session ends
    /// at `now`, and the day is the one of that start. With neither the day nor the duration changed,
    /// nothing changes.
    func timing(now: Date) -> Timing? {
        guard isDurationValid else { return nil }
        let dayChanged = dayKey != original.dayKey
        let durationChanged = isDurationChanged
        guard dayChanged || durationChanged else { return original }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var start = original.startedAt
        if dayChanged, let moved = Self.moment(onDay: dayKey, atTimeOf: original.startedAt, calendar: calendar) {
            start = moved
        }
        // Changed, it is valid here, so it has its minutes.
        let duration: TimeInterval
        if durationChanged, let minutes = durationMinutes {
            duration = TimeInterval(minutes * 60)
        } else {
            duration = original.endedAt.timeIntervalSince(original.startedAt)
        }
        var end = start.addingTimeInterval(duration)
        if end > now {
            end = now
            start = now.addingTimeInterval(-duration)
        }
        let day = start == original.startedAt ? original.dayKey : TrainingDay.key(for: start, in: timeZone)
        return Timing(startedAt: start, endedAt: end, dayKey: day)
    }

    /// The moment of the day of `key` at the time of day of `date`, both in `calendar`; `nil` for a key that
    /// is not a date. A time that does not exist on that day (a change to summer time) moves forward, as the
    /// calendar does.
    static func moment(onDay key: String, atTimeOf date: Date, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let time = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        var components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        components.hour = time.hour
        components.minute = time.minute
        components.second = time.second
        components.nanosecond = time.nanosecond
        return calendar.date(from: components)
    }
}

extension SessionCorrection {
    /// The correction of `session` as it is now: its day, its duration and its exercises with a set done,
    /// with their sets done, in order.
    init(_ session: Session) {
        let end = session.endedAt ?? session.startedAt
        let exercises = session.orderedExercises.compactMap { performed -> ExerciseEntry? in
            let done = performed.orderedSetLogs.filter(\.isCompleted)
            guard !done.isEmpty else { return nil }
            return ExerciseEntry(
                id: performed.id,
                name: performed.exerciseNameSnapshot,
                sets: done.map { log in
                    SetEntry(
                        id: log.id,
                        logID: log.id,
                        type: log.setType,
                        weightText: PlannedSetFormatting.weightFieldText(log.weightKg),
                        repsText: log.reps.map(String.init) ?? ""
                    )
                }
            )
        }
        self.init(
            original: Timing(startedAt: session.startedAt, endedAt: end, dayKey: session.dayKey),
            timeZone: session.timeZone,
            exercises: exercises,
            note: session.note
        )
    }
}
