import Testing
@testable import IronFlow

/// A notice stays 2,5 s, or 4 s with a long text; only an interface test asks for longer, with
/// -ui-testing and its own argument.
struct ToastDurationTests {
    private let short = "Peso salvo"
    private let long = "Descanso acabou. Próxima: Supino Reto com Barra · série 3 de 5"

    @Test("2,5 s or 4 s unless -ui-testing and a valid -ui-toast-seconds")
    func duration() {
        #expect(ToastDuration.standard(for: short) == .seconds(2.5))
        #expect(ToastDuration.standard(for: long) == .seconds(4))
        // The tests' own process has no -ui-testing: a notice keeps its standard time.
        #expect(ToastMessage(short).duration == .seconds(2.5))
        #expect(ToastMessage(long).duration == .seconds(4))
        #expect(ToastDuration.current(for: short, arguments: []) == .seconds(2.5))
        #expect(ToastDuration.current(for: long, arguments: []) == .seconds(4))
        // Without -ui-testing the argument does nothing.
        #expect(ToastDuration.current(for: short, arguments: ["-ui-toast-seconds", "15"]) == .seconds(2.5))
        #expect(ToastDuration.current(for: long, arguments: ["-ui-toast-seconds", "15"]) == .seconds(4))
        #expect(ToastDuration.current(for: short, arguments: ["-ui-testing"]) == .seconds(2.5))
        #if DEBUG
        #expect(ToastDuration.current(for: short, arguments: ["-ui-testing", "-ui-toast-seconds", "15"]) == .seconds(15))
        #expect(ToastDuration.current(for: long, arguments: ["-ui-testing", "-ui-toast-seconds", "15"]) == .seconds(15))
        #else
        // The hook is compiled into Debug builds only.
        #expect(ToastDuration.current(for: short, arguments: ["-ui-testing", "-ui-toast-seconds", "15"]) == .seconds(2.5))
        #endif
        // Invalid, zero and negative values keep the standard time.
        for value in ["", "x", "0", "-5", "inf", "nan"] {
            #expect(ToastDuration.current(for: short, arguments: ["-ui-testing", "-ui-toast-seconds", value]) == .seconds(2.5))
            #expect(ToastDuration.current(for: long, arguments: ["-ui-testing", "-ui-toast-seconds", value]) == .seconds(4))
        }
        #expect(ToastDuration.current(for: short, arguments: ["-ui-testing", "-ui-toast-seconds"]) == .seconds(2.5))
    }

    @Test("A notice with Desfazer stays 5 s, 20 s with VoiceOver, unless -ui-testing and a valid -ui-toast-seconds")
    func undoDuration() {
        for (isVoiceOverOn, standard) in [(false, Duration.seconds(5)), (true, .seconds(20))] {
            func undo(_ arguments: [String]) -> Duration {
                ToastDuration.undo(withVoiceOver: isVoiceOverOn, arguments: arguments)
            }
            #expect(undo([]) == standard)
            #expect(undo(["-ui-toast-seconds", "15"]) == standard)
            #if DEBUG
            #expect(undo(["-ui-testing", "-ui-toast-seconds", "15"]) == .seconds(15))
            #else
            #expect(undo(["-ui-testing", "-ui-toast-seconds", "15"]) == standard)
            #endif
            for value in ["", "x", "0", "-5", "inf", "nan"] {
                #expect(undo(["-ui-testing", "-ui-toast-seconds", value]) == standard)
            }
        }
    }

    @Test("VoiceOver reads that the change can be undone")
    func undoAnnouncement() {
        #expect(UndoMessage("Série 2 apagada").announcement == "Série 2 apagada. Dá para desfazer.")
        #expect(UndoMessage("Série 2 copiada abaixo").announcement == "Série 2 copiada abaixo. Dá para desfazer.")
    }
}
