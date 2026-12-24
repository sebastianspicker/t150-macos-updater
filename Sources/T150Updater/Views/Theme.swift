import SwiftUI

/// The few values the app defines itself. Controls keep the system's own look and accent
/// colour; green, orange and red are used for states only.
enum Theme {
    static let good = dynamic(light: 0x1A7434, dark: 0x5FD67C)
    static let caution = dynamic(light: 0x964700, dark: 0xFFB04D)
    static let stop = dynamic(light: 0xBE231B, dark: 0xFF857D)
    /// Supporting text. Darker than the system's secondary label, which misses 4.5:1 on white.
    static let quiet = dynamic(light: 0x55585E, dark: 0xB0B4BB)
    /// Solid text colour for drawings, where the translucent system label would show overlaps.
    static let ink = dynamic(light: 0x222326, dark: 0xE6E7EA)
    static let line = dynamic(light: 0xC9CCD1, dark: 0x4A4D53)
    static let panel = dynamic(light: 0xF1F2F4, dark: 0x202226)
    static let page = dynamic(light: 0xFFFFFF, dark: 0x18191C)

    static let title = Font.system(size: 23, weight: .semibold).width(.expanded)
    static let heading = Font.system(size: 14, weight: .semibold)
    static let text = Font.system(size: 14)
    static let note = Font.system(size: 12)

    static let panelWidth: CGFloat = 236
    static let measure: CGFloat = 600

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        func color(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
        }
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? color(dark) : color(light) })
    }
}

/// A one-point line in the app's own colour; the system divider is glaring on dark panels.
struct Hairline: View {
    var vertical = false
    var body: some View { Theme.line.frame(width: vertical ? 1 : nil, height: vertical ? nil : 1) }
}

extension View {
    func quiet() -> some View { font(Theme.note).foregroundStyle(Theme.quiet) }
    /// Text that may take as many lines as it needs.
    func wraps() -> some View { fixedSize(horizontal: false, vertical: true) }
}
