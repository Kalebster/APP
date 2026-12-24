#if DEBUG
import OSLog
import UIKit

/// Writes to the log every touch that reaches the app's window, in every interface test (`-ui-testing`): when
/// a test taps and nothing happens, it says whether the tap reached the app. The CI reads the lines when a
/// test fails and puts them beside the taps the test made (`ci/touches.py`). Debug builds only.
///
/// It only looks: a recognizer of the window that never recognizes anything, waits for no other and is
/// waited for by none, so no touch is held, delayed or taken from a button, the scrolling or the swipe of a
/// set. Sheets, menus and alerts are in the same window; the keyboard is not, so its keys are not written.
@MainActor
final class TouchLog: NSObject {
    /// The category of the lines, which the CI looks for; long enough for its check that the Release build
    /// does not carry it.
    static let category = "interface-test-touches"

    private static let shared = TouchLog()

    /// Watches each window from the moment it becomes the key one, before it can be touched.
    static func startIfTesting(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains("-ui-testing") else { return }
        NotificationCenter.default.addObserver(
            shared, selector: #selector(windowBecameKey), name: UIWindow.didBecomeKeyNotification, object: nil
        )
    }

    @objc private func windowBecameKey(_ notification: Notification) {
        guard let window = notification.object as? UIWindow else { return }
        Self.watch(window)
    }

    /// Adds the recorder to `view`, once.
    static func watch(_ view: UIView) {
        guard !(view.gestureRecognizers ?? []).contains(where: { $0 is TouchRecorder }) else { return }
        view.addGestureRecognizer(TouchRecorder.make())
    }

    /// "Toque|began|120|340|38|UIView": the phase, the point in the window, how many milliseconds after the
    /// touch was made the app received it (a busy app receives it late), and the kind of view under it. The
    /// time is the line's own.
    static func line(phase: String, point: CGPoint, delay: TimeInterval, target: String) -> String {
        "Toque|\(phase)|\(Int(point.x.rounded()))|\(Int(point.y.rounded()))|\(Int((delay * 1000).rounded()))|\(target)"
    }
}

/// Never recognizes, holds or cancels a touch: it writes down where each one starts and ends.
final class TouchRecorder: UIGestureRecognizer {
    private static let logger = Logger(subsystem: AppLog.subsystem, category: TouchLog.category)

    static func make() -> TouchRecorder {
        let recorder = TouchRecorder(target: nil, action: nil)
        recorder.cancelsTouchesInView = false
        recorder.delaysTouchesBegan = false
        recorder.delaysTouchesEnded = false
        return recorder
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func shouldRequireFailure(of otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func shouldBeRequiredToFail(by otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    private var path: [(Double, CGPoint)] = []

    private func pace(_ touches: Set<UITouch>, ended: Bool = false) {
        guard let touch = touches.first else { return }
        path.append((touch.timestamp, touch.location(in: nil)))
        guard ended, let first = path.first else { return }
        let steps = path.map { String(format: "%.0f:%.0f,%.0f", ($0.0 - first.0) * 1000, $0.1.x, $0.1.y) }.joined(separator: " ")
        Probe.write(String(format: "GESTO|%.0f|%d|", (touch.timestamp - first.0) * 1000, path.count) + steps, to: "gestures")
        path = []
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        pace(touches)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        path = []
        pace(touches)
        write(touches, phase: "began")
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        pace(touches, ended: true)
        write(touches, phase: "ended")
        endWhenOver(event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        write(touches, phase: "cancelled")
        endWhenOver(event)
    }

    private func write(_ touches: Set<UITouch>, phase: String) {
        for touch in touches {
            let line = TouchLog.line(
                phase: phase,
                point: touch.location(in: nil),
                delay: ProcessInfo.processInfo.systemUptime - touch.timestamp,
                target: touch.view.map { String(describing: type(of: $0)) } ?? "nenhuma"
            )
            Self.logger.notice("\(line, privacy: .public)")
        }
    }

    /// Ready for the next touch once every finger has left.
    private func endWhenOver(_ event: UIEvent) {
        let isTouched = (event.touches(for: self) ?? []).contains { $0.phase != .ended && $0.phase != .cancelled }
        if !isTouched {
            state = .failed
        }
    }
}
#endif
