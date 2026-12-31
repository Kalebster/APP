import Darwin
import OSLog
import QuartzCore
import SwiftUI

/// The moments the app must keep fast, as signpost intervals of the category "performance", which
/// Instruments shows in every build: the Início and the Histórico from the tap on their tab to the frame
/// that shows them (the Início with its indicators read again), the Histórico filtered and the calendar's
/// year from the tap that asks for them to the frame that shows them, and the ✓ of a set and each keystroke in a
/// set's field to the frame that shows them. An interval ends at the first frame after its work, so it
/// holds the drawing too. The opening is an event at the first frame of the Início.
///
/// In an interface test of a Debug build launched with `-ui-perf`, each duration is also written to the
/// log, with the opening (from the start of the process) and the scrolling of the Início and the
/// Histórico, watched frame by frame: the time frames came late and the time scrolled; with
/// `-ui-perf-empty`, the names end in " (sem dados)". The CI job
/// "Desempenho com 3 anos" reads them from the simulator's log (`ci/performance.py`). Nothing here reads
/// or writes data, and nothing personal is logged: only the moment's name and its durations.
@MainActor
enum PerformanceTrace {
    enum Moment: CaseIterable {
        case home
        case history
        /// "Mostrar N treinos" of "Filtrar treinos", or the ✕ of its strip, to the frame of the Histórico with
        /// the filter on or off.
        case historyFilter
        /// "Ano" of the calendar to the frame of the twelve months.
        case year
        case check
        case keystroke

        /// The name in the log and in the CI's table.
        var name: String {
            switch self {
            case .home: "Início"
            case .history: "Histórico"
            case .historyFilter: "Histórico (filtro)"
            case .year: "Ano"
            case .check: "✓"
            case .keystroke: "Tecla"
            }
        }
    }

    private static let signposter = OSSignposter(subsystem: AppLog.subsystem, category: "performance")
    private static let logger = Logger(subsystem: AppLog.subsystem, category: "performance")
    /// A moment started: its signpost interval and when it started.
    private struct Started: @unchecked Sendable {
        // The interval's state is only read on the main actor, where it was made.
        let state: OSSignpostIntervalState
        let start: ContinuousClock.Instant
    }

    /// The moments started and not ended yet.
    private static var started: [Moment: Started] = [:]
    private static var hasOpened = false
    /// The scrolling being watched.
    private static var scrolling: ScrollWatch?

    /// Whether the durations go to the log: only in an interface test launched with `-ui-perf`. The
    /// opening is not logged in a launch that writes ready-made data first (`-ui-seed`).
    private static let isReporting: Bool = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-ui-testing") && arguments.contains("-ui-perf")
        #else
        return false
        #endif
    }()

    /// Added to the names in the log when the test goes through the same moments without data first
    /// (`-ui-perf-empty`): what the simulator and the Debug build take by themselves, on the same machine.
    private static let nameSuffix: String = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-ui-perf-empty") ? " (sem dados)" : ""
        #else
        return ""
        #endif
    }()

    // MARK: - Intervals

    /// Starts `moment` now; one started before and not ended is dropped.
    static func begin(_ moment: Moment) {
        if let earlier = started[moment] {
            endInterval(moment, earlier.state)
        }
        started[moment] = Started(state: beginInterval(moment), start: .now)
    }

    /// Ends `moment` at the next frame, if it was started.
    static func endAtNextFrame(_ moment: Moment) {
        guard let interval = started.removeValue(forKey: moment) else { return }
        FrameTicker.once {
            endInterval(moment, interval.state)
            report("Medição|\(moment.name)\(nameSuffix)|\(milliseconds(interval.start.duration(to: .now)))")
        }
    }

    /// From now to the next frame: the ✓ of a set, a keystroke.
    static func measureToNextFrame(_ moment: Moment) {
        begin(moment)
        endAtNextFrame(moment)
    }

    /// The first frame of the Início after the app opened; later calls do nothing.
    static func opened() {
        guard !hasOpened else { return }
        hasOpened = true
        FrameTicker.once {
            signposter.emitEvent("Abertura")
            guard isReporting, !ProcessInfo.processInfo.arguments.contains("-ui-seed"), let start = processStart else { return }
            report("Medição|Abertura\(nameSuffix)|\(milliseconds(Date().timeIntervalSince(start)))")
        }
    }

    // MARK: - Parts

    /// Runs `work` and, in an interface test with `-ui-perf`, writes the time it took to the log as
    /// "Medição|<part>|<milliseconds>", the part named with " · " ("Histórico · Desde o começo"): a read
    /// that takes part in a moment, shown apart in the CI's table, without a limit.
    static func part<T>(_ name: String, _ work: () throws -> T) rethrows -> T {
        guard isReporting else { return try work() }
        let start = ContinuousClock.now
        defer { report("Medição|\(name)\(nameSuffix)|\(milliseconds(start.duration(to: .now)))") }
        return try work()
    }

    /// Calls `action` at the next frame, only in an interface test with `-ui-perf`: to measure apart, once
    /// a moment has ended, the reads that take part in it.
    static func atNextFrameWhenReporting(_ action: @escaping @MainActor () -> Void) {
        guard isReporting else { return }
        FrameTicker.once(action)
    }

    // MARK: - Review (only in the branch prova-revisao)

    private static var marks: [String: ContinuousClock.Instant] = [:]

    static func mark(_ name: String) {
        guard isReporting else { return }
        marks[name] = .now
    }

    static func markEndsAtNextFrame(_ name: String, as shown: String? = nil) {
        guard isReporting, let start = marks.removeValue(forKey: name) else { return }
        FrameTicker.once {
            report("Medição|\(shown ?? name)\(nameSuffix)|\(milliseconds(start.duration(to: .now)))")
        }
    }

    static func say(_ line: String) {
        report(line)
    }

    /// The time since the process started, for the parts of the opening.
    static func sinceStart(_ name: String) {
        guard isReporting, !ProcessInfo.processInfo.arguments.contains("-ui-seed"), let start = processStart else { return }
        report("Medição|\(name)\(nameSuffix)|\(milliseconds(Date().timeIntervalSince(start)))")
    }

    // MARK: - Scrolling

    /// Watches the frames while a scroll view of `screen` scrolls, from when it starts moving to when it
    /// stops; only in an interface test with `-ui-perf`.
    static func scrollPhaseChanged(on screen: String, from old: ScrollPhase, to new: ScrollPhase) {
        guard isReporting else { return }
        if old == .idle, new != .idle {
            scrolling?.stop()
            let watch = ScrollWatch()
            watch.start()
            scrolling = watch
        } else if new == .idle, let watch = scrolling {
            scrolling = nil
            guard let result = watch.stop() else { return }
            report("Rolagem|\(screen)\(nameSuffix)|\(milliseconds(result.late))|\(milliseconds(result.duration))")
        }
    }

    // MARK: - Private

    private static func report(_ line: String) {
        guard isReporting else { return }
        logger.notice("\(line, privacy: .public)")
    }

    private static func milliseconds(_ duration: Duration) -> String {
        let parts = duration.components
        return milliseconds(Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }

    private static func milliseconds(_ seconds: TimeInterval) -> String {
        String(format: "%.1f", seconds * 1_000)
    }

    /// When the process started, as the system keeps it.
    private static var processStart: Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let result = name.withUnsafeMutableBufferPointer { buffer in
            sysctl(buffer.baseAddress, u_int(buffer.count), &info, &size, nil, 0)
        }
        guard result == 0 else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000)
    }

    // Signpost names must be static text.
    private static func beginInterval(_ moment: Moment) -> OSSignpostIntervalState {
        switch moment {
        case .home: signposter.beginInterval("Início")
        case .history: signposter.beginInterval("Histórico")
        case .historyFilter: signposter.beginInterval("Histórico (filtro)")
        case .year: signposter.beginInterval("Ano")
        case .check: signposter.beginInterval("✓")
        case .keystroke: signposter.beginInterval("Tecla")
        }
    }

    private static func endInterval(_ moment: Moment, _ state: OSSignpostIntervalState) {
        switch moment {
        case .home: signposter.endInterval("Início", state)
        case .history: signposter.endInterval("Histórico", state)
        case .historyFilter: signposter.endInterval("Histórico (filtro)", state)
        case .year: signposter.endInterval("Ano", state)
        case .check: signposter.endInterval("✓", state)
        case .keystroke: signposter.endInterval("Tecla", state)
        }
    }
}

/// Calls back at each frame of the screen until stopped, or once.
@MainActor
private final class FrameTicker: NSObject {
    private var link: CADisplayLink?
    private let onFrame: @MainActor (CADisplayLink) -> Void
    private var isOnce = false

    init(onFrame: @escaping @MainActor (CADisplayLink) -> Void) {
        self.onFrame = onFrame
    }

    /// Calls `action` once, at the next frame: after the work of this turn of the main thread and its drawing.
    static func once(_ action: @escaping @MainActor () -> Void) {
        let ticker = FrameTicker { _ in action() }
        ticker.isOnce = true
        ticker.start()
    }

    /// The display link keeps the ticker until it is stopped.
    func start() {
        let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func frame(_ link: CADisplayLink) {
        if isOnce {
            stop()
        }
        onFrame(link)
    }
}

/// The frames of one scrolling: the time they came later than the screen's pace (a frame more than half a
/// frame late counts its delay) and the time between the first and the last.
@MainActor
private final class ScrollWatch {
    private var ticker: FrameTicker?
    private var first: CFTimeInterval?
    private var last: CFTimeInterval?
    private var late: CFTimeInterval = 0

    func start() {
        let ticker = FrameTicker { [weak self] link in self?.frame(link) }
        self.ticker = ticker
        ticker.start()
    }

    private func frame(_ link: CADisplayLink) {
        if let last {
            let delta = link.timestamp - last
            if delta > link.duration * 1.5 {
                late += delta - link.duration
            }
        } else {
            first = link.timestamp
        }
        last = link.timestamp
    }

    /// Stops watching: the time late and the time scrolled, in seconds; `nil` with fewer than two frames.
    @discardableResult
    func stop() -> (late: TimeInterval, duration: TimeInterval)? {
        ticker?.stop()
        ticker = nil
        guard let first, let last, last > first else { return nil }
        return (late, last - first)
    }
}
