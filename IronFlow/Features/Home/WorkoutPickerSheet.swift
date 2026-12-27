import SwiftData
import SwiftUI

/// "Escolher treino": the planned workouts, the one planned for today first (with "HOJE"), the others
/// in the order of the Treinos tab. Tapping a row hands its workout to `onChoose` and closes the sheet;
/// the caller starts the session once the sheet is gone. A workout without exercises cannot be started:
/// its row is faded, has no ▶ and says where to add them.
struct WorkoutPickerSheet: View {
    /// The workout planned for today, shown first; `nil` on a rest day.
    let todayWorkoutID: UUID?
    let onChoose: @MainActor (Workout) -> Void

    @Query(sort: [SortDescriptor(\Workout.createdAt), SortDescriptor(\Workout.name)]) private var workouts: [Workout]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let ordered = Self.ordered(workouts, todayID: todayWorkoutID)

        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(Text("Escolher treino"), explanation: Text("O treino começa assim que você tocar nele."))
                if ordered.isEmpty {
                    Text("Nenhum treino ainda")
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.secondaryText)
                } else {
                    rows(ordered)
                }
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Cancelar"), kind: .secondary, usesPrototypeStyle: true) {
                dismiss()
            }
            .accessibilityIdentifier("workoutPicker.cancel")
            .sheetButtonBar()
        }
    }

    /// The workout planned for today first, then the others in their order.
    static func ordered(_ workouts: [Workout], todayID: UUID?) -> [Workout] {
        guard let todayID, let today = workouts.first(where: { $0.id == todayID }) else { return workouts }
        return [today] + workouts.filter { $0.id != todayID }
    }

    /// The workouts in one block, a line between them.
    private func rows(_ workouts: [Workout]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(workouts.enumerated()), id: \.element.id) { index, workout in
                if index > 0 {
                    Theme.Colors.rowSeparator
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                let isEmpty = workout.exercises.isEmpty
                Button {
                    choose(workout)
                } label: {
                    WorkoutPickerRow(workout: workout, isToday: workout.id == todayWorkoutID)
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)
                .accessibilityIdentifier("workoutPicker.workout")
            }
        }
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func choose(_ workout: Workout) {
        onChoose(workout)
        dismiss()
    }
}

/// A workout of the picker: its name ("HOJE" when planned for today), "4 exercícios · 15 séries" with
/// its muscle groups on one line ("+N" for those that do not fit), and the white ▶. A workout without
/// exercises is faded, without ▶. VoiceOver reads all of it as one button.
private struct WorkoutPickerRow: View {
    let workout: Workout
    let isToday: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var playSide: CGFloat = 32

    var body: some View {
        let isEmpty = workout.exercises.isEmpty
        // "HOJE" beside the name; below it with the accessibility text sizes, where it was cut ("HO…").
        let nameLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                nameLayout {
                    Text(verbatim: workout.name)
                        .scaledFont(15, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    if isToday {
                        CapsuleBadge(
                            text: String(localized: "HOJE"),
                            weight: .bold,
                            tracking: 0.9,
                            padding: EdgeInsets(top: 2, leading: 7, bottom: 2, trailing: 7),
                            size: 9
                        )
                    }
                }
                // One line, with "+N" for the groups that do not fit, like the model; whole with the
                // accessibility text sizes.
                if isEmpty {
                    WorkoutDetailLine(summary: String(localized: "Sem exercícios · adicione na tela Treinos"))
                } else {
                    WorkoutDetailLine(
                        summary: WorkoutListSummary.cardSummary(for: workout),
                        groups: WorkoutListSummary.muscleGroups(of: workout)
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isEmpty {
                AppIcon(.play, size: 12, relativeTo: .subheadline)
                    .foregroundStyle(Theme.Colors.primaryButtonText)
                    .frame(width: playSide, height: playSide)
                    .background(Theme.Colors.primaryButton, in: Circle())
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .opacity(isEmpty ? 0.45 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityText(isEmpty: isEmpty)))
    }

    /// "Push, hoje, 4 exercícios · 15 séries, Peito · Ombros · Tríceps"; "Costas e Bíceps, Sem exercícios ·
    /// adicione na tela Treinos".
    private func accessibilityText(isEmpty: Bool) -> String {
        var parts = [workout.name]
        if isToday {
            parts.append(String(localized: "hoje"))
        }
        if isEmpty {
            parts.append(String(localized: "Sem exercícios · adicione na tela Treinos"))
        } else {
            parts.append(WorkoutListSummary.cardSummary(for: workout))
            let groups = WorkoutListSummary.muscleGroupsText(WorkoutListSummary.muscleGroups(of: workout))
            if !groups.isEmpty {
                parts.append(groups)
            }
        }
        return parts.joined(separator: ", ")
    }
}
