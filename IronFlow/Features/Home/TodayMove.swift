import Foundation

/// "Mover para outro dia" on the "Treino de hoje" card: what its ⋯ offers and what the card says once
/// today's workout went to another day. Pure logic, from the swaps of this week that hold
/// (`WeekPlanSwaps`).
struct TodayMove: Equatable {
    /// The swap today is in: the ⋯ offers "Desfazer a troca de dia" in place of "Mover para outro dia".
    let swapID: UUID?
    /// The later days of the week in no swap: without one, "Mover para outro dia" is unavailable.
    let daysToMoveTo: [Int]
    /// "Push foi para sábado. Hoje: Pull." once today's workout went to another day; it takes the place of
    /// the line under the card's title.
    let movedAwayText: String?

    /// Nothing moved and nowhere to move: no ⋯.
    static let none = TodayMove(swapID: nil, daysToMoveTo: [], movedAwayText: nil)

    /// What the card offers today, `today` being its weekday (1 = Monday). `workoutName(_:)` gives the name
    /// of a workout that exists.
    static func resolve(
        today: Int,
        swaps: [WeekPlanSwap],
        workoutName: (UUID) -> String?
    ) -> TodayMove {
        let swap = WeekPlanSwaps.swap(of: today, in: swaps)
        var movedAwayText: String?
        if let swap, swap.fromWeekday == today, let movedName = swap.fromWorkoutID.flatMap(workoutName) {
            movedAwayText = WeekPlanSwaps.movedAwayText(
                workoutName: movedName,
                to: swap.toWeekday,
                todayName: swap.toWorkoutID.flatMap(workoutName)
            )
        }
        return TodayMove(
            swapID: swap?.id,
            daysToMoveTo: WeekPlanSwaps.daysToMoveTo(from: today, swaps: swaps),
            movedAwayText: movedAwayText
        )
    }

    /// Whether the card shows its ⋯ in `state`: with the workout of today still to do, or on the rest day
    /// left by a swap, so it can be undone. Never during a session, once today's workout was done, or
    /// without workouts.
    func showsMenu(in state: TodayWorkoutState) -> Bool {
        switch state {
        case .scheduled: true
        case .nothingPlanned: swapID != nil
        case .inProgress, .scheduledCompleted, .noWorkouts: false
        }
    }

    /// Whether "Mover para outro dia" can be chosen: a later day of the week is free.
    var canMove: Bool {
        !daysToMoveTo.isEmpty
    }
}

/// What the ⋯ of the "Treino de hoje" card asked for.
enum TodayMoveAction: Hashable {
    /// "Mover para outro dia": opens "Mover Push para…".
    case move
    /// "Desfazer a troca de dia", of the swap today is in.
    case undo(swapID: UUID)
}
