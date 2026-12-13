import SwiftUI

/// Messages shown to the user for service errors.
enum UserFacingError {
    static func message(for error: any Error) -> String {
        switch error {
        case let error as ValidationError:
            message(for: error)
        case let error as WorkoutError:
            message(for: error)
        case let error as SessionError:
            message(for: error)
        case let error as ExerciseError:
            message(for: error)
        case let error as HistoryEditError:
            switch error {
            case .sessionMissing:
                String(localized: "Esse treino não está mais no histórico.")
            case .sessionNotFinished:
                String(localized: "Este treino ainda está em andamento.")
            case .invalidCorrection(let problem):
                problem.message
            }
        case let error as ExternalWorkoutError:
            switch error {
            case .futureDay:
                String(localized: "Não é possível marcar um dia que ainda não chegou.")
            case .alreadyMarked:
                String(localized: "Este dia já está marcado.")
            }
        case let error as WeeklyPlanError:
            switch error {
            case .invalidWeekday:
                String(localized: "Escolha um dia de segunda a domingo.")
            // As in the model, when a day of the swap is already in another one.
            case .dayAlreadyMoved:
                String(localized: "Desfaça a troca de dia antes")
            case .nothingToMove:
                String(localized: "Nada programado para hoje.")
            }
        // A repetition field that is empty or not a whole number, the only input error.
        case is PlannedSetInputError:
            String(localized: "Informe as repetições com números inteiros.")
        case is SaveError:
            String(localized: "Não foi possível salvar. Nenhuma alteração foi feita.")
        default:
            String(localized: "Algo deu errado. Tente novamente.")
        }
    }

    private static func message(for error: ValidationError) -> String {
        switch error {
        case .emptyName:
            String(localized: "Informe um nome.")
        case .nameTooLong:
            String(localized: "O nome pode ter no máximo \(Validation.maxNameLength) caracteres.")
        case .duplicateExerciseName:
            String(localized: "Já existe um exercício com esse nome.")
        case .invalidRepsMin:
            String(localized: "As repetições mínimas devem ser maiores que zero.")
        case .invalidRepsMax:
            String(localized: "As repetições máximas devem ser maiores que zero.")
        case .repsTooHigh:
            String(localized: "As repetições podem ser no máximo \(Validation.maxPlannedReps).")
        case .repsMinGreaterThanMax:
            String(localized: "O mínimo de repetições não pode ser maior que o máximo.")
        case .negativeWeight:
            String(localized: "A carga não pode ser negativa.")
        case .invalidWeight:
            String(localized: "Carga inválida.")
        case .tooManyDecimals:
            String(localized: "Use no máximo 2 casas decimais.")
        case .weightTooHigh:
            String(localized: "A carga pode ser no máximo \(PlannedSetFormatting.weightText(Validation.maxPlannedWeightKg)).")
        case .invalidReps:
            String(localized: "As repetições devem ser maiores que zero.")
        case .invalidBodyWeight:
            String(localized: "Digite um peso entre \(HomeSummary.number(Validation.bodyWeightRangeKg.lowerBound)) e \(HomeSummary.number(Validation.bodyWeightRangeKg.upperBound)) kg.")
        case .invalidHeight:
            String(localized: "Digite uma altura entre \(HomeSummary.number(Double(Validation.heightRangeCm.lowerBound))) e \(HomeSummary.number(Double(Validation.heightRangeCm.upperBound))) cm.")
        case .invalidCalorieGoal:
            String(localized: "Digite uma meta entre \(HomeSummary.number(Double(Validation.dailyCalorieGoalRangeKcal.lowerBound))) e \(HomeSummary.number(Double(Validation.dailyCalorieGoalRangeKcal.upperBound))) kcal.")
        case .invalidRest:
            String(localized: "Escolha um descanso de até 1 hora.")
        }
    }

    private static func message(for error: WorkoutError) -> String {
        switch error {
        case .exerciseArchived:
            String(localized: "Este exercício está arquivado e não pode ser adicionado.")
        case .exerciseAlreadyInWorkout:
            String(localized: "Este exercício já está no treino.")
        case .lastPlannedSet:
            String(localized: "O exercício precisa ter pelo menos uma série.")
        case .workoutHasNoExercises:
            String(localized: "O treino não tem exercícios.")
        case .exerciseMissing:
            String(localized: "Um exercício deste treino não existe mais.")
        case .plannedSetsMissing:
            String(localized: "Um exercício deste treino está sem séries.")
        case .invalidPosition:
            String(localized: "Não foi possível mover o exercício.")
        }
    }

    private static func message(for error: SessionError) -> String {
        switch error {
        case .activeSessionExists:
            String(localized: "Você já tem um treino em andamento.")
        case .multipleActiveSessions:
            String(localized: "Há mais de um treino em andamento. Conclua ou descarte o atual.")
        case .sessionNotActive:
            String(localized: "Este treino já foi encerrado.")
        case .noCompletedSets:
            String(localized: "Conclua pelo menos uma série ou descarte o treino.")
        case .repsRequired:
            String(localized: "Informe as repetições.")
        case .lastSet:
            String(localized: "O exercício precisa ter pelo menos 1 série.")
        case .setNotRestorable:
            String(localized: "Não dá mais para desfazer")
        }
    }

    private static func message(for error: ExerciseError) -> String {
        switch error {
        case .systemExerciseNotEditable:
            String(localized: "Exercícios padrão não podem ser editados.")
        case .systemExerciseNotDeletable:
            String(localized: "Exercícios padrão não podem ser excluídos, apenas arquivados.")
        case .confirmationRequired:
            String(localized: "Este exercício está em uso em treinos. Confirme a remoção.")
        case .muscleGroupMissing:
            String(localized: "Escolha o grupo muscular.")
        case .equipmentMissing:
            String(localized: "Escolha o equipamento.")
        case .primaryMuscleMissing:
            String(localized: "Escolha pelo menos 1 músculo principal.")
        case .muscleInBothLists:
            String(localized: "Um músculo não pode ser principal e secundário ao mesmo tempo.")
        case .archivedExerciseHasName(let name):
            String(localized: "Você já tem “\(name)” arquivado. Restaure em Exercícios › Meus ou use outro nome.")
        case .nameTakenByActiveExercise(let name):
            String(localized: "Já existe “\(name)”. Mude o nome deste exercício em Editar e tente de novo.")
        }
    }
}

extension View {
    /// Shows `message` in an alert while it is not `nil`; dismissing clears it.
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Não foi possível concluir",
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { if !$0 { message.wrappedValue = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
