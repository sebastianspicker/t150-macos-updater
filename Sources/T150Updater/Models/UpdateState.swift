import Foundation
import T150Core

enum UpdateStage: Int, CaseIterable {
    case installer, build, connect, backup, review, updating, result

    /// The six steps a person goes through; the result is not a step.
    var number: Int { min(rawValue + 1, 6) }
}

/// What is running right now. nil in the model means idle.
enum Work: Equatable {
    case checkingInstaller, checkingWheel, savingBackups, writing, restarting
}

/// The last thing the app really knows about the wheel, for the status panel.
enum WheelFact: Equatable {
    /// `lost`: known before, but not after a write that did not end as planned.
    case notChecked, lost, notFound, several, unreadable, engineBusy, incomplete
    case normal(version: Int?), recovery(version: Int)
}

/// How a run ended. Each case has its own screen.
enum Ending: Equatable {
    case installed(versionRead: Bool, recordSaved: Bool)
    case alreadyInstalled
    case newerFirmware(version: Int, inRecovery: Bool)
    case incompleteFirmware
    case writeStopped
    case verifiedNotRestarted, verifiedRestartSent

    /// Written and verified, but the wheel has not been seen running normally yet.
    var awaitsRestart: Bool { self == .verifiedNotRestarted || self == .verifiedRestartSent }
}

/// Something stopped and the person has to know. `detail` is the engine's own wording.
struct Problem: Equatable {
    var title: String
    var advice: String
    var detail: String?
    /// The session folder, when its logs help.
    var folder: URL?
}

extension Problem {
    static let onBattery = Problem(title: "This Mac is running on its battery", advice: "Connect the charger, then try again. Nothing was written.")
    static let engineBusy = Problem(title: "An update may still be running", advice: "Keep USB and power connected and do not restart the wheel. Wait a minute, then check again.")

    /// Plain words for each refusal the engine can give. The engine's own text stays available as a detail.
    static func refusal(_ code: String, _ message: String) -> Problem {
        let (title, advice): (String, String) = switch code {
        case "busy": (engineBusy.title, engineBusy.advice)
        case "multiple_devices": ("More than one Thrustmaster device is connected", "Unplug every other Thrustmaster device with its own USB plug, such as a second wheel, pedals or a shifter. Then check again.")
        case "status_unavailable": ("The wheel did not answer", "Unplug the USB cable, connect it again and check once more. If it stays like this, use another USB port.")
        case "recovery_required": ("The wheel is not in recovery mode", "Follow the four steps again. Nothing was written.")
        case "reconnect_required": ("The wheel has to be reconnected first", "An earlier step broke off since you last connected it. Unplug USB, hold L3 and R3, and connect it again. Nothing was written now.")
        case "device_changed": ("The wheel was disconnected or changed", "Follow the four steps again and save new backups. Nothing was written.")
        case "read_failed": ("The wheel could not be read", "Connect it directly to the Mac, follow the four steps again and save new backups. Nothing was written.")
        case "backup_failed": ("The backups could not be saved", "Check the free disk space, then try again. Nothing was written.")
        case "backups_differ": ("The two backups are not the same", "The connection is not reliable enough. Use another USB port without a hub, then try again. Nothing was written.")
        case "baseline_changed": ("The wheel changed since the backups", "Save new backups and try again. Nothing was written.")
        case "session_invalid", "session_used", "attempt_recorded": ("These backups can no longer be used", "Save new backups and try again. Nothing was written now.")
        case "ac_power_required": (onBattery.title, onBattery.advice)
        case "disk_full": ("There is not enough free disk space", "Free at least 100 MB, then save new backups. Nothing was written.")
        case "marker_failed", "log", "persistence", "session_directory": ("The app could not save its records", "Check the free disk space, then save new backups. Nothing was written.")
        case "unsupported_baseline": ("The wheel holds firmware this app does not know", "This can be a firmware from elsewhere, or an update that was interrupted. Nothing was written. The way back is Thrustmaster's own updater on a Windows PC.")
        case "memory", "sleep_assertion": ("macOS would not stay awake for the update", "Close other apps and try again. Nothing was written.")
        case "not_started": ("The app's own tool could not be started", "Nothing was written. Check the free disk space and that the session folder was not moved, then try again.")
        case "no_result": ("The check did not finish", "Check the free disk space and try again. Nothing was written.")
        default: ("The step could not be completed", "Nothing was written. Try again, and keep the session folder if it happens twice.")
        }
        return Problem(title: title, advice: advice, detail: message)
    }

    static func installer(_ error: Error, folder: URL?) -> Problem {
        let wrongFile = switch error as? UpdaterError { case .unsupportedInstaller, .damagedInstaller: true; default: false }
        return Problem(title: wrongFile ? "This file cannot be used" : "The firmware could not be taken out of the file", advice: error.localizedDescription, folder: folder)
    }
}
