import SwiftUI

/// "BI-SET  2 exercícios seguidos, sem descanso entre eles", above the first card of a group, in the workout
/// editor and in the session in progress. Its row in the list of cards: `bottom` is the space to the card.
struct ExerciseGroupLabel: View {
    let position: ExerciseGroups.Position
    let bottom: CGFloat
    let identifier: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: position.title)
                .scaledFont(10, weight: .heavy)
                .tracking(1.4)
                .foregroundStyle(Theme.Colors.exerciseGroup)
                .fixedSize()
            Text(verbatim: position.explanation)
                .scaledFont(12)
                .foregroundStyle(Theme.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
        .listRowInsets(EdgeInsets(
            top: 2,
            leading: Theme.Metrics.screenPadding + 4,
            bottom: bottom,
            trailing: Theme.Metrics.screenPadding
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}
