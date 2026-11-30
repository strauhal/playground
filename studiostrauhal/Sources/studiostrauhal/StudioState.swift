import AppKit
import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

@MainActor final class StudioState: ObservableObject {
    private let defaults: UserDefaults
    private static let settingsKey = "canny.parameters.v1"
    @Published var parameters = Parameters() {
        didSet {
            SavedSettings.write(parameters, key: Self.settingsKey, defaults: defaults)
            preview()
        }
    }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        parameters = SavedSettings.read(Parameters.self, key: Self.settingsKey, defaults: defaults) ?? Parameters()
    }
    @Published var source: NSImage?
    @Published var result: NSImage?
    @Published var url: URL?
    @Published var duration = 0.0
    @Published var fps = 30.0
    @Published var position = 0.0 { didSet { preview() } }
    @Published var status = "Open an image or video to begin"
    @Published var error: String?
    @Published var busy = false
    @Published var progress = 0.0
    @Published var output: URL?
    @Published var playing = false
    private var previewTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var playTask: Task<Void, Never>?
    var frames: Int { max(1, Int(ceil(duration * fps))) }

    func choose() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.image, .movie]; panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }
    func load(_ file: URL) {
        guard !busy else { return }
        stop(); loadTask?.cancel(); previewTask?.cancel()
        url = nil; source = nil; result = nil; duration = 0; status = "Opening \(file.lastPathComponent)…"
        loadTask = Task {
            do {
                if NSImage(contentsOf: file) != nil {
                    url = file; position = 0; status = "Image ready · export matches preview"
                } else {
                    let asset = AVURLAsset(url: file)
                    let seconds = try await asset.load(.duration).seconds
                    guard seconds.isFinite && seconds > 0, let track = try await asset.loadTracks(withMediaType: .video).first else { throw CocoaError(.fileReadCorruptFile) }
                    let rate = try await track.load(.nominalFrameRate)
                    try Task.checkCancellation()
                    duration = seconds; fps = rate > 0 ? min(240,Double(rate)) : 30
                    url = file; position = 0; status = "Video ready · \(frames) sampled frames"
                }
            } catch is CancellationError {} catch { self.error = error.localizedDescription; status = "Could not open media" }
        }
    }
    nonisolated static func image(_ url: URL, time: Double, video: Bool) async throws -> CGImage {
        if video {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
            do { generator.maximumSize = CGSize(width: 1100, height: 800) }
            return try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000)).image
        }
        guard let image = NSImage(contentsOf: url), let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { throw CocoaError(.fileReadCorruptFile) }
        if max(cg.width,cg.height) > 1100 {
            let ratio = 1100 / Double(max(cg.width,cg.height))
            let ctx = CGContext(data: nil, width: max(1,Int(Double(cg.width)*ratio)), height: max(1,Int(Double(cg.height)*ratio)), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(cg, in: CGRect(x: 0,y: 0,width: ctx.width,height: ctx.height)); return ctx.makeImage()!
        }
        return cg
    }
    func preview() {
        previewTask?.cancel()
        guard let url else { return }
        let p = parameters, time = position, video = duration > 0
        previewTask = Task {
            do {
                try await Task.sleep(nanoseconds: 50_000_000)
                let pair = try await Task.detached(priority: .userInitiated) {
                    let original = try await Self.image(url, time: time, video: video)
                    return (original, try EdgeProcessor.render(original,p))
                }.value
                try Task.checkCancellation()
                source = NSImage(cgImage: pair.0, size: .zero); result = NSImage(cgImage: pair.1, size: .zero)
            } catch is CancellationError {} catch { self.error = error.localizedDescription }
        }
    }
    func togglePlay() {
        if playing { stop(); return }
        guard duration > 0 else { return }; playing = true
        playTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 150_000_000)
                if Task.isCancelled { break }
                position = position + 0.15 >= duration ? 0 : position + 0.15
            }
        }
    }
    func stop() { playTask?.cancel(); playing = false }
    nonisolated static func write(_ cg: CGImage, to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let data = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url, options: .atomic)
    }
    func export(sequence: Bool) {
        guard let url, !busy else { return }
        stop()
        let panel = NSSavePanel()
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "_canny_frames"
        panel.title = "Export Canny Folder"
        panel.prompt = "Export Folder"
        guard panel.runModal() == .OK, let target = panel.url else { return }
        if FileManager.default.fileExists(atPath: target.path) { error = "Choose a new folder name for the frame sequence."; return }
        let p = parameters, rate = fps, time = position, video = duration > 0, count = sequence ? frames : 1
        busy = true; progress = 0; status = "Exporting…"
        exportTask = Task {
            var completed = 0
            do {
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
                for i in 0..<count {
                    try Task.checkCancellation()
                    let destination = sequence ? target.appendingPathComponent(String(format: "frame_%06d.png",i)) : target.appendingPathComponent("canny.png")
                    try await Task.detached {
                        let cg = try await Self.image(url,time: sequence ? Double(i)/rate : time,video: video)
                        try Self.write(EdgeProcessor.render(cg,p),to: destination)
                    }.value
                    completed += 1; progress = Double(completed)/Double(count)
                    status = "Exporting \(completed) / \(count)"
                }
                output = target; status = "Exported \(count) \(count == 1 ? "frame" : "frames")"
            } catch is CancellationError { output = sequence ? target : nil; status = "Cancelled · \(completed) frames saved" }
            catch { self.error = error.localizedDescription; status = "Export stopped · \(completed) frames saved"; if sequence { output = target } }
            busy = false
        }
    }
    func cancel() { exportTask?.cancel() }
}
