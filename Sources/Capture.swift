import Foundation

@MainActor
final class Capture {
    private var running: Process?
    private let executable: URL
    private let temporaryDirectory: URL

    init(executable: URL = URL(fileURLWithPath: "/usr/sbin/screencapture"),
         temporaryDirectory: URL = FileManager.default.temporaryDirectory) {
        self.executable = executable
        self.temporaryDirectory = temporaryDirectory
    }

    // Read only the result of this selection. Reading back the system clipboard
    // could show an unrelated copy or trigger a paste permission prompt.
    func start(onFinish: @escaping @MainActor (Result<Data?, Error>) -> Void) throws {
        guard running == nil else { return }
        let directory = temporaryDirectory.appendingPathComponent("SnapToClip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        let output = directory.appendingPathComponent("Selection.png")
        let task = Process()
        task.executableURL = executable
        task.arguments = ["-i", "-Jselection", "-d", "-t", "png", output.path]
        task.terminationHandler = { [weak self] process in
            let result = Result<Data?, Error> {
                // Escape either returns a failure status or leaves no image.
                guard process.terminationReason == .exit, process.terminationStatus == 0,
                      FileManager.default.fileExists(atPath: output.path) else { return nil }
                return try Data(contentsOf: output, options: .uncached)
            }
            let cleanup = Result { try FileManager.default.removeItem(at: directory) }
            DispatchQueue.main.async {
                self?.running = nil
                onFinish(result)
                if case .failure(let error) = cleanup {
                    NSLog("SnapToClip couldn’t remove its temporary capture: %@", error.localizedDescription)
                }
            }
        }
        do {
            try task.run()
            running = task
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }
}
