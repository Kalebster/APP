import Foundation
import SwiftData
import Testing
@testable import IronFlow

/// Only in the branch prova-revisao: changes drawn with a fixed seed, on workouts and sessions, against a separate
/// account of what must be there.
@MainActor
struct ReviewFuzzTests {
    struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    struct Done: Equatable { var exercise: UUID; var kg: Double?; var reps: Int; var type: SetType }

    @Test("PROVA sorteio: workouts, sessions, updates and corrections keep what was done", arguments: Array(UInt64(1)...80))
    func fuzz(seed: UInt64) throws {
        var random = Generator(state: seed)
        let harness = try ServiceTestHarness()
        let context = harness.context
        let history = SessionHistoryService(context: context, now: harness.clock.now)
        var library: [Exercise] = []
        for index in 0..<14 {
            library.append(try harness.insertSystemExercise(name: "Exercício \(index)", muscleGroup: .chest, libraryKey: "k\(index)"))
        }
        var trail: [String] = []
        /// Each finished session: its sets done, by exercise in order.
        var record: [UUID: [[Done]]] = [:]

        func check(_ ok: Bool, _ what: String) {
            if !ok { Issue.record("semente \(seed): \(what) | \(trail.suffix(12).joined(separator: " → "))") }
        }
        func shape(_ session: Session) -> [[Done]] {
            session.orderedExercises.map { performed in
                performed.orderedSetLogs.filter(\.isCompleted).map {
                    Done(exercise: performed.exercise?.id ?? performed.id, kg: $0.weightKg, reps: $0.reps ?? -1, type: $0.setType)
                }
            }.filter { !$0.isEmpty }
        }
        func checkGroups(_ ids: [(UUID?, UUID)], _ what: String) {
            for id in Set(ids.compactMap(\.0)) {
                let at = ids.indices.filter { ids[$0].0 == id }
                let places = Set(at.map { ids[$0].1 }).count
                check(at.last! - at.first! + 1 == at.count, "\(what): grupo separado")
                check((2...3).contains(places), "\(what): grupo de \(places)")
            }
        }
        func checkPlan(_ workout: Workout) {
            let items = workout.orderedExercises
            check(items.map(\.sortIndex) == Array(0..<items.count), "plano: ordem dos exercícios \(items.map(\.sortIndex))")
            check(Set(items.compactMap { $0.exercise?.id }).count == items.count, "plano: exercício repetido")
            for item in items {
                check(!item.plannedSets.isEmpty, "plano: exercício sem série")
                check(item.orderedPlannedSets.map(\.sortIndex) == Array(0..<item.plannedSets.count), "plano: ordem das séries")
            }
            checkGroups(items.map { ($0.groupID, $0.id) }, "plano")
        }

        let workout = try harness.workouts.createWorkout(name: "A", exercises: Array(library.prefix(4)))
        for round in 0..<6 {
            // The plan.
            for _ in 0..<Int.random(in: 0...6, using: &random) {
                let items = workout.orderedExercises
                guard let item = items.randomElement(using: &random) else { break }
                switch Int.random(in: 0..<8, using: &random) {
                case 0: trail.append("juntar"); _ = try harness.workouts.joinWithNext(item)
                case 1: trail.append("separar"); _ = try harness.workouts.leaveGroup(item)
                case 2:
                    trail.append("mover")
                    try harness.workouts.moveExercises(in: workout, fromOffsets: [Int.random(in: 0..<items.count, using: &random)], toOffset: Int.random(in: 0...items.count, using: &random))
                    _ = try harness.workouts.settleGroups(in: workout)
                case 3 where items.count > 2: trail.append("tirar"); try harness.workouts.removeExercise(item)
                case 4:
                    trail.append("pôr")
                    if let new = library.filter({ e in !items.contains { $0.exercise?.id == e.id } }).randomElement(using: &random) { _ = try harness.workouts.addExercises([new], to: workout) }
                case 5: trail.append("+série"); _ = try harness.workouts.addPlannedSetCopyingLast(to: item)
                case 6 where item.plannedSets.count > 1: trail.append("-série"); try harness.workouts.removePlannedSet(item.orderedPlannedSets.randomElement(using: &random)!)
                default:
                    trail.append("tipo")
                    try harness.workouts.setType(SetType.allCases.randomElement(using: &random)!, of: item.orderedPlannedSets.randomElement(using: &random)!)
                }
                checkPlan(workout)
            }

            // The session.
            harness.clock.advance(by: Double.random(in: 20_000...200_000, using: &random))
            let session = try harness.sessions.startSession(from: workout)
            trail.append("INICIAR \(round)")
            var done: [UUID: Done] = [:]
            var undo: RemovedSet?
            func checkSession(_ what: String) {
                let items = session.orderedExercises
                check(items.map(\.sortIndex) == Array(0..<items.count), "\(what): ordem \(items.map(\.sortIndex))")
                check(Set(items.compactMap { $0.exercise?.id }).count == items.count, "\(what): exercício repetido")
                for item in items {
                    check(!item.setLogs.isEmpty, "\(what): exercício sem série")
                    check(item.orderedSetLogs.map(\.sortIndex) == Array(0..<item.setLogs.count), "\(what): ordem das séries")
                }
                checkGroups(items.map { ($0.groupID, $0.plannedExerciseID ?? $0.id) }, what)
                var now: [UUID: Done] = [:]
                for item in items { for log in item.setLogs where log.isCompleted { now[log.id] = Done(exercise: item.exercise?.id ?? item.id, kg: log.weightKg, reps: log.reps ?? -1, type: log.setType) } }
                check(now == done, "\(what): séries feitas \(now.count) em vez de \(done.count), ou com outros valores")
            }
            checkSession("início")
            for _ in 0..<Int.random(in: 5...30, using: &random) {
                harness.clock.advance(by: Double.random(in: 5...200, using: &random))
                let items = session.orderedExercises
                guard let item = items.randomElement(using: &random), let log = item.orderedSetLogs.randomElement(using: &random) else { break }
                var name = ""
                switch Int.random(in: 0..<13, using: &random) {
                case 0...4:
                    name = "feita"
                    let kg = Bool.random(using: &random) ? Double(Int.random(in: 1...300, using: &random)) / 2 : nil, reps = Int.random(in: 1...20, using: &random)
                    if !log.isCompleted {
                        try harness.sessions.completeSet(log, weightKg: kg, reps: reps)
                        done[log.id] = Done(exercise: item.exercise?.id ?? item.id, kg: kg, reps: reps, type: log.setType)
                    }
                case 5: name = "desfeita"; if log.isCompleted { try harness.sessions.uncompleteSet(log); done[log.id] = nil }
                case 6: name = "+série"; _ = try harness.sessions.addSetCopyingLast(to: item)
                case 7: name = "copiar"; _ = try harness.sessions.copySet(log)
                case 8:
                    name = "apagar série"
                    if item.setLogs.count > 1 { let id = log.id; undo = try harness.sessions.removeSet(log); undo.map { _ in done[id] = nil } }
                case 9:
                    name = "desfazer"
                    if let removed = undo {
                        undo = nil
                        if session.exercises.contains(where: { $0.id == removed.sessionExerciseID }) {
                            let back = try harness.sessions.restoreSet(removed)
                            if back.isCompleted, let owner = back.sessionExercise { done[back.id] = Done(exercise: owner.exercise?.id ?? owner.id, kg: back.weightKg, reps: back.reps ?? -1, type: back.setType) }
                        }
                    }
                case 10:
                    name = "substituir"
                    if let new = library.filter({ e in !items.contains { $0.exercise?.id == e.id } }).randomElement(using: &random) { try harness.sessions.replaceExercise(item, with: new) }
                case 11:
                    name = "tipo"
                    let type = SetType.allCases.randomElement(using: &random)!
                    try harness.sessions.setType(type, of: log)
                    done[log.id]?.type = type
                default:
                    if items.count > 2, Int.random(in: 0..<3, using: &random) == 0 {
                        name = "tirar exercício"
                        for log in item.setLogs { done[log.id] = nil }
                        if undo?.sessionExerciseID == item.id { undo = nil }
                        try harness.sessions.removeExercise(item)
                    } else {
                        name = "pôr exercício"
                        if let new = library.filter({ e in !items.contains { $0.exercise?.id == e.id } }).randomElement(using: &random) { _ = try harness.sessions.addExercises([new], to: session) }
                    }
                }
                trail.append(name)
                checkSession(name)
            }

            // "Última vez" against the whole history, read one by one.
            let last = try harness.sessions.lastPerformances(for: session)
            for item in session.exercises {
                guard let exercise = item.exercise else { continue }
                let past = try context.fetch(FetchDescriptor<Session>()).filter { !$0.isActive }.sorted { $0.startedAt > $1.startedAt }
                    .lazy.compactMap { shape($0).first { $0.first?.exercise == exercise.id } }.first
                check(last[exercise.id]?.map(\.reps) == past?.map(\.reps), "última vez diferente")
            }

            if done.isEmpty { try harness.sessions.discardSession(session); trail.append("DESCARTAR"); continue }
            let before = shape(session)
            let offered = PlanUpdate.offer(for: session)
            try harness.sessions.finishSession(session)
            trail.append("CONCLUIR")
            check(shape(session) == before, "concluir mudou as séries feitas")
            check(session.exercises.allSatisfy { $0.setLogs.allSatisfy(\.isCompleted) && !$0.setLogs.isEmpty }, "concluído com série não feita ou exercício vazio")
            check(SessionTotals(recordedIn: session) == SessionTotals(of: session), "totais do concluído")
            record[session.id] = before

            if let offer = PlanUpdate.offer(for: session) ?? offered, Bool.random(using: &random) {
                let chosen = offer.changes.filter { _ in Int.random(in: 0..<4, using: &random) > 0 }
                let sets = workout.exercises.reduce(0) { $0 + $1.plannedSets.count }
                trail.append("ATUALIZAR \(chosen.count) de \(offer.changes.count)")
                _ = try harness.workouts.applyPlanUpdate(chosen, to: workout)
                checkPlan(workout)
                check(workout.exercises.reduce(0) { $0 + $1.plannedSets.count } >= sets, "atualizar tirou séries do plano")
            }

            // "Corrigir treino" of any finished session.
            if let id = record.keys.sorted(by: { $0.uuidString < $1.uuidString }).randomElement(using: &random),
               let old = try context.fetch(FetchDescriptor<Session>(predicate: #Predicate { $0.id == id })).first {
                var correction = SessionCorrection(old)
                var expected = record[id]!
                for _ in 0..<Int.random(in: 0...3, using: &random) {
                    let e = Int.random(in: 0..<correction.exercises.count, using: &random)
                    guard !correction.exercises[e].sets.isEmpty else { continue }
                    let s = Int.random(in: 0..<correction.exercises[e].sets.count, using: &random)
                    switch Int.random(in: 0..<4, using: &random) {
                    case 0: correction.exercises[e].sets[s].weightText = "82,5"; expected[e][s].kg = 82.5
                    case 1: correction.exercises[e].sets[s].repsText = "7"; expected[e][s].reps = 7
                    case 2: correction.removeSet(id: correction.exercises[e].sets[s].id, fromExercise: correction.exercises[e].id); expected[e].remove(at: s)
                    default: correction.setType(.failure, ofSet: correction.exercises[e].sets[s].id, inExercise: correction.exercises[e].id); expected[e][s].type = .failure
                    }
                }
                trail.append("CORRIGIR")
                if correction.problem == nil {
                    try history.correct(old, with: correction)
                    record[id] = expected.filter { !$0.isEmpty }
                    check(SessionTotals(recordedIn: old) == SessionTotals(of: old), "totais depois de corrigir")
                }
            }
            if record.count > 3, let id = record.keys.sorted(by: { $0.uuidString < $1.uuidString }).randomElement(using: &random),
               let old = try context.fetch(FetchDescriptor<Session>(predicate: #Predicate { $0.id == id })).first {
                trail.append("APAGAR")
                try history.delete(old)
                record[id] = nil
            }
            let all = try context.fetch(FetchDescriptor<Session>())
            check(Set(all.map(\.id)) == Set(record.keys), "treinos \(all.count) em vez de \(record.count)")
            for session in all { check(shape(session) == record[session.id], "o histórico mudou sozinho") }
            let logs = try context.fetch(FetchDescriptor<SetLog>())
            check(logs.allSatisfy { $0.sessionExercise?.session != nil }, "série solta no banco")
            let planned = try context.fetch(FetchDescriptor<PlannedSet>())
            check(planned.allSatisfy { $0.workoutExercise?.workout != nil }, "série planejada solta no banco")
        }
    }
}
