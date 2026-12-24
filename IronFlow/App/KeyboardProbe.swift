import Foundation

/// Temporary, only on the branch prova-teclado, never merged: the margin above the keyboard while typing, to measure
/// where the field ends up with each value (`-probe-keyboard-margin 40`).
enum KeyboardProbe {
    static let margin: CGFloat = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-probe-keyboard-margin"), index + 1 < arguments.count,
              let value = Double(arguments[index + 1]) else { return 16 }
        return value
    }()
}
