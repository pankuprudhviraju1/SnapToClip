import Foundation

@main
struct CaptureTests {
    @MainActor
    static func attempt(_ capture: Capture) async throws -> Data? {
        try await withCheckedThrowingContinuation { result in
            do {
                try capture.start { result.resume(with: $0) }
                try capture.start { _ in fatalError("Opened a second selector") }
            } catch {
                result.resume(throwing: error)
            }
        }
    }

    @MainActor
    static func main() async throws {
        let manager = FileManager.default
        let fixture = try Data(contentsOf: URL(fileURLWithPath: "Resources/Camera.png"))
        // The test binary is also a stub for screencapture. Check flags, permissions and cleanup.
        if CommandLine.arguments.count > 1 {
            let args = Array(CommandLine.arguments.dropFirst())
            precondition(args.dropLast() == ["-i", "-Jselection", "-d", "-t", "png"])
            let output = URL(fileURLWithPath: args.last!)
            let dir = output.deletingLastPathComponent()
            let attrs = try manager.attributesOfItem(atPath: dir.path)
            precondition(attrs[.posixPermissions] as? Int == 0o700)
            let mode = dir.deletingLastPathComponent().lastPathComponent
            if mode == "empty" { exit(0) }
            try fixture.write(to: output)
            exit(mode == "cancel" ? 1 : 0)
        }

        let executable = URL(fileURLWithPath: CommandLine.arguments[0])
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? manager.removeItem(at: root) }
        for mode in ["copied", "cancel", "empty", "missing"] {
            let directory = root.appendingPathComponent(mode)
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            let path = mode == "missing" ? root.appendingPathComponent("no-command") : executable
            let capture = Capture(executable: path, temporaryDirectory: directory)
            for _ in 0..<2 {
                do {
                    let bytes = try await attempt(capture)
                    precondition(mode != "missing")
                    precondition(bytes == (mode == "copied" ? fixture : nil))
                } catch {
                    if mode != "missing" { throw error }
                }
                let remaining = try manager.contentsOfDirectory(atPath: directory.path)
                precondition(remaining.isEmpty, "Temporary capture survived \(mode)")
            }
        }
        print("Passed capture arguments, selection, cancellation, retries, overlapping clicks and cleanup.")
    }
}
