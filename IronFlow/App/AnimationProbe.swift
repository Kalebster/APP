#if DEBUG
import OSLog
import UIKit

/// Temporary, only on the branch prova-falhas-27: every 4 s, writes which layers of the app are animating.
@MainActor
enum AnimationProbe {
    private static let logger = Logger(subsystem: AppLog.subsystem, category: "animation-probe")
    private static var timer: Timer?

    static func start() {
        guard ProcessInfo.processInfo.arguments.contains("-ui-testing") else { return }
        ProbeSwitch.listen()
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { _ in
            MainActor.assumeIsolated { write() }
        }
    }

    private static func write() {
        var lines: [String] = []
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                walk(window.layer, window: window, path: [], lines: &lines)
            }
        }
        logger.notice("Animacao|total|\(lines.count, privacy: .public)")
        for line in lines.sorted(by: { !$0.contains("|match-") && $1.contains("|match-") }).prefix(14) {
            logger.notice("Animacao|\(line, privacy: .public)")
        }
    }

    private static func walk(_ layer: CALayer, window: UIWindow, path: [String], lines: inout [String]) {
        let name = (layer.delegate.map { String(describing: type(of: $0)) } ?? String(describing: type(of: layer))).prefix(46)
        let here = path + [String(name)]
        for key in layer.animationKeys() ?? [] {
            guard let animation = layer.animation(forKey: key) else { continue }
            let keyPath = (animation as? CAPropertyAnimation)?.keyPath ?? "-"
            let frame = layer.convert(layer.bounds, to: window.layer)
            lines.append("\(type(of: window))|\(key)|\(type(of: animation))|\(keyPath)|rep \(animation.repeatCount)|dur \(animation.duration)|\(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))|\(here.suffix(6).joined(separator: ">"))")
        }
        for sublayer in layer.sublayers ?? [] {
            walk(sublayer, window: window, path: here, lines: &lines)
        }
    }
}

/// Asked from outside, with the test stuck: what UIKit and SwiftUI still count as moving. Only reads.
@MainActor
final class ProbeSwitch {
    private static var animators: [(animator: Weak, from: String)] = []
    private struct Weak { weak var value: UIViewPropertyAnimator? }

    static func listen() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterAddObserver(center, nil, { _, _, _, _, _ in
            Task { @MainActor in ProbeSwitch.dump() }
        }, "br.com.fiolift.probe.dump" as CFString, nil, .deliverImmediately)
        watchAnimators()
    }

    private static func watchAnimators() {
        let selector = NSSelectorFromString("startAnimation")
        guard let method = class_getInstanceMethod(UIViewPropertyAnimator.self, selector) else { return }
        typealias Function = @convention(c) (AnyObject, Selector) -> Void
        let original = unsafeBitCast(method_getImplementation(method), to: Function.self)
        let block: @convention(block) @MainActor (AnyObject) -> Void = { object in
            if let animator = object as? UIViewPropertyAnimator {
                let calls = Thread.callStackSymbols.dropFirst(2).prefix(9).map { $0.split(separator: " ", maxSplits: 3).last.map(String.init) ?? "" }
                animators.removeAll { $0.animator.value == nil }
                animators.append((animator: Weak(value: animator), from: calls.joined(separator: " < ")))
            }
            original(object, selector)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    private static var text = ""
    private static func put(_ line: String) { text += String(line.prefix(900)).replacingOccurrences(of: "\n", with: " ") + "\n" }

    private static func dump() {
        text = ""
        put("=== RETRATO \(getpid()) \(Date())")
        for item in animators {
            guard let animator = item.animator.value else { continue }
            put("ANIMADOR \(animator) state \(animator.state.rawValue) running \(animator.isRunning) fração \(animator.fractionComplete) de \(item.from)")
        }
        for name in ["UIViewInProcessAnimationManager", "_UIViewInProcessAnimationManager", "UIViewInProcessAnimationState"] {
            guard let found = NSClassFromString(name) else { put("CLASSE \(name): não existe"); continue }
            for shared in ["sharedManager", "_sharedManager", "shared"] {
                let selector = NSSelectorFromString(shared)
                guard class_getClassMethod(found, selector) != nil,
                      let manager = (found as AnyObject).perform(selector)?.takeUnretainedValue() else { continue }
                put("GERENTE \(name).\(shared): \(manager)")
                ivars(of: manager, depth: 0)
            }
        }
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                put("JANELA \(type(of: window)) \(window.isKeyWindow) \(window.rootViewController.map { "\(type(of: $0))" } ?? "-")")
                hosts(in: window)
            }
        }
        if !hasListedClasses {
            hasListedClasses = true
            var count: UInt32 = 0
            let names = objc_copyImageNames(&count)
            for index in 0..<Int(count) where String(cString: names[index]).contains("XCTAutomationSupport") {
                var classCount: UInt32 = 0
                guard let classes = objc_copyClassNamesForImage(names[index], &classCount) else { continue }
                for position in 0..<Int(classCount) {
                    let name = String(cString: classes[position])
                    guard name.contains("Idle") || name.contains("Animation"), let found = NSClassFromString(name) else { continue }
                    put("XCTEST \(name): " + methods(of: found).joined(separator: " "))
                }
            }
        }
        if let file = fopen("/tmp/iron-dump.txt", "a") {
            fputs(text, file)
            fclose(file)
        }
    }
    private static var hasListedClasses = false

    private static func methods(of type: AnyClass) -> [String] {
        [type, object_getClass(type)].compactMap { $0 }.flatMap { found -> [String] in
            var count: UInt32 = 0
            guard let list = class_copyMethodList(found, &count) else { return [] }
            return (0..<Int(count)).map { NSStringFromSelector(method_getName(list[$0])) }
        }
    }

    /// The object's own variables: objects by their description, numbers by their value.
    private static func ivars(of object: AnyObject, depth: Int) {
        var type: AnyClass? = object_getClass(object)
        while let current = type, current != NSObject.self {
            var count: UInt32 = 0
            guard let list = class_copyIvarList(current, &count) else { break }
            for index in 0..<Int(count) {
                guard let name = ivar_getName(list[index]).map({ String(cString: $0) }),
                      let encoding = ivar_getTypeEncoding(list[index]).map({ String(cString: $0) }) else { continue }
                let address = Unmanaged.passUnretained(object).toOpaque() + ivar_getOffset(list[index])
                let start = String(repeating: "  ", count: depth + 1) + name + " " + encoding + " = "
                if encoding.hasPrefix("@"), !encoding.hasPrefix("@?") {
                    guard let value = object_getIvar(object, list[index]) as AnyObject? else { put(start + "nil"); continue }
                    if let items = value as? [AnyObject] {
                        put(start + "\(items.count) itens")
                        for item in items.prefix(12) { put("      • \(item)"); if depth < 1 { ivars(of: item, depth: depth + 2) } }
                    } else if let table = value as? [AnyHashable: Any] {
                        put(start + "\(table.count) itens")
                        for (key, item) in table.prefix(12) { put("      • \(key): \(item)") }
                    } else {
                        put(start + "\(value)")
                    }
                } else if ["B", "c", "C"].contains(encoding) {
                    put(start + "\(address.load(as: UInt8.self))")
                } else if ["q", "Q"].contains(encoding) {
                    put(start + "\(address.load(as: Int64.self))")
                } else if encoding == "d" {
                    put(start + "\(address.load(as: Double.self))")
                } else if ["i", "I"].contains(encoding) {
                    put(start + "\(address.load(as: Int32.self))")
                } else {
                    put(start + "?")
                }
            }
            free(list)
            type = class_getSuperclass(current)
        }
    }

    /// The SwiftUI hosting views and what their variables say about the next frame.
    private static func hosts(in view: UIView) {
        if String(describing: type(of: view)).contains("HostingView") {
            put("HOSPEDEIRA \(String(describing: type(of: view)).prefix(220)) \(view.convert(view.bounds, to: nil)) janela \(view.window != nil)")
            var mirror: Mirror? = Mirror(reflecting: view)
            while let current = mirror {
                for child in current.children {
                    guard let label = child.label else { continue }
                    let lower = label.lowercased()
                    if ["link", "update", "render", "timer", "anim", "frame"].contains(where: lower.contains) {
                        put("    \(label) = \(String(describing: child.value).prefix(300))")
                        for inner in Mirror(reflecting: child.value).children.prefix(20) {
                            put("        \(inner.label ?? "-") = \(String(describing: inner.value).prefix(200))")
                        }
                    }
                }
                mirror = current.superclassMirror
            }
        }
        for subview in view.subviews { hosts(in: subview) }
    }
}
#endif
