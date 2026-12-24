import SwiftUI
import T150Core

private struct Boxed: ViewModifier {
    func body(content: Content) -> some View {
        content.clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
    }
}

/// The official build, the PS5 fix and the repaired build are always visible; the other
/// experimental builds sit in a collapsed group.
struct BuildView: View {
    @ObservedObject var model: UpdateModel
    @State private var showExtras = false

    var body: some View {
        if let targets = model.firmware?.profile.targets, let target = model.target {
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 0) {
                    let main = [.official, .recommendedFix, .modified].flatMap { role in targets.filter { $0.role == role } }
                    ForEach(main) { row($0, target); if $0.id != main.last?.id { Hairline().padding(.leading, 42) } }
                }
                .modifier(Boxed())
                DisclosureGroup(isExpanded: $showExtras) {
                    let extras = targets.filter { $0.role == .extra }
                    VStack(spacing: 0) { ForEach(extras) { row($0, target); if $0.id != extras.last?.id { Hairline().padding(.leading, 42) } } }
                        .modifier(Boxed()).padding(.top, 8)
                } label: { Text("Four more test builds, not needed for the PS5 fix").font(Theme.text) }
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(target.summary).font(Theme.text).wraps()
                        Text("Full name: \(target.title)").quiet().wraps()
                        Text("SHA-256 of the complete image: \(target.targetSHA256)").quiet().wraps()
                    }.textSelection(.enabled).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
                } label: { Text("About \(target.name)").font(Theme.text) }
                if !target.isOfficial {
                    VStack(alignment: .leading, spacing: 12) {
                        Checkbox("I know that this is modified firmware and not from Thrustmaster. It can affect the warranty.", isOn: $model.modifiedAcknowledged)
                        if target.requiresDoubleOptIn {
                            Checkbox("I also know that this build is experimental: it changes how the wheel talks to a console. I will try it out and switch back if something is wrong.", isOn: $model.experimentalAcknowledged, locked: !model.modifiedAcknowledged)
                        }
                        Text("You can go back to the official firmware with this app as long as the last installation was completed.").quiet().wraps()
                    }
                }
            }
            .disabled(model.busy)
            .onAppear { if target.role == .extra { showExtras = true } }
        }
    }

    private func row(_ option: FirmwareTarget, _ selected: FirmwareTarget) -> some View {
        let isSelected = option.identifier == selected.identifier
        return Button { model.selectTarget(option.identifier) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle").font(.system(size: 17))
                    .foregroundStyle(isSelected ? Color.accentColor : Theme.quiet).frame(width: 18).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.name).font(Theme.heading)
                    Text(option.tagline).font(Theme.text).wraps()
                    Text(option.tested).quiet().wraps()
                }
                Spacer(minLength: 0)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.accentColor.opacity(0.10) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
