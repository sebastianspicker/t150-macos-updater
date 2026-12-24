import AppKit
import SwiftUI
import T150Core

/// The whole update flow. The views only read it and call its actions; every gate is
/// checked here again before anything happens.
@MainActor
final class UpdateModel: ObservableObject {
    @Published private(set) var stage: UpdateStage = .installer
    @Published private(set) var work: Work?
    @Published private(set) var progress: UpdateProgress = .working
    @Published private(set) var ending: Ending?
    @Published private(set) var problem: Problem?
    @Published private(set) var wheel: WheelFact = .notChecked
    @Published private(set) var onMainsPower = true
    @Published private(set) var firmware: ImportedFirmware?
    @Published private(set) var target: FirmwareTarget?
    @Published private(set) var plan: [EngineResult.Run] = []
    /// The folder with two saved, matching backups. The engine's artifacts are single-use,
    /// so every attempt gets a new one inside the import session.
    @Published private(set) var backups: URL?
    @Published private(set) var startupFailure: String?
    @Published private(set) var unfinished: UnfinishedUpdate?

    // What the person confirms. Each one is a gate below.
    @Published var secured = false
    @Published var powerConnected = false
    @Published var ps3 = false
    @Published var stableUSB = false
    @Published var modifiedAcknowledged = false {
        didSet { if !modifiedAcknowledged { experimentalAcknowledged = false } }
    }
    /// Second, separate opt-in for experimental targets (`requiresDoubleOptIn`).
    @Published var experimentalAcknowledged = false
    @Published var backupAcknowledged = false
    @Published var confirmUpdate = false
    @Published var help: HelpTopic?

    let base: URL
    private let services: UpdateServices
    private var instanceLock: InstanceLock?
    private var activity: NSObjectProtocol?
    /// The engine profile the saved backups were prepared for.
    private var preparedProfile: String?

    init(services: UpdateServices = UpdateServices()) {
        self.services = services
        var folder = services.supportFolder
        do {
            try PrivateFiles.createDirectory(folder)
            // The engine refuses every symbolic link in a path, for example a moved home folder.
            if let real = realpath(folder.path, nil) {
                folder = URL(fileURLWithPath: String(cString: real), isDirectory: true); free(real)
            }
            instanceLock = try InstanceLock(url: folder.appendingPathComponent("gui.lock"))
            try PrivateFiles.createDirectory(folder.appendingPathComponent("Sessions", isDirectory: true))
        } catch { startupFailure = error.localizedDescription }
        base = folder
        onMainsPower = services.isOnAC()
        if startupFailure == nil, let found = UnfinishedUpdate.newest(in: sessions), !FileManager.default.fileExists(atPath: dismissal(of: found).path) {
            unfinished = found
        }
        if startupFailure == nil { removeLeftoverImports() }
    }

    /// The list is made here, before an import can start; only the removal runs in the background.
    private func removeLeftoverImports() {
        let sessions = sessions, leftovers = LeftoverImports.find(in: sessions), delete = services.removeFolder
        guard !leftovers.isEmpty else { return }
        Task.detached(priority: .utility) { LeftoverImports.remove(leftovers, in: sessions, using: delete) }
    }

    // MARK: Gates

    var busy: Bool { work != nil }
    var canAct: Bool { !busy && startupFailure == nil }
    var checklistDone: Bool { secured && powerConnected && ps3 && stableUSB }
    /// Official: always. Modified: the modified-firmware acknowledgement. Experimental:
    /// that one and the separate experimental acknowledgement, both ticked for this target.
    var targetReady: Bool {
        guard let target else { return false }
        if target.isOfficial { return true }
        return modifiedAcknowledged && (!target.requiresDoubleOptIn || experimentalAcknowledged)
    }
    var canSaveBackups: Bool { canAct && stage == .backup && checklistDone && targetReady && firmware != nil }
    var canUpdate: Bool {
        canAct && stage == .review && checklistDone && targetReady && backupAcknowledged
            && backups != nil && preparedProfile != nil && preparedProfile == target?.identifier
    }
    /// The build can change until writing starts, and again when nothing had to be written.
    var canChangeBuild: Bool {
        guard canAct, firmware != nil else { return false }
        switch stage {
        case .build, .connect, .backup, .review: return true
        case .result: return ending == .alreadyInstalled
        case .installer, .updating: return false
        }
    }
    /// After a write that stopped or was not confirmed, this run offers no new update.
    var canChooseInstaller: Bool {
        guard canAct, stage != .updating else { return false }
        if let ending { return ending != .writeStopped && !ending.awaitsRestart }
        return true
    }

    // MARK: Installer and build

    func chooseInstaller() {
        guard canChooseInstaller else { return }
        let panel = NSOpenPanel()
        panel.title = "Choose the Thrustmaster installer"
        panel.message = "Choose \(FirmwareProfile.reviewed[0].installerName). It is only read, never run."
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let selected = panel.url else { return }
        Task { await importInstaller(selected) }
    }

    func importInstaller(_ selected: URL) async {
        guard canChooseInstaller else { return }
        let session = sessions.appendingPathComponent(UUID().uuidString, isDirectory: true)
        firmware = nil; target = nil; ending = nil; wheel = .notChecked
        discardAttempt()
        modifiedAcknowledged = false
        secured = false; powerConnected = false; ps3 = false; stableUSB = false
        stage = .installer
        begin(.checkingInstaller)
        let run = services.importInstaller
        do {
            let imported = try await Task.detached(priority: .userInitiated) { try run(selected, session) }.value
            firmware = imported
            target = imported.profile.targets.first
            stage = .build
            end()
        } catch {
            let kept = FileManager.default.fileExists(atPath: session.path) ? session : nil
            stop(.installer(error, folder: kept))
        }
    }

    func selectTarget(_ identifier: String) {
        guard canChangeBuild, stage == .build, identifier != target?.identifier,
              let selected = firmware?.profile.targets.first(where: { $0.identifier == identifier }) else { return }
        target = selected; modifiedAcknowledged = false; problem = nil
    }

    /// Back to the build choice. Prepared backups stay on disk but are not used for an
    /// update any more: the next attempt acknowledges, saves and compares again.
    func changeBuild() {
        guard canChangeBuild else { return }
        if stage == .review || stage == .result { discardAttempt(); modifiedAcknowledged = false }
        // The wheel may be unplugged and its switch moved in between, so these are asked again.
        secured = false; powerConnected = false; ps3 = false; stableUSB = false
        ending = nil; problem = nil; stage = .build
    }

    func returnToInstaller() {
        guard canAct, stage == .build else { return }
        problem = nil; stage = .installer
    }

    func confirmBuild() async {
        guard canAct, stage == .build, targetReady else { return }
        stage = .connect
        await checkWheel()
    }

    // MARK: Wheel

    func checkWheel() async {
        let awaiting = ending?.awaitsRestart == true
        guard canAct, let firmware, let target, stage == .connect || stage == .backup || awaiting else { return }
        begin(.checkingWheel)
        do {
            let result = try await engine("status", firmware.session)
            let check = WheelCheck.after(ok: result.ok, code: result.code, state: result.state, pid: result.device?.pid,
                                         version: result.device?.applicationVersion, targetVersion: target.version, awaitingRestart: awaiting)
            end()
            switch check {
            case .engineBusy: wheel = .engineBusy; problem = .engineBusy
            case .notFound:
                wheel = .notFound
                problem = Problem(title: "No wheel found", advice: "Check the wheel's power supply and its USB cable, then check again.")
            case .severalDevices: wheel = .several; problem = .refusal("multiple_devices", result.message)
            case .unreadable: wheel = .unreadable; problem = .refusal("status_unavailable", result.message)
            // After this run wrote to the wheel, that is a stopped write and offers no new update.
            case .incompleteFirmware: wheel = .incomplete; finish(awaiting ? .writeStopped : .incompleteFirmware)
            case .enterRecovery(let version): wheel = .normal(version: version); stage = .connect
            case .readyForBackup(let version): wheel = .recovery(version: version); stage = .backup
            case .newerFirmware(let version, let inRecovery):
                wheel = inRecovery ? .recovery(version: version) : .normal(version: version)
                finish(.newerFirmware(version: version, inRecovery: inRecovery))
            case .confirmed(let versionRead):
                wheel = .normal(version: versionRead ? target.version : nil)
                finish(.installed(versionRead: versionRead, recordSaved: true))
                settle()
            case .notConfirmed:
                let version = result.device?.applicationVersion
                wheel = result.state == "recovery" ? .recovery(version: version ?? 0) : .normal(version: version)
                problem = Problem(title: "The restart is not confirmed yet", advice: "Unplug USB, connect it again without holding L3 and R3, and let the wheel turn once. Then check again. Do not start another update.")
            }
        } catch {
            // This check never writes, but an update before it did, so do not say that nothing was written.
            stop(awaiting ? Problem(title: "The check did not finish", advice: "Check the free disk space, then check again. Do not start another update.", detail: error.localizedDescription)
                          : problem(for: error))
        }
    }

    func refreshPower() { onMainsPower = services.isOnAC() }

    // MARK: Backups

    func saveBackups() async {
        guard canSaveBackups, let firmware, let target else { return }
        refreshPower()
        guard onMainsPower else { problem = .onBattery; return }
        discardAttempt()
        let folder = firmware.session.appendingPathComponent("Update-\(UUID().uuidString)", isDirectory: true)
        do { try PrivateFiles.createDirectory(folder) } catch { problem = .refusal("persistence", error.localizedDescription); return }
        begin(.savingBackups)
        let follower = follow(folder.appendingPathComponent("prepare.log")) { UpdateProgress.prepare(log: $0) }
        defer { follower.cancel() }
        do {
            let result = try await engine("prepare", folder, ["--firmware", firmware.decodedFile.path, "--profile", target.identifier])
            if !result.ok, result.code == "already_current" {
                try requireProfile(result, target)
                backups = folder
                end(); finish(.alreadyInstalled); return
            }
            if !result.ok, result.code == "application_incomplete" { wheel = .incomplete; end(); finish(.incompleteFirmware); return }
            guard result.ok else { throw EngineRefusal(code: result.state == "multiple_devices" ? "multiple_devices" : result.code, message: result.message) }
            try requireProfile(result, target)
            plan = result.plan ?? []; backups = folder; preparedProfile = result.profile
            stage = .review
            end()
        } catch { stopBeforeWrite(error) }
    }

    // MARK: Update

    func update() async {
        guard canUpdate, let target, let attempt = backups, let firmware else { return }
        refreshPower()
        guard onMainsPower else { problem = .onBattery; return }
        stage = .updating
        begin(.writing)
        let runs = plan.count
        let follower = follow(attempt.appendingPathComponent("apply.log")) { UpdateProgress.apply(log: $0, runs: runs) }
        defer { follower.cancel() }
        var applyVerified = false
        var flash: String?          // of the last readable result
        var restartIssued: Bool?    // finish's own report; nil when it gave no readable result
        do {
            let applied = try await engine("apply", attempt, ["--confirm-program"])
            flash = statedFlash(applied, target)
            guard applied.ok else { throw EngineRefusal(code: applied.code, message: applied.message) }
            try requireProfile(applied, target)
            applyVerified = true
            follower.cancel()
            work = .restarting; progress = .working
            let finished = try await engine("finish", attempt, ["--confirm-restart"])
            flash = statedFlash(finished, target); restartIssued = finished.restartIssued
            // Seen running with the new version. A record that could not be saved does not change that.
            let running = finished.restartIssued == true && flash == "verified" && finished.state == "normal"
                && finished.device?.pid == 0xb677 && finished.device?.applicationVersion == target.version
            guard running else { throw EngineRefusal(code: finished.code, message: finished.message) }
            try requireProfile(finished, target)
            wheel = .normal(version: target.version)
            end(); finish(.installed(versionRead: true, recordSaved: finished.ok))
            if !finished.ok { settle() }
        } catch {
            let code = (error as? EngineRefusal)?.code
            wheel = code == "busy" ? .engineBusy : .lost
            // A tool that never ran changed nothing: neither the flash nor the restart.
            if code == "not_started" { if applyVerified { restartIssued = false } else { flash = "unchanged" } }
            switch UpdateOutcome.after(flash: flash, applyVerified: applyVerified, markers: SessionMarkers.read(attempt), restartIssued: restartIssued) {
            case .notWritten: stopBeforeWrite(error)
            case .writeMayHaveStarted: stopAfterWrite(.writeStopped, error, firmware.session)
            case .verifiedNotRestarted: stopAfterWrite(.verifiedNotRestarted, error, firmware.session)
            case .verifiedRestartSent: stopAfterWrite(.verifiedRestartSent, error, firmware.session)
            }
        }
    }

    // MARK: Folders and links

    var sessions: URL { base.appendingPathComponent("Sessions", isDirectory: true) }
    func showBackups() { if let folder = backups ?? firmware?.session { NSWorkspace.shared.open(folder) } }
    func show(_ folder: URL) { NSWorkspace.shared.open(folder) }
    func showAllSessions() { NSWorkspace.shared.open(sessions) }
    func downloadInstaller() { NSWorkspace.shared.open(FirmwareProfile.installerURL) }
    func showSupportPage() { NSWorkspace.shared.open(FirmwareProfile.supportURL) }
    func showRecoveryGuide() { NSWorkspace.shared.open(FirmwareProfile.recoveryURL) }

    func dismissUnfinished() {
        guard let unfinished else { return }
        try? PrivateFiles.writeNew(Data(), to: dismissal(of: unfinished))
        self.unfinished = nil
    }
    /// An empty file next to the sessions; nothing inside a session is ever changed.
    private func dismissal(of update: UnfinishedUpdate) -> URL {
        base.appendingPathComponent("dismissed-" + update.folder.lastPathComponent)
    }

    /// The app itself saw this update complete, so the next start does not bring it up again.
    private func settle() {
        guard let backups else { return }
        try? PrivateFiles.writeNew(Data(), to: base.appendingPathComponent("dismissed-" + backups.lastPathComponent))
    }

    // MARK: Internals

    /// "verified" counts only for the selected build. For any other one, nothing is proven.
    private func statedFlash(_ result: EngineResult, _ target: FirmwareTarget) -> String? {
        result.flash == "verified" && result.profile != target.identifier ? "uncertain" : result.flash
    }

    private func engine(_ operation: String, _ session: URL, _ extra: [String] = []) async throws -> EngineResult {
        let run = services.engine
        return try await Task.detached { try run(operation, session, extra) }.value
    }

    private func requireProfile(_ result: EngineResult, _ target: FirmwareTarget) throws {
        guard result.profile == target.identifier else {
            throw EngineRefusal(code: "wrong_profile", message: "The device tool reported another build than the selected one.")
        }
    }

    /// Reads the engine's log now and then, only to show the phase.
    private func follow(_ log: URL, _ read: @escaping @Sendable (String) -> UpdateProgress) -> Task<Void, Never> {
        progress = .working
        return Task { [weak self] in
            while !Task.isCancelled {
                let text = await Task.detached { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }.value
                guard !Task.isCancelled, let self else { return }
                let phase = read(text)
                if phase != self.progress { self.progress = phase }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }

    private func begin(_ next: Work) {
        work = next; problem = nil; progress = .working
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled, .idleDisplaySleepDisabled], reason: "T150 firmware verification and update")
    }
    private func end() {
        if let activity { ProcessInfo.processInfo.endActivity(activity); self.activity = nil }
        work = nil
    }
    private func finish(_ result: Ending) {
        ending = result; stage = .result; problem = nil
        if case .installed = result { unfinished = nil } // A complete update settles an earlier one.
    }
    private func stop(_ reason: Problem) { end(); problem = reason }

    private func problem(for error: Error) -> Problem {
        if let refusal = error as? EngineRefusal { return .refusal(refusal.code, refusal.message) }
        return Problem(title: "The step could not be completed", advice: error.localizedDescription)
    }

    private func discardAttempt() {
        backups = nil; preparedProfile = nil; plan = []; backupAcknowledged = false; confirmUpdate = false
    }

    /// Nothing was written. The prepared attempt is spent; a retry starts with new backups,
    /// and what may have caused the stop has to be confirmed again.
    private func stopBeforeWrite(_ error: Error) {
        discardAttempt()
        powerConnected = false; ps3 = false; stableUSB = false
        let reason = problem(for: error)
        let reconnect = ["recovery_required", "reconnect_required", "device_changed", "read_failed", "multiple_devices", "busy"]
        if let refusal = error as? EngineRefusal, reconnect.contains(refusal.code) {
            wheel = refusal.code == "busy" ? .engineBusy : .notChecked
            stage = .connect
        } else { stage = .backup }
        stop(reason)
    }

    private func stopAfterWrite(_ result: Ending, _ error: Error, _ session: URL) {
        end(); finish(result)
        let busy = (error as? EngineRefusal)?.code == "busy"
        problem = Problem(title: busy ? Problem.engineBusy.title : "", advice: busy ? Problem.engineBusy.advice : "", detail: error.localizedDescription, folder: session)
    }
}
