import Foundation

/// A region of the body that groups muscle groups in the filters of the exercise lists ("Tronco",
/// "Costas", "Braços", "Pernas"). It is never stored: an exercise keeps only its muscle group.
///
/// "Corpo inteiro" and "Outro" are in no region; they stay on the first line of the filters by themselves.
enum MuscleRegion: String, CaseIterable, Hashable, Sendable {
    case trunk
    case back
    case arms
    case legs

    var displayName: LocalizedStringResource {
        switch self {
        case .trunk: "Tronco"
        case .back: "Costas"
        case .arms: "Braços"
        case .legs: "Pernas"
        }
    }

    /// The muscle groups of the region, in the order of their filters.
    var groups: [MuscleGroup] {
        switch self {
        case .trunk: [.chest, .abs]
        case .back: [.back, .upperBack, .traps, .lowerBack]
        case .arms: [.shoulders, .biceps, .triceps, .forearms]
        case .legs: [.quadriceps, .hamstrings, .glutes, .adductors, .calves]
        }
    }
}

extension MuscleGroup {
    /// The region of the group, or none ("Corpo inteiro", "Outro").
    var region: MuscleRegion? {
        MuscleRegion.allCases.first { $0.groups.contains(self) }
    }
}
