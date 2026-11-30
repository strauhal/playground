import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct GridSettings: Sendable, Codable, Equatable {
    var columns = 20
    var rows = 20
    var width = 400
    var height = 400
    var start = 0
    // Optional storage lets preferences from older versions decode unchanged.
    private var overlayEnabled: Bool?
    var gridOverlay: Bool {
        get { overlayEnabled ?? false }
        set { overlayEnabled = newValue }
    }
    var lineColorMode: String?
    var customRed: Double?
    var customGreen: Double?
    var customBlue: Double?
    var lineColor: CGColor {
        switch lineColorMode ?? "White" {
        case "Black": return CGColor(gray: 0, alpha: 1)
        case "Custom": return CGColor(red: customRed ?? 1, green: customGreen ?? 0, blue: customBlue ?? 0, alpha: 1)
        default: return CGColor(gray: 1, alpha: 1)
        }
    }
    func validate() throws {
        guard (1...200).contains(columns), (1...200).contains(rows), (1...8192).contains(width), (1...8192).contains(height), start >= 0 else { throw ToolError.invalid }
    }
}
enum ToolError: LocalizedError {
    case invalid, empty, oversized, unreadable(String)
    var errorDescription: String? {
        switch self {
        case .invalid: return "Use 1–200 rows/columns, 1–8192 pixel tiles, and a nonnegative starting number."
        case .empty: return "No supported images were found in this folder."
        case .oversized: return "This grid exceeds 100 million pixels. Reduce the tile size or grid dimensions."
        case .unreadable(let name): return "Could not read image: \(name)"
        }
    }
}
enum ImageTools {
    static func read(_ url: URL) throws -> CGImage {
        guard let image = NSImage(contentsOf: url), let cg = image.cgImage(forProposedRect: nil,context: nil,hints: nil) else { throw ToolError.unreadable(url.lastPathComponent) }
        return cg
    }
    static func save(_ image: CGImage, _ url: URL) throws {
        guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png,properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url, options: .atomic)
    }
    static func files(_ folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder,includingPropertiesForKeys: [.isRegularFileKey],options: [.skipsHiddenFiles]).filter {
            ["png","jpg","jpeg","tif","tiff","bmp","heic"].contains($0.pathExtension.lowercased()) && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
    static func grid(_ files: [URL], settings s: GridSettings, output: URL, progress: @Sendable (Double) async -> Void) async throws {
        try s.validate()
        guard !files.isEmpty else { throw ToolError.empty }
        let width = s.width*s.columns, height = s.height*s.rows, capacity = s.columns*s.rows
        guard width*height <= 100_000_000 else { throw ToolError.oversized }
        let pages = (files.count+capacity-1)/capacity
        for page in 0..<pages {
            try Task.checkCancellation()
            try autoreleasepool {
                guard let ctx = CGContext(data: nil,width: width,height: height,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ToolError.oversized }
                ctx.setFillColor(CGColor(gray: 0,alpha: 1)); ctx.fill(CGRect(x: 0,y: 0,width: width,height: height))
                ctx.interpolationQuality = .high
                for i in 0..<min(capacity,files.count-page*capacity) {
                    try Task.checkCancellation()
                    let image = try read(files[page*capacity+i])
                    // Core Graphics drawing starts at the bottom; place row zero at the top.
                    ctx.draw(image,in: CGRect(x: (i%s.columns)*s.width,y: height-(i/s.columns+1)*s.height,width: s.width,height: s.height))
                }
                if s.gridOverlay {
                    // Integer pixel rectangles avoid antialiased or doubled strokes.
                    ctx.setShouldAntialias(false)
                    ctx.setFillColor(s.lineColor)
                    for column in 0...s.columns {
                        let x = min(column * s.width, width - 1)
                        ctx.fill(CGRect(x: x, y: 0, width: 1, height: height))
                    }
                    for row in 0...s.rows {
                        let y = max(0, height - 1 - row * s.height)
                        ctx.fill(CGRect(x: 0, y: y, width: width, height: 1))
                    }
                }
                guard let image = ctx.makeImage() else { throw ToolError.oversized }
                try save(image,output.appendingPathComponent(String(format: "grid_%06d.png",page+s.start)))
            }
            await progress(Double(page+1)/Double(pages))
        }
    }
    static func slice(_ url: URL, settings s: GridSettings, output: URL, progress: @Sendable (Double) async -> Void) async throws {
        try s.validate()
        let image = try read(url)
        guard s.columns <= image.width && s.rows <= image.height else { throw ToolError.invalid }
        for row in 0..<s.rows {
            for col in 0..<s.columns {
                try Task.checkCancellation()
                // Proportional integer boundaries include every pixel, even for nondivisible sizes.
                let x = col*image.width/s.columns, y = row*image.height/s.rows
                let right = (col+1)*image.width/s.columns, bottom = (row+1)*image.height/s.rows
                guard let tile = image.cropping(to: CGRect(x: x,y: y,width: right-x,height: bottom-y)) else { throw ToolError.invalid }
                try save(tile,output.appendingPathComponent(String(format: "frame_%06d.png",s.start+row*s.columns+col)))
            }
            await progress(Double(row+1)/Double(s.rows))
        }
    }
}

@MainActor final class ImageToolsState: ObservableObject {
    @Published var sampleFPS = 12.0
    @Published var frameLimit = 600
    @Published var input: URL?
    private let defaults: UserDefaults
    private let settingsKey: String
    @Published var settings = GridSettings() {
        didSet { SavedSettings.write(settings, key: settingsKey, defaults: defaults) }
    }
    init(slice: Bool, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settingsKey = slice ? "slice.settings.v1" : "grid.settings.v1"
        settings = SavedSettings.read(GridSettings.self, key: settingsKey, defaults: defaults) ?? GridSettings()
    }
    @Published var busy = false
    @Published var progress = 0.0
    @Published var status = "Choose your source to begin"
    @Published var error: String?
    @Published var output: URL?
    private var task: Task<Void, Never>?
    func choose(slice: Bool) {
        let p = NSOpenPanel(); p.canChooseDirectories = !slice; p.canChooseFiles = true
        p.allowedContentTypes = slice ? [.image] : [.item]
        p.allowsOtherFileTypes = !slice
        if p.runModal() == .OK, let url = p.url { load(url, slice: slice) }
    }
    func load(_ url: URL, slice: Bool) {
        guard !busy else { return }
        do {
            if slice { _ = try ImageTools.read(url) }
            else if VideoFrames.isFolder(url) { guard !(try ImageTools.files(url)).isEmpty else { throw ToolError.empty } }
            input = url; status = "Ready"
        } catch { self.error = error.localizedDescription }
    }
    func run(slice: Bool) {
        guard let input, !busy else { return }
        do { try settings.validate() } catch { self.error = error.localizedDescription; return }
        let p = NSSavePanel(); p.nameFieldStringValue = slice ? "sliced_frames" : "image_grids"
        guard p.runModal() == .OK, let destination = p.url else { return }
        guard !FileManager.default.fileExists(atPath: destination.path) else { error = "Choose a new output folder name."; return }
        let settings = settings
        let rate = sampleFPS, limit = frameLimit
        busy = true; progress = 0; status = "Processing…"
        task = Task {
            let worker = Task.detached {
                try FileManager.default.createDirectory(at: destination,withIntermediateDirectories: false)
                let update: @Sendable (Double) async -> Void = { value in await MainActor.run { self.progress = value } }
                if slice { try await ImageTools.slice(input,settings: settings,output: destination,progress: update) }
                else {
                    let extraction = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                    defer { try? FileManager.default.removeItem(at: extraction) }
                    let files: [URL]
                    if VideoFrames.isFolder(input) { files = try ImageTools.files(input) }
                    else {
                        await MainActor.run { self.status = "Extracting video frames…" }
                        files = try await VideoFrames.extract(input, into: extraction, fps: rate, limit: limit) { value in await update(value * 0.5) }
                    }
                    await MainActor.run { self.status = "Building grids…" }
                    try await ImageTools.grid(files, settings: settings, output: destination) { value in await update(0.5 + value * 0.5) }
                }
            }
            do {
                try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                status = "Export complete"
            } catch is CancellationError { status = "Cancelled · completed images kept" }
            catch { self.error = error.localizedDescription; status = "Export stopped" }
            output = destination; busy = false
        }
    }
    func cancel() { task?.cancel() }
}
struct ImageToolsView: View {
    let slice: Bool
    @StateObject private var s: ImageToolsState
    init(slice: Bool) {
        self.slice = slice
        _s = StateObject(wrappedValue: ImageToolsState(slice: slice))
    }
    var body: some View {
        VStack(alignment: .leading,spacing: 22) {
            Text(slice ? "Slice Studio" : "Grid Studio").font(.largeTitle.bold())
            Text(slice ? "Split any image into frames, left to right, top to bottom." : "Arrange images from a folder or video left to right, top to bottom across numbered grid pages.").foregroundStyle(.secondary)
            GroupBox {
                VStack(alignment: .leading,spacing: 18) {
                    Button(slice ? "Choose Image…" : "Choose Folder or Video…") { s.choose(slice: slice) }
                    if !slice, let source = s.input, !VideoFrames.isFolder(source) {
                        HStack {
                            Text("Sample FPS")
                            TextField("FPS", value: $s.sampleFPS, format: .number).frame(width: 65)
                            Text("Max frames")
                            TextField("Limit", value: $s.frameLimit, format: .number).frame(width: 75)
                        }
                        Text("Samples from the start up to the frame limit, at up to 2048 px per frame.").font(.caption).foregroundStyle(.secondary)
                    }
                    Text(s.input?.path ?? (slice ? "Drop an image here" : "Drop an image folder or video here")).font(.caption).textSelection(.enabled)
                    HStack {
                        number("Columns",value: $s.settings.columns)
                        number("Rows",value: $s.settings.rows)
                        number("Start number",value: $s.settings.start)
                    }
                    if !slice {
                        Toggle("Grid overlay", isOn: $s.settings.gridOverlay)
                        if s.settings.gridOverlay {
                            Picker("Line color", selection: Binding(
                                get: { s.settings.lineColorMode ?? "White" },
                                set: { s.settings.lineColorMode = $0 }
                            )) {
                                Text("Black").tag("Black")
                                Text("White").tag("White")
                                Text("Custom").tag("Custom")
                            }.pickerStyle(.segmented)
                            if s.settings.lineColorMode == "Custom" {
                                ColorPicker("Custom line color", selection: Binding(
                                    get: { Color(cgColor: s.settings.lineColor) },
                                    set: { color in
                                        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                                        s.settings.customRed = rgb.redComponent
                                        s.settings.customGreen = rgb.greenComponent
                                        s.settings.customBlue = rgb.blueComponent
                                    }
                                ), supportsOpacity: false)
                            }
                        }
                        Text("Draw 1 px lines at every cell boundary, including the outer border.").font(.caption).foregroundStyle(.secondary)
                        HStack { number("Tile width (px)",value: $s.settings.width); number("Tile height (px)",value: $s.settings.height) }
                        Text("Natural filename order: frame_2 before frame_10. Images stretch to the tile size. Empty cells are black. PNG output.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Rows and columns divide the entire source image. Remainder pixels are included; tile sizes may differ by one pixel. PNG output.").font(.caption).foregroundStyle(.secondary)
                    }
                    Button(slice ? "Export Sliced Frames…" : "Export Grids…") { s.run(slice: slice) }.buttonStyle(.borderedProminent).tint(.purple).disabled(s.input == nil)
                }.padding(16)
            }.disabled(s.busy)
            if s.busy { ProgressView(value: s.progress); Button("Cancel",action: s.cancel) }
            Text(s.status).font(.callout).foregroundStyle(.secondary)
            if let output = s.output { Button("Show Output in Finder") { NSWorkspace.shared.activateFileViewerSelecting([output]) } }
            Spacer()
        }.padding(30).frame(maxWidth: 900,maxHeight: .infinity,alignment: .topLeading)
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: nil) { providers in
            guard !s.busy else { return false }
            return FileDrop.accept(providers) { s.load($0, slice: slice) }
        }
        .alert("Image Tools",isPresented: Binding(get: { s.error != nil },set: { if !$0 { s.error = nil } })) { Button("OK",role: .cancel) {} } message: { Text(s.error ?? "") }
    }
    func number(_ title: String,value: Binding<Int>) -> some View {
        VStack(alignment: .leading) { Text(title).font(.caption); TextField(title,value: value,format: .number).textFieldStyle(.roundedBorder) }
    }
}
