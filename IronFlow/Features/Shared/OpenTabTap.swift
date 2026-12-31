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
        provaNote("VOLTA, telas \(controller?.navigationController?.viewControllers.count ?? -1)")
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
            answerer.system = (tabs.delegate as? TabBarAnswerer)?.system ?? tabs.delegate
            let mine = TabBarAnswerer.ownQuestions.map { answerer.system?.responds(to: $0) == true }
            tabs.delegate = answerer
            self.tabs = tabs
            provaNote("ASSUMIU iOS \(UIDevice.current.systemVersion) \(type(of: tabs)) delegate \(String(describing: answerer.system.map { type(of: $0) })) responde tela/aba \(mine) agora \(tabs.delegate === answerer) abas \(tabs.tabs.count) barra \(type(of: tabs.tabBar)) delegate da barra \(String(describing: tabs.tabBar.delegate.map { type(of: $0) })) nav \(String(describing: navigationController.map { type(of: $0) }))")
        }

        private func giveBack() {
            guard let tabs, tabs.delegate === answerer else { return }
            tabs.delegate = answerer.system
            provaNote("DEVOLVEU")
        }
    }
}

private final class TabBarAnswerer: NSObject, UITabBarControllerDelegate {
    /// SwiftUI's own. Read off the main actor only by the two questions of the Objective-C runtime below, which
    /// UIKit asks on the main thread.
    nonisolated(unsafe) weak var system: (any UITabBarControllerDelegate)?
    var onTap: @MainActor () -> Void = {}

    nonisolated static let ownQuestions = [
        #selector(UITabBarControllerDelegate.tabBarController(_:shouldSelect:)),
        #selector(UITabBarControllerDelegate.tabBarController(_:shouldSelectTab:)),
    ]

    nonisolated override func responds(to selector: Selector!) -> Bool {
        guard Self.ownQuestions.contains(selector) else {
            return super.responds(to: selector) || system?.responds(to: selector) == true
        }
        // The one of the two SwiftUI answers, or the first when it answers neither.
        let answered = Self.ownQuestions.filter { system?.responds(to: $0) == true }
        return answered.isEmpty ? selector == Self.ownQuestions.first : answered.contains(selector)
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        provaNote("PASSOU \(selector.map(NSStringFromSelector) ?? "?")")
        return system
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelect screen: UIViewController) -> Bool {
        provaNote("PERGUNTOU tela, aberta \(screen === tabs.selectedViewController)")
        guard screen !== tabs.selectedViewController else {
            onTap()
            return false
        }
        return system?.tabBarController?(tabs, shouldSelect: screen) ?? true
    }

    func tabBarController(_ tabs: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        provaNote("PERGUNTOU aba \(tab.title), aberta \(tab === tabs.selectedTab)")
        guard tab !== tabs.selectedTab else {
            onTap()
            return false
        }
        return system?.tabBarController?(tabs, shouldSelectTab: tab) ?? true
    }
}

/// Only in the branch prova-correcoes.
nonisolated func provaNote(_ line: String) {
    let path = "/tmp/ironflow-prova/aba.log"
    try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
    guard let data = "\(Date().timeIntervalSince1970) \(line)\n".data(using: .utf8) else { return }
    if let handle = FileHandle(forWritingAtPath: path) {
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
        try? handle.close()
    } else {
        FileManager.default.createFile(atPath: path, contents: data)
    }
}
