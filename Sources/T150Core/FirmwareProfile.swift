import Foundation
import CryptoKit

/// A compiled native-engine target built from a reviewed installer's decoded image.
/// The engine rebuilds and hash-checks every target independently; this entry only
/// selects which compiled engine profile to request and how to describe it.
public struct FirmwareTarget: Equatable, Sendable, Identifiable {
    public let identifier: String
    public let title: String
    public let version: Int
    public let targetSHA256: String
    /// Experimental targets need a second, separate acknowledgement in addition to
    /// the modified-firmware one before any backup or write step is offered.
    public let requiresDoubleOptIn: Bool
    public let summary: String
    /// Short name for headlines and buttons. `title` is the full technical name.
    public let name: String
    /// One line shown under the name in the build picker.
    public let tagline: String
    /// Where this exact build has run so far. Always visible, never softened.
    public let tested: String
    public let role: Role
    public var id: String { identifier }
    public var isOfficial: Bool { role == .official }

    /// How the build picker presents a target.
    public enum Role: Sendable {
        /// Thrustmaster's image, unchanged.
        case official
        /// A modified build offered next to the official one.
        case modified
        /// The build that fixed the ACC PS5 stutter.
        case recommendedFix
        /// Experimental builds kept for completeness and further testing.
        case extra
    }
}

/// Trust is established by a reviewed app release, never by an editable manifest.
/// Adding a profile also requires a corresponding independent native-engine gate.
public struct FirmwareProfile: Equatable, Sendable {
    public let identifier: String
    public let version: Int
    public let installerName: String
    public let installerSize: Int
    public let installerSHA256: String
    public let driverSHA256: String
    public let wrappedSHA256: String
    public let decodedSHA256: String
    public let firmwareMember: String
    public let driverMember: String
    /// The first target is always the unmodified official image.
    public let targets: [FirmwareTarget]

    public static let reviewed: [FirmwareProfile] = [FirmwareProfile(
        identifier: "t150-lpc11-v35-2026-ttrs-2",
        version: 35,
        installerName: "2026_TTRS_2.exe",
        installerSize: 50_836_032,
        installerSHA256: "fccd2dff4ecebf4a13616d6d7acb836ba668c0d327c1f5bb990947355842bc09",
        driverSHA256: "e2c25fcca27b69588fb7489c6edf5d2245cbd8d6b4287ce9be558f32ccac8fc4",
        wrappedSHA256: "5d1278d27c8edfdcaffc7886b0d2cc4832ac7d112afa3bd645462e88b790202b",
        decodedSHA256: "267e00a01864a217a83fe6b007cda58651c817ad9706e5cc9e517993f14d08d4",
        firmwareMember: "FW_Updater_C64/firmware/T150_LPC11_v35.tmf",
        driverMember: "Drivers_Win10/amd64/tmwbulk.sys",
        targets: [FirmwareTarget(
            identifier: "t150-v35-boot5",
            title: "Official V35",
            version: 35,
            targetSHA256: "37a481796e85d05cf75bafc56bea73fb647b0cfc63270dbb3761d699ee6c5056",
            requiresDoubleOptIn: false,
            summary: "Thrustmaster's firmware V35 from the installer you chose, byte for byte.",
            name: "Official V35",
            tagline: "Thrustmaster's own firmware, unchanged.",
            tested: "Installed on a real wheel with this updater's engine.",
            role: .official
        ), FirmwareTarget(
            identifier: "t150-v35-fixes-boot5",
            title: "V35 + fixes",
            version: 35,
            targetSHA256: "7822b9095ee0ebdf466d7a8cbc4bf1fb332521fac89cefd87a63963e8ac03f34",
            requiresDoubleOptIn: false,
            summary: "Official V35 with six defects repaired. The settings memory no longer overflows, which can lock up the wheel after many setting changes. The wheel restarts after a short power dip instead of hanging. Four checks stop malformed USB and force-feedback commands. It is not meant to change anything on a PlayStation.",
            name: "V35 + fixes",
            tagline: "Official V35 with six defects repaired.",
            tested: "Tested in an emulator only. The same repairs are part of the PS5 stutter fix, which has run on a real wheel.",
            role: .modified
        ), FirmwareTarget(
            identifier: "t150-v35-full-boot5",
            title: "V35 + fixes + PS5 stutter patch (experimental)",
            version: 35,
            targetSHA256: "a4444a06ce5a7dcd5e2afaeab76015b588ee55548613ccb17fc8f3148c29509b",
            requiresDoubleOptIn: true,
            summary: "The first attempt at the stutter. It contains V35 + fixes, adds a frame counter and a timestamp to what the wheel sends a PlayStation, ignores pedal noise, and queues force-feedback commands.",
            name: "PS5 stutter patch (first attempt)",
            tagline: "The first attempt at the stutter. It did not help.",
            tested: "Tried with a PS5 on one real wheel: the stutter stayed the same.",
            role: .extra
        ), FirmwareTarget(
            identifier: "t150-v35-sibrec-boot5",
            title: "V35 + sibling mimic + recorder (experimental)",
            version: 35,
            targetSHA256: "6874dd15c981581325396fe6e595fe46ed73c79b1ae1b9a19f3a7685ff60f9a9",
            requiresDoubleOptIn: true,
            summary: "Half of the PS5 stutter fix: the wheel answers the console with 64-byte packets like Thrustmaster's T300 and T248, but does not answer the T300's feature reports. A recorder counts what the console asks.",
            name: "Sibling mimic",
            tagline: "Only the first half of the PS5 stutter fix.",
            tested: "Tested in an emulator only.",
            role: .extra
        ), FirmwareTarget(
            identifier: "t150-v35-sibrec-feat-boot5",
            title: "V35 + sibling mimic + T300 features + recorder (experimental)",
            version: 35,
            targetSHA256: "e921b91ee581809c2e138be7706864df608efd69e463f1ccde1db206766f6886",
            requiresDoubleOptIn: true,
            summary: "For stutter in Assetto Corsa Competizione on the PS5. In PlayStation mode the wheel answers the console's questions the way Thrustmaster's T300 does: 64-byte replies, and feature reports 0x03, 0x4a and 0x49. It also contains the six repairs of V35 + fixes, and a recorder that counts what the console asks.",
            name: "PS5 stutter fix",
            tagline: "For stutter in Assetto Corsa Competizione on the PS5.",
            tested: "One tester drove several races on a PS5 without stutter. That is one wheel, and nothing was measured.",
            role: .recommendedFix
        ), FirmwareTarget(
            identifier: "t150-v35-sibrec-raw-boot5",
            title: "V35 + sibling mimic + recorder + RAW keepalive (experimental)",
            version: 35,
            targetSHA256: "1e2de4a320788b58ade80b68a3c9c1c32582588343f13df52bd06d61d733128a",
            requiresDoubleOptIn: true,
            summary: "The Sibling mimic build plus one more T300 behaviour: after the console sends the command RAW, the wheel reports every 8 ms even when nothing moves. Only useful if a record shows that the console sends RAW.",
            name: "Sibling mimic + RAW keepalive",
            tagline: "Sibling mimic plus the T300's 8 ms reports.",
            tested: "Tested in an emulator only.",
            role: .extra
        ), FirmwareTarget(
            identifier: "t150-v35-sibrec-feat-raw-boot5",
            title: "V35 + sibling mimic + T300 features + recorder + RAW keepalive (experimental)",
            version: 35,
            targetSHA256: "e934f1e6ce741eab4a0e0e0ed24392348310e70732b251a5fb079ae081932005",
            requiresDoubleOptIn: true,
            summary: "The PS5 stutter fix plus the T300's RAW behaviour: after the console sends the command RAW, the wheel reports every 8 ms even when nothing moves. Only useful if a record shows that the console sends RAW.",
            name: "PS5 stutter fix + RAW keepalive",
            tagline: "The PS5 stutter fix plus the T300's 8 ms reports.",
            tested: "Tested in an emulator only.",
            role: .extra
        )]
    )]

    public static let supportURL = URL(string: "https://support.thrustmaster.com/en/product/t150ffb-en/")!
    /// The one accepted file on Thrustmaster's own server, so that it stays reachable when the
    /// support page moves on to a newer installer. The pinned hash still decides.
    public static let installerURL = URL(string: "https://ts.thrustmaster.com/download/pub/webupdate/T500RS/2026_TTRS_2.exe")!
    public static let recoveryURL = URL(string: "https://ts.thrustmaster.com/download/accessories/Manuals/T150/T150_Bootloader_Method.pdf")!

    /// Only size and hash decide. The name just picks the more helpful message for a refused file.
    public static func identify(_ data: Data, name: String = "") throws -> FirmwareProfile {
        let digest = sha256(data)
        guard let profile = reviewed.first(where: { $0.installerSize == data.count && $0.installerSHA256 == digest }) else {
            if let expected = reviewed.first(where: { $0.installerName == name }) {
                throw UpdaterError.damagedInstaller(name: name, size: data.count, expectedSize: expected.installerSize)
            }
            throw UpdaterError.unsupportedInstaller
        }
        return profile
    }
}

public func sha256(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

public enum UpdaterError: LocalizedError {
    case unsupportedInstaller
    case damagedInstaller(name: String, size: Int, expectedSize: Int)
    case invalid(String)
    case missingTool(String)
    case process(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedInstaller:
            return "This version of the app only knows \(FirmwareProfile.reviewed.map(\.installerName).joined(separator: ", ")). Any other installer is refused, also a newer one and also a renamed one. The wheel has not been touched."
        case .damagedInstaller(let name, let size, let expectedSize):
            let format = { (bytes: Int) in ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file) }
            return size == expectedSize
                ? "This copy of \(name) was changed. Download it again from Thrustmaster. The wheel has not been touched."
                : "This copy of \(name) is not complete (\(format(size)) of \(format(expectedSize))). Download it again from Thrustmaster. The wheel has not been touched."
        case .invalid(let text), .process(let text): return text
        case .missingTool(let name): return "The app is incomplete: its tool \(name) is missing. Install or build the app again."
        }
    }
}
