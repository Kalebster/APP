import SwiftData
import SwiftUI

/// "Programação semanal": how many days have a workout, the week's goal it makes, and the seven days of
/// the current week, Monday to Sunday, each with its date and its workout or "Descanso". Tapping a day
/// opens its sheet, where choosing saves at once and closes it; the day then shows a light gray outline for a
/// moment. A day has at most one workout; the same workout can be on several days.
///
/// As in the model, the navigation and tab bars are hidden: the screen has its own "‹ Treinos" (or
/// "‹ Início", `backTitle`), and the swipe from the edge still goes back.
struct WeeklyPlanView: View {
    /// The screen it was opened from: "Treinos" or "Início".
    let backTitle: LocalizedStringKey

    @Query(sort: [SortDescriptor(\Workout.createdAt), SortDescriptor(\Workout.name)]) private var workouts: [Workout]
    /// The weekly plan: at most seven records, so all of them are read.
    @Query private var plan: [WeeklyPlanDay]
    /// The swaps of "Mover para outro dia": a few records, so all of them are read.
    @Query private var weekSwaps: [WeekPlanSwap]

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    /// The moment "Hoje" and the dates are shown for; follows the day, as the Home does.
    @State private var now = AppClock.now
    @State private var editingDay: WeeklyPlanSummary.Row?
    /// The day just changed, outlined for a moment.
    @State private var changedWeekday: Int?
    @State private var errorMessage: String?
    /// "Troca de dia desfeita".
    @State private var toast: ToastMessage?
    /// The title's size at the text size of the moment, and the width it has.
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 29
    @State private var titleWidth: CGFloat?

    /// Smaller than 1 only where a word of the title does not fit in the width (the largest text on 375
    /// points): the title shrinks just enough not to break "Programação" in two.
    private var titleShrink: CGFloat {
        guard let titleWidth else { return 1 }
        return SystemFont.shrinkToFitWords(
            of: String(localized: "Programação semanal"),
            size: titleSize,
            weight: .heavy,
            tracking: Self.titleTracking,
            in: titleWidth
        )
    }

    private static let titleTracking: CGFloat = -0.5

    var body: some View {
        let calendar = TrainingDay.calendar
        let rows = WeeklyPlanSummary.rows(
            plan: plan,
            workouts: workouts,
            todayWeekday: TrainingDay.planWeekday(of: now, calendar: calendar)
        )
        let plannedDays = WeeklyPlanSummary.plannedDayCount(plan: plan, workouts: workouts)
        let week = WeekSummary.week(containing: now, calendar: calendar)
        let byID = Dictionary(workouts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // The plan itself below; the swaps of this week above it, each with its own "Desfazer".
        let swaps = WeekPlanSwaps.current(weekSwaps, plan: plan, now: now, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Programação semanal")
                        .scaledFont(29, weight: .heavy, lineHeight: 1.05, shrink: titleShrink)
                        .tracking(Self.titleTracking)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("plan.title")
                    Text(verbatim: WeeklyPlanSummary.headerText(plannedDays: plannedDays))
                        .scaledFont(13)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .accessibilityIdentifier("plan.header")
                }
                .padding(.bottom, 6)

                goalCard(plannedDays: plannedDays)
                    .padding(.bottom, 6)

                if !swaps.isEmpty {
                    // 26 points down to the days, as in the model.
                    VStack(spacing: 8) {
                        ForEach(swaps) { swap in
                            if let movedName = swap.fromWorkoutID.flatMap({ byID[$0]?.name }) {
                                WeekMoveNotice(
                                    text: WeekPlanSwaps.noticeText(
                                        movedName: movedName,
                                        otherName: swap.toWorkoutID.flatMap { byID[$0]?.name },
                                        from: swap.fromWeekday,
                                        to: swap.toWeekday
                                    )
                                ) {
                                    undo(swapID: swap.id)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 18)
                }

                ForEach(rows) { row in
                    let workout = row.workoutID.flatMap { byID[$0] }
                    Button {
                        editingDay = row
                    } label: {
                        WeeklyPlanDayRow(
                            row: row,
                            dayNumber: calendar.component(.day, from: week.days[row.weekday - 1]),
                            workout: workout,
                            isChanged: changedWeekday == row.weekday
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: WeeklyPlanDayRow.accessibilityText(row: row, workout: workout)))
                    .accessibilityHint(Text("Abre as opções de treino deste dia."))
                    .accessibilityIdentifier(row.isToday ? "plan.today" : "plan.day.\(row.weekday)")
                }

                Text("A programação não impede treinar em outros dias · toque num dia para mudar")
                    .scaledFont(10)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, Theme.Metrics.screenPadding)
            // On what scrolls, so a drag that starts in the place of the button scrolls too.
            .repeatedTapShield()
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                TextBackButton(title: backTitle) {
                    dismiss()
                }
                .accessibilityIdentifier("plan.back")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            // The model's 8 above its 36-point top row, with the 44-point back button centered on it.
            .padding(.top, 4)
            .background(Theme.Colors.screenBackground)
        }
        .screenBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.screen")
        // The navigation bar is hidden for the model's own top row; the swipe back stays.
        .background(InteractivePopEnabler())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $editingDay) { row in
            WeeklyPlanDaySheet(row: row, workouts: workouts) { workout in
                choose(workout, for: row.weekday)
            }
        }
        .task(id: changedWeekday) {
            guard changedWeekday != nil else { return }
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                // Another day was changed: its own task clears its outline.
                return
            }
            withAnimation(.easeOut(duration: 0.3)) {
                changedWeekday = nil
            }
        }
        .updatingCurrentDate($now)
        .errorAlert($errorMessage)
        .toast($toast)
    }

    /// "Desfazer" of a notice: both days follow the plan again this week. A second tap finds the swap gone
    /// and does nothing.
    private func undo(swapID: UUID) {
        do {
            if try WeekPlanSwapService(context: context).undo(swapID: swapID) {
                toast = ToastMessage(String(localized: "Troca de dia desfeita"))
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    /// "Meta da semana: 4 treinos" on the highlight, with what it means.
    private func goalCard(plannedDays: Int) -> some View {
        HStack(spacing: 12) {
            IconTile(
                .target,
                iconSize: 16,
                side: 36,
                cornerRadius: 10,
                foreground: Theme.Colors.highlightText,
                background: Theme.Colors.highlightBadge
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: WeeklyPlanSummary.goalText(plannedDays: plannedDays))
                    .scaledFont(15, weight: .heavy)
                    .foregroundStyle(Theme.Colors.brightText)
                Text("É o anel da semana no Início. Cada dia com treino conta 1.")
                    // The lines in whole points, as the model's WebKit lays them out.
                    .scaledFont(11, lineHeight: 1.35, webKitLine: true)
                    .foregroundStyle(Theme.Colors.highlightSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .highlightStyle(padding: EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12), cornerRadius: 15)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan.goal")
    }

    /// Plans `workout` for the day, or makes it a rest day when there is none, and outlines the day.
    private func choose(_ workout: Workout?, for weekday: Int) {
        let service = WeeklyPlanService(context: context)
        do {
            if let workout {
                try service.setWorkout(workout, for: weekday)
            } else {
                try service.clear(weekday: weekday)
            }
            changedWeekday = weekday
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}

/// A swap of "Mover para outro dia" in the Programação semanal: "NESTA SEMANA" and "Push vai de sexta para
/// sábado, e Pull vem para sexta.", with a white "Desfazer" 12 points after the text (at the right edge
/// once the text takes two lines), as in the model. On the card with a blue outline; with the accessibility
/// text sizes, the button goes below the text.
private struct WeekMoveNotice: View {
    let text: String
    let onUndo: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var buttonHeight: CGFloat = 32

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 0) {
                Text("Nesta semana")
                    .scaledFont(11, weight: .bold, lineHeight: 18.0 / 11)
                    .tracking(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.Colors.brightText)
                Text(verbatim: text)
                    .scaledFont(13, lineHeight: 18.0 / 13)
                    .foregroundStyle(Theme.Colors.mediumText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("plan.move")
            VanishingButton(action: onUndo) {
                Text("Desfazer")
                    .scaledFont(13, weight: .bold)
                    .foregroundStyle(Theme.Colors.primaryButtonText)
                    .padding(.horizontal, 14)
                    .frame(minHeight: buttonHeight)
                    .background(Theme.Colors.primaryButton, in: Capsule())
                    // 6 points above and below and 4 at the sides answer too, as in the model.
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, -6)
            .padding(.horizontal, -4)
            .accessibilityLabel(Text("Desfazer a troca de dia"))
            .accessibilityIdentifier("plan.move.undo")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The model's 12, 14, 12 and 12 inside its border of 1, drawn here inside the padding.
        .padding(EdgeInsets(top: 13, leading: 15, bottom: 13, trailing: 13))
        .background(Theme.Colors.cardBackground, in: shape)
        .overlay(shape.strokeBorder(Theme.Colors.accent, lineWidth: 1))
    }
}

/// One day: its abbreviation and date in a square (lighter with a workout), the workout with what it
/// holds, or "Descanso" in gray, and a chevron. Today is on the highlight with "HOJE". VoiceOver reads the day,
/// "hoje" for today, the choice and what the workout holds.
private struct WeeklyPlanDayRow: View {
    let row: WeeklyPlanSummary.Row
    let dayNumber: Int
    /// The day's workout; `nil` on a rest day.
    let workout: Workout?
    /// Just changed: outlined in light gray.
    let isChanged: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var dateSide: CGFloat = 46

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        HStack(spacing: 12) {
            dateSquare
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(verbatim: row.choiceText)
                        .scaledFont(15, weight: workout == nil ? .semibold : .bold)
                        .foregroundStyle(workout == nil ? Theme.Colors.secondaryText : Theme.Colors.brightText)
                        .lineLimit(lineLimit)
                    if row.isToday {
                        CapsuleBadge(
                            text: String(localized: "HOJE"),
                            weight: .bold,
                            tracking: 0.9,
                            padding: EdgeInsets(top: 2, leading: 7, bottom: 2, trailing: 7),
                            size: 9
                        )
                        .accessibilityHidden(true)
                    }
                }
                // One line, with "+N" for the groups that do not fit, like the model.
                detail
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            AppIcon(.chevronRight, size: 12)
                .foregroundStyle(Theme.Colors.dimText)
        }
        .padding(.vertical, 10)
        .padding(.leading, 10)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.isToday ? Theme.Colors.highlightBackground : Theme.Colors.cardBackground, in: shape)
        // Only today's row has a border, as in the model.
        .overlay(shape.strokeBorder(Theme.Colors.highlightBorder, lineWidth: 1).opacity(row.isToday ? 1 : 0))
        .overlay(shape.strokeBorder(Theme.Colors.lightAccent, lineWidth: 2).opacity(isChanged ? 1 : 0))
        .contentShape(shape)
    }

    /// The name: two lines at most, cut at the end; whole with the accessibility text sizes.
    private var lineLimit: Int? {
        dynamicTypeSize.isAccessibilitySize ? nil : 2
    }

    /// "SEG" over "12", lighter on a day with a workout.
    private var dateSquare: some View {
        VStack(spacing: 1) {
            Text(verbatim: WeeklyPlanSummary.dayAbbreviation(row.weekday))
                .scaledFont(11, weight: .heavy)
                .tracking(0.8)
            Text(verbatim: "\(dayNumber)")
                .scaledFont(15, weight: .heavy)
        }
        .foregroundStyle(workout == nil ? Theme.Colors.dimText : Theme.Colors.plannedDayLetter)
        .frame(width: dateSide, height: dateSide)
        .background(
            workout == nil ? Theme.Colors.unplannedDayBackground : Theme.Colors.plannedDayBackground,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    /// "2 exercícios · 6 séries" and, darker, " · Dorsais · Bíceps"; "Nenhum exercício ainda"; or "Sem
    /// treino neste dia".
    private var detail: WorkoutDetailLine {
        guard let workout else {
            return WorkoutDetailLine(summary: String(localized: "Sem treino neste dia"))
        }
        return WeeklyPlanDaySheet.detail(of: workout)
    }

    /// What VoiceOver reads for a day: "sexta-feira, hoje, Push, 4 exercícios · 15 séries, Peito · Ombros ·
    /// Tríceps" or "terça-feira, descanso".
    static func accessibilityText(row: WeeklyPlanSummary.Row, workout: Workout?) -> String {
        var parts = [row.accessibilityText]
        if let workout {
            parts.append(contentsOf: WeeklyPlanDaySheet.contentParts(of: workout))
        }
        return parts.joined(separator: ", ")
    }
}

/// The sheet of one day: "Terça" (or "Sexta · hoje"), "Descanso" and every workout with what it holds,
/// the day's choice checked, and "Cancelar". Choosing saves at once and closes the sheet.
struct WeeklyPlanDaySheet: View {
    let row: WeeklyPlanSummary.Row
    let workouts: [Workout]
    /// Called with the chosen workout, or `nil` for "Descanso", once the sheet starts closing.
    let onChoose: @MainActor (Workout?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader(
                    Text(verbatim: WeeklyPlanSummary.sheetTitle(weekday: row.weekday, isToday: row.isToday)),
                    explanation: Text("Escolha o treino deste dia. A mudança é salva na hora.")
                )
                options
            }
            .sheetContentPadding()
        } bottom: {
            SheetButton(Text("Cancelar"), kind: .secondary, usesPrototypeStyle: true) {
                dismiss()
            }
            .accessibilityIdentifier("plan.sheet.cancel")
            .sheetButtonBar()
        }
    }

    /// "Descanso" and the workouts in one block, a line between them.
    private var options: some View {
        VStack(spacing: 0) {
            option(
                title: String(localized: "Descanso"),
                detail: WorkoutDetailLine(summary: String(localized: "Sem treino neste dia")),
                spoken: [String(localized: "Descanso"), String(localized: "Sem treino neste dia")],
                isSelected: row.workoutID == nil,
                identifier: "plan.option.rest"
            ) {
                choose(nil)
            }
            ForEach(workouts) { workout in
                Theme.Colors.rowSeparator
                    .frame(height: 1)
                    .accessibilityHidden(true)
                option(
                    title: workout.name,
                    detail: Self.detail(of: workout, groupsColor: Theme.Colors.secondaryText),
                    spoken: [workout.name] + Self.contentParts(of: workout),
                    isSelected: row.workoutID == workout.id,
                    identifier: "plan.option.\(workout.name)"
                ) {
                    choose(workout)
                }
            }
        }
        .background(Theme.Colors.screenBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func option(
        title: String,
        detail: WorkoutDetailLine,
        spoken: [String],
        isSelected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .scaledFont(14, weight: .bold)
                        .foregroundStyle(Theme.Colors.brightText)
                    // One line, with "+N" for the groups that do not fit, like the model.
                    detail
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                AppIcon(.check, size: 13)
                    .foregroundStyle(Theme.Colors.lightAccent)
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 20)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken.joined(separator: ", ")))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }

    /// Choosing the day's own choice again only closes the sheet.
    private func choose(_ workout: Workout?) {
        dismiss()
        if workout?.id != row.workoutID {
            onChoose(workout)
        }
    }

    /// "4 exercícios · 15 séries" and, in `groupsColor` (darker unless given), " · Peito · Ombros ·
    /// Tríceps"; "Nenhum exercício ainda" for a workout without exercises.
    static func detail(of workout: Workout, groupsColor: Color = Theme.Colors.dimText) -> WorkoutDetailLine {
        guard !workout.exercises.isEmpty else {
            return WorkoutDetailLine(summary: String(localized: "Nenhum exercício ainda"))
        }
        return WorkoutDetailLine(
            summary: WorkoutListSummary.cardSummary(for: workout),
            groups: WorkoutListSummary.muscleGroups(of: workout),
            groupsColor: groupsColor
        )
    }

    /// What VoiceOver reads after a workout's name: "4 exercícios · 15 séries", "Peito · Ombros ·
    /// Tríceps"; "Nenhum exercício ainda".
    static func contentParts(of workout: Workout) -> [String] {
        guard !workout.exercises.isEmpty else { return [String(localized: "Nenhum exercício ainda")] }
        let groups = WorkoutListSummary.muscleGroupsText(WorkoutListSummary.muscleGroups(of: workout))
        return [WorkoutListSummary.cardSummary(for: workout)] + (groups.isEmpty ? [] : [groups])
    }
}
