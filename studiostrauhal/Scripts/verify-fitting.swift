import AppKit
@testable import studiostrauhal

func XCTUnwrap<T>(_ value: T?) throws -> T {
    guard let value else { throw CocoaError(.coderInvalidValue) }
    return value
}
func XCTAssertEqual<T: Equatable>(_ a: T, _ b: T) { precondition(a == b, "\(a) != \(b)") }
func XCTAssertEqual(_ a: CGFloat, _ b: CGFloat, accuracy: CGFloat) { precondition(abs(a-b) <= accuracy) }
@main struct StudioVerification {
    @MainActor static func main() async throws {
        let tests = StudioVerification()
        try tests.testPortraitAndLandscapeFitting()
        try tests.testFolderEnumeration()
        let suite = "studiostrauhal-verification-" + UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let first = AppState(defaults: preferences)
        first.preset = .cats; first.exportSize = .px256; first.keepWholeImage = true
        first.sequenceFPS = 7; first.sequenceFrameLimit = 39
        first.temporalEnabled = false; first.temporalStrength = 0.91
        first.folderUseCanny = true; first.folderKeepInputs = true; first.showFolderInput = false
        first.keepNeuralJunk = true; first.cleanupStrength = 0.37
        first.pixelArtEnabled = false; first.pixelGrid = 32; first.paletteLevels = 3
        let restored = AppState(defaults: preferences)
        precondition(restored.preset == .cats && restored.exportSize == .px256 && restored.keepWholeImage)
        precondition(restored.sequenceFPS == 7 && restored.sequenceFrameLimit == 39)
        precondition(!restored.temporalEnabled && restored.temporalStrength == 0.91)
        precondition(restored.folderUseCanny && restored.folderKeepInputs && !restored.showFolderInput)
        precondition(restored.keepNeuralJunk && restored.cleanupStrength == 0.37)
        precondition(!restored.pixelArtEnabled && restored.pixelGrid == 32 && restored.paletteLevels == 3)
        print("PASS: every sequence control persists across state recreation")
        let expected = URL(fileURLWithPath: "/tmp/studiostrauhal-drop-test.png")
        let dropped: URL = await withCheckedContinuation { continuation in
            let accepted = FileDrop.accept([NSItemProvider(object: expected as NSURL)]) { url in
                continuation.resume(returning: url)
            }
            precondition(accepted)
        }
        precondition(dropped == expected)
        precondition(!FileDrop.accept([NSItemProvider(object: "not a file" as NSString)]) { _ in
            preconditionFailure("Non-file drop should not load")
        })
        print("PASS: Finder URL drop decoding and rejection of non-file drops")
        print("PASS: portrait/landscape crop and white borders; natural folder ordering and filtering")
    }
    @MainActor func testPortraitAndLandscapeFitting() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let state = AppState()
        for (width, height) in [(400, 200), (200, 400)] {
            let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let source = folder.appendingPathComponent("source.png")
            try ImageTools.save(context.makeImage()!, source)
            for margins in [false, true] {
                state.keepWholeImage = margins
                state.loadInput(source)
                let prepared = try XCTUnwrap(state.inputURL)
                defer { try? FileManager.default.removeItem(at: prepared) }
                let cg = try ImageTools.read(prepared)
                XCTAssertEqual(cg.width, cg.height)
                let bitmap = NSBitmapImageRep(cgImage: cg)
                let corner = try XCTUnwrap(bitmap.colorAt(x: 1, y: 1)?.usingColorSpace(.deviceRGB))
                XCTAssertEqual(corner.redComponent, margins ? 1 : 0, accuracy: 0.03)
                let middle = try XCTUnwrap(bitmap.colorAt(x: cg.width/2, y: cg.height/2)?.usingColorSpace(.deviceRGB))
                XCTAssertEqual(middle.redComponent, 0, accuracy: 0.03)
            }
        }
    }
    func testFolderEnumeration() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["frame10.png", "frame2.png", ".hidden.png", "notes.txt"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("nested.png"), withIntermediateDirectories: false)
        XCTAssertEqual(try ImageTools.files(folder).map(\.lastPathComponent), ["frame2.png", "frame10.png"])
    }
}
