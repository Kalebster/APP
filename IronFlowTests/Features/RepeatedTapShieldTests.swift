import CoreGraphics
import Testing
@testable import IronFlow

/// The place of a button that left the screen takes no touch for 0,5 s; only an interface test asks for
/// longer, with -ui-testing and its own argument.
@MainActor
struct RepeatedTapShieldTests {
    @Test("0,5 s unless -ui-testing and a valid -ui-tap-shield-seconds")
    func duration() {
        #expect(TapShieldDuration.standard == .seconds(0.5))
        #expect(TapShieldDuration.current(arguments: []) == .seconds(0.5))
        #expect(TapShieldDuration.current(arguments: ["-ui-tap-shield-seconds", "8"]) == .seconds(0.5))
        #expect(TapShieldDuration.current(arguments: ["-ui-testing"]) == .seconds(0.5))
        #if DEBUG
        #expect(TapShieldDuration.current(arguments: ["-ui-testing", "-ui-tap-shield-seconds", "8"]) == .seconds(8))
        #else
        // The hook is compiled into Debug builds only.
        #expect(TapShieldDuration.current(arguments: ["-ui-testing", "-ui-tap-shield-seconds", "8"]) == .seconds(0.5))
        #endif
        for value in ["", "x", "0", "-5", "inf", "nan"] {
            #expect(TapShieldDuration.current(arguments: ["-ui-testing", "-ui-tap-shield-seconds", value]) == .seconds(0.5))
        }
        #expect(TapShieldDuration.current(arguments: ["-ui-testing", "-ui-tap-shield-seconds"]) == .seconds(0.5))
    }

    @Test("The last button tapped is the one protected, until its own time is over")
    func protectsTheLastButton() throws {
        let shield = RepeatedTapShield()
        #expect(shield.cover == nil)

        shield.protect(CGRect(x: 10, y: 20, width: 44, height: 44))
        let first = try #require(shield.cover)
        #expect(first.area == CGRect(x: 10, y: 20, width: 44, height: 44))

        shield.protect(CGRect(x: 200, y: 20, width: 44, height: 44))
        let second = try #require(shield.cover)
        #expect(second.area.minX == 200)

        shield.release(first.id)
        #expect(shield.cover == second)
        shield.release(second.id)
        #expect(shield.cover == nil)
    }

    @Test("A button without an area protects nothing")
    func ignoresAnEmptyArea() {
        let shield = RepeatedTapShield()
        shield.protect(.zero)
        #expect(shield.cover == nil)
    }
}
