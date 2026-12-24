/// The phase a running engine operation is in, read from the log it writes. For display
/// only: nothing is decided from it. Any line order it does not know is just `working`.
public enum UpdateProgress: Equatable, Sendable {
    case working
    /// Saving the backups: which of the two complete reads is running.
    case reading(copy: Int, of: Int)
    /// The third read, compared with the backups before anything is written.
    case comparing
    /// `of` is the number of separate areas in the plan, not of sectors.
    case writing(part: Int, of: Int)
    /// The complete read after writing.
    case verifying

    private static let read = "read_stream_trigger=", writeEnable = "program_control=40/0d "

    public static func prepare(log: String) -> UpdateProgress {
        let reads = count(read, in: log)
        return (1...2).contains(reads) ? .reading(copy: reads, of: 2) : .working
    }

    public static func apply(log: String, runs: Int) -> UpdateProgress {
        let reads = count(read, in: log), writes = count(writeEnable, in: log)
        switch (reads, writes) {
        case (1, 0): return .comparing
        case (1, 1...max(runs, 1)) where runs > 0: return .writing(part: writes, of: runs)
        // A read that failed after writing is repeated once.
        case (2...3, runs) where runs > 0: return .verifying
        default: return .working
        }
    }

    private static func count(_ prefix: String, in log: String) -> Int {
        log.split(separator: "\n").reduce(0) { $0 + ($1.hasPrefix(prefix) ? 1 : 0) }
    }
}
