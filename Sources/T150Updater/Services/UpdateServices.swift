import Foundation
import T150Core

/// Everything the update flow needs from outside, so that the flow can be tested
/// without a wheel, an installer or the real support folder.
struct UpdateServices: Sendable {
    var importInstaller: @Sendable (_ installer: URL, _ session: URL) throws -> ImportedFirmware = {
        try InstallerImporter.inspect(installer: $0, session: $1, unshield: EngineClient.tool("unshield"))
    }
    var engine: @Sendable (_ operation: String, _ session: URL, _ extra: [String]) throws -> EngineResult = {
        try EngineClient.run($0, session: $1, extra: $2)
    }
    /// Only ever called for what LeftoverImports accepts.
    var removeFolder: @Sendable (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }
    var isOnAC: @Sendable () -> Bool = { PowerState.isOnAC }
    var supportFolder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/T150 Firmware Updater", isDirectory: true)
}
