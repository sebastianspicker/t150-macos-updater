import Darwin
import Foundation

/// What the app tells the user after an update attempt stopped. The engine's own
/// statement about the flash comes first; its durable session markers decide when there
/// is no readable result. Which call threw is never used.
public enum UpdateOutcome: Equatable, Sendable {
    case notWritten, writeMayHaveStarted, verifiedNotRestarted, verifiedRestartSent

    /// - flash: `flash` of the last readable result: "unchanged", "uncertain", "verified" or
    ///   "unknown", which leaves the decision to what apply said and to the markers.
    /// - applyVerified: apply returned ok for the selected target (full readback matched).
    /// - markers: nil when the update folder is no longer where the app left it.
    /// - restartIssued: finish's reported flag, nil when finish gave no readable result.
    public static func after(flash: String?, applyVerified: Bool, markers: SessionMarkers?,
                             restartIssued: Bool?) -> UpdateOutcome {
        if flash == "uncertain" { return .writeMayHaveStarted }
        if flash == "unchanged" && !applyVerified { return .notWritten }
        if applyVerified || flash == "verified" || markers?.applied == true {
            // The marker is saved just before the reset, so without a result it counts as sent.
            return restartIssued ?? markers?.restartStarted ?? true ? .verifiedRestartSent : .verifiedNotRestarted
        }
        guard let markers else { return .writeMayHaveStarted }
        return markers.applyStarted ? .writeMayHaveStarted : .notWritten
    }
}

/// The files the engine leaves in an update folder. Their names are also used in
/// Native/t150_engine.c.
public struct SessionMarkers: Equatable, Sendable {
    public var applyStarted, applied, restartStarted, finished: Bool

    /// nil unless the prepared folder itself is there: only then does a missing marker mean anything.
    public static func read(_ folder: URL) -> SessionMarkers? {
        func exists(_ name: String) -> Bool? {
            var information = stat()
            if lstat(folder.appendingPathComponent(name).path, &information) == 0 { return true }
            return errno == ENOENT ? false : nil
        }
        guard exists("manifest.json") == true, let applyStarted = exists("apply-started"), let applied = exists("applied"),
              let restartStarted = exists("restart-started"), let finished = exists("finished") else { return nil }
        return SessionMarkers(applyStarted: applyStarted, applied: applied, restartStarted: restartStarted, finished: finished)
    }
}

/// An update that began writing and never finished, found again when the app starts.
public struct UnfinishedUpdate: Equatable, Sendable {
    public let folder: URL
    /// The new firmware was read back and matched; only the restart was not confirmed.
    public let verified: Bool

    /// The update that began writing last decides; a finished one settles the matter. The date is
    /// that of the engine's own start marker: opening a folder in Finder can change the folder's date.
    public static func newest(in sessions: URL) -> UnfinishedUpdate? {
        let files = FileManager.default
        func children(_ folder: URL) -> [URL] {
            (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        }
        let started = children(sessions).flatMap(children)
            .filter { $0.lastPathComponent.hasPrefix("Update-") }
            .compactMap { folder -> (URL, SessionMarkers, Date)? in
                guard let markers = SessionMarkers.read(folder), markers.applyStarted else { return nil }
                let date = (try? files.attributesOfItem(atPath: folder.appendingPathComponent("apply-started").path)[.modificationDate]) as? Date
                return (folder, markers, date ?? .distantPast)
            }
        guard let last = started.max(by: { $0.2 < $1.2 }), !last.1.finished else { return nil }
        return UnfinishedUpdate(folder: last.0, verified: last.1.applied)
    }
}
