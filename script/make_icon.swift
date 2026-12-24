// Draws the app icon and the README header.
// Usage: script/make_icon.sh (writes Resources/AppIcon.icns, AppIcon.png, header-light.svg, header-dark.svg)
//
// The mark is a steering wheel whose rim has 16 blocks, one for each 4 KiB block of the
// wheel's memory. The two at 12 o'clock hold the bootloader, which the app never writes;
// racing wheels have their centre mark in the same place.
import AppKit

guard CommandLine.arguments.count == 2 else { fatalError("usage: make_icon OUTPUT_DIRECTORY") }
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}
let yellow = color(0xffcf00), black = color(0x16181c), white = color(0xffffff)
let block = CGFloat.pi / 8

/// One block of the rim, from `start` clockwise. The gap is equally wide inside and outside.
func rimBlock(_ centre: CGPoint, inner: CGFloat, outer: CGFloat, start: CGFloat, angle: CGFloat = block, gap: CGFloat) -> CGPath {
    let o = asin(gap / 2 / outer), i = asin(gap / 2 / inner), path = CGMutablePath()
    path.addArc(center: centre, radius: outer, startAngle: start - o, endAngle: start - angle + o, clockwise: true)
    path.addArc(center: centre, radius: inner, startAngle: start - angle + i, endAngle: start - i, clockwise: false)
    path.closeSubpath()
    return path
}

/// Drawn on a 1024-point canvas. Small sizes get their own simpler drawing: at 32 pixels the
/// gaps would blur, and at 16 pixels everything sits on whole pixels.
func drawIcon(_ ctx: CGContext, pixels: Int) {
    let margin: CGFloat = pixels <= 16 ? 64 : 100, side = 1024 - 2 * margin
    let tile = CGPath(roundedRect: CGRect(x: margin, y: margin, width: side, height: side), cornerWidth: side * 0.2245, cornerHeight: side * 0.2245, transform: nil)
    ctx.saveGState()
    if pixels > 32 { ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: color(0x000000, 0.28)) }
    ctx.addPath(tile); ctx.setFillColor(yellow); ctx.fillPath()
    ctx.restoreGState()

    let centre = CGPoint(x: 512, y: 512)
    ctx.setFillColor(black)
    if pixels <= 16 { // One pixel is 64 points.
        ctx.addEllipse(in: CGRect(x: 192, y: 192, width: 640, height: 640))
        ctx.addEllipse(in: CGRect(x: 320, y: 320, width: 384, height: 384))
        ctx.fillPath(using: .evenOdd)
        ctx.fill(CGRect(x: 256, y: 448, width: 512, height: 128))
        ctx.fill(CGRect(x: 448, y: 256, width: 128, height: 256))
        return
    }
    let small = pixels <= 32
    let outer: CGFloat = 316, inner: CGFloat = small ? 212 : 226, spoke: CGFloat = small ? 84 : 70
    ctx.fill(CGRect(x: centre.x - inner - 8, y: centre.y - spoke / 2, width: 2 * inner + 16, height: spoke))
    ctx.fill(CGRect(x: centre.x - spoke / 2, y: centre.y - inner - 8, width: spoke, height: inner + 8))
    ctx.fillEllipse(in: CGRect(x: centre.x - 88, y: centre.y - 88, width: 176, height: 176))
    if small {
        ctx.addEllipse(in: CGRect(x: centre.x - outer, y: centre.y - outer, width: 2 * outer, height: 2 * outer))
        ctx.addEllipse(in: CGRect(x: centre.x - inner, y: centre.y - inner, width: 2 * inner, height: 2 * inner))
        ctx.fillPath(using: .evenOdd)
        ctx.setFillColor(white)
        ctx.addPath(rimBlock(centre, inner: inner, outer: outer, start: .pi / 2 + block, angle: 2 * block, gap: 0))
        ctx.fillPath()
        return
    }
    for index in 0..<16 { // Block 0 ends at 12 o'clock, block 1 starts there.
        ctx.setFillColor(index < 2 ? white : black)
        ctx.addPath(rimBlock(centre, inner: inner, outer: outer, start: .pi / 2 + block - CGFloat(index) * block, gap: pixels <= 64 ? 26 : 20))
        ctx.fillPath()
    }
}

func png(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: rep)!
    graphics.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    drawIcon(graphics.cgContext, pixels: pixels)
    graphics.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

// make_icon.sh turns this folder into the .icns file.
let iconset = output.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try png(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try png(1024).write(to: output.appendingPathComponent("AppIcon.png"))

// MARK: README header

/// The letters are drawn here, so the header needs no font and no font licence. Each is a
/// set of strokes on a grid 100 units high; the number is the advance width.
let letters: [Character: (CGFloat, String)] = [
    "F": (92, "M9 100V9H88M9 54H76"), "I": (18, "M9 0V100"), "E": (92, "M88 9H9V91H88M9 50H78"),
    "R": (104, "M9 100V9H66A23 23 0 0 1 66 55H9M58 55L94 100"), "P": (100, "M9 100V9H66A25 25 0 0 1 66 59H9"),
    "M": (126, "M9 100V9H16L63 76L110 9H117V100"), "W": (150, "M9 0L43 80L75 24L107 80L141 0"),
    "A": (116, "M6 100L52 9H64L110 100M27 68H89"), "U": (108, "M9 0V54A45 37 0 0 0 99 54V0"),
    "D": (110, "M9 9H58A41 41 0 0 1 58 91H9Z"), "T": (100, "M0 9H100M50 9V100"), " ": (44, ""),
]
func header(ink: String) -> String {
    var body = "", x: CGFloat = 0
    for letter in "FIRMWARE UPDATER" {
        let (width, path) = letters[letter]!
        if !path.isEmpty { body += "<path transform=\"translate(\(Int(x)) 0)\" d=\"\(path)\"/>" }
        x += width + 17
    }
    // The same rim as in the icon, in SVG coordinates (y points down).
    var rim = ""
    for index in 0..<16 {
        let start = -CGFloat.pi / 2 + CGFloat(index - 1) * block, end = start + block, outer: CGFloat = 78, inner: CGFloat = 56, gap: CGFloat = 5
        let o = asin(gap / 2 / outer), i = asin(gap / 2 / inner)
        func point(_ radius: CGFloat, _ angle: CGFloat) -> String { String(format: "%.2f %.2f", 80 + radius * cos(angle), 80 + radius * sin(angle)) }
        rim += "<path\(index < 2 ? " class=\"boot\"" : "") d=\"M\(point(outer, start + o))A\(Int(outer)) \(Int(outer)) 0 0 1 \(point(outer, end - o))"
        rim += "L\(point(inner, end - i))A\(Int(inner)) \(Int(inner)) 0 0 0 \(point(inner, start + i))Z\"/>"
    }
    let scale = 0.44, width = 196 + Int(x * scale)
    return """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(width) 160" width="\(width)" height="160" role="img" aria-label="Firmware Updater">
    <style>.boot{fill:#ffcf00}</style>
    <g fill="\(ink)">\(rim)<path d="M22 72H138V88H22ZM72 80H88V138H72Z"/><circle cx="80" cy="80" r="21"/></g>
    <g transform="translate(196 58) scale(\(scale))" fill="none" stroke="\(ink)" stroke-width="18" stroke-linejoin="miter">\(body)</g>
    </svg>

    """
}
try header(ink: "#16181c").write(to: output.appendingPathComponent("header-light.svg"), atomically: true, encoding: .utf8)
try header(ink: "#f2f3f5").write(to: output.appendingPathComponent("header-dark.svg"), atomically: true, encoding: .utf8)
