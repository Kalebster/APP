import UIKit

/// Takes the place of the delegate SwiftUI gives to one of UIKit's controllers, for what SwiftUI has no way to say:
/// a subclass answers the few messages it is there for, and every other goes on to SwiftUI's own (`system`).
@MainActor
class SystemDelegateStandIn: NSObject {
    /// SwiftUI's own. Read off the main actor only by the two questions of the Objective-C runtime below, which
    /// UIKit asks on the main thread.
    nonisolated(unsafe) weak var system: (any NSObjectProtocol)?

    nonisolated override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || system?.responds(to: selector) == true
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        system
    }
}
