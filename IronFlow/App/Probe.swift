import QuartzCore
import SwiftUI
import UIKit

/// Temporary, only on the branch prova-respostas, never merged: the app as it was before the corrections, the Início made
/// slow on purpose, and what each gesture and each frame of the list did, written to /tmp of the Mac.
enum Probe {
    static let arguments = ProcessInfo.processInfo.arguments
    static let isOld = arguments.contains("-probe-old")
    static let isMarginAtOnce = isOld || arguments.contains("-probe-margin-at-once")
    static let isMarginFrameByFrame = !arguments.contains("-probe-margin-state")
    static let marginHeight: CGFloat = isOld ? 16 : 50
    static let isSlowHome = arguments.contains("-probe-slow-home")

    static func has(_ name: String) -> Bool { arguments.contains("-probe-" + name) }

    static func write(_ line: String, to file: String) {
        guard let handle = fopen("/tmp/iron-\(file).txt", "a") else { return }
        fputs(line + "\n", handle)
        fclose(handle)
    }
}

/// Every change of the place of the list on top while a keyboard comes and goes: "ms|on screen|decided|bottom inset".
@MainActor
final class FrameProbe: NSObject {
    static let shared = FrameProbe()
    private weak var list: UIScrollView?
    private var last = ""
    private var everyFrameUntil = 0.0
    private var link: CADisplayLink?

    static func startIfAsked() {
        guard Probe.arguments.contains("-probe-frames") else { return }
        let center = NotificationCenter.default
        center.addObserver(shared, selector: #selector(opens), name: UIResponder.keyboardWillShowNotification, object: nil)
        center.addObserver(shared, selector: #selector(closes), name: UIResponder.keyboardWillHideNotification, object: nil)
        followTheListIfAsked()
    }

    static func followTheListIfAsked() {
        guard Probe.has("scroll") else { return }
        Task { @MainActor in
            while true {
                try? await Task.sleep(for: .milliseconds(300))
                let top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first.flatMap(topList)
                if top !== shared.list {
                    shared.list = top
                    Probe.write("TECLADO lista \(shared.now)", to: "frames")
                }
                shared.startLink()
            }
        }
    }

    @objc private func opens() { mark("abre") }
    @objc private func closes() { mark("fecha") }

    private func mark(_ name: String) {
        Probe.write("TECLADO \(name) \(now)", to: "frames")
        everyFrameUntil = CACurrentMediaTime() + 0.9
        list = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first.flatMap(Self.topList)
        startLink()
    }

    private func startLink() {
        guard link == nil else { return }
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    private var now: Int { Int(CACurrentMediaTime() * 1000) }

    @objc private func tick() {
        guard let list else { return }
        let shown = list.layer.presentation()?.bounds.origin.y ?? list.contentOffset.y
        let text = String(format: "%.1f|%.1f|%.1f|%.1f%@", shown, list.contentOffset.y, list.adjustedContentInset.bottom, list.contentSize.height, list.isDragging ? "d" : "")
        guard text != last || CACurrentMediaTime() < everyFrameUntil else { return }
        last = text
        Probe.write("\(now)|\(text)", to: "frames")
    }

    private static func topList(of view: UIView) -> UIScrollView? {
        for child in view.subviews.reversed() where !child.isHidden {
            if let found = topList(of: child) { return found }
        }
        if let list = view as? UIScrollView, list.bounds.height > 400, list.bounds.width > 300 { return list }
        return nil
    }
}

extension View {
    @ViewBuilder
    func probeIf<Changed: View>(_ name: String, _ change: (Self) -> Changed) -> some View {
        if Probe.has(name) { change(self) } else { self }
    }

    @ViewBuilder
    func probeUnless<Changed: View>(_ name: String, _ change: (Self) -> Changed) -> some View {
        if Probe.has(name) { self } else { change(self) }
    }
}
