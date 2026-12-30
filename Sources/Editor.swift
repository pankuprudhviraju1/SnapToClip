import AppKit
import SwiftUI

@MainActor
final class Editors: NSObject, NSWindowDelegate {
    private var windows: [NSWindow] = []
    private var previousApp: NSRunningApplication?

    func open(_ shot: Screenshot, copy: @escaping @MainActor (Data) -> Bool) {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let available = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 720)
        let size = CGSize(width: min(max(720, shot.size.width + 48), available.width * 0.9),
                          height: min(max(440, shot.size.height + 142), available.height * 0.85))
        let rect = CGRect(x: available.midX - size.width / 2, y: available.midY - size.height / 2,
                          width: size.width, height: size.height)
        let window = NSWindow(contentRect: rect, styleMask: [.titled, .resizable, .closable],
                              backing: .buffered, defer: false)
        window.title = "Edit Screenshot"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.delegate = self
        let content = Editor(shot: shot, copy: copy, close: { [weak window] in window?.close() })
        window.contentView = NSHostingView(rootView: content)
        window.contentMinSize = CGSize(width: 660, height: 340)
        if let app = NSWorkspace.shared.frontmostApplication, app != NSRunningApplication.current {
            previousApp = app
        }
        windows.append(window)
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        windows.removeAll { $0 === window }
        if windows.isEmpty {
            if NSApp.isActive { previousApp?.activate(options: []) }
            previousApp = nil
        }
    }
}

private struct Editor: View {
    let shot: Screenshot
    let copy: @MainActor (Data) -> Bool
    let close: () -> Void
    @StateObject private var drawing = Drawing()

    var body: some View {
        VStack(spacing: 0) {
            tools.padding(.horizontal, 16).frame(height: 54)
            Divider()
            SketchSurface(shot: shot, drawing: drawing)
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .underPageBackgroundColor))
            Divider()
            HStack(spacing: 12) {
                Text("\(shot.pixels.width, format: .number.grouping(.never)) × \(shot.pixels.height, format: .number.grouping(.never)) px")
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", action: close).keyboardShortcut(.cancelAction)
                Button("Copy & Close") {
                    guard let png = shot.render(drawing.marks), copy(png) else { drawing.copyFailed = true; return }
                    close()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16).frame(height: 56)
        }
        .alert("Couldn’t copy the screenshot", isPresented: $drawing.copyFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your edits are still here. Try copying again.")
        }
    }

    private var tools: some View {
        HStack(spacing: 14) {
            Picker("Tool", selection: $drawing.tool) {
                ForEach(Tool.allCases, id: \.self) { tool in
                    Image(systemName: tool.icon).accessibilityLabel(tool.rawValue)
                        .help(tool.rawValue).tag(tool)
                }
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 190)
            Divider().frame(height: 22)
            HStack(spacing: 8) {
                ForEach(Drawing.palette.indices, id: \.self) { index in
                    let (name, color) = Drawing.palette[index]
                    Button {
                        drawing.color = color
                    } label: {
                        Circle().fill(Color(nsColor: color))
                            .overlay(Circle().stroke(.primary.opacity(0.16), lineWidth: 1))
                            .frame(width: 18, height: 18)
                            .padding(3)
                            .overlay(Circle().stroke(.primary.opacity(drawing.color == color ? 0.85 : 0), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain).help(name).accessibilityLabel(name)
                    .accessibilityAddTraits(drawing.color == color ? .isSelected : [])
                }
            }
            Menu {
                ForEach([2, 4, 8] as [CGFloat], id: \.self) { weight in
                    let name = weight == 2 ? "Thin" : weight == 4 ? "Medium" : "Thick"
                    Button { drawing.width = weight } label: {
                        if drawing.width == weight { Label(name, systemImage: "checkmark") }
                        else { Text(name) }
                    }
                }
            } label: {
                Capsule().frame(width: 26, height: drawing.width)
            }.frame(width: 60).help("Line width").accessibilityLabel("Line width")
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button(action: drawing.undo) {
                    Image(systemName: "arrow.uturn.backward").frame(width: 18)
                }.help("Undo (⌘Z)").accessibilityLabel("Undo")
                    .keyboardShortcut("z", modifiers: .command).disabled(drawing.marks.isEmpty)
                Button(action: drawing.redo) {
                    Image(systemName: "arrow.uturn.forward").frame(width: 18)
                }.help("Redo (⇧⌘Z)").accessibilityLabel("Redo")
                    .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(drawing.undone.isEmpty)
            }
        }
    }
}

private struct SketchSurface: NSViewRepresentable {
    let shot: Screenshot
    @ObservedObject var drawing: Drawing

    func makeNSView(context: Context) -> SketchView { SketchView(shot: shot, drawing: drawing) }
    func updateNSView(_ view: SketchView, context: Context) { view.needsDisplay = true }
}

private final class SketchView: NSView {
    let shot: Screenshot
    let drawing: Drawing
    private var active: Mark?

    init(shot: Screenshot, drawing: Drawing) {
        self.shot = shot
        self.drawing = drawing
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Screenshot drawing area")
    }

    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // Keep all annotations in source pixels, including when resizing mid-edit.
    private var scale: CGFloat {
        min(bounds.width / shot.bounds.width, bounds.height / shot.bounds.height)
    }

    private var imageRect: CGRect {
        let width = shot.bounds.width * scale, height = shot.bounds.height * scale
        return CGRect(x: bounds.midX - width/2, y: bounds.midY - height/2, width: width, height: height)
    }

    override func resetCursorRects() { addCursorRect(imageRect, cursor: .crosshair) }

    override func draw(_ dirtyRect: NSRect) {
        guard scale > 0, let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: imageRect.minX, y: imageRect.minY)
        context.scaleBy(x: scale, y: scale)
        context.interpolationQuality = .high
        shot.draw(in: context, marks: drawing.marks)
        context.clip(to: shot.bounds)
        active?.draw(in: context)
    }

    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: (p.x - imageRect.minX) / scale, y: (p.y - imageRect.minY) / scale)
    }

    override func mouseDown(with event: NSEvent) {
        guard scale > 0, shot.bounds.contains(point(event)) else { return }
        active = Mark(tool: drawing.tool, color: drawing.color.cgColor,
                      width: drawing.width / scale, points: [point(event)])
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        active?.extend(to: point(event))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        active?.extend(to: point(event))
        if let active { drawing.commit(active) }
        active = nil
        needsDisplay = true
    }
}
