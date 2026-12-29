import Foundation
import Testing
@testable import IronFlow

struct SetTypeTests {
    @Test("Six types in the approved order with their Portuguese names and explanations")
    func approvedTypesNamesAndExplanations() {
        #expect(SetType.allCases.map { String(localized: $0.displayName) } == ["Aquecimento", "Preparatória", "Válida", "Falha", "Drop set", "Rest-pause"])
        #expect(SetType.allCases.map { String(localized: $0.explanation) } == [
            "Leve, para aquecer. Não conta nos kg levantados.",
            "Mais pesada, para chegar pronto na carga. Não conta nos kg levantados.",
            "A série de trabalho. Conta nos kg levantados.",
            "Até não conseguir mais repetições. Conta nos kg levantados.",
            "Logo depois da anterior, com menos peso e sem descanso. Conta nos kg levantados.",
            "Depois de 15 s de descanso, mais repetições com o mesmo peso. Conta nos kg levantados.",
        ])
    }

    /// Storage keys are written to the database: changing one would break existing data.
    @Test("Storage keys are stable and unique")
    func storageKeysAreStable() {
        let keys = SetType.allCases.map(\.rawValue)
        #expect(keys == ["warmup", "feeder", "working", "failure", "dropset", "restpause"])
        #expect(Set(keys).count == keys.count)
    }

    @Test("Known keys map to their type and unknown keys to Válida")
    func storageKeyDecoding() {
        for type in SetType.allCases {
            #expect(SetType(storageKey: type.rawValue) == type)
        }
        #expect(SetType(storageKey: "superset") == .working)
        #expect(SetType(storageKey: "") == .working)
    }

    @Test("Every type but warm-up and feeder counts in the load lifted")
    func liftedLoad() {
        #expect(SetType.allCases.filter(\.countsTowardLiftedLoad) == [.working, .failure, .dropSet, .restPause])
    }

    @Test("Every type but warm-up and feeder makes up the exercise's target")
    func target() {
        #expect(SetType.allCases.filter(\.countsTowardTarget) == [.working, .failure, .dropSet, .restPause])
    }

    @Test("The legend always has the first four types, and a drop set or a rest-pause only when the workout uses them")
    func legend() {
        #expect(SetType.legend(using: []) == [.warmup, .feeder, .working, .failure])
        #expect(SetType.legend(using: [.working, .restPause]) == [.warmup, .feeder, .working, .failure, .restPause])
        #expect(SetType.legend(using: [.restPause, .dropSet, .working]) == SetType.allCases)
    }

    @Test("A copy of a warm-up or feeder set is a working set; the others keep their type")
    func typeOfCopy() {
        #expect(SetType.allCases.map(\.typeOfCopy) == [.working, .working, .working, .failure, .dropSet, .restPause])
    }
}
