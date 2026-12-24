import SwiftUI
import T150Core

enum HelpTopic: String, CaseIterable, Identifiable {
    case start, builds, recoveryMode, stopped, restart, files, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .start: "Before you start"
        case .builds: "The firmware builds"
        case .recoveryMode: "Recovery mode"
        case .stopped: "If an update did not finish"
        case .restart: "If the restart is missing"
        case .files: "Backups and privacy"
        case .about: "About this app"
        }
    }
}

extension UpdateModel {
    /// These pages tell the person to unplug the wheel. While it may be written, they stay closed.
    func holdsBack(_ topic: HelpTopic) -> Bool {
        (stage == .updating || wheel == .engineBusy) && [.recoveryMode, .stopped, .restart].contains(topic)
    }
}

struct HelpView: View {
    @ObservedObject var model: UpdateModel
    @State var topic: HelpTopic
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 0) {
            List(HelpTopic.allCases, selection: Binding(get: { topic }, set: { if let new = $0 { topic = new } })) { Text($0.title).font(Theme.text).padding(.vertical, 2).listRowSeparator(.hidden).tag($0) }
                .listStyle(.plain).scrollContentBackground(.hidden).padding(.top, 16).padding(.horizontal, 6)
                .frame(width: 212).background(Theme.panel)
            Hairline(vertical: true)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(topic.title).font(Theme.title).accessibilityAddTraits(.isHeader)
                        if model.holdsBack(topic) {
                            ProblemView(problem: Problem(title: "Not now: something is working on the wheel",
                                                         advice: "Keep USB and power connected and do not restart the wheel. The steps on this page are shown again when it has ended."), show: model.show)
                        } else { page }
                    }
                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(28)
                }.id(topic)
                Hairline()
                HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction).controlSize(.large) }.padding(.horizontal, 20).frame(height: 56)
            }.background(Theme.page)
        }
        .frame(width: 760, height: 560)
        .onExitCommand { dismiss() }
    }

    private func text(_ value: LocalizedStringKey) -> some View { Text(value).font(Theme.text).wraps() }

    @ViewBuilder private var page: some View {
        switch topic {
        case .start:
            text("The app takes the firmware out of Thrustmaster's own installer and puts it on a T150 over USB. It accepts one file only: **\(FirmwareProfile.reviewed[0].installerName)**, which contains firmware V35.")
            text("It first saves two copies of what is on the wheel. It writes only what differs, checks every byte, and only then restarts the wheel. The part of the memory that starts the wheel is never written.")
            text("What it cannot prevent: a cable that slips out, a power cut, or a forced restart of the Mac while it is writing. The wheel can then hold only part of the firmware. The official way back is Thrustmaster's updater on a Windows PC. Nobody has tested that way after a real power cut yet.")
            Button("Open Thrustmaster's Support Page", action: model.showSupportPage)
        case .builds:
            ForEach(FirmwareProfile.reviewed[0].targets) { target in
                VStack(alignment: .leading, spacing: 3) {
                    Text(target.name).font(Theme.heading).accessibilityAddTraits(.isHeader)
                    Text(target.summary).font(Theme.text).wraps()
                    Text(target.tested).quiet().wraps()
                }
            }
            text("You can switch between these builds in any direction, as long as the wheel holds exactly one of them. The app never installs an older version than the wheel has.")
        case .recoveryMode:
            text("Leave the wheel's power supply connected and set the slide switch on the base to **PS3**. Unplug USB, hold **L3** and **R3** on the base, plug USB in again, and let go.")
            text("In recovery mode the wheel does not turn and its MODE light is off. That is normal.")
            text("To leave recovery mode without installing anything, unplug USB and connect it again without holding L3 or R3. Do that only if no installation was started.")
            Button("Thrustmaster's Guide with Photos (PDF)", action: model.showRecoveryGuide)
        case .stopped:
            text("The wheel may hold only part of the new firmware. The part that starts it was not touched, so it can still go into recovery mode.")
            StepList(steps: [
                "Keep the folder with the backups and logs. Do not rename or change anything in it.",
                "On a Windows PC, install Thrustmaster's driver package for the T150.",
                "Put the wheel into recovery mode there: hold L3 and R3 while you connect USB.",
                "Run Thrustmaster's Firmware Update and install the official firmware.",
            ])
            text("You can unplug the wheel from the Mac once the app is no longer working and you are ready for these steps. The app will not write to this wheel again until its firmware is complete. It cannot put a backup back on the wheel.")
            text("If this does not help, contact Thrustmaster's support. Tell them the step where it stopped and what the wheel does now.")
            HStack {
                Button("Thrustmaster's Guide (PDF)", action: model.showRecoveryGuide)
                Button("Support Page", action: model.showSupportPage)
                Button("Show All Backups", action: model.showAllSessions)
            }
        case .restart:
            text("The new firmware is on the wheel, and every byte was compared. Only the restart is missing or was not seen.")
            StepList(steps: [
                "Wait until the wheel stands still.",
                "Unplug USB and the wheel's power supply, then connect both again without holding L3 or R3.",
                "Let the wheel turn once. If the app shows the button **Check the Wheel**, press it.",
            ])
            text("If you closed the app in between, there is nothing more to do: when the wheel turns once and its MODE light is on, the update is complete. Do not start another update.")
            text("A wheel that was just plugged into a Mac does not always tell its version. The app then says that it starts normally. That is enough, because the firmware was checked before.")
        case .files:
            text("Every session is saved in your Library folder and can be read only by your user account. It holds the two backups, the check after writing, and the logs.")
            text("Nothing is uploaded. There is no account and no usage statistics.")
            text("Do not publish these folders. The backups contain Thrustmaster's firmware, and the logs contain details of your wheel and your user name.")
            Button("Show All Backups", action: model.showAllSessions)
        case .about:
            text("An independent project under the MIT License. It is not affiliated with, endorsed by or supported by Thrustmaster. Thrustmaster and T150 are named only to say which wheel it works with.")
            text("It comes without any warranty. Installing firmware can leave a wheel unusable, and modified firmware can affect the warranty. You use it at your own risk.")
            text("It does not make the wheel work in games on the Mac.")
        }
    }
}
