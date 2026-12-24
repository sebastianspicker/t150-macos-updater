import SwiftUI
import T150Core

struct InstallerView: View {
    @ObservedObject var model: UpdateModel
    private let file = FirmwareProfile.reviewed[0]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let unfinished = model.unfinished { UnfinishedView(model: model, update: unfinished) }
            VStack(alignment: .leading, spacing: 14) {
                StepList(steps: [
                    "Download **\(file.installerName)** from Thrustmaster (51 MB). It is made for Windows. You never run it.",
                    "Choose the file here. The app takes only the wheel's firmware out of it.",
                ])
                Button("Open Thrustmaster's support page instead", action: model.showSupportPage).buttonStyle(.link).font(Theme.text).padding(.leading, 28)
            }
            Hairline()
            VStack(alignment: .leading, spacing: 16) {
                fact("Stutter in Assetto Corsa Competizione on the PS5?", "In the next step you can choose a build for that. It helped on the one wheel it was tried on.")
                fact("Before you start", "If power or USB fails while the app is writing, the official way back needs a Windows PC. Know where you could borrow one.")
                fact("Other versions", "Only this one file is accepted. A newer Thrustmaster installer needs a newer version of this app.")
            }
        }
    }
    private func fact(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Theme.heading).accessibilityAddTraits(.isHeader)
            Text(text).font(Theme.text).wraps()
        }
    }
}

/// Shown at the start when an earlier update began writing and never finished.
struct UnfinishedView: View {
    @ObservedObject var model: UpdateModel
    let update: UnfinishedUpdate
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 18)).foregroundStyle(Theme.caution).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(update.verified ? "An earlier update was not restarted" : "An earlier update did not finish").font(Theme.heading).accessibilityAddTraits(.isHeader)
                Text(update.verified
                    ? "The firmware was installed and checked, but the restart was not confirmed. If that was only a moment ago, leave everything connected for two minutes. If the wheel turns once when you plug it in and its MODE light comes on, the update is complete and you can hide this."
                    : "If that was only a moment ago, it may still be running: leave everything connected for two minutes. The backups from before that update are saved.")
                    .font(Theme.text).wraps()
                HStack {
                    Button("What to Do") { model.help = update.verified ? .restart : .stopped }
                    Button("Show Backups") { model.show(update.folder) }
                    Button("Do Not Show Again", action: model.dismissUnfinished)
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.caution.opacity(0.10)))
    }
}
