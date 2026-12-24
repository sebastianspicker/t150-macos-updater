import SwiftUI
import T150Core

/// The window: what is known about the wheel on the left, one task on the right, and the
/// button for that task in a footer that is always visible.
struct ContentView: View {
    @ObservedObject var model: UpdateModel

    var body: some View {
        HStack(spacing: 0) {
            StatusPanel(model: model)
            Hairline(vertical: true)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(model.screenTitle).font(Theme.title).foregroundStyle(model.screenColor).wraps().accessibilityAddTraits(.isHeader)
                            if let intro = model.screenIntro { Text(intro).font(Theme.text).wraps().textSelection(.enabled) }
                        }
                        if let failure = model.startupFailure {
                            Text(failure).font(Theme.text).wraps().textSelection(.enabled)
                        } else {
                            if let problem = model.problem, !problem.title.isEmpty { ProblemView(problem: problem, show: model.show) }
                            screen
                        }
                    }
                    .frame(maxWidth: Theme.measure, alignment: .leading)
                    .padding(.horizontal, 34).padding(.top, 30).padding(.bottom, 26)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // A new screen or a new message starts at the top, where the message is.
                .id("\(model.stage)-\(model.problem?.title ?? "")")
                if model.startupFailure == nil { Hairline(); FooterView(model: model) }
            }
            .background(Theme.page)
        }
        .sheet(item: $model.help) { HelpView(model: model, topic: $0) }
        .alert("Install \(model.target?.name ?? "the firmware") on the wheel now?", isPresented: $model.confirmUpdate) {
            Button("Cancel", role: .cancel) { }.keyboardShortcut(.defaultAction)
            Button("Install") { Task { await model.update() } }
        } message: {
            Text("Leave USB, wheel power and Mac power connected until the app says it is done. The wheel turns by itself at the end. You cannot cancel once writing has started. If power or USB fails during writing, the official way back needs a Windows PC.")
        }
        .onChange(of: model.announcement) { _, text in AccessibilityNotification.Announcement(text).post() }
    }

    @ViewBuilder private var screen: some View {
        switch model.stage {
        case .installer: InstallerView(model: model)
        case .build: BuildView(model: model)
        case .connect: ConnectView(model: model)
        case .backup: BackupView(model: model)
        case .review: ReviewView(model: model)
        case .updating: UpdatingView(model: model)
        case .result: ResultView(model: model)
        }
    }
}

struct FooterView: View {
    @ObservedObject var model: UpdateModel

    var body: some View {
        HStack(spacing: 14) {
            if model.canGoBack { Button("Back", action: model.goBack).controlSize(.large) }
            if model.stage != .result { Text("Step \(model.stage.number) of 6").quiet() }
            Spacer(minLength: 8)
            if let work = model.work {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text(work.text(model.progress)).font(Theme.text)
            } else if let action = model.primaryAction {
                if let hint = action.hint { Text(hint).quiet().multilineTextAlignment(.trailing).wraps() }
                if let second = model.secondaryAction { Button(second.title, action: second.run).controlSize(.large) }
                Button(action.title, action: action.run)
                    .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction).disabled(action.hint != nil)
            }
        }
        .padding(.horizontal, 24).frame(height: 62).background(Theme.page)
    }
}

/// A button in the footer. With a hint it is disabled, and the hint says what is missing.
struct FooterAction {
    let title: String
    var hint: String?
    let run: () -> Void
}

extension Work {
    func text(_ progress: UpdateProgress) -> String {
        switch self {
        case .checkingInstaller: "Checking the installer…"
        case .checkingWheel: "Looking for the wheel…"
        case .savingBackups:
            if case .reading(let copy, let of) = progress { "Saving copy \(copy) of \(of)…" } else { "Saving the backups…" }
        case .writing: "Do not unplug anything"
        case .restarting: "Restarting the wheel. Keep your hands off it."
        }
    }
}

extension UpdateModel {
    var primaryAction: FooterAction? {
        switch stage {
        case .installer: return FooterAction(title: "Choose Installer…", run: chooseInstaller)
        case .build: return FooterAction(title: "Continue", hint: targetReady ? nil : "Tick the boxes to continue") { Task { await self.confirmBuild() } }
        case .connect: return FooterAction(title: "Check the Wheel") { Task { await self.checkWheel() } }
        case .backup: return FooterAction(title: "Save Backups", hint: checklistDone ? nil : "Tick all four boxes to continue") { Task { await self.saveBackups() } }
        case .review: return FooterAction(title: "Install…", hint: backupAcknowledged ? nil : "Tick the box to continue") { if self.canUpdate { self.confirmUpdate = true } }
        case .updating: return nil
        case .result:
            switch ending {
            case .alreadyInstalled: return FooterAction(title: "Choose Another Build", run: changeBuild)
            case .writeStopped, .incompleteFirmware: return FooterAction(title: "What to Do Now") { self.help = .stopped }
            case .verifiedNotRestarted, .verifiedRestartSent: return FooterAction(title: "Check the Wheel") { Task { await self.checkWheel() } }
            default: return FooterAction(title: "Quit") { NSApp.terminate(nil) }
            }
        }
    }
    var secondaryAction: FooterAction? {
        switch (stage, ending) {
        case (.installer, _): FooterAction(title: "Download…", run: downloadInstaller)
        case (.result, .alreadyInstalled): FooterAction(title: "Quit") { NSApp.terminate(nil) }
        default: nil
        }
    }
    var canGoBack: Bool { canChangeBuild && [.connect, .backup, .review].contains(stage) || canAct && stage == .build }
    func goBack() { if stage == .build { returnToInstaller() } else { changeBuild() } }

    /// The help page that fits what is on screen.
    var helpForState: HelpTopic {
        if wheel == .engineBusy { return .start }
        return switch (stage, ending) {
        case (.build, _): .builds
        case (.connect, _), (.backup, _): .recoveryMode
        case (.result, .writeStopped), (.result, .incompleteFirmware): .stopped
        case (.result, .verifiedNotRestarted), (.result, .verifiedRestartSent): .restart
        default: .start
        }
    }

    var announcement: String { [screenTitle, problem?.title, problem?.advice].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ") }

    var screenColor: Color {
        switch ending {
        case .writeStopped, .incompleteFirmware: Theme.stop
        default: .primary
        }
    }

    var screenTitle: String {
        if startupFailure != nil { return "The app cannot start" }
        switch stage {
        case .installer: return "Update your T150 from this Mac"
        case .build: return "Choose the firmware"
        case .connect: return wheel == .engineBusy ? "Leave the wheel connected" : "Put the wheel into recovery mode"
        case .backup: return "Save two backups"
        case .review: return "Ready to install"
        case .updating: return "Installing \(target?.name ?? "the firmware")"
        case .result:
            switch ending {
            case .installed: return "\(target?.name ?? "The firmware") is installed"
            case .alreadyInstalled: return "\(target?.name ?? "This firmware") is already installed"
            case .newerFirmware: return "The wheel has newer firmware"
            case .incompleteFirmware: return "The wheel's firmware is incomplete"
            case .writeStopped: return "The update did not finish"
            case .verifiedNotRestarted: return "Installed, but not restarted yet"
            case .verifiedRestartSent: return "Installed, restart not confirmed"
            case nil: return ""
            }
        }
    }

    var screenIntro: String? {
        guard startupFailure == nil else { return nil }
        switch stage {
        case .installer: return "You need the wheel with its power supply, its USB cable, and this Mac on its charger. You do not have to connect the wheel yet."
        case .build: return "Every build is made on this Mac from the file you chose. You can still change your mind until the installation starts."
        case .connect: return wheel == .engineBusy ? nil : "In this mode the wheel stays still and its MODE light is off. Nothing is written in this step."
        case .backup: return "The app reads the wheel's whole memory twice and compares both copies. Nothing is written in this step."
        case .review: return "Both backups are saved and match. Check the details once more."
        case .updating: return "This normally takes less than a minute. You cannot quit until it is done."
        case .result:
            switch ending {
            case .installed(let versionRead, let recordSaved):
                let seen = versionRead ? "Every byte was checked, and the wheel has restarted and reports V\(target?.version ?? 0)."
                    : "Every byte was checked, and the wheel starts normally. In this mode it does not tell the Mac its version."
                return seen + (recordSaved ? "" : " Only the last note in the session folder could not be saved.")
            case .alreadyInstalled: return "Nothing was written. The backups that showed this are saved."
            case .newerFirmware(let version, _): return "The wheel reports V\(version), and this app installs V\(target?.version ?? 0). It never installs an older version. Nothing was written."
            case .incompleteFirmware: return "An earlier installation was probably interrupted. This app cannot repair that, and it has not written anything now."
            case .writeStopped: return "The wheel may hold only part of the new firmware. The part that starts it was not touched."
            case .verifiedNotRestarted: return "The new firmware is on the wheel and every byte was checked. Only the restart is missing."
            case .verifiedRestartSent: return "The new firmware is on the wheel and every byte was checked. The wheel was told to restart, but did not report back in time."
            case nil: return nil
            }
        }
    }
}
