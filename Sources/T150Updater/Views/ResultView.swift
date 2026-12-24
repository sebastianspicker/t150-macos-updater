import SwiftUI
import T150Core

/// One screen per ending. Each says what to do next, in order.
struct ResultView: View {
    @ObservedObject var model: UpdateModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            switch model.ending {
            case .installed:
                section("Back to playing", [
                    "Check that the wheel turned once and its MODE light is on.",
                    "Unplug it from the Mac and set the slide switch back: **PS4** for a PS4 or PS5.",
                    "Connect it to your console and drive a few laps before a race that matters.",
                ])
                Text("Keep the backups. They are the firmware your wheel had before. This app does not make the wheel work in games on the Mac.").font(Theme.text).wraps()
                Button("Show Backups in Finder", action: model.showBackups)
            case .alreadyInstalled:
                section("To use the wheel again", leaveRecovery)
            case .newerFirmware(_, let inRecovery):
                if inRecovery { section("To use the wheel again", leaveRecovery) }
            case .writeStopped:
                section("Do this now", [
                    "Leave the wheel's USB and power connected while you read on.",
                    "Do not start another update, and do not restart the wheel to see if it works.",
                    "Keep the backups and logs. Do not rename or move their folder.",
                    "Press **What to Do Now** for the way back. It needs a Windows PC and Thrustmaster's own updater.",
                ])
                evidence
            case .incompleteFirmware:
                section("The way back", [
                    "Use Thrustmaster's own updater on a Windows PC. It can install the official firmware while the wheel is in recovery mode.",
                    "If that does not work, contact Thrustmaster's support and say that the wheel only starts in recovery mode.",
                ])
                Button("Thrustmaster's guide (PDF)", action: model.showRecoveryGuide)
            // Another tool is still working on the wheel: nothing here may suggest unplugging.
            case .verifiedNotRestarted where model.wheel == .engineBusy, .verifiedRestartSent where model.wheel == .engineBusy:
                evidence
            case .verifiedNotRestarted, .verifiedRestartSent:
                section("Finish the restart", [
                    "Keep your hands off the wheel. If it is turning, wait until it stops.",
                    "Unplug USB and the wheel's power supply, wait a moment, and connect both again. Do not hold L3 or R3.",
                    "Let the wheel turn once, then press **Check the Wheel**.",
                ])
                Text("Do not start another update.").font(Theme.heading)
                evidence
            case nil: EmptyView()
            }
        }
    }

    private let leaveRecovery: [LocalizedStringKey] = [
        "Unplug the USB cable and connect it again without holding L3 or R3.",
        "Let the wheel turn once. Its MODE light comes on again.",
        "For a PS4 or PS5, set the slide switch back to **PS4**.",
    ]
    private func section(_ title: String, _ steps: [LocalizedStringKey]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(Theme.heading).accessibilityAddTraits(.isHeader)
            StepList(steps: steps)
        }
    }
    @ViewBuilder private var evidence: some View {
        Button("Show Backups and Logs in Finder", action: model.showBackups)
        if let problem = model.problem, problem.title.isEmpty { TechnicalDetail(problem: Problem(title: "", advice: "", detail: problem.detail), show: model.show) }
    }
}
