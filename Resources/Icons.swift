import AppKit

// Display the supplied camera at its native 40 px size on a Retina menu bar.
// The surrounding blue selection highlight is outside the button's bounds.
let source = NSImage(contentsOfFile: "Resources/Camera.png")!
source.size = NSSize(width: 58, height: 58)
let tile = NSRect(x: 8, y: 12, width: 40, height: 40)  // AppKit origin is bottom left.

@MainActor
func render(_ pixels: Int, to path: String, inset: CGFloat = 0) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    let bounds = NSRect(origin: .zero, size: bitmap.size)
    NSColor.clear.setFill()
    bounds.fill(using: .copy)
    let rect = bounds.insetBy(dx: inset, dy: inset)
    // Clip one source pixel inside the edge to exclude antialiased blue corners.
    let edge = rect.width / tile.width
    let mask = rect.insetBy(dx: edge, dy: edge)
    let radius = 11 * edge
    NSBezierPath(roundedRect: mask, xRadius: radius, yRadius: radius).addClip()
    source.draw(in: rect, from: tile, operation: .sourceOver, fraction: 1)
    let png = bitmap.representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: path))
}

let build = CommandLine.arguments[1]
let resources = "\(build)/SnapToClip.app/Contents/Resources"
try render(20, to: "\(resources)/Camera.png")
try render(40, to: "\(resources)/Camera@2x.png")
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        let name = "icon_\(points)x\(points)\(suffix).png"
        let pixels = points * scale
        try render(pixels, to: "\(build)/AppIcon.iconset/\(name)", inset: CGFloat(pixels) * 0.1)
    }
}
