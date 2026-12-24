#if DEBUG
import UIKit

/// Temporary, only on the branch prova-falhas-27: which animation the test tool still counts as running.
/// XCTest counts UIKit's animations inside the app (XCTAnimationsIdleNotifier) and waits for the count to be
/// zero. Every start and stop it counts is written down with who asked for it. Only reads.
enum IdleCountProbe {
    private struct Event {
        let what: String
        let state: UInt
        let addresses: [UInt]
        let time: Double
    }
    private final class Seen {
        weak var object: NSObject?
        var starts = 0
        var stops = 0
        var text = ""
        var addresses: [UInt] = []
    }
    nonisolated(unsafe) private static var events: [Event] = []
    nonisolated(unsafe) private static var seen: [UInt: Seen] = [:]
    nonisolated(unsafe) private static var current: UInt = 0
    nonisolated(unsafe) private static var starts = 0
    nonisolated(unsafe) private static var stops = 0
    nonisolated(unsafe) private static var isWatching = false
    nonisolated(unsafe) private static var found = "sem XCTAnimationsIdleNotifier"
    private static let lock = NSRecursiveLock()

    /// The test tool's library may arrive after the app starts: looked for until it is there.
    @MainActor
    static func watch() {
        watchStates()
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
            guard let notifier = NSClassFromString("XCTAnimationsIdleNotifier") else { return }
            timer.invalidate()
            var hooked: [String] = []
            for name in ["animationDidStart", "animationDidStop"] {
                let selector = NSSelectorFromString(name)
                let method = class_getClassMethod(notifier, selector) ?? class_getInstanceMethod(notifier, selector)
                guard let method, method_getNumberOfArguments(method) == 2 else { continue }
                typealias Function = @convention(c) (AnyObject, Selector) -> Void
                let original = unsafeBitCast(method_getImplementation(method), to: Function.self)
                let isStart = name == "animationDidStart"
                let block: @convention(block) (AnyObject) -> Void = { object in
                    note(isStart ? "XCT começa" : "XCT acaba", state: current, counts: isStart ? 1 : -1)
                    original(object, selector)
                }
                method_setImplementation(method, imp_implementationWithBlock(block))
                hooked.append(name + (class_getClassMethod(notifier, selector) != nil ? " (classe)" : ""))
            }
            found = "ligado em: " + hooked.joined(separator: ", ") + " às \(CACurrentMediaTime())"
            isWatching = true
        }
    }

    private static func watchStates() {
        guard let state = NSClassFromString("UIViewAnimationState") else { found += "; sem UIViewAnimationState"; return }
        for name in ["animationDidStart:", "animationDidStop:finished:", "sendDelegateAnimationDidStop:finished:"] {
            let selector = NSSelectorFromString(name)
            guard let method = class_getInstanceMethod(state, selector) else { continue }
            if method_getNumberOfArguments(method) == 3 {
                typealias Function = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
                let original = unsafeBitCast(method_getImplementation(method), to: Function.self)
                let block: @convention(block) (AnyObject, AnyObject?) -> Void = { object, first in
                    inside(object, name) { original(object, selector, first) }
                }
                method_setImplementation(method, imp_implementationWithBlock(block))
            } else if method_getNumberOfArguments(method) == 4 {
                typealias Function = @convention(c) (AnyObject, Selector, AnyObject?, UInt) -> Void
                let original = unsafeBitCast(method_getImplementation(method), to: Function.self)
                let block: @convention(block) (AnyObject, AnyObject?, UInt) -> Void = { object, first, second in
                    inside(object, name) { original(object, selector, first, second) }
                }
                method_setImplementation(method, imp_implementationWithBlock(block))
            }
        }
    }

    private static func inside(_ object: AnyObject, _ name: String, _ body: () -> Void) {
        let key = UInt(bitPattern: Unmanaged.passUnretained(object).toOpaque())
        lock.lock()
        let before = current
        current = key
        if seen[key]?.object !== object { seen[key] = nil }
        if seen[key] == nil {
            let new = Seen()
            new.object = object as? NSObject
            new.text = "\(object)"
            seen[key] = new
        }
        lock.unlock()
        note(name, state: key, counts: 0)
        body()
        current = before
    }

    private static func note(_ what: String, state: UInt, counts: Int) {
        let addresses = Thread.callStackReturnAddresses.dropFirst(2).prefix(26).map { $0.uintValue }
        lock.lock()
        defer { lock.unlock() }
        if counts > 0 { starts += 1 } else if counts < 0 { stops += 1 }
        if let item = seen[state] {
            if counts > 0 { item.starts += 1; item.addresses = addresses } else if counts < 0 { item.stops += 1 }
        }
        events.append(Event(what: what, state: state, addresses: addresses, time: CACurrentMediaTime()))
        if events.count > 3000 { events.removeFirst(1000) }
    }

    private static func symbols(_ addresses: [UInt]) -> String {
        addresses.map { address in
            var info = Dl_info()
            guard let pointer = UnsafeRawPointer(bitPattern: address), dladdr(pointer, &info) != 0, let name = info.dli_sname else {
                return "?"
            }
            return String(cString: name)
        }.joined(separator: " < ")
    }

    /// What the test tool still counts. With `isStuck`, also each of the last starts and stops.
    @MainActor
    static func text(isStuck: Bool, ivars: (AnyObject) -> Void, put: (String) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        put("CONTA \(found); começos \(starts), fins \(stops), diferença \(starts - stops), agora \(CACurrentMediaTime())")
        if let notifier = NSClassFromString("XCTAnimationsIdleNotifier") {
            let selector = NSSelectorFromString("isAnimationInProgress")
            if let method = class_getClassMethod(notifier, selector) {
                typealias Function = @convention(c) (AnyObject, Selector) -> Bool
                put("CONTA em movimento: \(unsafeBitCast(method_getImplementation(method), to: Function.self)(notifier, selector))")
            }
        }
        for (key, item) in seen where item.starts > item.stops {
            put("SEM FIM \(String(key, radix: 16)) começos \(item.starts) fins \(item.stops) vivo \(item.object != nil) \(item.text)")
            put("    de \(symbols(item.addresses))")
            if let object = item.object { ivars(object) }
        }
        guard isStuck else { return }
        for event in events.suffix(90) {
            put(String(format: "EVENTO %.3f ", event.time) + "\(event.what) \(String(event.state, radix: 16)) \(symbols(event.addresses))")
        }
    }
}
#endif
