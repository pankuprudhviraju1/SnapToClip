import AppKit

struct Screenshot {
    let png: Data
    let pixels: CGImage
    let size: CGSize

    init?(_ png: Data) {
        guard let bitmap = NSBitmapImageRep(data: png), let image = bitmap.cgImage else { return nil }
        self.png = png
        pixels = image
        size = bitmap.size
    }

    var bounds: CGRect { CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height) }

    func render(_ marks: [Mark]) -> Data? {
        guard !marks.isEmpty else { return png }
        let rgb = pixels.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
        guard let context = CGContext(data: nil, width: pixels.width, height: pixels.height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: rgb ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        draw(in: context, marks: marks)
        guard let image = context.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: image)
        rep.size = size
        return rep.representation(using: .png, properties: [:])
    }

    // The on-screen view and the exported PNG use the same bottom-left pixel coordinates.
    func draw(in context: CGContext, marks: [Mark]) {
        context.saveGState()
        context.clip(to: bounds)
        context.draw(pixels, in: bounds)
        for mark in marks { mark.draw(in: context) }
        context.restoreGState()
    }

    @MainActor
    static func copy(_ data: Data, to board: NSPasteboard) -> Bool {
        let item = NSPasteboardItem()
        guard item.setData(data, forType: .png) else { return false }
        board.clearContents()
        return board.writeObjects([item])
    }
}

enum Tool: String, CaseIterable {
    case pen = "Pen", marker = "Highlighter", arrow = "Arrow", box = "Rectangle", oval = "Oval"

    var icon: String {
        switch self {
        case .pen: "pencil"
        case .marker: "highlighter"
        case .arrow: "arrow.up.right"
        case .box: "rectangle"
        case .oval: "circle"
        }
    }
}

struct Mark {
    let tool: Tool
    let color: CGColor
    let width: CGFloat
    var points: [CGPoint]

    mutating func extend(to point: CGPoint) {
        guard point != points.last else { return }
        if tool != .pen && tool != .marker && points.count == 2 {
            points[1] = point
        } else {
            points.append(point)
        }
    }

    func draw(in context: CGContext) {
        guard let start = points.first, let end = points.last else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        let weight = tool == .marker ? width * 5 : width
        context.setLineWidth(weight)
        if tool == .marker { context.setAlpha(0.38) }
        let dx = end.x - start.x, dy = end.y - start.y
        let rect = CGRect(x: start.x, y: start.y, width: dx, height: dy).standardized
        switch tool {
        case .pen, .marker:
            if points.count == 1 {
                context.fillEllipse(in: CGRect(x: start.x - weight / 2, y: start.y - weight / 2,
                                               width: weight, height: weight))
                return
            }
            context.move(to: start)
            for i in 1..<(points.count - 1) {
                let a = points[i], b = points[i + 1]
                context.addQuadCurve(to: CGPoint(x: (a.x + b.x)/2, y: (a.y + b.y)/2), control: a)
            }
            context.addLine(to: end)
            context.strokePath()
        case .arrow:
            let length = min(width * 4.5, hypot(dx, dy) * 0.45)
            let angle = atan2(dy, dx)
            context.move(to: start)
            context.addLine(to: end)
            for side in [-0.55, 0.55] as [CGFloat] {
                context.move(to: end)
                context.addLine(to: CGPoint(x: end.x - length * cos(angle + side),
                                            y: end.y - length * sin(angle + side)))
            }
            context.strokePath()
        case .box: context.stroke(rect)
        case .oval: context.strokeEllipse(in: rect)
        }
    }
}

@MainActor
final class Drawing: ObservableObject {
    @Published var copyFailed = false
    @Published var tool: Tool = .pen
    @Published var color: NSColor = palette[0].1
    @Published var width: CGFloat = 4
    @Published private(set) var marks: [Mark] = []
    @Published private(set) var undone: [Mark] = []

    static let palette: [(String, NSColor)] = [
        ("Red", .init(srgbRed: 1, green: 0.20, blue: 0.22, alpha: 1)),
        ("Yellow", .init(srgbRed: 1, green: 0.82, blue: 0, alpha: 1)),
        ("Green", .init(srgbRed: 0.10, green: 0.80, blue: 0.42, alpha: 1)),
        ("Blue", .init(srgbRed: 0.04, green: 0.51, blue: 1, alpha: 1)),
        ("White", .white), ("Black", .black)
    ]

    func commit(_ mark: Mark) {
        guard mark.tool == .pen || mark.tool == .marker || mark.points.first != mark.points.last else { return }
        marks.append(mark)
        undone.removeAll()
    }

    func undo() {
        if let mark = marks.popLast() { undone.append(mark) }
    }

    func redo() {
        if let mark = undone.popLast() { marks.append(mark) }
    }
}
