import Darwin
import Foundation

/// When the app is killed during an import, the unpacked vendor files stay behind, about 120 MB.
/// They are the only thing the app ever removes from a session: `Sessions/<UUID>/Import`.
public enum LeftoverImports {
    /// Call this before a new import can start, so that a running one is never in the list.
    public static func find(in sessions: URL) -> [URL] {
        func names(_ folder: URL) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }
        return names(sessions).map { sessions.appendingPathComponent($0, isDirectory: true) }
            // The listed name decides: a file system that ignores case would also find "import".
            .filter { names($0).contains("Import") }
            .map { $0.appendingPathComponent("Import", isDirectory: true) }
            .filter { isLeftover($0, in: sessions) }
    }

    /// Everything else is refused. Each step has to be a real folder of this user, never a link.
    public static func isLeftover(_ folder: URL, in sessions: URL) -> Bool {
        let session = folder.deletingLastPathComponent()
        return sessions.lastPathComponent == "Sessions" && folder.lastPathComponent == "Import"
            && UUID(uuidString: session.lastPathComponent) != nil
            && session.deletingLastPathComponent().path == sessions.path
            && [sessions, session, folder].allSatisfy(isOwnFolder)
    }

    /// Each folder is checked again right before it is removed.
    public static func remove(_ folders: [URL], in sessions: URL, using delete: (URL) throws -> Void) {
        for folder in folders where isLeftover(folder, in: sessions) { try? delete(folder) }
    }

    private static func isOwnFolder(_ folder: URL) -> Bool {
        var information = stat()
        return lstat(folder.path, &information) == 0 && information.st_mode & S_IFMT == S_IFDIR && information.st_uid == getuid()
    }
}
