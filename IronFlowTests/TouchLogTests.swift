#if DEBUG
import Testing
import UIKit
@testable import IronFlow

/// The recorder of the interface tests' touches only looks: it holds, delays and takes nothing.
@MainActor
struct TouchLogTests {
    @Test("Holds, delays and cancels no touch, and neither waits for nor stops another recognizer")
    func onlyLooks() {
        let recorder = TouchRecorder.make()
        #expect(!recorder.cancelsTouchesInView)
        #expect(!recorder.delaysTouchesBegan)
        #expect(!recorder.delaysTouchesEnded)
        for other in [UITapGestureRecognizer(), UIPanGestureRecognizer(), UILongPressGestureRecognizer()] {
            #expect(!recorder.canPrevent(other))
            #expect(!recorder.canBePrevented(by: other))
            #expect(!recorder.shouldRequireFailure(of: other))
            #expect(!recorder.shouldBeRequiredToFail(by: other))
        }
    }

    @Test("A window has one recorder, however many times it becomes the key one")
    func oncePerWindow() {
        let view = UIView()
        TouchLog.watch(view)
        TouchLog.watch(view)
        #expect((view.gestureRecognizers ?? []).filter { $0 is TouchRecorder }.count == 1)
    }

    @Test("The line the CI reads")
    func line() {
        #expect(TouchLog.line(phase: "began", point: CGPoint(x: 120.4, y: 339.6), delay: 0.0384, target: "UIView") == "Toque|began|120|340|38|UIView")
    }
}
#endif
