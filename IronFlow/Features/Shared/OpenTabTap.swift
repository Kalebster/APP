import SwiftUI
import UIKit

/// The tap on the tab already open, which the iPhone answers by taking that tab back to its first screen, whatever
/// is typed on the one shown. A screen with something to lose holds that tap (`holdsOpenTabTap`), asks, and goes
/// back itself once answered (`goToFirstScreen`).
@MainActor
final class OpenTabTap {
    fileprivate weak var controller: UIViewController?

    /// Goes where the tap that was held would have gone: the first screen of the tab.
    func goToFirstScreen() {
        controller?.navigationController?.popToRootViewController(animated: true)
    }
}

extension View {
    /// While `isHeld` and this screen is shown, a tap on its tab, already open, only calls `onTap`. The other tabs
    /// open as always, and this screen waits there as it was left.
    func holdsOpenTabTap(_ isHeld: Bool, _ tap: OpenTabTap, onTap: @escaping @MainActor () -> Void) -> some View {
        background {
            OpenTabTapReader(isHeld: isHeld, tap: tap, onTap: onTap)
                .accessibilityHidden(true)
        }
    }
}

/// While the tap is held, answers for the tab bar in the place of SwiftUI: whether the open tab may be tapped is
/// answered here, and everything else goes on to SwiftUI, which takes its place back as soon as the screen leaves.
private struct OpenTabTapReader: UIViewControllerRepresentable {
    let isHeld: Bool
    let tap: OpenTabTap
    let onTap: @MainActor () -> Void

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        tap.controller = controller
        controller.answerer.onTap = onTap
        controller.isHeld = isHeld
    }

    final class Controller: UIViewController {
        let answerer = TabBarAnswerer()
        private weak var tabs: UITabBarController?

        var isHeld = false {
            didSet {
                isHeld ? takeOver() : giveBack()
            }
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            if isHeld {
                takeOver()
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            giveBack()
        }

        private func takeOver() {
            guard viewIfLoaded?.window != nil, let tabs = tabBarController, tabs.delegate !== answerer else { return }
            // Never one of these after another: only SwiftUI's own is given back.
            if let other = tabs.delegate as? TabBarAnswerer {
                answerer.system = other.system
            } else {
                answerer.system = tabs.delegate
            }
            tabs.delegate = answerer
            self.tabs = tabs
        }

        private func giveBack() {
            guard let tabs, tabs.delegate === answerer else { return }
            tabs.delegate = answerer.systemDelegate
        }
    }
}

private final class TabBarAnswerer: SystemDelegateStandIn, UITabBarControllerDelegate {
    var onTap: @MainActor () -> Void = {}
    var systemDelegate: (any UITabBarControllerDelegate)? { system as? any UITabBarControllerDelegate }

    private nonisolated static let ownQuestions = [
        #selector(UITabBarControllerDelegate.tabBarController(_:shouldSelect:)),
        #selector(UITabBarControllerDelegate.tabBarController(_:shouldSelectTab:)),
    ]

    nonisolated override func responds(to selector: Selector!) -> Bool {
        guard Self.ownQuestions.contains(selector) else {
            return super.responds(to: selector)
        }
        // The one of the two SwiftUI answers, or the first when it answers neither.
        let answered = Self.ownQuestions.filter { system?.responds(to: $0) == true }
        return answered.isEmpty ? selector == Self.ownQuestions.first : answered.contains(selector)
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelect screen: UIViewController) -> Bool {
        guard screen !== tabs.selectedViewController else {
            onTap()
            return false
        }
        return systemDelegate?.tabBarController?(tabs, shouldSelect: screen) ?? true
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard tab !== tabs.selectedTab else {
            onTap()
            return false
        }
        return systemDelegate?.tabBarController?(tabs, shouldSelectTab: tab) ?? true
    }
}
