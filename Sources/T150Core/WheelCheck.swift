/// What a `status` answer from the engine means for the next step. Decided from the
/// result code, state name, product id and version together; an answer that does not
/// add up is never treated as a wheel that is ready.
public enum WheelCheck: Equatable, Sendable {
    /// Another engine process holds the lock. It may be writing right now.
    case engineBusy
    /// No Thrustmaster USB device is connected.
    case notFound
    /// More than one is connected, so the engine did not talk to any of them.
    case severalDevices
    /// A device answered in a way this app does not know.
    case unreadable
    /// The wheel runs normally. The version is nil until a host has initialized it.
    case enterRecovery(version: Int?)
    case readyForBackup(version: Int)
    case newerFirmware(version: Int, inRecovery: Bool)
    /// The page with the version is erased: a write broke off before it was complete.
    case incompleteFirmware
    /// After a verified write: the wheel starts normally, or not (yet). A wheel that was
    /// plugged in again on a Mac runs normally without reporting its version.
    case confirmed(versionRead: Bool), notConfirmed

    static let recoveryProduct = 0xb676, normalProduct = 0xb677, uninitializedProduct = 0xb65d
    static let erasedVersion = 0xffff

    public static func after(ok: Bool, code: String, state: String?, pid: Int?, version: Int?,
                             targetVersion: Int, awaitingRestart: Bool) -> WheelCheck {
        if code == "busy" { return .engineBusy }
        if state == "multiple_devices" { return .severalDevices }
        guard ok else { return .unreadable }
        if state == "disconnected" { return .notFound }
        switch (state, pid, version) {
        case ("normal", normalProduct, let version?):
            if awaitingRestart { return version == targetVersion ? .confirmed(versionRead: true) : .notConfirmed }
            return version > targetVersion ? .newerFirmware(version: version, inRecovery: false) : .enterRecovery(version: version)
        case ("normal", uninitializedProduct, _):
            return awaitingRestart ? .confirmed(versionRead: false) : .enterRecovery(version: nil)
        case ("recovery", recoveryProduct, let version?):
            if version == erasedVersion || version == 0 { return .incompleteFirmware }
            if awaitingRestart { return .notConfirmed }
            return version > targetVersion ? .newerFirmware(version: version, inRecovery: true) : .readyForBackup(version: version)
        default:
            return .unreadable
        }
    }
}
