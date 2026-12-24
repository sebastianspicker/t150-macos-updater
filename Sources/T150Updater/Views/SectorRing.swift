import SwiftUI

/// The wheel's memory, drawn as the rim of the wheel: 16 blocks of 4 KiB. The two at
/// 12 o'clock hold the bootloader and are never written.
enum SectorLook { case locked, unknown, saved, planned, writing, written, verified, uncertain }

struct SectorShape: Shape {
    let index: Int
    /// Rim width as a part of the radius.
    var width: CGFloat = 0.27
    func path(in rect: CGRect) -> Path {
        let outer = min(rect.width, rect.height) / 2 - 1, inner = outer * (1 - width), gap = outer * 0.06
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        // Block 0 ends at 12 o'clock and block 1 starts there, so the locked pair is centred.
        let start = Angle.degrees(-90 + Double(index - 1) * 22.5).radians, end = start + .pi / 8
        let outerGap = asin(gap / 2 / outer), innerGap = asin(gap / 2 / inner)
        var path = Path()
        path.addArc(center: centre, radius: outer, startAngle: .radians(start + outerGap), endAngle: .radians(end - outerGap), clockwise: false)
        path.addArc(center: centre, radius: inner, startAngle: .radians(end - innerGap), endAngle: .radians(start + innerGap), clockwise: true)
        path.closeSubpath()
        return path
    }
}

struct SectorRing: View {
    let sectors: [SectorLook]
    var symbol: String?
    var symbolColor: Color = .primary
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false

    var body: some View {
        ZStack {
            ForEach(sectors.indices, id: \.self) { block(SectorShape(index: $0), sectors[$0]) }
            if let symbol {
                Image(systemName: symbol).font(.system(size: 34, weight: .semibold)).foregroundStyle(symbolColor)
            }
        }
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { dimmed = true } } }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func block(_ shape: SectorShape, _ look: SectorLook) -> some View {
        switch look {
        case .locked: shape.fill(Theme.ink)
        case .unknown: shape.stroke(Theme.quiet, lineWidth: 1)
        case .saved: shape.fill(Theme.quiet.opacity(0.55))
        case .planned: shape.fill(Color.accentColor.opacity(0.18)).overlay(shape.stroke(Color.accentColor, lineWidth: 1.5))
        case .writing: shape.fill(Color.accentColor).opacity(dimmed ? 0.35 : 1)
        case .written: shape.fill(Color.accentColor)
        case .verified: shape.fill(Theme.good)
        case .uncertain: shape.fill(Theme.stop.opacity(0.25)).overlay(shape.stroke(Theme.stop, lineWidth: 1.5))
        }
    }
}

extension UpdateModel {
    /// Shows only what is known: whole transfers from the engine's log, never a guess in between.
    var sectors: [SectorLook] {
        var looks = [SectorLook](repeating: .unknown, count: 16)
        func planned(_ part: Int? = nil) -> [Int] {
            (part.map { plan.indices.contains($0) ? [plan[$0]] : [] } ?? plan).flatMap { $0.address / 4096 ..< ($0.address + $0.length) / 4096 }.filter { (2..<16).contains($0) }
        }
        func mark(_ indices: [Int], _ look: SectorLook) { for index in indices { looks[index] = look } }
        if backups != nil { mark(Array(2..<16), .saved) }
        switch (stage, ending) {
        case (.review, _): mark(planned(), .planned)
        case (.updating, _):
            mark(planned(), .planned)
            switch progress {
            case .writing(let part, _):
                for done in 0..<(part - 1) { mark(planned(done), .written) }
                mark(planned(part - 1), .writing)
            case .verifying: mark(planned(), .written)
            default: if work == .restarting { mark(Array(2..<16), .verified) }
            }
        case (.result, .installed), (.result, .verifiedNotRestarted), (.result, .verifiedRestartSent): mark(Array(2..<16), .verified)
        case (.result, .writeStopped): mark(planned(), .uncertain)
        case (.result, .incompleteFirmware): mark(Array(2..<16), .uncertain)
        default: break
        }
        looks[0] = .locked; looks[1] = .locked
        return looks
    }

    var ringSymbol: (name: String, color: Color)? {
        switch ending {
        case .installed: ("checkmark", Theme.good)
        case .alreadyInstalled, .newerFirmware: ("equal", .primary)
        case .writeStopped, .incompleteFirmware: ("exclamationmark", Theme.stop)
        case .verifiedNotRestarted, .verifiedRestartSent: ("arrow.clockwise", Theme.caution)
        case nil: nil
        }
    }

    var ringCaption: String {
        switch (stage, ending) {
        case (.review, _): "Marked: the blocks this update changes"
        case (.updating, _):
            switch progress {
            case .writing(let part, let count): count == 1 ? "Writing the marked blocks" : "Writing area \(part) of \(count)"
            case .verifying: "Checking every block"
            default: work == .restarting ? "Every block checked" : "Comparing with your backups"
            }
        case (.result, .installed), (.result, .verifiedNotRestarted), (.result, .verifiedRestartSent): "Every block checked"
        case (.result, .writeStopped): "Marked blocks: not proven"
        case (.result, .incompleteFirmware): "Firmware incomplete"
        default: backups != nil ? "Saved twice" : "The wheel's memory in 16 blocks. The two solid ones start the wheel and are never written."
        }
    }
}
