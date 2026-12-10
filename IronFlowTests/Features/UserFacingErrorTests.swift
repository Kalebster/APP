import Foundation
import Testing
@testable import IronFlow

struct UserFacingErrorTests {
    private struct UnknownError: Error {}

    @Test("Every validation, workout, session, exercise, marking and weekly plan error has its own message")
    func distinctMessages() {
        let errors: [any Error] = [
            ValidationError.emptyName, ValidationError.nameTooLong, ValidationError.duplicateExerciseName,
            ValidationError.invalidRepsMin, ValidationError.invalidRepsMax, ValidationError.repsMinGreaterThanMax,
            ValidationError.negativeWeight, ValidationError.invalidWeight, ValidationError.tooManyDecimals,
            ValidationError.invalidReps, ValidationError.repsTooHigh, ValidationError.weightTooHigh,
            ValidationError.invalidBodyWeight, ValidationError.invalidHeight, ValidationError.invalidCalorieGoal,
            PlannedSetInputError.repsRequired,
            WorkoutError.exerciseArchived, WorkoutError.exerciseAlreadyInWorkout, WorkoutError.lastPlannedSet,
            WorkoutError.workoutHasNoExercises, WorkoutError.exerciseMissing, WorkoutError.plannedSetsMissing,
            WorkoutError.invalidPosition,
            SessionError.activeSessionExists, SessionError.multipleActiveSessions, SessionError.sessionNotActive,
            SessionError.noCompletedSets, SessionError.repsRequired, SessionError.lastSet, SessionError.setNotRestorable,
            ExerciseError.systemExerciseNotEditable, ExerciseError.systemExerciseNotDeletable,
            ExerciseError.confirmationRequired(workoutIDs: []),
            ExternalWorkoutError.futureDay, ExternalWorkoutError.alreadyMarked,
            WeeklyPlanError.invalidWeekday, WeeklyPlanError.dayAlreadyMoved, WeeklyPlanError.nothingToMove,
        ]

        let messages = errors.map { UserFacingError.message(for: $0) }

        #expect(messages.allSatisfy { !$0.isEmpty })
        #expect(Set(messages).count == errors.count)
    }

    @Test("Specific messages for the errors the workout screens show")
    func workoutMessages() {
        #expect(UserFacingError.message(for: WorkoutError.exerciseAlreadyInWorkout) == "Este exercício já está no treino.")
        #expect(UserFacingError.message(for: ValidationError.nameTooLong) == "O nome pode ter no máximo 60 caracteres.")
        #expect(UserFacingError.message(for: ValidationError.repsTooHigh) == "As repetições podem ser no máximo 100.")
        #expect(UserFacingError.message(for: ValidationError.invalidBodyWeight) == "Digite um peso entre 20 e 300 kg.")
        #expect(UserFacingError.message(for: ValidationError.invalidHeight) == "Digite uma altura entre 100 e 250 cm.")
        #expect(UserFacingError.message(for: ValidationError.invalidCalorieGoal) == "Digite uma meta entre 800 e 8.000 kcal.")
        #expect(UserFacingError.message(for: ValidationError.tooManyDecimals) == "Use no máximo 2 casas decimais.")
        #expect(UserFacingError.message(for: ValidationError.weightTooHigh) == "A carga pode ser no máximo 1.000 kg.")
        #expect(UserFacingError.message(for: PlannedSetInputError.repsRequired) == "Informe as repetições com números inteiros.")
    }

    @Test("Specific messages for the errors the session screens show")
    func sessionMessages() {
        #expect(UserFacingError.message(for: SessionError.activeSessionExists) == "Você já tem um treino em andamento.")
        #expect(UserFacingError.message(for: SessionError.noCompletedSets) == "Conclua pelo menos uma série ou descarte o treino.")
        #expect(UserFacingError.message(for: SessionError.repsRequired) == "Informe as repetições.")
        #expect(UserFacingError.message(for: SessionError.sessionNotActive) == "Este treino já foi encerrado.")
        #expect(UserFacingError.message(for: ValidationError.invalidReps) == "As repetições devem ser maiores que zero.")
        #expect(UserFacingError.message(for: SessionError.lastSet) == "O exercício precisa ter pelo menos 1 série.")
        #expect(UserFacingError.message(for: SessionError.setNotRestorable) == "Não dá mais para desfazer")
    }

    @Test("Specific messages for Mover para outro dia")
    func moveMessages() {
        #expect(UserFacingError.message(for: WeeklyPlanError.dayAlreadyMoved) == "Desfaça a troca de dia antes")
        #expect(UserFacingError.message(for: WeeklyPlanError.nothingToMove) == "Nada programado para hoje.")
    }

    @Test("Save failures and unknown errors get a generic message")
    func genericMessages() {
        let save = UserFacingError.message(for: SaveError.saveFailed("disk full"))
        let unknown = UserFacingError.message(for: UnknownError())

        #expect(save == "Não foi possível salvar. Nenhuma alteração foi feita.")
        #expect(unknown == "Algo deu errado. Tente novamente.")
    }
}
