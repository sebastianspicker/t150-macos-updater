import SwiftUI
import T150Core

struct ConnectView: View {
    @ObservedObject var model: UpdateModel
    var body: some View {
        // While another engine may be writing, nothing here may suggest unplugging.
        if model.wheel != .engineBusy {
            VStack(alignment: .leading, spacing: 20) {
                if case .normal = model.wheel, model.problem == nil {
                    Label("The wheel is connected, but not in recovery mode yet.", systemImage: "info.circle").font(Theme.heading)
                }
                WheelBaseDrawing().frame(maxWidth: .infinity)
                StepList(steps: [
                    "Leave the wheel's power supply connected. Set the slide switch on the base to **PS3**.",
                    "Unplug the wheel's USB cable from the Mac.",
                    "Hold **L3** and **R3** on the base, and plug the USB cable in again while you hold them.",
                    "Let go, then press **Check the Wheel**.",
                ])
                Button("Thrustmaster's guide with photos (PDF)", action: model.showRecoveryGuide).buttonStyle(.link).font(Theme.text).padding(.leading, 28)
            }
        }
    }
}

struct BackupView: View {
    @ObservedObject var model: UpdateModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Checkbox("The wheel is mounted firmly. Hands, cables and other things are clear of it.", isOn: $model.secured)
            Checkbox("The wheel's power supply and the Mac's charger are connected. The Mac's lid stays open.", isOn: $model.powerConnected)
            Checkbox("The slide switch is on PS3, and no other Thrustmaster device is connected.", isOn: $model.ps3)
            Checkbox("The USB cable sits firmly, and I will not touch it until the installation is done.", isOn: $model.stableUSB)
            Text("Best without a USB hub. If you only have a hub, use one with its own power supply.").quiet().wraps().padding(.top, 4)
        }.disabled(model.busy)
    }
}

struct ReviewView: View {
    @ObservedObject var model: UpdateModel
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 12) {
                row("On the wheel now", installed)
                row("Will be installed", model.target.map { "\($0.name) (V\($0.version))" } ?? "")
                if let target = model.target { row("Tested", target.tested) }
                row("Will be written", "\(model.plan.reduce(0) { $0 + $1.length } / 4096) of 16 memory blocks. The two blocks that start the wheel are never written.")
                row("Afterwards", "The app checks every byte, then restarts the wheel. The wheel turns by itself once.")
            }
            VStack(alignment: .leading, spacing: 12) {
                Button("Show Backups in Finder", action: model.showBackups).disabled(model.busy)
                Checkbox("I know where the backups are. Power and USB are connected, and the wheel can turn freely.", isOn: $model.backupAcknowledged).disabled(model.busy)
            }
        }
    }
    private var installed: String { if case .recovery(let version) = model.wheel { "V\(version)" } else { "Read and saved" } }
    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).font(Theme.text).foregroundStyle(Theme.quiet).gridColumnAlignment(.leading)
            Text(value).font(Theme.text).wraps()
        }.accessibilityElement(children: .combine)
    }
}

struct UpdatingView: View {
    @ObservedObject var model: UpdateModel

    private var current: Int {
        if model.work == .restarting { return 3 }
        switch model.progress {
        case .writing: return 1
        case .verifying: return 2
        default: return 0
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 16) {
                phase(0, "Compare the wheel with the backups")
                phase(1, writing)
                phase(2, "Read everything back and check it")
                phase(3, "Restart the wheel")
            }
            Text("Leave USB, wheel power and the Mac's charger connected, and keep the lid open. If something fails, the app stops and tells you what to do. It never tries a second time on its own.")
                .font(Theme.text).wraps()
        }
    }
    private var writing: String {
        if case .writing(let part, let count) = model.progress, count > 1 { return "Write the new firmware, area \(part) of \(count)" }
        return "Write the new firmware"
    }
    private func phase(_ index: Int, _ text: String) -> some View {
        let done = index < current, active = index == current
        return HStack(spacing: 12) {
            Group {
                if active { ProgressView().controlSize(.small) }
                else { Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? Theme.good : Theme.quiet).font(.system(size: 17)) }
            }.frame(width: 20, height: 20)
            Text(text).font(active ? Theme.heading : Theme.text).foregroundStyle(active || done ? Color.primary : Theme.quiet)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(text).accessibilityValue(done ? "Done" : active ? "Running" : "Not started")
    }
}
