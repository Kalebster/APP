import Foundation

/// The kind of a set: warm-up, feeder, working, failure, drop set or rest-pause.
///
/// The raw value is the stable storage key and never depends on the interface language;
/// `displayName` provides the name shown to the user. The order of the cases is the order shown.
enum SetType: String, CaseIterable, Sendable {
    case warmup
    case feeder
    case working
    case failure
    /// Right after the set before it, with less load and no rest. Added with version 10 of the data.
    case dropSet = "dropset"
    /// 15 s after the set before it, with the same load. Added with version 10 of the data.
    case restPause = "restpause"

    /// Creates a type from its storage key.
    ///
    /// Unknown keys can only come from data written by a newer app version; they are read as
    /// `.working`, the type of every set recorded before set types existed.
    init(storageKey: String) {
        self = SetType(rawValue: storageKey) ?? .working
    }

    var displayName: LocalizedStringResource {
        switch self {
        case .warmup: "Aquecimento"
        case .feeder: "Preparatória"
        case .working: "Válida"
        case .failure: "Falha"
        case .dropSet: "Drop set"
        case .restPause: "Rest-pause"
        }
    }

    /// What the type means, as the set type sheet explains it.
    var explanation: LocalizedStringResource {
        switch self {
        case .warmup: "Leve, para aquecer. Não conta nos kg levantados."
        case .feeder: "Mais pesada, para chegar pronto na carga. Não conta nos kg levantados."
        case .working: "A série de trabalho. Conta nos kg levantados."
        case .failure: "Até não conseguir mais repetições. Conta nos kg levantados."
        case .dropSet: "Logo depois da anterior, com menos peso e sem descanso. Conta nos kg levantados."
        case .restPause: "Depois de 15 s de descanso, mais repetições com o mesmo peso. Conta nos kg levantados."
        }
    }

    /// Whether the set's load × repetitions count in the load lifted ("kg levantados"). Warm-up and
    /// feeder sets prepare the work and do not.
    var countsTowardLiftedLoad: Bool {
        switch self {
        case .working, .failure, .dropSet, .restPause: true
        case .warmup, .feeder: false
        }
    }

    /// Whether the set's repetition target makes up the exercise's target in the session ("meta 8–12
    /// reps"). Warm-up and feeder sets have targets of their own, outside the work, and do not.
    var countsTowardTarget: Bool {
        switch self {
        case .working, .failure, .dropSet, .restPause: true
        case .warmup, .feeder: false
        }
    }

    /// The types of the editor's legend for a workout whose sets have the types `used`: the first four always,
    /// a drop set and a rest-pause only when it uses them.
    static func legend(using used: some Sequence<SetType>) -> [SetType] {
        let used = Set(used)
        return allCases.filter { type in
            switch type {
            case .warmup, .feeder, .working, .failure: true
            case .dropSet, .restPause: used.contains(type)
            }
        }
    }

    /// The type of a new set that comes after a set of this type ("+ Adicionar série"): a working set after a
    /// warm-up or feeder set, the same type after the others.
    var typeOfCopy: SetType {
        switch self {
        case .warmup, .feeder: .working
        case .working, .failure, .dropSet, .restPause: self
        }
    }
}

extension Sequence {
    /// The set a new one takes its load and repetitions from ("+ Adicionar série"), of an exercise's sets in
    /// order: the last one; after a warm-up or feeder set, whose load is not the work's, the last working set,
    /// or `nil` without any (the new one starts empty). The new set has the last one's `SetType.typeOfCopy`.
    func setToCopy(type: (Element) -> SetType) -> Element? {
        var last: Element?
        var lastWorking: Element?
        for set in self {
            last = set
            if type(set) == .working {
                lastWorking = set
            }
        }
        guard let last else { return nil }
        return type(last).typeOfCopy == type(last) ? last : lastWorking
    }
}
