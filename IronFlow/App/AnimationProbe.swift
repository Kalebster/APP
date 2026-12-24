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
#endif
