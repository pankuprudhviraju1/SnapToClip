import AppKit

// Finder draws the draggable icons over this background. Use the same logical
// coordinates for the standard and Retina representations.
let size = NSSize(width: 600, height: 400)
let bounds = NSRect(origin: .zero, size: size)
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
}

@MainActor
func label(_ text: String, top: CGFloat, font: NSFont, ink: NSColor) {
    let title = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: ink])
    title.draw(at: NSPoint(x: round((size.width - title.size().width) / 2),
                           y: size.height - top - title.size().height))
}

@MainActor
func render(scale: Int) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
        pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGradient(colors: [color(0xE1EEFF), color(0xF8FBFF), color(0xEAF4FF)])!.draw(in: bounds, angle: 75)
    label("Install SnapToClip", top: 49, font: .systemFont(ofSize: 29, weight: .bold), ink: color(0x102747))
    label("Drag SnapToClip to the Applications folder.", top: 92,
          font: .systemFont(ofSize: 16), ink: color(0x395777))

    // A subtle viewfinder frame echoes the menu bar camera.
    for x in [CGFloat(1), -1] {
        for y in [CGFloat(1), -1] {
            NSGraphicsContext.saveGraphicsState()
            let origin = NSPoint(x: x > 0 ? 24 : size.width - 24, y: y > 0 ? 24 : size.height - 24)
            let path = NSBezierPath()
            path.move(to: NSPoint(x: origin.x, y: origin.y + 22*y))
            path.curve(to: NSPoint(x: origin.x + 22*x, y: origin.y),
                       controlPoint1: origin, controlPoint2: origin)
            path.lineWidth = 3
            path.lineCapStyle = .round
            color(0xA4C6F3).setStroke()
            path.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    let arrow = NSBezierPath()
    let mid = size.height - 190
    arrow.move(to: NSPoint(x: 265, y: mid))
    arrow.line(to: NSPoint(x: 335, y: mid))
    arrow.move(to: NSPoint(x: 318, y: mid + 17))
    arrow.line(to: NSPoint(x: 335, y: mid))
    arrow.line(to: NSPoint(x: 318, y: mid - 17))
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(0x1478EA).setStroke()
    arrow.stroke()
    let name = scale == 1 ? "Installer.png" : "Installer@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
}

try render(scale: 1)
try render(scale: 2)
