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
        controller.answerer.onTap = {
            provaAba("onTap called")
            onTap()
        }
        provaAba("update isHeld \(isHeld) window \(controller.viewIfLoaded?.window != nil) tabs \(String(describing: controller.tabBarController.map { String(reflecting: type(of: $0)) })) nav \(String(describing: controller.navigationController.map { String(reflecting: type(of: $0)) }))")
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
            provaAba("takeOver window \(viewIfLoaded?.window != nil) tabs \(tabBarController != nil)")
            guard viewIfLoaded?.window != nil, let tabs = tabBarController, tabs.delegate !== answerer else { return }
            // Never one of these after another: only SwiftUI's own is given back.
            if let other = tabs.delegate as? TabBarAnswerer {
                answerer.system = other.system
            } else {
                answerer.system = tabs.delegate
            }
            tabs.delegate = answerer
            self.tabs = tabs
            ProvaPops.start()
            provaAba("took over from \(String(describing: answerer.system.map { String(reflecting: type(of: $0)) })) of \(NSStringFromClass(type(of: tabs)))")
            provaAba("tabBar \(NSStringFromClass(type(of: tabs.tabBar))) its delegate \(String(describing: tabs.tabBar.delegate.map { String(reflecting: type(of: $0)) })) selected \(String(describing: tabs.selectedViewController.map { String(reflecting: type(of: $0)) })) tab \(String(describing: tabs.selectedTab))")
            if let system = answerer.system { provaAba("methods of the delegate: " + ProvaPops.methods(of: object_getClass(system)!)) }
            provaAba("methods of the tab controller: " + ProvaPops.methods(of: type(of: tabs)))
            for seconds in [1.0, 4, 8] {
                Task { @MainActor [weak tabs, weak self] in
                    try? await Task.sleep(for: .seconds(seconds))
                    guard let tabs, let self else { return }
                    provaAba("after \(seconds) s the delegate is ours: \(tabs.delegate === self.answerer)")
                }
            }
        }

        private func giveBack() {
            provaAba("giveBack")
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
        let answer = provaResponds(to: selector)
        provaAba("responds \(NSStringFromSelector(selector)) \(answer)")
        return answer
    }

    nonisolated private func provaResponds(to selector: Selector!) -> Bool {
        guard Self.ownQuestions.contains(selector) else {
            return super.responds(to: selector)
        }
        // The one of the two SwiftUI answers, or the first when it answers neither.
        let answered = Self.ownQuestions.filter { system?.responds(to: $0) == true }
        return answered.isEmpty ? selector == Self.ownQuestions.first : answered.contains(selector)
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelect screen: UIViewController) -> Bool {
        provaAba("shouldSelect asked, same \(screen === tabs.selectedViewController)")
        guard screen !== tabs.selectedViewController else {
            onTap()
            return false
        }
        return systemDelegate?.tabBarController?(tabs, shouldSelect: screen) ?? true
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        provaAba("shouldSelectTab asked, same \(tab === tabs.selectedTab)")
        guard tab !== tabs.selectedTab else {
            onTap()
            return false
        }
        return systemDelegate?.tabBarController?(tabs, shouldSelectTab: tab) ?? true
    }
}

/// Only in the branch prova-correcoes.
nonisolated func provaAba(_ text: String) {
    let url = URL(filePath: "/tmp/ironflow-prova/aba.log")
    try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
    let before = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    try? (before + "\(Date().timeIntervalSince1970) " + text + "\n").write(to: url, atomically: true, encoding: .utf8)
}

/// Only in the branch prova-correcoes: who takes the tab back to its first screen.
@MainActor
enum ProvaPops {
    private static var started = false

    static func methods(of type: AnyClass) -> String {
        var count: UInt32 = 0
        guard let list = class_copyMethodList(type, &count) else { return "-" }
        defer { free(list) }
        return (0..<Int(count)).map { NSStringFromSelector(method_getName(list[$0])) }.joined(separator: " ")
    }

    static func start() {
        guard !started else { return }
        started = true
        for (original, other) in [
            (#selector(UINavigationController.popToRootViewController(animated:)), #selector(UINavigationController.provaPopToRoot(animated:))),
            (#selector(UINavigationController.popToViewController(_:animated:)), #selector(UINavigationController.provaPop(to:animated:))),
            (#selector(UINavigationController.popViewController(animated:)), #selector(UINavigationController.provaPop(animated:))),
            (#selector(UINavigationController.setViewControllers(_:animated:)), #selector(UINavigationController.provaSet(_:animated:))),
        ] {
            guard let first = class_getInstanceMethod(UINavigationController.self, original),
                  let second = class_getInstanceMethod(UINavigationController.self, other) else { continue }
            method_exchangeImplementations(first, second)
        }
    }

    static func stack(_ name: String) {
        provaAba(name)
        for line in Thread.callStackSymbols.dropFirst(2).prefix(32) {
            provaAba("    " + line.split(separator: " ", omittingEmptySubsequences: true).dropFirst().filter { !$0.hasPrefix("0x") }.joined(separator: " "))
        }
    }
}

extension UINavigationController {
    @objc func provaPopToRoot(animated: Bool) -> [UIViewController]? {
        ProvaPops.stack("popToRoot")
        return provaPopToRoot(animated: animated)
    }

    @objc func provaPop(to screen: UIViewController, animated: Bool) -> [UIViewController]? {
        ProvaPops.stack("popTo")
        return provaPop(to: screen, animated: animated)
    }

    @objc func provaPop(animated: Bool) -> UIViewController? {
        ProvaPops.stack("pop")
        return provaPop(animated: animated)
    }

    @objc func provaSet(_ screens: [UIViewController], animated: Bool) {
        ProvaPops.stack("set \(viewControllers.count) -> \(screens.count)")
        provaSet(screens, animated: animated)
    }
}
