import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// The note of an exercise and the note of a workout: the limits, empty, erased, and where each one shows.
@MainActor
struct NoteTests {
    let harness: ServiceTestHarness
    let bench: Exercise
    let workout: Workout

    init() throws {
        harness = try ServiceTestHarness()
        bench = try harness.insertSystemExercise(name: "Supino Reto (Barra)", muscleGroup: .chest, libraryKey: "bench-press")
        workout = try harness.makeWorkout(name: "Push", items: [(bench, [.reps(8, 12)])])
        harness.clock.advance(by: 60)
    }

    // MARK: - Rules

    @Test("A note is kept without the spaces around it and up to its limit; only spaces are no note")
    func rules() {
        #expect(NoteRules.exerciseLimit == 200)
        #expect(NoteRules.sessionLimit == 500)
        #expect(NoteRules.stored("  banco no furo 4\n\n", limit: 200) == "banco no furo 4")
        #expect(NoteRules.stored("primeira\nsegunda", limit: 200) == "primeira\nsegunda")
        #expect(NoteRules.stored("", limit: 200) == nil)
        #expect(NoteRules.stored(" \n ", limit: 200) == nil)
        #expect(NoteRules.stored(String(repeating: "a", count: 200), limit: 200)?.count == 200)
        #expect(NoteRules.stored(String(repeating: "a", count: 201), limit: 200)?.count == 200)
        #expect(NoteRules.stored("  " + String(repeating: "a", count: 200), limit: 200)?.count == 200)
        #expect(NoteRules.typed("banco ", over: "banco", limit: 200) == "banco ")
        // Letters with accents and emoji count as one, and are never cut in half.
        #expect(NoteRules.typed("ã👨‍👩‍👧é", over: "", limit: 2) == "ã👨‍👩‍👧")
        #expect(NoteRules.stored("ã👨‍👩‍👧é", limit: 2) == "ã👨‍👩‍👧")
    }

    @Test("A full note takes nothing more, wherever it is typed or pasted: what was already written stays")
    func fullNote() {
        // At the start, in the middle and at the end.
        #expect(NoteRules.typed("Xabcde", over: "abcde", limit: 5) == "abcde")
        #expect(NoteRules.typed("abXYcde", over: "abcde", limit: 5) == "abcde")
        #expect(NoteRules.typed("abcdeX", over: "abcde", limit: 5) == "abcde")
        // Only what fits comes in.
        #expect(NoteRules.typed("XYZabcd", over: "abcd", limit: 5) == "Xabcd")
        #expect(NoteRules.typed("abXYZcd", over: "abcd", limit: 5) == "abXcd")
        // In the place of a selection.
        #expect(NoteRules.typed("aXYZe", over: "abcde", limit: 4) == "aXYe")
        // The same letter as the ones beside it.
        #expect(NoteRules.typed("aaaaaa", over: "aaaaa", limit: 5) == "aaaaa")
        // Below the limit, and when erasing, it is as typed.
        #expect(NoteRules.typed("abXcd", over: "abcd", limit: 5) == "abXcd")
        #expect(NoteRules.typed("abd", over: "abcd", limit: 5) == "abd")
        #expect(NoteRules.typed("", over: "abcde", limit: 5) == "")
        #expect(NoteRules.typed("ã👨‍👩‍👧é", over: "ãé", limit: 2) == "ãé")
        #expect(NoteRules.typed("abcdefgh", over: "", limit: 5) == "abcde")
    }

    // MARK: - The exercise

    @Test("The note of an exercise is the same in every workout; saving it empty erases it")
    func exerciseNote() throws {
        try harness.exercises.setNote(" Banco no furo 4 ", of: bench)
        #expect(bench.note == "Banco no furo 4")
        #expect(bench.updatedAt == harness.clock.current)
        let second = try harness.workouts.createWorkout(name: "Upper", exercises: [bench])
        #expect(workout.orderedExercises[0].exercise?.note == "Banco no furo 4")
        #expect(second.orderedExercises[0].exercise?.note == "Banco no furo 4")
        let session = try harness.sessions.startSession(from: workout)
        #expect(session.orderedExercises[0].exercise?.note == "Banco no furo 4")

        // The same note again (a double tap on "Salvar") changes nothing.
        let updated = bench.updatedAt
        harness.clock.advance(by: 1)
        try harness.exercises.setNote("Banco no furo 4", of: bench)
        #expect(bench.updatedAt == updated)

        try harness.exercises.setNote("   ", of: bench)
        #expect(bench.note == nil)
    }

    // MARK: - The workout

    @Test("The note of the session is kept while it is in progress and once it is finished; then only Corrigir changes it")
    func sessionNote() throws {
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.setNote("Dormi mal", of: session)
        #expect(session.note == "Dormi mal")
        try harness.sessions.setNote("", of: session)
        #expect(session.note == nil)
        try harness.sessions.setNote(String(repeating: "b", count: 600), of: session)
        #expect(session.note?.count == 500)
        try harness.sessions.setNote("Dormi mal", of: session)

        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 10)
        try harness.sessions.finishSession(session)
        #expect(session.note == "Dormi mal")
        #expect(throws: SessionError.sessionNotActive) {
            try harness.sessions.setNote("Outra", of: session)
        }
        #expect(session.note == "Dormi mal")
        // The next session of the workout starts without it.
        #expect(try harness.sessions.startSession(from: workout).note == nil)
    }

    @Test("\"Corrigir treino\" changes and erases the note; without touching it, it stays")
    func correctedNote() throws {
        let session = try harness.sessions.startSession(from: workout)
        try harness.sessions.setNote("Dormi mal", of: session)
        try harness.sessions.completeSet(session.orderedExercises[0].orderedSetLogs[0], weightKg: 40, reps: 10)
        try harness.sessions.finishSession(session)
        let history = SessionHistoryService(context: harness.context, now: harness.clock.now)

        var correction = SessionCorrection(session)
        #expect(correction.noteText == "Dormi mal")
        try history.correct(session, with: correction)
        #expect(session.note == "Dormi mal")

        correction.noteText = " O ombro incomodou "
        try history.correct(session, with: correction)
        #expect(session.note == "O ombro incomodou")

        correction = SessionCorrection(session)
        correction.noteText = " "
        try history.correct(session, with: correction)
        #expect(session.note == nil)
        #expect(SessionCorrection(session).noteText == "")
    }
}
