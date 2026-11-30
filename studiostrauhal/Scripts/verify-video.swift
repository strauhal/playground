import AppKit
import AVFoundation
@testable import studiostrauhal

@main struct VideoVerification {
    static func main() async throws {
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let frames = try await VideoFrames.extract(source, into: root.appendingPathComponent("frames"), fps: 2, limit: 3) { _ in }
        precondition(frames.count == 3)
        precondition(frames.map(\.lastPathComponent) == ["frame_000000.png", "frame_000001.png", "frame_000002.png"])
        for frame in frames {
            let image = try ImageTools.read(frame)
            precondition(image.width > 0 && image.height > 0 && max(image.width, image.height) <= 2048)
        }
        var settings = GridSettings()
        settings.columns = 2; settings.rows = 2; settings.width = 64; settings.height = 64
        try await ImageTools.grid(frames, settings: settings, output: root) { _ in }
        let grids = try ImageTools.files(root)
        precondition(grids.count == 1)
        let cancelled = Task {
            try await VideoFrames.extract(source, into: root.appendingPathComponent("cancelled"), fps: 12, limit: 600) { _ in }
        }
        cancelled.cancel()
        do { _ = try await cancelled.value; preconditionFailure("Cancellation was ignored") }
        catch is CancellationError {}
        print("PASS: video sampling, limits, ordered frames, readable bounded images, grid export, cancellation")
    }
}
