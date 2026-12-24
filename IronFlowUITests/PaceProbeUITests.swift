import XCTest

/// Temporary, only on the branch prova-respostas, never merged: how long `swipeUp` and `swipeDown` keep the finger on
/// the Início, beside the same 200 points as a drag, at a few velocities.
final class PaceProbeUITests: IronFlowUITestCase {
    @MainActor
    func testPace() throws {
        let app = launchOnHome()
        func mark(_ name: String) {
            guard let file = fopen("/tmp/iron-gestures.txt", "a") else { return print("sem arquivo") }
            fputs("RITMO|\(name)\n", file)
            fclose(file)
        }
        for _ in 0..<4 {
            mark("swipeUp")
            app.swipeUp()
            mark("swipeDown")
            app.swipeDown()
        }
        for value in [0, 400, 600, 800, 1000, 1200, 1500, 2000] as [Double] {
            let velocity = value == 0 ? XCUIGestureVelocity.default : XCUIGestureVelocity(rawValue: value)
            for _ in 0..<3 {
                for (y, distance) in [(640, -200), (380, 200)] as [(CGFloat, CGFloat)] {
                    mark("arrasto \(Int(value))")
                    let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 201, dy: y))
                    start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)), withVelocity: velocity, thenHoldForDuration: 0)
                }
            }
        }
    }
}
