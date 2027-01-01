import Foundation

/// Only in prova-correcoes: what the app does, with the time, for the log of the CI.
enum ProvaLog {
    static func write(_ text: String) {
        let line = String(format: "%.3f ", Date().timeIntervalSince1970) + text + "\n"
        try? FileManager.default.createDirectory(atPath: "/tmp/ironflow-prova", withIntermediateDirectories: true)
        let path = "/tmp/ironflow-prova/app.log"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: URL(fileURLWithPath: path))
        }
    }
}
