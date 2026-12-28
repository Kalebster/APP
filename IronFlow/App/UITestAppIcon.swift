#if DEBUG
import UIKit

/// Test hook: changes the app's icon in the interface tests (`-ui-testing` and `-ui-app-icon <name>`), for the
/// screenshots of the Home Screen with each one. The app has no screen to choose it yet. "AppIcon" goes back to the
/// one the app comes with. The iPhone says it changed in an alert of its own. Debug builds only.
@MainActor
enum UITestAppIcon {
    static let argument = "-ui-app-icon"

    /// The iPhone only changes the icon of an app on screen: it waits until the app is.
    static func applyIfRequested(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains("-ui-testing"),
              let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return }
        let name = arguments[index + 1]
        Task {
            if UIApplication.shared.applicationState != .active {
                for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification).map({ _ in () }) {
                    break
                }
            }
            do {
                try await UIApplication.shared.setAlternateIconName(name == "AppIcon" ? nil : name)
            } catch {
                assertionFailure("The app has no icon \(name): \(error)")
            }
        }
    }
}
#endif
