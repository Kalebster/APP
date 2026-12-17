import SwiftUI

/// A workout in the "Meus treinos" grid: name, what it holds and up to 3 of its muscle groups, a start button (▶)
/// and an options menu (⋮) with "Editar treino", "Renomear treino" and "Excluir treino". The workout planned for today is highlighted, with "HOJE". The card opens
/// the workout's editor; the other two controls sit over it, not inside its button, so each one is its
/// own accessibility element. The card fills the height it is given, so the cards of a row match.
struct WorkoutGridCard: View {
    let workout: Workout
    /// Planned for today in the weekly plan.
    let isToday: Bool
    /// The workout's name while its deletion waits for confirmation, shown on the ⋮ menu; `nil` otherwise.
    @Binding var deletionName: String?
    let onOpen: @MainActor () -> Void
    let onEdit: @MainActor () -> Void
    let onStart: @MainActor () -> Void
    let onRename: @MainActor () -> Void
    /// "Excluir treino" in the menu: asks for the confirmation.
    let onDelete: @MainActor () -> Void
    /// "Excluir treino" in the confirmation: deletes the workout.
    let onConfirmDelete: @MainActor () -> Void

    /// The card's minimum height, 128 points at the default text size, without its padding.
    @ScaledMetric(relativeTo: .body) private var minContentHeight: CGFloat = 106

    var body: some View {
        let summary = WorkoutListSummary.cardSummary(for: workout)
        let groups = WorkoutListSummary.muscleGroupsText(WorkoutListSummary.muscleGroups(of: workout))
        // Up to 3 groups on the card, as in the model; VoiceOver reads them all.
        let shownGroups = WorkoutListSummary.muscleGroupsText(WorkoutListSummary.cardMuscleGroups(of: workout))

        ZStack {
            Button(action: onOpen) {
                // 9 between the blocks, as in the model; "HOJE" 5 above the name.
                let content = VStack(alignment: .leading, spacing: 9) {
                    VStack(alignment: .leading, spacing: 5) {
                        if isToday {
                            CapsuleBadge(
                                text: String(localized: "HOJE"),
                                weight: .bold,
                                tracking: 0.9,
                                padding: EdgeInsets(top: 3, leading: 7, bottom: 3, trailing: 7)
                            )
                        }
                        // The lines in whole points, as the model's WebKit lays them out.
                        Text(workout.name)
                            .scaledFont(15, weight: .heavy, webKitLine: true)
                            .foregroundStyle(Theme.Colors.brightText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            // 3 points down beside the ⋮, as in the model, when there is no "HOJE" above.
                            .padding(.top, isToday ? 0 : 3)
                            // The room of the ⋮ menu, which sits over the top corner.
                            .padding(.trailing, 26)
                    }
                    // Without "HOJE", the model's row holds the name and the ⋮ (27, 5 of it below the row):
                    // the row is never lower than 22.
                    .frame(minHeight: isToday ? nil : 22, alignment: .topLeading)
                    // One line under the other, 1,35 times the size each, as the model's two lines.
                    VStack(alignment: .leading, spacing: 0) {
                        Text(summary)
                            .scaledFont(11, lineHeight: 1.35, webKitLine: true)
                        if !shownGroups.isEmpty {
                            Text(verbatim: shownGroups)
                                .scaledFont(11, lineHeight: 1.35, webKitLine: true)
                        }
                    }
                    .foregroundStyle(isToday ? Theme.Colors.highlightSecondaryText : Theme.Colors.secondaryText)
                    .multilineTextAlignment(.leading)
                    // The room of the start button, which sits over the bottom corner.
                    Color.clear.frame(height: 34)
                }
                .frame(maxWidth: .infinity, minHeight: minContentHeight, maxHeight: .infinity, alignment: .topLeading)

                let padding = EdgeInsets(top: 12, leading: 12, bottom: 10, trailing: 9)
                if isToday {
                    content.highlightStyle(padding: padding, cornerRadius: 17)
                } else {
                    content.cardStyle(padding: padding, cornerRadius: 17)
                }
            }
            .buttonStyle(.plain)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .accessibilityLabel(Text(verbatim: accessibilityText(summary: summary, groups: groups)))
            .accessibilityIdentifier("workouts.card")
        }
        .overlay(alignment: .topTrailing) {
            optionsMenu
        }
        .overlay(alignment: .bottomTrailing) {
            startButton(isEnabled: !workout.exercises.isEmpty)
        }
        .accessibilityElement(children: .contain)
    }

    /// "Push, programado para hoje, 4 exercícios · 12 séries, Peito · Ombros · Tríceps".
    private func accessibilityText(summary: String, groups: String) -> String {
        var parts = [workout.name]
        if isToday {
            parts.append(String(localized: "programado para hoje"))
        }
        parts.append(summary)
        if !groups.isEmpty {
            parts.append(groups)
        }
        return parts.joined(separator: ", ")
    }

    /// The ⋮ menu: edit, rename and delete, with the delete confirmation. 27 points of dots in a 44-point
    /// touch area.
    private var optionsMenu: some View {
        Menu {
            Button("Editar treino", systemImage: "slider.horizontal.3", action: onEdit)
            Button("Renomear treino", systemImage: "pencil", action: onRename)
            Button("Excluir treino", systemImage: "trash", role: .destructive, action: onDelete)
        } label: {
            AppIcon(.moreVertical, size: 15)
                // A fixed gray, so the accent color of the menu does not tint the dots.
                .foregroundStyle(Theme.Colors.secondaryText)
                .frame(width: 27, height: 27)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .padding(.top, 2)
        .accessibilityLabel(Text("Opções de \(workout.name)"))
        .accessibilityIdentifier("workouts.menu")
        // On the ⋮ itself, so the confirmation points to the button it came from.
        .confirmationDialog(
            Text("Excluir “\(deletionName ?? "")”?"),
            isPresented: Binding(
                get: { deletionName != nil },
                set: { if !$0 { deletionName = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Excluir treino", role: .destructive, action: onConfirmDelete)
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("O histórico dos treinos já feitos continua salvo. Não dá para desfazer.")
        }
    }

    /// The ▶ button: starts a session of the workout. Unavailable while the workout has no exercises.
    private func startButton(isEnabled: Bool) -> some View {
        Button(action: onStart) {
            AppIcon(.play, size: 13)
                .foregroundStyle(Theme.Colors.primaryButtonText)
                .frame(width: 34, height: 34)
                .background(Theme.Colors.primaryButton, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        // The circle is 5 points inside its 44-point touch area; it sits 9 and 10 points from the card's edges.
        .padding(.bottom, 5)
        .padding(.trailing, 4)
        .accessibilityLabel(Text("Iniciar \(workout.name)"))
        .accessibilityIdentifier("workouts.start")
    }
}

/// The "Treino livre" row: starts a session without a planned workout.
struct FreeWorkoutCard: View {
    let onStart: @MainActor () -> Void

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: 12) {
                IconTile(.bolt, iconSize: 17, side: 36, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Treino livre")
                        .scaledFont(14, weight: .bold)
                    Text("Escolha os exercícios na hora e registre suas séries")
                        .scaledFont(12)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                AppIcon(.chevronRight, size: 12)
                    .foregroundStyle(Theme.Colors.dimText)
            }
            .cardStyle(padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14), cornerRadius: 17)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("workouts.free")
    }
}

/// A recent session, a row of the "Treinos recentes" card: its name, the day and time it started, its
/// duration and a chevron. Read as one sentence by VoiceOver.
struct RecentSessionRow: View {
    let session: Session

    var body: some View {
        let name = SessionFormatting.name(session.workoutNameSnapshot)
        // The app's Gregorian calendar, in the phone's time zone as before: never the phone's own calendar
        // (a Buddhist or Japanese one would show another year).
        let calendar = TrainingDay.calendar
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .scaledFont(14, weight: .bold)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(verbatim: "\(SessionFormatting.weekdayDateText(session.startedAt, calendar: calendar)) · \(SessionFormatting.timeText(session.startedAt, calendar: calendar))")
                    .scaledFont(12)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            Spacer(minLength: 8)
            if let duration = session.duration {
                Text(verbatim: SessionFormatting.compactDurationText(duration))
                    .scaledFont(12, weight: .semibold)
                    .foregroundStyle(Theme.Colors.mediumText)
            }
            AppIcon(.chevronRight, size: 12)
                .foregroundStyle(Theme.Colors.dimText)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SessionFormatting.recentAccessibilityText(
            name: name,
            startedAt: session.startedAt,
            duration: session.duration,
            calendar: calendar
        )))
        .accessibilityHint(Text("Abre o detalhe do treino."))
    }
}

/// Takes the place of the grid when there are no workouts.
struct EmptyWorkoutsCard: View {
    let onCreate: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 8) {
            IconTile(.tabWorkouts, iconSize: 17, side: 36, cornerRadius: 10)
            Text("Nenhum treino ainda")
                .scaledFont(14, weight: .bold)
            Text("Seus treinos aparecerão aqui.")
                .scaledFont(12)
                .foregroundStyle(Theme.Colors.secondaryText)
            Button(action: onCreate) {
                Text("Criar treino")
                    .scaledFont(13, weight: .bold)
                    .foregroundStyle(Theme.Colors.lightAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .overlay(Capsule().strokeBorder(Theme.Colors.lightAccent, lineWidth: 1))
                    // 5 more points above and below respond to touches, for a 44-point touch area.
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // The touch area takes no room: the card keeps the model's 34-point button.
            .padding(.vertical, -5)
            .accessibilityIdentifier("workouts.empty.create")
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .cardStyle(padding: EdgeInsets(top: 16, leading: 12, bottom: 12, trailing: 12), cornerRadius: 17)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workouts.empty")
    }
}
