import SwiftUI

/// What a workout holds, on one line of 11 points, as in the model's rows of "Escolher treino" and of the
/// Programação semanal: "4 exercícios · 15 séries" and, darker (as light in the sheet of a day), " · Peito ·
/// Ombros · Tríceps". When not
/// every group fits, the groups that fit and "+N" for the others ("· Peito · Ombros +1", "· +3"); the line
/// is cut at its end only when not even "+N" fits. With the accessibility text sizes the line wraps, with
/// every group. The rows give VoiceOver every group in their own label.
struct WorkoutDetailLine: View {
    /// "4 exercícios · 15 séries", "Sem treino neste dia"...
    let summary: String
    /// The muscle groups after the summary; none for a rest day or a workout without exercises.
    var groups: [MuscleGroup] = []
    /// The groups' color: darker than the summary in the rows of "Escolher treino" and of the Programação
    /// semanal (`dimText`), as light as it in the sheet of a day (`secondaryText`), as in the model.
    var groupsColor: Color = Theme.Colors.dimText

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize || groups.isEmpty {
                Text(text(shown: groups.count))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            } else {
                // The first that fits on the line: every group, then one fewer with "+N", down to "+N" alone,
                // which is cut at its end when even it does not fit.
                ViewThatFits(in: .horizontal) {
                    ForEach((0...groups.count).reversed(), id: \.self) { (shown: Int) in
                        Text(text(shown: shown))
                            .lineLimit(1)
                    }
                }
            }
        }
        .scaledFont(11)
    }

    /// The summary and, in `groupsColor`, " · " with `shown` of the groups and "+N" for the others.
    private func text(shown: Int) -> AttributedString {
        var text = AttributedString(summary)
        text.foregroundColor = Theme.Colors.secondaryText
        if !groups.isEmpty {
            var more = AttributedString(" · " + WorkoutListSummary.muscleGroupsText(groups, shown: shown))
            more.foregroundColor = groupsColor
            text += more
        }
        return text
    }
}
