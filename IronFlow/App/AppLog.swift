/// The app's own subsystem in the system's log, the same for every `Logger` and signpost. The CI reads the
/// measures of the performance test by this name (`.github/workflows/ios-ci.yml`, "Read the measures").
enum AppLog {
    static let subsystem = "br.com.fiolift.app"
}
