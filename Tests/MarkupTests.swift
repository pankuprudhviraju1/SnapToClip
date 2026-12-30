import AppKit

@main
struct MarkupTests {
    @MainActor
    static func main() throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: "Resources/Camera.png"))
        let shot = Screenshot(data)!
        precondition(shot.render([]) == data)
        precondition(shot.size == CGSize(width: 29, height: 29))
        precondition(Screenshot(Data()) == nil)
        let drawing = Drawing()
        let start = CGPoint(x: 11, y: 12)
        let end = CGPoint(x: 46, y: 28)
        for tool in Tool.allCases {
            var mark = Mark(tool: tool, color: NSColor.red.cgColor, width: 4, points: [start])
            mark.extend(to: end)
            drawing.commit(mark)
            let rendered = Screenshot(shot.render(drawing.marks)!)!
            precondition(rendered.bounds == shot.bounds && rendered.size == shot.size)
            let pixels = NSBitmapImageRep(data: rendered.png)!
            let before = NSBitmapImageRep(data: data)!
            var changed = 0
            for x in 0..<pixels.pixelsWide {
                for y in 0..<pixels.pixelsHigh {
                    let red = pixels.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!.redComponent
                    let original = before.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!.redComponent
                    if red > original + 0.1 {
                        changed += 1
                        precondition(y >= 58 - 28 - 11, "Unexpected vertical flip")
                    }
                }
            }
            precondition(changed > 10, "Missing mark for \(tool)")
            drawing.undo()
            precondition(drawing.marks.isEmpty && shot.render(drawing.marks) == data)
            drawing.redo()
            precondition(drawing.marks.count == 1)
            drawing.undo()
        }
        drawing.commit(Mark(tool: .pen, color: NSColor.red.cgColor, width: 5, points: [start]))
        precondition(drawing.undone.isEmpty)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        precondition(Screenshot.copy(data, to: board))
        precondition(board.data(forType: .png) == data)
        let edit = shot.render(drawing.marks)!
        precondition(Screenshot.copy(edit, to: board))
        precondition(board.data(forType: .png) == edit && edit != data)
        precondition(board.canReadObject(forClasses: [NSImage.self], options: [:]))
        let visible = CGRect(x: -1920, y: 65, width: 1920, height: 975)
        for image in [CGSize(width: 50, height: 4000), CGSize(width: 2560, height: 1300), shot.bounds.size] {
            let frame = Preview.frame(image: image, visible: visible)
            precondition(frame.maxX == visible.maxX - 16 && frame.minY == visible.minY + 16)
            precondition(visible.contains(frame))
        }
        print("Passed all five tools, undo/redo, pixel size, Retina size, native PNG paste and preview placement.")
    }
}
