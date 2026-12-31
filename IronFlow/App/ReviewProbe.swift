#if DEBUG
import Foundation
import SwiftData

/// Only in the branch prova-revisao: writes to a file what happened to the finished sessions, so the tests can tell
/// whether one was lost or came twice. Launched with `-ui-testing -ui-review-log <path>`.
@MainActor
enum ReviewProbe {
    static let path: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-ui-testing"),
              let index = arguments.firstIndex(of: "-ui-review-log"),
              arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }()

    static func note(_ line: String) {
        guard let path, let data = (line + "\n").data(using: .utf8) else { return }
        if let handle = FileHandle(forWritingAtPath: path) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: path, contents: data)
        }
    }

    /// Every finished session, as the store has it now.
    static func dump(_ context: ModelContext) {
        guard path != nil else { return }
        do {
            let sessions = try context.fetch(FetchDescriptor<Session>())
            let sets = try context.fetch(FetchDescriptor<SetLog>())
            var count: [UUID: Int] = [:]
            var loose = 0
            for log in sets {
                if let id = log.sessionExercise?.session?.id { count[id, default: 0] += 1 } else { loose += 1 }
            }
            note("INICIO")
            for session in sessions {
                let kind = session.endedAt == nil ? "ABERTA" : "FEITA"
                note("\(kind)|\(session.id.uuidString)|\(session.startedAt.timeIntervalSince1970)|\(count[session.id] ?? 0)")
            }
            note("SOLTAS|\(loose)")
            note("FIM")
        } catch {
            note("ERRO|\(error)")
        }
    }
}
#endif
