import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let capture = Capture()
    private let preview = Preview()
    private let editors = Editors()
    private let camera = NSImage(named: "Camera") ??
        NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Copy a screenshot")
    private var item: NSStatusItem!
    private var resetIcon: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "SnapToClip"
        guard let button = item.button else { return }
        camera?.size = NSSize(width: 20, height: 20)
        button.image = camera
        button.setAccessibilityLabel("Copy a screenshot to the clipboard")
        button.toolTip = "Drag to copy. Click the thumbnail to draw, or paste with ⌘V."
        button.target = self
        button.action = #selector(clicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            NSMenu.popUpContextMenu(options(), with: event, for: sender)
            return
        }
        resetIcon?.invalidate()
        sender.image = camera
        preview.dismiss()
        do {
            try capture.start { [weak self] result in
                guard let self else { return }
                switch result {
                case .success(.none): break
                case .success(.some(let data)): self.received(data)
                case .failure(let error): self.showError("Couldn’t load the screenshot", error)
                }
            }
        } catch {
            showError("Couldn’t start the screenshot selector", error)
        }
    }

    private func received(_ data: Data) {
        guard let shot = Screenshot(data) else {
            showError("Couldn’t open the screenshot", CocoaError(.fileReadCorruptFile))
            return
        }
        let edit: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.editors.open(shot) { [weak self] in self?.copyImage($0) ?? false }
        }
        if copyImage(shot.png) { preview.show(shot, edit: edit) }
        else { edit() }
    }

    private func copyImage(_ data: Data) -> Bool {
        guard Screenshot.copy(data, to: .general) else { return false }
        showCopied()
        return true
    }

    private func showCopied() {
        guard let check = NSImage(systemSymbolName: "checkmark.circle.fill",
                                  accessibilityDescription: "Screenshot copied") else { return }
        check.size = NSSize(width: 20, height: 20)
        item.button?.image = check
        resetIcon = Timer.scheduledTimer(withTimeInterval: 0.85, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.item.button?.image = self?.camera }
        }
    }

    private func options() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Drag to copy an area", action: nil, keyEquivalent: "")
        menu.addItem(withTitle: "Space to select a window · Esc to cancel", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        switch SMAppService.mainApp.status {
        case .enabled: login.state = .on
        case .requiresApproval: login.title = "Approve Open at Login…"
        default: break
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit SnapToClip", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
        return menu
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch {
            showError("Couldn’t change Open at Login", error)
        }
    }

    private func showError(_ title: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
