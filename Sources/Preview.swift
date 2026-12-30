import AppKit

// A panel that will not take the insertion point away from the current chat.
@MainActor
final class Preview {
    private var panel: NSPanel?
    private var timeout: Timer?
    private let seconds: TimeInterval

    init(seconds: TimeInterval = 6) {
        self.seconds = seconds
    }

    static func frame(image: CGSize, visible: CGRect) -> CGRect {
        let scale = min(184 / image.width, 136 / image.height)
        let width = max(104, (image.width * scale).rounded()) + 10
        let height = max(60, (image.height * scale).rounded()) + 10
        return CGRect(x: visible.maxX - width - 16, y: visible.minY + 16, width: width, height: height)
    }

    func show(_ shot: Screenshot, edit: @escaping @MainActor () -> Void) {
        dismiss()
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let frame = Self.frame(image: shot.bounds.size, visible: screen.visibleFrame)
        let window = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.title = "Screenshot Preview"
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.animationBehavior = .none
        window.acceptsMouseMovedEvents = true
        let tile = PreviewTile(frame: CGRect(origin: .zero, size: frame.size), image: shot.pixels)
        tile.onHover = { [weak self] inside in
            if inside { self?.timeout?.invalidate() }
            else { self?.startTimer() }
        }
        tile.onClick = { [weak self] shouldEdit in
            self?.dismiss()
            if shouldEdit { edit() }
        }
        window.contentView = tile
        panel = window
        window.setFrame(frame, display: false)
        startTimer()
        window.orderFrontRegardless()
    }

    private func startTimer() {
        timeout?.invalidate()
        timeout = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss(animated: true) }
        }
    }

    func dismiss(animated: Bool = false) {
        timeout?.invalidate()
        timeout = nil
        guard let window = panel else { return }
        panel = nil
        if let tile = window.contentView as? PreviewTile {
            tile.onClick = nil
            tile.onHover = nil
        }
        window.ignoresMouseEvents = true
        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.18
                window.animator().alphaValue = 0
            } completionHandler: {
                MainActor.assumeIsolated { window.close() }
            }
        } else {
            window.close()
        }
    }
}

private final class PreviewTile: NSButton {
    let captured: CGImage
    var onClick: ((Bool) -> Void)?
    var onHover: ((Bool) -> Void)?
    private var tracking: NSTrackingArea?
    private var hovered = false
    private var closeFrame: CGRect { CGRect(x: 7, y: bounds.height - 29, width: 22, height: 22) }

    init(frame: CGRect, image: CGImage) {
        captured = image
        super.init(frame: frame)
        title = ""
        isBordered = false
        target = self
        action = #selector(openEditor)
        setAccessibilityLabel("Edit screenshot")
        setAccessibilityHelp("Click to draw on the copied screenshot. Right-click to dismiss.")
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        needsDisplay = true
        onHover?(true)
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        needsDisplay = true
        onHover?(false)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onClick?(!(hovered && closeFrame.contains(point)))
    }

    override func rightMouseDown(with event: NSEvent) { onClick?(false) }
    @objc private func openEditor() { onClick?(true) }
    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let outer = NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7)
        NSColor(white: 0.065, alpha: 0.97).setFill()
        outer.fill()
        NSColor.white.withAlphaComponent(0.3).setStroke()
        outer.lineWidth = 1
        outer.stroke()

        let inside = bounds.insetBy(dx: 5, dy: 5)
        let imageSize = CGSize(width: captured.width, height: captured.height)
        let ratio = min(inside.width / imageSize.width, inside.height / imageSize.height)
        let size = CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
        let fitted = CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                            width: size.width, height: size.height)
        context.interpolationQuality = .high
        context.draw(captured, in: fitted)
        NSColor.white.withAlphaComponent(0.75).setStroke()
        let outline = NSBezierPath(rect: inside)
        outline.lineWidth = 0.5
        outline.stroke()
        guard hovered else { return }
        let label = CGRect(x: bounds.maxX - 53, y: 9, width: 44, height: 22)
        NSColor.black.withAlphaComponent(0.78).setFill()
        NSBezierPath(roundedRect: label, xRadius: 11, yRadius: 11).fill()
        NSBezierPath(ovalIn: closeFrame).fill()
        for (title, rect, size) in [("Edit", label, 12.0), ("×", closeFrame, 16.0)] {
            let text = NSAttributedString(string: title, attributes: [
                .foregroundColor: NSColor.white,
                .font: NSFont.systemFont(ofSize: size, weight: .semibold)
            ])
            text.draw(at: CGPoint(x: rect.midX - text.size().width / 2, y: rect.midY - text.size().height / 2))
        }
    }
}
