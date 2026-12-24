import SwiftUI

/// Something stopped: says what, what to do, and keeps the technical wording one click away.
struct ProblemView: View {
    let problem: Problem
    let show: (URL) -> Void
    @State private var expanded = false
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 18)).foregroundStyle(Theme.caution).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(problem.title).font(Theme.heading).accessibilityAddTraits(.isHeader)
                Text(problem.advice).font(Theme.text).wraps().textSelection(.enabled)
                TechnicalDetail(problem: problem, show: show)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.caution.opacity(0.10)))
        .overlay(alignment: .leading) { UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 8).fill(Theme.caution).frame(width: 4) }
    }
}

struct TechnicalDetail: View {
    let problem: Problem
    let show: (URL) -> Void
    var body: some View {
        if problem.detail != nil || problem.folder != nil {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    if let detail = problem.detail { Text(detail).quiet().wraps().textSelection(.enabled) }
                    if let folder = problem.folder { Button("Show the logs in Finder") { show(folder) } }
                }.padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
            } label: { Text("Technical details").quiet() }
        }
    }
}

/// Numbered instructions. Used only where the order matters.
struct StepList: View {
    let steps: [LocalizedStringKey]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(steps.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(index + 1)").font(.system(size: 15, weight: .semibold).monospacedDigit()).frame(width: 16, alignment: .trailing)
                    Text(steps[index]).font(Theme.text).wraps()
                }.accessibilityElement(children: .combine)
            }
        }
    }
}

/// A checkbox whose text stays readable while it is still locked: it has to be read first.
struct Checkbox: View {
    let text: String
    @Binding var isOn: Bool
    var locked = false
    init(_ text: String, isOn: Binding<Bool>, locked: Bool = false) { self.text = text; _isOn = isOn; self.locked = locked }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Toggle(text, isOn: $isOn).toggleStyle(.checkbox).labelsHidden().disabled(locked)
            Text(text).font(Theme.text).foregroundStyle(locked ? Theme.quiet : .primary).wraps()
                .contentShape(Rectangle()).onTapGesture { if !locked { isOn.toggle() } }.accessibilityHidden(true)
        }
    }
}

/// A simplified front view of the base with the three things recovery mode needs.
struct WheelBaseDrawing: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Theme.panel).frame(width: 336, height: 92).position(x: 180, y: 78)
            RoundedRectangle(cornerRadius: 20).stroke(Theme.quiet, lineWidth: 1.5).frame(width: 336, height: 92).position(x: 180, y: 78)
            rim.position(x: 180, y: 78)
            button("L3").position(x: 52, y: 78)
            button("R3").position(x: 308, y: 78)
            HStack(spacing: 8) {
                Text("PS4").font(Theme.note).foregroundStyle(Theme.quiet)
                RoundedRectangle(cornerRadius: 3).stroke(Color.primary, lineWidth: 1.5).frame(width: 38, height: 16)
                    .overlay(alignment: .trailing) { RoundedRectangle(cornerRadius: 2).fill(Color.accentColor).frame(width: 17, height: 11).padding(.trailing, 2.5) }
                Text("PS3").font(.system(size: 12, weight: .bold))
            }.position(x: 180, y: 176)
        }
        .frame(width: 360, height: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drawing of the wheel base: hold the buttons L3 and R3, with the slide switch on PS3")
    }
    private var rim: some View {
        ZStack {
            Circle().fill(Theme.page).frame(width: 146, height: 146)
            ForEach([90.0, 180, 270], id: \.self) { angle in
                Capsule().fill(Theme.ink).frame(width: 12, height: 58).offset(y: -29).rotationEffect(.degrees(angle))
            }
            Circle().fill(Theme.ink).frame(width: 34, height: 34)
            Circle().stroke(Theme.ink, lineWidth: 15).frame(width: 131, height: 131)
        }
    }
    private func button(_ name: String) -> some View {
        ZStack {
            Circle().fill(Theme.page)
            Circle().fill(Color.accentColor.opacity(0.16))
            Circle().stroke(Color.accentColor, lineWidth: 2.5)
            Text(name).font(.system(size: 14, weight: .bold))
        }.frame(width: 48, height: 48)
    }
}
