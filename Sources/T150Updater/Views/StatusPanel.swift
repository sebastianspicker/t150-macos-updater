import SwiftUI
import T150Core

/// What the app knows about the wheel, on every screen. Nothing here is assumed.
struct StatusPanel: View {
    @ObservedObject var model: UpdateModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Firmware Updater").font(.system(size: 15, weight: .semibold).width(.expanded))
                Text("for Thrustmaster T150").quiet()
            }
            .accessibilityElement(children: .combine)
            SectorRing(sectors: model.sectors, symbol: model.ringSymbol?.name, symbolColor: model.ringSymbol?.color ?? .primary)
                .frame(width: 148, height: 148).frame(maxWidth: .infinity).padding(.top, 26)
            Text(model.ringCaption).quiet().multilineTextAlignment(.center).wraps()
                .frame(maxWidth: .infinity).padding(.top, 12)
            VStack(alignment: .leading, spacing: 14) {
                fact("Wheel", wheel.text, wheel.symbol, wheel.color)
                fact("Mac power", model.onMainsPower ? "Mains power" : "Battery", model.onMainsPower ? "powerplug" : "battery.50percent",
                     model.onMainsPower ? .primary : Theme.caution)
                fact("Backups", model.backups == nil ? "None yet" : "Two matching copies", model.backups == nil ? "internaldrive" : "checkmark.circle.fill",
                     model.backups == nil ? .primary : Theme.good)
                if let target = model.target { fact("New firmware", target.name, "shippingbox", .primary) }
            }.padding(.top, 26)
            Spacer(minLength: 12)
            Button("Help") { model.help = model.helpForState }.buttonStyle(.link).font(Theme.text)
            Text("Independent project, not affiliated with Thrustmaster").quiet().wraps().padding(.top, 8)
        }
        .padding(.horizontal, 22).padding(.vertical, 24)
        .frame(width: Theme.panelWidth, alignment: .leading)
        .background(Theme.panel)
        .task {
            while !Task.isCancelled { model.refreshPower(); try? await Task.sleep(for: .seconds(4)) }
        }
    }

    private func fact(_ label: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(color).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).quiet()
                Text(value).font(.system(size: 13, weight: .medium)).wraps()
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(label).accessibilityValue(value)
    }

    private var wheel: (text: String, symbol: String, color: Color) {
        switch model.wheel {
        case .notChecked: ("Not checked yet", "steeringwheel", .primary)
        case .lost: ("Not known right now", "questionmark.circle", Theme.caution)
        case .notFound: ("Not found", "questionmark.circle", Theme.caution)
        case .several: ("Several devices", "exclamationmark.triangle", Theme.caution)
        case .unreadable: ("No answer", "questionmark.circle", Theme.caution)
        case .engineBusy: ("In use by an update", "hourglass", Theme.caution)
        case .incomplete: ("Firmware incomplete", "exclamationmark.triangle", Theme.stop)
        case .normal(let version): (version.map { "Connected, V\($0)" } ?? "Connected", "steeringwheel", .primary)
        case .recovery(let version): ("Recovery mode, V\(version)", "steeringwheel", .primary)
        }
    }
}
