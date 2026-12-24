#if DEBUG
import Darwin
import Foundation
import QuartzCore

/// Temporary, only on the branch prova-rolagem-27: while the Início scrolls, what the main thread is doing when
/// no frame came for 30 ms, written to /tmp/iron-stalls.txt of the Mac that runs the simulator.
final class StallProbe: @unchecked Sendable {
    static let shared = StallProbe()

    private static let maxSamples = 600
    private static let maxFrames = 90
    private let frames = UnsafeMutablePointer<UInt>.allocate(capacity: StallProbe.maxSamples * StallProbe.maxFrames)
    private let counts = UnsafeMutablePointer<Int>.allocate(capacity: StallProbe.maxSamples)
    private let times = UnsafeMutablePointer<Double>.allocate(capacity: StallProbe.maxSamples)
    private let offsets = UnsafeMutablePointer<Double>.allocate(capacity: StallProbe.maxSamples)
    private let sampleCount = UnsafeMutablePointer<Int>.allocate(capacity: 1)
    private let lastTick = UnsafeMutablePointer<Double>.allocate(capacity: 1)
    private let offsetNow = UnsafeMutablePointer<Double>.allocate(capacity: 1)
    private var mainThread: thread_t = 0
    private var stackTop: UInt = 0
    private var stackBottom: UInt = 0
    private var started = 0.0
    private var startOffset = 0.0
    private var number = 0
    private var ticks: [String] = []

    var offset: Double {
        get { offsetNow.pointee }
        set { offsetNow.pointee = newValue }
    }

    private init() {
        sampleCount.pointee = 0
        lastTick.pointee = 0
        offsetNow.pointee = 0
    }

    @MainActor
    func begin() {
        if mainThread == 0 {
            mainThread = mach_thread_self()
            stackTop = UInt(bitPattern: pthread_get_stackaddr_np(pthread_self()))
            stackBottom = stackTop - UInt(pthread_get_stacksize_np(pthread_self()))
            let thread = Thread { self.watch() }
            thread.qualityOfService = .userInteractive
            thread.start()
        }
        number += 1
        ticks = []
        sampleCount.pointee = 0
        started = CACurrentMediaTime()
        startOffset = offset
        lastTick.pointee = started
    }

    @MainActor
    func tick(late: Double) {
        let now = CACurrentMediaTime()
        if late > 0 {
            ticks.append(String(format: "    atraso de %.0f ms, visto em %.0f ms, y %.0f", late * 1000, (now - started) * 1000, offset))
        }
        lastTick.pointee = now
    }

    @MainActor
    func end() {
        lastTick.pointee = 0
        usleep(6000)
        var text = String(format: "ROLAGEM %d de %d (%@): y %.0f -> %.0f em %.0f ms\n", number, getpid(),
                          ProcessInfo.processInfo.arguments.contains("-ui-perf-empty") ? "sem dados" : "3 anos",
                          startOffset, offset, (CACurrentMediaTime() - started) * 1000)
        text += ticks.map { $0 + "\n" }.joined()
        for index in 0..<sampleCount.pointee {
            let names = (0..<counts[index]).map { name(of: frames[index * Self.maxFrames + $0]) }
            text += String(format: "  AMOSTRA %.0f ms, y %.0f: ", (times[index] - started) * 1000, offsets[index]) + names.joined(separator: " < ") + "\n"
        }
        guard let file = fopen("/tmp/iron-stalls.txt", "a") else { return }
        fputs(text, file)
        fclose(file)
    }

    private func name(of address: UInt) -> String {
        var info = Dl_info()
        guard dladdr(UnsafeRawPointer(bitPattern: address), &info) != 0 else { return "?" }
        let image = info.dli_fname.map { String(cString: $0).split(separator: "/").last.map(String.init) ?? "?" } ?? "?"
        let symbol = info.dli_sname.map { String(cString: $0) } ?? "?"
        return "\(image)`\(symbol)"
    }

    private func watch() {
        while true {
            usleep(4000)
            let last = lastTick.pointee
            guard last > 0, sampleCount.pointee < Self.maxSamples else { continue }
            let now = CACurrentMediaTime()
            guard now - last > 0.030 else { continue }
            capture(at: now)
        }
    }

    /// Nothing here allocates: the main thread may be stopped holding the lock of the memory.
    private func capture(at time: Double) {
        let index = sampleCount.pointee
        let base = frames + index * Self.maxFrames
        var state = arm_thread_state64_t()
        var size = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        guard thread_suspend(mainThread) == KERN_SUCCESS else { return }
        let result = withUnsafeMutablePointer(to: &state) { pointer in
            pointer.withMemoryRebound(to: natural_t.self, capacity: Int(size)) {
                thread_get_state(mainThread, thread_state_flavor_t(6), $0, &size)
            }
        }
        var count = 0
        if result == KERN_SUCCESS {
            base[0] = UInt(state.__pc)
            base[1] = UInt(state.__lr)
            count = 2
            var frame = UInt(state.__fp)
            while count < Self.maxFrames, frame > stackBottom, frame < stackTop - 16, frame % 8 == 0,
                  let pointer = UnsafePointer<UInt>(bitPattern: frame) {
                let next = pointer[0]
                base[count] = pointer[1]
                count += 1
                guard next > frame else { break }
                frame = next
            }
        }
        thread_resume(mainThread)
        counts[index] = count
        times[index] = time
        offsets[index] = offsetNow.pointee
        sampleCount.pointee = index + 1
    }
}
#endif
