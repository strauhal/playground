import AVFoundation
import AppKit

/// Bounded disk-backed sampling shared by Grid and Pix2Pix Sequence.
enum VideoFrames {
    static func isFolder(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }
    static func extract(_ url: URL, into folder: URL, fps: Double, limit: Int,
                        progress: @Sendable (Double) async -> Void) async throws -> [URL] {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0,
              let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw AppError.message("This file has no readable video track. Use a macOS-compatible video such as MOV or MP4.")
        }
        let native = Double(try await track.load(.nominalFrameRate))
        let rate = min(native > 0 ? native : 30, max(0.1, min(60, fps.isFinite ? fps : 12)))
        let count = max(1, Int(min(Double(max(1, min(10000, limit))), ceil(duration * rate))))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 2048, height: 2048)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        var files: [URL] = []
        for index in 0..<count {
            try Task.checkCancellation()
            let frame = try await generator.image(at: CMTime(seconds: Double(index) / rate, preferredTimescale: 60000)).image
            try Task.checkCancellation()
            let file = folder.appendingPathComponent(String(format: "frame_%06d.png", index))
            try ImageTools.save(frame, file)
            files.append(file)
            await progress(Double(index + 1) / Double(count))
        }
        return files
    }
}
