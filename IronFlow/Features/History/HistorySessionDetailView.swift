import SwiftUI

/// A finished session, read-only (`HistorySessionScreen` gives it its title and its ⋯): the day and time it started, its duration and its volume at the top,
/// "NOTA DO TREINO" when it has one, and each exercise in the card of an exercise's history (`ExerciseSetRow`): the sets done in two columns, each
/// with its number in the color of its type and "kg × reps". It receives plain values only, so it never
/// reads or changes the store, the planned workout or the exercise library.
struct HistorySessionDetailView: View {
    let detail: HistorySessionDetail

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                header
                    .padding(.bottom, 15)

                if let note = detail.note {
                    noteCard(note)
                        .padding(.bottom, 15)
                }

                if detail.exercises.isEmpty {
                    Text("Nenhum exercício registrado.")
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .frame(maxWidth: .infinity)
                        .cardStyle(padding: EdgeInsets(top: 18, leading: 14, bottom: 18, trailing: 14), cornerRadius: 17)
                        .accessibilityIdentifier("history.detail.empty")
                }

                ForEach(detail.exercises) { exercise in
                    HistoryExerciseCard(exercise: exercise)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, Theme.Metrics.screenPadding)
        }
        .screenBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history.detail")
    }

    /// "15 de outubro, 18:04", then the duration and the volume side by side; one below the other with the
    /// accessibility text sizes.
    private var header: some View {
        let cards = Group {
            if let duration = detail.durationTile {
                HistoryValueCard(title: String(localized: "Duração"), tile: duration, identifier: "history.detail.duration")
            }
            HistoryValueCard(title: String(localized: "Volume"), tile: detail.volumeTile, identifier: "history.detail.volume")
        }
        return VStack(alignment: .leading, spacing: 9.5) {
            Text(verbatim: SessionFormatting.dateText(detail.startedAt, calendar: detail.calendar))
                .scaledFont(13, lineHeight: 18 / 13)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityIdentifier("history.detail.date")
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 9) { cards }
            } else {
                HStack(alignment: .top, spacing: 9) { cards }
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension HistorySessionDetailView {
    /// "NOTA DO TREINO" and the note, whole.
    private func noteCard(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Nota do treino")
                .textCase(.uppercase)
                .scaledFont(10, weight: .heavy)
                .tracking(1.4)
                .foregroundStyle(Theme.Colors.secondaryText)
            Text(verbatim: note)
                .scaledFont(14, lineHeight: 20 / 14)
                .foregroundStyle(Theme.Colors.brightText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14), cornerRadius: 17)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Nota do treino: \(note)"))
        .accessibilityIdentifier("history.detail.note")
    }
}

/// A performed exercise: its name ("kg é a ajuda" for a Graviton) and its sets done, as the card of an
/// exercise's history shows a session.
private struct HistoryExerciseCard: View {
    let exercise: HistorySessionDetail.ExerciseRecord

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .leading), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: exercise.name)
                    .scaledFont(14, weight: .bold, lineHeight: 18 / 14)
                    .foregroundStyle(Theme.Colors.brightText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if exercise.isAssisted {
                    Text("kg é a ajuda")
                        .scaledFont(12)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
                ForEach(exercise.sets, id: \.number) { record in
                    ExerciseSetRow(record: record, isBest: false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: record.detailAccessibilityText))
                        .accessibilityIdentifier("history.detail.set")
                }
            }
        }
        .cardStyle(padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14), cornerRadius: 17)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history.detail.exercise")
    }
}
