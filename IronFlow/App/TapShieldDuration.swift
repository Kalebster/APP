import Foundation

/// How long the place of a button that left the screen takes no touch (`RepeatedTapShield`).
enum TapShieldDuration {
    /// Longer than the two taps of a double tap are apart, and too short to be noticed.
    static let standard: Duration = .seconds(0.5)

    /// 0,5 s, or, in a Debug build launched for interface tests, the seconds given with
    /// `-ui-tap-shield-seconds <s>`: a test hook, so a test on a slow machine can tap elsewhere while the
    /// place is still protected. The app as people use it always has 0,5 s.
    static func current(arguments: [String] = ProcessInfo.processInfo.arguments) -> Duration {
        #if DEBUG
        if arguments.contains("-ui-testing"),
           let index = arguments.firstIndex(of: "-ui-tap-shield-seconds"),
           arguments.indices.contains(index + 1),
           let seconds = Double(arguments[index + 1]),
           seconds.isFinite, seconds > 0 {
            return .seconds(seconds)
        }
        #endif
        return standard
    }
}
